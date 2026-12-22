import Foundation

final class FileSearchProvider: AsyncResultProvider {
    let id = "files"
    var routedKeywords: Set<String> { Set(preferences.keywords(for: .files)) }
    var isEnabled: Bool { FeatureFlags.isEnabled(.fileSearch) && preferences.fileSearchEnabled }

    private let preferences: Preferences
    private let notify: (PanelNotice) -> Void
    private let spotlight = SpotlightFileSearch()
    private let resultLimit = 30
    private var checkedFolders = Set<String>()

    init(preferences: Preferences, notify: @escaping (PanelNotice) -> Void) {
        self.preferences = preferences
        self.notify = notify
    }

    func search(_ query: Query, cancellation: CancellationFlag, completion: @escaping ([ResultItem]) -> Void) {
        guard KeywordRouter.routes(query, to: self),
              query.remainder.count >= SpotlightFileSearch.minimumTermLength else {
            spotlight.cancel()
            completion([])
            return
        }
        let folders = self.folders
        guard !folders.isEmpty else {
            spotlight.cancel()
            notify(.noFileSearchFolders)
            completion([])
            return
        }
        checkFolderAccess(folders)
        let term = SearchKey.fold(query.remainder)
        let limit = resultLimit
        spotlight.search(term: query.remainder, scopes: folders, enough: limit) { urls in
            guard !cancellation.isCancelled else { return }
            completion(Self.items(for: urls, term: term, limit: limit))
        }
    }

    private var folders: [URL] {
        preferences.fileSearchFolders.map { URL(fileURLWithPath: $0, isDirectory: true) }
    }

    private func checkFolderAccess(_ folders: [URL]) {
        let unchecked = folders.filter { !checkedFolders.contains($0.path) }
        guard !unchecked.isEmpty else { return }
        checkedFolders.formUnion(unchecked.map(\.path))
        let notify = self.notify
        DispatchQueue.global(qos: .userInitiated).async {
            let denied = FolderAccess.deniedFolders(unchecked)
            guard !denied.isEmpty else { return }
            DispatchQueue.main.async {
                notify(.folderAccessNeeded(denied.map(\.lastPathComponent)))
            }
        }
    }

    static func rank(_ urls: [URL], term: [UInt8]) -> [FileMatch] {
        urls.compactMap { url in
            FuzzyMatcher.score(term, SearchKey(url.lastPathComponent)).map { FileMatch(url: url, score: $0) }
        }
        .sorted { lhs, rhs in
            lhs.score != rhs.score ? lhs.score > rhs.score : lhs.url.lastPathComponent.count < rhs.url.lastPathComponent.count
        }
    }

    static func items(for urls: [URL], term: [UInt8], limit: Int) -> [ResultItem] {
        rank(urls, term: term).prefix(limit).map(makeItem)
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
            alternate: ResultAction(title: "Reveal in Finder") { AppLauncher.reveal(url) },
            copyText: url.path
        )
    }
}

struct FileMatch {
    let url: URL
    let score: Double
}

enum FolderAccess {
    static func deniedFolders(_ folders: [URL]) -> [URL] {
        folders.filter { folder in
            guard FileManager.default.fileExists(atPath: folder.path) else { return false }
            do {
                _ = try FileManager.default.contentsOfDirectory(atPath: folder.path)
                return false
            } catch {
                return true
            }
        }
    }
}
