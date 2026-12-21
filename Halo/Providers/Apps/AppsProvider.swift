import AppKit

final class AppsProvider: ResultProvider {
    let id = "apps"
    var isEnabled: Bool { FeatureFlags.isEnabled(.appLauncher) }
    private let index: AppIndex

    init(index: AppIndex) {
        self.index = index
    }

    func results(for query: Query) -> [ResultItem] {
        guard query.mode == .all, !query.folded.isEmpty else { return [] }
        return index.entries.compactMap { entry in
            guard let score = score(query.folded, entry) else { return nil }
            return makeItem(entry, score: score)
        }
    }

    private func score(_ term: [UInt8], _ entry: AppEntry) -> Double? {
        let primary = FuzzyMatcher.score(term, entry.key)
        let secondary = entry.alternateKey.flatMap { FuzzyMatcher.score(term, $0) }.map { $0 - 5 }
        return [primary, secondary].compactMap { $0 }.max()
    }

    private func makeItem(_ entry: AppEntry, score: Double) -> ResultItem {
        let url = URL(fileURLWithPath: entry.path)
        return ResultItem(
            id: "app:\(entry.path)",
            title: entry.name,
            subtitle: (entry.path as NSString).abbreviatingWithTildeInPath,
            icon: .file(entry.path),
            category: .app,
            score: score + 20,
            primary: ResultAction(title: "Open") { AppLauncher.open(url) },
            alternate: ResultAction(title: "Reveal in Finder") { AppLauncher.reveal(url) },
            autocompletion: entry.name,
            copyText: entry.path
        )
    }
}

enum AppLauncher {
    static func open(_ url: URL) {
        NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration(), completionHandler: nil)
    }

    static func openFile(_ url: URL) {
        NSWorkspace.shared.open(url)
    }

    static func reveal(_ url: URL) {
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }
}
