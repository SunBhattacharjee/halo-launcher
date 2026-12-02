import Foundation

final class FileSearchProvider: AsyncResultProvider {
    let id = "files"
    let routedKeywords = ReservedKeywords.files
    var isEnabled: Bool { FeatureFlags.isEnabled(.fileSearch) && preferences.fileSearchEnabled }

    private let preferences: Preferences
    private let notify: (PanelNotice) -> Void
    private let spotlight = SpotlightFileSearch()
    private let resultLimit = 30
    private var checkedFolderAccess = false

    init(preferences: Preferences, notify: @escaping (PanelNotice) -> Void) {
        self.preferences = preferences
        self.notify = notify
    }

    func search(_ query: Query, cancellation: CancellationFlag, completion: @escaping ([ResultItem]) -> Void) {
        guard KeywordRouter.routes(query, to: self),
              query.remainder.count >= SpotlightFileSearch.minimumTermLength else {
            spotlight.cancel()
            return
        }
        checkFolderAccessOnce()
        let term = SearchKey.fold(query.remainder)
        let limit = resultLimit
        spotlight.search(term: query.remainder, scopes: folders) { urls in
            guard !cancellation.isCancelled else { return }
            completion(Self.rank(urls, term: term).prefix(limit).map(Self.makeItem))
        }
    }

    private var folders: [URL] {
        preferences.fileSearchFolders.map { URL(fileURLWithPath: $0, isDirectory: true) }
    }

    private func checkFolderAccessOnce() {
        guard !checkedFolderAccess else { return }
        checkedFolderAccess = true
        let folders = self.folders
        let notify = self.notify
        DispatchQueue.global(qos: .userInitiated).async {
            let denied = FolderAccess.deniedFolders(folders)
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
