import Foundation

final class QueryEngine {
    private let providers: [ResultProvider]
    private let asyncProviders: [AsyncResultProvider]
    private let usage: UsageStore
    private let resultLimit = 40
    private var currentCancellation: CancellationFlag?

    init(providers: [ResultProvider], asyncProviders: [AsyncResultProvider], usage: UsageStore) {
        self.providers = providers
        self.asyncProviders = asyncProviders
        self.usage = usage
    }

    func search(_ query: Query, update: @escaping ([ResultItem]) -> Void) {
        currentCancellation?.cancel()
        let cancellation = CancellationFlag()
        currentCancellation = cancellation

        var collected = providers
            .filter { $0.isEnabled }
            .flatMap { $0.results(for: query) }
        update(rank(collected, query: query))

        for provider in asyncProviders where provider.isEnabled {
            provider.search(query, cancellation: cancellation) { [weak self] items in
                guard let self, !cancellation.isCancelled, !items.isEmpty else { return }
                collected += items
                update(self.rank(collected, query: query))
            }
        }
    }

    private func rank(_ items: [ResultItem], query: Query) -> [ResultItem] {
        let boosted = deduplicate(items).map { item -> ResultItem in
            guard item.learnsFromUsage else { return item }
            var copy = item
            copy.score += usage.boost(for: item.id, query: query.text)
            return copy
        }
        return Array(boosted.sorted(by: Self.isOrderedBefore).prefix(resultLimit))
    }

    private func deduplicate(_ items: [ResultItem]) -> [ResultItem] {
        var best: [String: ResultItem] = [:]
        for item in items {
            if let existing = best[item.id], existing.score >= item.score { continue }
            best[item.id] = item
        }
        return Array(best.values)
    }

    private static func isOrderedBefore(_ lhs: ResultItem, _ rhs: ResultItem) -> Bool {
        if lhs.score != rhs.score { return lhs.score > rhs.score }
        if lhs.category != rhs.category { return lhs.category.rawValue < rhs.category.rawValue }
        return lhs.title.localizedStandardCompare(rhs.title) == .orderedAscending
    }
}
