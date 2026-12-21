import Foundation

protocol KeywordRouting {
    var routedKeywords: Set<String> { get }
    var standaloneKeywords: Set<String> { get }
    var usesCustomKeywords: Bool { get }
}

extension KeywordRouting {
    var routedKeywords: Set<String> { [] }
    var standaloneKeywords: Set<String> { [] }
    var usesCustomKeywords: Bool { false }
}

protocol ResultProvider: AnyObject, KeywordRouting {
    var id: String { get }
    var isEnabled: Bool { get }
    func results(for query: Query) -> [ResultItem]
}

protocol AsyncResultProvider: AnyObject, KeywordRouting {
    var id: String { get }
    var isEnabled: Bool { get }
    /// Calls `completion` on the main thread one or more times; each call replaces the
    /// provider's previous results for this query. Call it with `[]` when there is nothing
    /// to search so a panel waiting on this provider can settle.
    func search(_ query: Query, cancellation: CancellationFlag, completion: @escaping ([ResultItem]) -> Void)
}

final class CancellationFlag {
    private let lock = NSLock()
    private var cancelled = false

    var isCancelled: Bool {
        lock.lock()
        defer { lock.unlock() }
        return cancelled
    }

    func cancel() {
        lock.lock()
        cancelled = true
        lock.unlock()
    }
}
