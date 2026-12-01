import Foundation

struct WebSearchEngine: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var keyword: String
    var urlTemplate: String
    var isEnabled = true
    var isFallback = false

    func url(for term: String) -> URL? {
        guard let encoded = term.addingPercentEncoding(withAllowedCharacters: .urlQueryValueAllowed) else { return nil }
        return URL(string: urlTemplate.replacingOccurrences(of: "{query}", with: encoded))
    }

    var homeURL: URL? {
        guard let url = url(for: ""), let scheme = url.scheme, let host = url.host else { return nil }
        return URL(string: "\(scheme)://\(host)")
    }

    static let defaults: [WebSearchEngine] = [
        WebSearchEngine(name: "Google", keyword: "g", urlTemplate: "https://www.google.com/search?q={query}", isFallback: true),
        WebSearchEngine(name: "DuckDuckGo", keyword: "ddg", urlTemplate: "https://duckduckgo.com/?q={query}"),
        WebSearchEngine(name: "YouTube", keyword: "yt", urlTemplate: "https://www.youtube.com/results?search_query={query}"),
        WebSearchEngine(name: "GitHub", keyword: "gh", urlTemplate: "https://github.com/search?q={query}"),
        WebSearchEngine(name: "Wikipedia", keyword: "wiki", urlTemplate: "https://en.wikipedia.org/wiki/Special:Search?search={query}"),
        WebSearchEngine(name: "Apple Maps", keyword: "maps", urlTemplate: "https://maps.apple.com/?q={query}"),
        WebSearchEngine(name: "Amazon", keyword: "amz", urlTemplate: "https://www.amazon.com/s?k={query}"),
        WebSearchEngine(name: "Stack Overflow", keyword: "so", urlTemplate: "https://stackoverflow.com/search?q={query}"),
        WebSearchEngine(name: "Google Translate", keyword: "tr", urlTemplate: "https://translate.google.com/?text={query}")
    ]
}

extension CharacterSet {
    static let urlQueryValueAllowed: CharacterSet = {
        var set = CharacterSet.urlQueryAllowed
        set.remove(charactersIn: "&+=?#/")
        return set
    }()
}

enum URLDetector {
    private static let pattern = #"^(https?://)?([a-z0-9-]+\.)+[a-z]{2,}(:\d+)?(/\S*)?$"#

    static func url(from text: String) -> URL? {
        guard !text.contains(" "), text.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil else { return nil }
        let lowered = text.lowercased()
        return URL(string: lowered.hasPrefix("http://") || lowered.hasPrefix("https://") ? text : "https://\(text)")
    }
}
