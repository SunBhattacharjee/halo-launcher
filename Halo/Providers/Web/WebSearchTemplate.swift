import Foundation

enum WebSearchTemplate {
    static let placeholder = "{query}"
    private static let placeholderAliases = ["{query}", "%7Bquery%7D", "%s"]
    private static let queryParameters = [
        "q", "query", "search_query", "searchquery", "search", "search_term", "searchterm",
        "searchtext", "field-keywords", "_nkw", "keywords", "keyword", "term", "text", "wd", "k", "s"
    ]

    static func make(from address: String, requiresPlaceholder: Bool = true) -> String? {
        let trimmed = address.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !trimmed.contains(where: \.isWhitespace) else { return nil }
        let withScheme = hasScheme(trimmed) ? trimmed : "\(defaultScheme(for: trimmed))://\(trimmed)"
        let normalized = normalizingPlaceholder(in: withScheme)
        let candidate = normalized.contains(placeholder) ? normalized : replacingSearchValue(in: normalized) ?? (requiresPlaceholder ? nil : normalized)
        guard let candidate, isUsable(candidate) else { return nil }
        return candidate
    }

    static func siteName(for template: String) -> String? {
        guard let host = WebSearchEngine(name: "", keyword: "", urlTemplate: template).url(for: "halo")?.host else { return nil }
        let labels = host.split(separator: ".").map(String.init)
        guard labels.count > 1, !labels.allSatisfy({ $0.allSatisfy(\.isNumber) }) else { return host }
        let label = labels[siteLabelIndex(in: labels)]
        return label.prefix(1).uppercased() + label.dropFirst()
    }

    static func siteLabelIndex(in labels: [String]) -> Int {
        let index = labels.count - 2
        guard index > 0, labels[index + 1].count == 2,
              ["co", "com", "org", "net", "gov", "ac"].contains(labels[index]) else { return max(index, 0) }
        return index - 1
    }

    private static func hasScheme(_ address: String) -> Bool {
        address.range(of: #"^[a-z][a-z0-9+.-]*:(?!\d)"#, options: [.regularExpression, .caseInsensitive]) != nil
    }

    private static func defaultScheme(for address: String) -> String {
        let host = address.prefix { !":/?#".contains($0) }.lowercased()
        let isIPAddress = host.contains(".") && host.allSatisfy { $0.isNumber || $0 == "." }
        return host == "localhost" || host.hasSuffix(".local") || isIPAddress ? "http" : "https"
    }

    private static func normalizingPlaceholder(in address: String) -> String {
        placeholderAliases.reduce(address) {
            $0.replacingOccurrences(of: $1, with: placeholder, options: .caseInsensitive)
        }
    }

    private static func replacingSearchValue(in address: String) -> String? {
        guard var components = URLComponents(string: address),
              var items = components.percentEncodedQueryItems,
              let index = searchItemIndex(in: items) else { return nil }
        let token = "HALO-QUERY-\(UUID().uuidString)"
        items[index].value = token
        components.percentEncodedQueryItems = items
        components.fragment = nil
        return components.string?.replacingOccurrences(of: token, with: placeholder)
    }

    private static func searchItemIndex(in items: [URLQueryItem]) -> Int? {
        for parameter in queryParameters {
            if let index = items.firstIndex(where: { $0.name.lowercased() == parameter }) { return index }
        }
        return nil
    }

    private static func isUsable(_ template: String) -> Bool {
        let engine = WebSearchEngine(name: "", keyword: "", urlTemplate: template)
        guard let url = engine.url(for: "halo"), let scheme = url.scheme?.lowercased() else { return false }
        guard scheme == "http" || scheme == "https" else { return true }
        return url.host?.isEmpty == false
    }
}
