import AppKit

final class WebSearchProvider: ResultProvider {
    let id = "web"
    var isEnabled: Bool { FeatureFlags.isEnabled(.webSearch) }
    let usesCustomKeywords = true
    var builtInKeywords: () -> Set<String> = { [] }
    private let preferences: Preferences

    init(preferences: Preferences) {
        self.preferences = preferences
    }

    var routedKeywords: Set<String> {
        let reserved = builtInKeywords()
        return Set(enabledEngines.map { $0.keyword.lowercased() }.filter { !$0.isEmpty && !reserved.contains($0) })
    }

    private var enabledEngines: [WebSearchEngine] {
        preferences.webSearchEngines.filter { $0.isEnabled }
    }

    func results(for query: Query) -> [ResultItem] {
        guard query.mode == .all, !query.isEmpty else { return [] }
        let engines = enabledEngines
        if query.hasKeywordSeparator, routedKeywords.contains(query.keyword),
           let engine = engines.first(where: { $0.keyword.lowercased() == query.keyword }) {
            return [keywordItem(engine, term: query.remainder)]
        }
        var items: [ResultItem] = []
        if let detected = URLDetector.detect(query.text) {
            items.append(urlItem(detected.url, score: detected.isExplicit ? 1200 : 150))
        }
        let fallbacks = engines.filter { $0.isFallback }
        for (index, engine) in fallbacks.enumerated() {
            items.append(fallbackItem(engine, term: query.text, order: index))
        }
        return items
    }

    private func keywordItem(_ engine: WebSearchEngine, term: String) -> ResultItem {
        let hasTerm = !term.isEmpty
        let url = hasTerm ? engine.url(for: term) : engine.homeURL
        return ResultItem(
            id: "web:\(engine.id)",
            title: hasTerm ? "Search \(engine.name) for “\(term)”" : "Search \(engine.name)",
            subtitle: hasTerm ? engine.name : "Type your search, or press ↩ to open \(engine.name)",
            icon: .symbol("globe"),
            category: .web,
            score: hasTerm ? 2000 : 1500,
            primary: ResultAction(title: "Search") { Self.open(url) },
            learnsFromUsage: false,
            copyText: url?.absoluteString
        )
    }

    private func fallbackItem(_ engine: WebSearchEngine, term: String, order: Int) -> ResultItem {
        let url = engine.url(for: term)
        return ResultItem(
            id: "web:fallback:\(engine.id)",
            title: "Search \(engine.name) for “\(term)”",
            subtitle: "Web search",
            icon: .symbol("magnifyingglass"),
            category: .fallback,
            score: 1 - Double(order) * 0.01,
            primary: ResultAction(title: "Search") { Self.open(url) },
            learnsFromUsage: false,
            copyText: url?.absoluteString
        )
    }

    private func urlItem(_ url: URL, score: Double) -> ResultItem {
        ResultItem(
            id: "web:url",
            title: "Open \(url.absoluteString)",
            subtitle: "Open in default browser",
            icon: .symbol("safari"),
            category: .web,
            score: score,
            primary: ResultAction(title: "Open") { Self.open(url) },
            learnsFromUsage: false,
            copyText: url.absoluteString
        )
    }

    private static func open(_ url: URL?) {
        guard let url else { return }
        NSWorkspace.shared.open(url)
    }
}
