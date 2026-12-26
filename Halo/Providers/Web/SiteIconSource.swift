import Foundation

struct SiteIconSite: Hashable {
    private static let privateSuffixes: Set<String> = [
        "local", "localhost", "localdomain", "localnet", "internal", "intranet", "private",
        "lan", "home", "corp", "lab", "box", "test", "invalid", "onion", "arpa"
    ]

    let host: String
    let homeURL: URL

    init?(engine: WebSearchEngine) {
        guard let url = engine.homeURL, ["https", "http"].contains(url.scheme?.lowercased() ?? ""), url.port == nil,
              let host = url.host?.lowercased(), Self.isPublic(host),
              let homeURL = URL(string: "https://\(host)/") else { return nil }
        self.host = host
        self.homeURL = homeURL
    }

    var publicDomain: String {
        let domain = Self.domain(of: host)
        return host == "www.\(domain)" ? host : domain
    }

    static func isFetchable(_ url: URL) -> Bool {
        guard url.scheme?.lowercased() == "https", url.port == nil, let host = url.host?.lowercased() else { return false }
        return isPublic(host)
    }

    func isSameSite(as url: URL) -> Bool {
        guard let other = url.host?.lowercased() else { return false }
        return Self.domain(of: other) == Self.domain(of: host)
    }

    private static func isPublic(_ host: String) -> Bool {
        let labels = host.split(separator: ".").map(String.init)
        guard labels.count > 1, let last = labels.last, !host.contains(":"),
              !host.contains(where: { $0 == "/" || $0 == "%" }) else { return false }
        return !last.allSatisfy(\.isNumber) && !privateSuffixes.contains(last)
    }

    private static func domain(of host: String) -> String {
        let labels = host.split(separator: ".").map(String.init)
        guard labels.count > 1 else { return host }
        return labels[WebSearchTemplate.siteLabelIndex(in: labels)...].joined(separator: ".")
    }
}

enum SiteIconSource {
    static func links(inHTML html: String, baseURL: URL) -> [URL] {
        matches(#"<link\b[^>]*>"#, in: html)
            .enumerated()
            .compactMap { index, tag in candidate(tag: tag[0], order: index, baseURL: baseURL) }
            .sorted { $0.rank != $1.rank ? $0.rank > $1.rank : $0.order < $1.order }
            .map(\.url)
    }

    static func wellKnown(for site: SiteIconSite) -> [URL] {
        ["/apple-touch-icon.png", "/favicon.ico"].compactMap { URL(string: $0, relativeTo: site.homeURL)?.absoluteURL }
    }

    static func fallback(for site: SiteIconSite) -> URL? {
        URL(string: "https://icons.duckduckgo.com/ip3/\(site.publicDomain).ico")
    }

    private static func candidate(tag: String, order: Int, baseURL: URL) -> (url: URL, rank: Int, order: Int)? {
        let attributes = attributes(of: tag)
        let rel = (attributes["rel"] ?? "").lowercased().split(whereSeparator: \.isWhitespace)
        let isTouchIcon = rel.contains { $0.hasPrefix("apple-touch-icon") }
        guard isTouchIcon || rel.contains("icon"), let href = attributes["href"], !href.isEmpty else { return nil }
        guard let url = URL(string: href.replacingOccurrences(of: "&amp;", with: "&"), relativeTo: baseURL)?.absoluteURL,
              SiteIconSite.isFetchable(url),
              url.pathExtension.lowercased() != "svg", attributes["type"]?.lowercased().contains("svg") != true else { return nil }
        let size = attributes["sizes"].flatMap { Int($0.lowercased().prefix { $0.isNumber }) } ?? 0
        return (url, isTouchIcon ? 1000 + size : size, order)
    }

    private static func attributes(of tag: String) -> [String: String] {
        matches(#"([a-zA-Z-]+)\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s"'>]+))"#, in: tag)
            .reduce(into: [:]) { result, groups in
                let name = groups[1].lowercased()
                if result[name] == nil { result[name] = groups[2] + groups[3] + groups[4] }
            }
    }

    private static func matches(_ pattern: String, in text: String) -> [[String]] {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) else { return [] }
        return regex.matches(in: text, range: NSRange(text.startIndex..., in: text)).map { match in
            (0..<match.numberOfRanges).map { index in
                Range(match.range(at: index), in: text).map { String(text[$0]) } ?? ""
            }
        }
    }
}
