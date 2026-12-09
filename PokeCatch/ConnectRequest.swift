import Foundation

struct ConnectRequest {
    let host: String
    let remaining: Data

    enum ParseError: Error {
        case headerTooLarge, unsupportedRequest
    }

    static func parse(_ data: Data) throws -> ConnectRequest? {
        let separator = Data("\r\n\r\n".utf8)
        guard let range = data.range(of: separator) else {
            if data.count > 16_384 { throw ParseError.headerTooLarge }
            return nil
        }
        guard range.upperBound <= 16_384 else { throw ParseError.headerTooLarge }
        let header = String(decoding: data[..<range.lowerBound], as: UTF8.self)
        let parts = (header.components(separatedBy: "\r\n").first ?? "").split(separator: " ")
        guard parts.count == 3, parts[0] == "CONNECT",
              parts[2] == "HTTP/1.1" || parts[2] == "HTTP/1.0" else {
            throw ParseError.unsupportedRequest
        }
        let address = parts[1].split(separator: ":", omittingEmptySubsequences: false)
        guard address.count == 2, address[1] == "443", !address[0].isEmpty,
              address[0].utf8.allSatisfy({ byte in
                  (65...90).contains(byte) || (97...122).contains(byte)
                      || (48...57).contains(byte) || byte == 45 || byte == 46
              }) else { throw ParseError.unsupportedRequest }
        return ConnectRequest(host: String(address[0]), remaining: Data(data[range.upperBound...]))
    }
}
