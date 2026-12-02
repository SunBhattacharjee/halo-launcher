import Foundation

final class SpotlightFileSearch {
    static let minimumTermLength = 2
    static let candidateLimit = 500

    private let debounce: TimeInterval
    private var query: NSMetadataQuery?
    private var observer: NSObjectProtocol?
    private var pending: DispatchWorkItem?

    init(debounce: TimeInterval = 0.08) {
        self.debounce = debounce
    }

    func search(term: String, scopes: [URL], completion: @escaping ([URL]) -> Void) {
        cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.start(term: term, scopes: scopes, completion: completion)
        }
        pending = work
        DispatchQueue.main.asyncAfter(deadline: .now() + debounce, execute: work)
    }

    func cancel() {
        pending?.cancel()
        pending = nil
        query?.stop()
        query = nil
        if let observer {
            NotificationCenter.default.removeObserver(observer)
        }
        observer = nil
    }

    static func pattern(for term: String) -> String {
        let characters = term.filter { !$0.isWhitespace }.map { character -> String in
            "*?\\".contains(character) ? "\\\(character)" : String(character)
        }
        return "*" + characters.joined(separator: "*") + "*"
    }

    private func start(term: String, scopes: [URL], completion: @escaping ([URL]) -> Void) {
        let query = NSMetadataQuery()
        query.predicate = NSPredicate(format: "%K LIKE[cd] %@", NSMetadataItemFSNameKey, Self.pattern(for: term))
        query.searchScopes = scopes
        observer = NotificationCenter.default.addObserver(forName: .NSMetadataQueryDidFinishGathering, object: query, queue: .main) { [weak self] _ in
            let urls = Self.urls(from: query)
            self?.cancel()
            completion(urls)
        }
        self.query = query
        query.start()
    }

    private static func urls(from query: NSMetadataQuery) -> [URL] {
        query.disableUpdates()
        defer { query.enableUpdates() }
        let count = min(query.resultCount, candidateLimit)
        return (0..<count).compactMap { index in
            guard let item = query.result(at: index) as? NSMetadataItem,
                  let path = item.value(forAttribute: NSMetadataItemPathKey) as? String else { return nil }
            return URL(fileURLWithPath: path)
        }
    }
}
