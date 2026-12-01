import Foundation

final class SnippetsProvider: ResultProvider {
    let id = "snippets"
    var isEnabled: Bool { FeatureFlags.isEnabled(.snippets) }
    private let store: SnippetStore
    private let paster: ClipboardPaster
    private let keywords: Set<String> = ["snip", "snippet"]

    init(store: SnippetStore, paster: ClipboardPaster) {
        self.store = store
        self.paster = paster
    }

    func results(for query: Query) -> [ResultItem] {
        guard let term = searchTerm(for: query) else { return [] }
        return store.snippets.compactMap { snippet in
            guard let score = score(snippet, term: term) else { return nil }
            return makeItem(snippet, score: score)
        }
    }

    private func searchTerm(for query: Query) -> [UInt8]? {
        switch query.mode {
        case .snippets:
            return query.folded
        case .all where keywords.contains(query.keyword):
            return SearchKey.fold(query.remainder)
        default:
            return nil
        }
    }

    private func score(_ snippet: Snippet, term: [UInt8]) -> Double? {
        if term.isEmpty { return 500 }
        let keys = store.searchKeys(for: snippet)
        let byKeyword = FuzzyMatcher.score(term, keys.keyword).map { $0 + 50 }
        let byName = FuzzyMatcher.score(term, keys.name)
        return [byKeyword, byName].compactMap { $0 }.max()
    }

    private func makeItem(_ snippet: Snippet, score: Double) -> ResultItem {
        let paster = self.paster
        let preview = snippet.content.replacingOccurrences(of: "\n", with: " ")
        return ResultItem(
            id: "snippet:\(snippet.id.uuidString)",
            title: snippet.name,
            subtitle: snippet.keyword.isEmpty ? preview : "\(snippet.keyword) · \(preview)",
            icon: .symbol("text.quote"),
            category: .snippet,
            score: score + 1000,
            primary: ResultAction(title: "Paste") { paster.paste(text: snippet.content) },
            alternate: ResultAction(title: "Copy") { paster.copy(text: snippet.content) }
        )
    }
}
