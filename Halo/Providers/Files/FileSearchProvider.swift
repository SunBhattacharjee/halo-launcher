import Foundation

final class FileSearchProvider: AsyncResultProvider {
    let id = "files"
    var isEnabled: Bool { FeatureFlags.isEnabled(.fileSearch) }
    private let roots: [URL]
    private let keywords: Set<String> = ["f", "find", "open"]
    private let queue = DispatchQueue(label: "halo.file-search", qos: .userInitiated)

    init(roots: [URL] = FileSearchProvider.defaultRoots) {
        self.roots = roots
    }

    static var defaultRoots: [URL] {
        let home = FileManager.default.homeDirectoryForCurrentUser
        return ["Desktop", "Documents", "Downloads"].map { home.appendingPathComponent($0) }
    }

    func search(_ query: Query, cancellation: CancellationFlag, completion: @escaping ([ResultItem]) -> Void) {
        guard query.mode == .all, query.hasKeywordSeparator, keywords.contains(query.keyword), !query.remainder.isEmpty else { return }
        let term = SearchKey.fold(query.remainder)
        let roots = self.roots
        queue.async {
            let matches = FuzzyFileWalker.search(term: term, roots: roots, cancellation: cancellation)
            DispatchQueue.main.async {
                guard !cancellation.isCancelled else { return }
                completion(matches.map(Self.makeItem))
            }
        }
    }

    private static func makeItem(_ match: FileMatch) -> ResultItem {
        let url = match.url
        return ResultItem(
            id: "file:\(url.path)",
            title: url.lastPathComponent,
            subtitle: (url.deletingLastPathComponent().path as NSString).abbreviatingWithTildeInPath,
            icon: .file(url.path),
            category: .file,
            score: match.score + 1000,
            primary: ResultAction(title: "Open") { AppLauncher.openFile(url) },
            alternate: ResultAction(title: "Reveal in Finder") { AppLauncher.reveal(url) }
        )
    }
}

struct FileMatch {
    let url: URL
    let score: Double
}

enum FuzzyFileWalker {
    static func search(
        term: [UInt8],
        roots: [URL],
        maxDepth: Int = 6,
        maxVisited: Int = 60_000,
        limit: Int = 30,
        cancellation: CancellationFlag
    ) -> [FileMatch] {
        var matches: [FileMatch] = []
        var visited = 0
        let options: FileManager.DirectoryEnumerationOptions = [.skipsHiddenFiles, .skipsPackageDescendants]
        for root in roots {
            guard let enumerator = FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil, options: options) else { continue }
            for case let url as URL in enumerator {
                visited += 1
                if visited > maxVisited || (visited % 512 == 0 && cancellation.isCancelled) {
                    return top(matches, limit: limit)
                }
                if enumerator.level > maxDepth {
                    enumerator.skipDescendants()
                    continue
                }
                if let score = FuzzyMatcher.score(term, SearchKey(url.lastPathComponent)) {
                    matches.append(FileMatch(url: url, score: score - Double(enumerator.level) * 5))
                }
            }
        }
        return top(matches, limit: limit)
    }

    private static func top(_ matches: [FileMatch], limit: Int) -> [FileMatch] {
        Array(matches.sorted { $0.score > $1.score }.prefix(limit))
    }
}
