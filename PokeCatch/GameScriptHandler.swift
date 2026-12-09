import Foundation
import WebKit
import Network

/// Loads only the public domestic game bundle. HTTPS trust evaluation stays enabled.
final class GameScriptHandler: NSObject, WKURLSchemeHandler {
    private struct Request {
        let schemeTask: WKURLSchemeTask
        var download: URLSessionDataTask?
    }
    private var requests: [ObjectIdentifier: Request] = [:]
    private let proxy = LocalDNSProxy()
    private var session: URLSession?
    private var starting = false

    func webView(_ webView: WKWebView, start urlSchemeTask: WKURLSchemeTask) {
        guard let url = urlSchemeTask.request.url, GameSpeedAdapter.sourceURL(for: url) != nil else {
            urlSchemeTask.didFailWithError(URLError(.unsupportedURL))
            return
        }
        let id = ObjectIdentifier(urlSchemeTask as AnyObject)
        requests[id] = Request(schemeTask: urlSchemeTask)
        if session != nil { download(id); return }
        guard !starting else { return }
        starting = true
        proxy.start { [weak self] result in
            DispatchQueue.main.async {
                guard let self else { return }
                self.starting = false
                switch result {
                case .success(let port):
                    let config = URLSessionConfiguration.ephemeral
                    config.timeoutIntervalForRequest = 20
                    config.timeoutIntervalForResource = 40
                    config.urlCache = nil
                    let endpoint = NWEndpoint.hostPort(host: "127.0.0.1", port: NWEndpoint.Port(rawValue: port)!)
                    config.proxyConfigurations = [ProxyConfiguration(httpCONNECTProxy: endpoint)]
                    self.session = URLSession(configuration: config)
                    for id in Array(self.requests.keys) { self.download(id) }
                case .failure(let error):
                    let pending = Array(self.requests.values)
                    self.requests.removeAll()
                    pending.forEach { $0.schemeTask.didFailWithError(error) }
                }
            }
        }
    }

    private func download(_ id: ObjectIdentifier) {
        guard let request = requests[id], request.download == nil,
              let resourceURL = request.schemeTask.request.url,
              let url = GameSpeedAdapter.sourceURL(for: resourceURL), let session else { return }
        let task = session.dataTask(with: url) { [weak self] data, response, error in
            DispatchQueue.main.async {
                guard let self, let request = self.requests.removeValue(forKey: id) else { return }
                if let error { request.schemeTask.didFailWithError(error); return }
                guard let response = response as? HTTPURLResponse, response.statusCode == 200,
                      response.url == url, let data, data.count <= 16 * 1024 * 1024,
                      let source = String(data: data, encoding: .utf8) else {
                    request.schemeTask.didFailWithError(URLError(.badServerResponse))
                    return
                }
                let body = GameSpeedAdapter.adapt(source).map { Data($0.utf8) } ?? data
                let scriptResponse = HTTPURLResponse(url: resourceURL, statusCode: 200, httpVersion: "HTTP/1.1",
                    headerFields: ["Content-Type": "application/javascript; charset=utf-8",
                                   "Access-Control-Allow-Origin": "https://cqmth.asia",
                                   "Cache-Control": "no-store"])!
                request.schemeTask.didReceive(scriptResponse)
                request.schemeTask.didReceive(body)
                request.schemeTask.didFinish()
            }
        }
        requests[id]?.download = task
        task.resume()
    }

    func webView(_ webView: WKWebView, stop urlSchemeTask: WKURLSchemeTask) {
        requests.removeValue(forKey: ObjectIdentifier(urlSchemeTask as AnyObject))?.download?.cancel()
    }

    deinit {
        session?.invalidateAndCancel()
        proxy.stop()
    }
}
