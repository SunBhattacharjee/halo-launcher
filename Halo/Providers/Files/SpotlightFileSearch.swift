import Foundation

final class SpotlightFileSearch {
    static let minimumTermLength = 2
    static let candidateLimit = 2000

    private let debounce: TimeInterval
    private var query: NSMetadataQuery?
    private var observer: NSObjectProtocol?
    private var pending: DispatchWorkItem?

    init(debounce: TimeInterval = 0.08) {
        self.debounce = debounce
    }

    /// Delivers pass 1 (`*term*`) as soon as Spotlight gathers it, then, when pass 1 alone
    /// isn't enough, pass 1 merged with pass 2 (`*t*e*r*m*`). `update` runs once or twice.
    func search(term: String, scopes: [URL], enough: Int, update: @escaping ([URL]) -> Void) {
        cancel()
        guard !scopes.isEmpty else {
            update([])
            return
        }
        let work = DispatchWorkItem { [weak self] in
            self?.run(pattern: Self.substringPattern(for: term), scopes: scopes) { substring in
                let plan = Self.firstPassPlan(count: substring.count, enough: enough)
                if plan.emitsNow {
                    update(substring)
                }
                guard plan.runsSecondPass else { return }
                self?.run(pattern: Self.pattern(for: term), scopes: scopes) { scattered in
                    update(Self.merge(substring, scattered))
                }
            }
        }
        pending = work
        DispatchQueue.main.asyncAfter(deadline: .now() + debounce, execute: work)
    }

    /// An empty pass 1 is held back so the panel doesn't collapse before pass 2 lands.
    static func firstPassPlan(count: Int, enough: Int) -> (emitsNow: Bool, runsSecondPass: Bool) {
        (emitsNow: count > 0, runsSecondPass: count < enough)
    }

    func cancel() {
        pending?.cancel()
        pending = nil
        stopQuery()
    }

    static func pattern(for term: String) -> String {
        "*" + escaped(term.filter { !$0.isWhitespace }).joined(separator: "*") + "*"
    }

    static func substringPattern(for term: String) -> String {
        "*" + escaped(term.trimmingCharacters(in: .whitespaces)).joined() + "*"
    }

    static func merge(_ first: [URL], _ second: [URL]) -> [URL] {
        var seen = Set(first)
        return first + second.filter { seen.insert($0).inserted }
    }

    private static func escaped(_ text: String) -> [String] {
        text.map { character in
            "*?\\".contains(character) ? "\\\(character)" : String(character)
        }
    }

    private func run(pattern: String, scopes: [URL], completion: @escaping ([URL]) -> Void) {
        stopQuery()
        let query = NSMetadataQuery()
        query.predicate = NSPredicate(format: "%K LIKE[cd] %@", NSMetadataItemFSNameKey, pattern)
        query.searchScopes = scopes
        observer = NotificationCenter.default.addObserver(forName: .NSMetadataQueryDidFinishGathering, object: query, queue: .main) { [weak self] _ in
            let urls = Self.urls(from: query)
            self?.stopQuery()
            completion(urls)
        }
        self.query = query
        query.start()
    }

    private func stopQuery() {
        query?.stop()
        query = nil
        if let observer {
            NotificationCenter.default.removeObserver(observer)
        }
        observer = nil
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
