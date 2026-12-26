import Foundation

final class SnippetsProvider: ResultProvider {
    let id = "snippets"
    var isEnabled: Bool { FeatureFlags.isEnabled(.snippets) }
    private static let exactShortcutScore = 900.0
    private let store: SnippetStore
    private let paster: ClipboardPaster
    private let notify: (PanelNotice) -> Void
    var routedKeywords: Set<String> { Set(keywordSource.keywords(for: .snippets)) }
    private let keywordSource: KeywordSource

    init(store: SnippetStore, paster: ClipboardPaster, keywords: KeywordSource, notify: @escaping (PanelNotice) -> Void) {
        self.store = store
        self.keywordSource = keywords
        self.paster = paster
        self.notify = notify
    }

    func results(for query: Query) -> [ResultItem] {
        guard let term = searchTerm(for: query) else { return exactShortcutItems(for: query) }
        return store.snippets.compactMap { snippet in
            guard snippet.isUsable, let score = score(snippet, term: term) else { return nil }
            return makeItem(snippet, score: score + 1000)
        }
    }

    private func exactShortcutItems(for query: Query) -> [ResultItem] {
        guard query.mode == .all else { return [] }
        return store.snippets
            .filter { $0.isUsable && $0.matchesShortcut(query.text) }
            .map { makeItem($0, score: Self.exactShortcutScore) }
    }

    private func searchTerm(for query: Query) -> [UInt8]? {
        switch query.mode {
        case .snippets:
            return query.folded
        case .all where routedKeywords.contains(query.keyword):
            return SearchKey.fold(query.remainder)
        default:
            return nil
        }
    }

    private func score(_ snippet: Snippet, term: [UInt8]) -> Double? {
        if term.isEmpty { return 500 }
        let keys = store.searchKeys(for: snippet)
        let byKeyword = FuzzyMatcher.score(term, keys.keyword, policy: .keyword).map { $0 + 50 }
        let byName = FuzzyMatcher.score(term, keys.name)
        return [byKeyword, byName].compactMap { $0 }.max()
    }

    private func pasteAction(_ text: String) -> ResultAction {
        let paster = self.paster
        let notify = self.notify
        return ResultAction(title: "Paste", dismissCheck: { paster.canAutoPaste }) {
            if paster.canAutoPaste {
                paster.paste(text: text)
            } else {
                paster.copy(text: text)
                notify(.accessibilityNeeded)
            }
        }
    }

    private func makeItem(_ snippet: Snippet, score: Double) -> ResultItem {
        let paster = self.paster
        let preview = snippet.preview
        return ResultItem(
            id: "snippet:\(snippet.id.uuidString)",
            title: snippet.displayName,
            subtitle: snippet.keyword.isEmpty ? preview : "\(snippet.keyword) · \(preview)",
            icon: .symbol("text.quote"),
            category: .snippet,
            score: score,
            primary: pasteAction(snippet.content),
            alternate: ResultAction(title: "Copy") { paster.copy(text: snippet.content) },
            copyText: snippet.content
        )
    }
}
