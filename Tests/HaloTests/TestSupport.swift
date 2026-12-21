import Foundation
@testable import Halo

enum TestItems {
    static func item(
        _ id: String,
        score: Double = 100,
        primary: String = "Open",
        alternate: String? = nil,
        confirm: Bool = false,
        copyText: String? = nil,
        copyAction: (() -> Void)? = nil,
        pinAction: (() -> Void)? = nil
    ) -> ResultItem {
        ResultItem(
            id: id,
            title: id,
            icon: .symbol("circle"),
            category: .system,
            score: score,
            primary: ResultAction(title: primary, dismissesPanel: false) {},
            alternate: alternate.map { ResultAction(title: $0) {} },
            requiresConfirmation: confirm,
            learnsFromUsage: false,
            copyText: copyText,
            copyAction: copyAction,
            pinAction: pinAction
        )
    }
}

final class StubSyncProvider: ResultProvider {
    let id: String
    var isEnabled = true
    var items: [ResultItem]
    var routedKeywords: Set<String>

    init(id: String = "sync", items: [ResultItem] = [], keywords: Set<String> = []) {
        self.id = id
        self.items = items
        self.routedKeywords = keywords
    }

    func results(for query: Query) -> [ResultItem] { items }
}

final class StubAsyncProvider: AsyncResultProvider {
    let id = "async"
    var isEnabled = true
    var routedKeywords: Set<String>
    private(set) var completions: [([ResultItem]) -> Void] = []

    init(keywords: Set<String> = []) {
        self.routedKeywords = keywords
    }

    func search(_ query: Query, cancellation: CancellationFlag, completion: @escaping ([ResultItem]) -> Void) {
        completions.append(completion)
    }
}
