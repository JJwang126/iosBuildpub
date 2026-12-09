import Foundation
import Darwin

final class DNSResolver {
    enum LookupError: Error { case invalidResponse, noAddresses }

    private struct Reply: Decodable {
        struct Answer: Decodable {
            let type: Int
            let data: String
        }
        let status: Int
        let answers: [Answer]?
        enum CodingKeys: String, CodingKey {
            case status = "Status"
            case answers = "Answer"
        }
    }

    private let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 10
        configuration.timeoutIntervalForResource = 15
        configuration.urlCache = nil
        return URLSession(configuration: configuration)
    }()

    func lookup(_ host: String, completion: @escaping (Result<[String], Error>) -> Void) {
        var components = URLComponents(string: "https://223.5.5.5/resolve")!
        components.queryItems = [URLQueryItem(name: "name", value: host),
                                 URLQueryItem(name: "type", value: "A")]
        var request = URLRequest(url: components.url!)
        request.setValue("application/dns-json", forHTTPHeaderField: "Accept")
        // Default URLSession trust evaluation verifies the HTTPS endpoint's certificate.
        session.dataTask(with: request) { data, response, error in
            if let error { completion(.failure(error)); return }
            guard let response = response as? HTTPURLResponse, response.statusCode == 200,
                  let data else { completion(.failure(LookupError.invalidResponse)); return }
            do { completion(.success(try Self.parse(data))) }
            catch { completion(.failure(error)) }
        }.resume()
    }

    static func parse(_ data: Data) throws -> [String] {
        let reply = try JSONDecoder().decode(Reply.self, from: data)
        guard reply.status == 0 else { throw LookupError.noAddresses }
        let addresses = (reply.answers ?? []).filter { answer in
            var address = in_addr()
            return answer.type == 1 && inet_pton(AF_INET, answer.data, &address) == 1
        }.map(\.data)
        guard !addresses.isEmpty else { throw LookupError.noAddresses }
        return addresses
    }

    deinit { session.invalidateAndCancel() }
}
