import Foundation

enum GameSpeedAdapter {
    static let speeds = [1, 5, 10, 15, 20]
    static let original = "return bo(co || config.SPEEDS.includes(y) ? Math.max(1, y) : Math.max(1, ...config.SPEEDS.filter(ae => ae <= y)))"

    static func adapt(_ source: String) -> String? {
        guard source.components(separatedBy: original).count == 2 else { return nil }
        let replacement = "return (window.__POKECATCH_SPEED_V1__ && window.__POKECATCH_SPEED_V1__.enabled === true && [1,5,10,15,20].includes(window.__POKECATCH_SPEED_V1__.speed)) ? window.__POKECATCH_SPEED_V1__.speed : bo(co || config.SPEEDS.includes(y) ? Math.max(1, y) : Math.max(1, ...config.SPEEDS.filter(ae => ae <= y)))"
        return "window.__POKECATCH_NATIVE_SPEED_READY__=true;\n" + source.replacingOccurrences(of: original, with: replacement)
    }

    static func sourceURL(for url: URL) -> URL? {
        guard var parts = URLComponents(url: url, resolvingAgainstBaseURL: false),
              parts.scheme == "pokecatch-script", parts.host == "cqmth.asia",
              parts.port == nil, parts.user == nil, parts.password == nil,
              parts.path.range(of: #"^/bundle/app\.[A-Za-z0-9]+\.js$"#, options: .regularExpression) != nil
        else { return nil }
        parts.scheme = "https"
        return parts.url
    }
}
