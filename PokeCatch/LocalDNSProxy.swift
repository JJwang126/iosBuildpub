import Foundation
import Network

/// Local CONNECT transport only. WebKit performs end-to-end TLS; no traffic is decrypted here.
final class LocalDNSProxy {
    private let queue = DispatchQueue(label: "PokeCatch.local-dns-proxy")
    private let resolver = DNSResolver()
    private var listener: NWListener?
    private var tunnels: [UUID: Tunnel] = [:]

    func start(completion: @escaping (Result<UInt16, Error>) -> Void) {
        queue.async {
            do {
                let parameters = NWParameters.tcp
                parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
                let listener = try NWListener(using: parameters)
                self.listener = listener
                var didComplete = false
                listener.stateUpdateHandler = { state in
                    switch state {
                    case .ready:
                        guard !didComplete, let port = listener.port else { return }
                        didComplete = true
                        completion(.success(port.rawValue))
                    case .failed(let error):
                        if !didComplete { didComplete = true; completion(.failure(error)) }
                        self.stopOnQueue()
                    default: break
                    }
                }
                listener.newConnectionHandler = { client in
                    let id = UUID()
                    let tunnel = Tunnel(client: client, resolver: self.resolver, queue: self.queue) {
                        self.tunnels.removeValue(forKey: id)
                    }
                    self.tunnels[id] = tunnel
                    tunnel.start()
                }
                listener.start(queue: self.queue)
            } catch { completion(.failure(error)) }
        }
    }

    func stop() { queue.async { self.stopOnQueue() } }

    private func stopOnQueue() {
        listener?.stateUpdateHandler = nil
        listener?.newConnectionHandler = nil
        listener?.cancel()
        listener = nil
        let active = Array(tunnels.values)
        active.forEach { $0.finish() }
        tunnels.removeAll()
    }
}

private final class Tunnel {
    private let client: NWConnection
    private let resolver: DNSResolver
    private let queue: DispatchQueue
    private let onFinish: () -> Void
    private var upstream: NWConnection?
    private var buffer = Data()
    private var host = ""
    private var addresses: [String] = []
    private var triedFallback = false
    private var established = false
    private var finished = false
    private var timeout: DispatchWorkItem?

    init(client: NWConnection, resolver: DNSResolver, queue: DispatchQueue,
         onFinish: @escaping () -> Void) {
        self.client = client
        self.resolver = resolver
        self.queue = queue
        self.onFinish = onFinish
    }

    func start() {
        client.stateUpdateHandler = { [weak self] state in
            guard let self else { return }
            switch state {
            case .ready: self.readHeader()
            case .failed, .cancelled: self.finish()
            default: break
            }
        }
        setTimeout { [weak self] in self?.finish() }
        client.start(queue: queue)
    }

    private func readHeader() {
        client.receive(minimumIncompleteLength: 1, maximumLength: 16_384) { [weak self] data, _, done, error in
            guard let self, !self.finished else { return }
            if let data { self.buffer.append(data) }
            do {
                if let request = try ConnectRequest.parse(self.buffer) {
                    self.host = request.host
                    self.buffer = request.remaining
                    self.connect(to: request.host)
                } else if done || error != nil { self.finish() }
                else { self.readHeader() }
            } catch { self.reject("405 Method Not Allowed") }
        }
    }

    private func connect(to address: String) {
        guard !finished else { return }
        let connection = NWConnection(host: NWEndpoint.Host(address), port: 443, using: .tcp)
        upstream = connection
        connection.stateUpdateHandler = { [weak self, weak connection] state in
            guard let self, let connection, self.upstream === connection, !self.finished else { return }
            switch state {
            case .ready:
                self.timeout?.cancel()
                self.established = true
                self.client.send(content: Data("HTTP/1.1 200 Connection Established\r\n\r\n".utf8),
                                 completion: .contentProcessed { error in
                    if error != nil { self.finish(); return }
                    if !self.buffer.isEmpty {
                        connection.send(content: self.buffer, completion: .contentProcessed { error in
                            if error != nil { self.finish() }
                        })
                        self.buffer.removeAll()
                    }
                    self.pipe(from: self.client, to: connection)
                    self.pipe(from: connection, to: self.client)
                })
            case .waiting, .failed: self.connectionFailed()
            default: break
            }
        }
        setTimeout { [weak self] in self?.connectionFailed() }
        connection.start(queue: queue)
    }

    private func connectionFailed() {
        guard !finished else { return }
        timeout?.cancel()
        upstream?.stateUpdateHandler = nil
        upstream?.cancel()
        upstream = nil
        if established { finish(); return }
        if !triedFallback {
            triedFallback = true
            resolver.lookup(host) { [weak self] result in
                guard let self else { return }
                self.queue.async {
                    guard !self.finished else { return }
                    switch result {
                    case .success(let addresses):
                        self.addresses = addresses
                        self.connectNextAddress()
                    case .failure: self.reject("502 Bad Gateway")
                    }
                }
            }
        } else { connectNextAddress() }
    }

    private func connectNextAddress() {
        guard !addresses.isEmpty else { reject("502 Bad Gateway"); return }
        connect(to: addresses.removeFirst())
    }

    private func pipe(from source: NWConnection, to destination: NWConnection) {
        guard !finished else { return }
        source.receive(minimumIncompleteLength: 1, maximumLength: 65_536) { [weak self] data, _, done, error in
            guard let self, !self.finished else { return }
            if let data, !data.isEmpty {
                destination.send(content: data, completion: .contentProcessed { sendError in
                    if sendError != nil || error != nil || done { self.finish() }
                    else { self.pipe(from: source, to: destination) }
                })
            } else if done || error != nil { self.finish() }
            else { self.pipe(from: source, to: destination) }
        }
    }

    private func reject(_ status: String) {
        guard !finished else { return }
        client.send(content: Data("HTTP/1.1 \(status)\r\nContent-Length: 0\r\n\r\n".utf8),
                    completion: .contentProcessed { _ in self.finish() })
    }

    private func setTimeout(_ action: @escaping () -> Void) {
        timeout?.cancel()
        let work = DispatchWorkItem(block: action)
        timeout = work
        queue.asyncAfter(deadline: .now() + 10, execute: work)
    }

    func finish() {
        guard !finished else { return }
        finished = true
        timeout?.cancel()
        client.stateUpdateHandler = nil
        upstream?.stateUpdateHandler = nil
        client.cancel()
        upstream?.cancel()
        onFinish()
    }
}
