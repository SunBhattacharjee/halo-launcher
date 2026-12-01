import Foundation

final class SystemCommandsProvider: ResultProvider {
    let id = "system"
    var isEnabled: Bool { FeatureFlags.isEnabled(.systemCommands) }
    private let commands: [SystemCommand]
    private let browsers = BrowserCatalog()

    init(commands: [SystemCommand]) {
        self.commands = commands
    }

    func results(for query: Query) -> [ResultItem] {
        guard query.mode == .all, !query.folded.isEmpty else { return [] }
        let matched = commands.compactMap { command in
            command.score(for: query.folded).map { makeItem(command, score: $0) }
        }
        return levelItems(for: query) + matched + browserItems(for: query)
    }

    private func makeItem(_ command: SystemCommand, score: Double) -> ResultItem {
        ResultItem(
            id: "system:\(command.id)",
            title: command.title,
            subtitle: command.subtitle(),
            icon: .symbol(command.symbol),
            category: .system,
            score: score,
            primary: ResultAction(title: "Run", dismissesPanel: !command.keepsPanelOpen, perform: command.perform),
            requiresConfirmation: command.requiresConfirmation
        )
    }

    private func levelItems(for query: Query) -> [ResultItem] {
        guard query.hasKeywordSeparator, let value = Int(query.remainder), (0...100).contains(value) else { return [] }
        let level = Float(value) / 100
        switch query.keyword {
        case "brightness", "bright", "br":
            return [levelItem(id: "brightness", title: "Set Brightness to \(value)%", symbol: "sun.max") { _ = Brightness.set(level) }]
        case "volume", "vol":
            return [levelItem(id: "volume", title: "Set Volume to \(value)%", symbol: "speaker.wave.2") { _ = Volume.set(level) }]
        default:
            return []
        }
    }

    private func levelItem(id: String, title: String, symbol: String, perform: @escaping () -> Void) -> ResultItem {
        ResultItem(
            id: "system:level:\(id)",
            title: title,
            icon: .symbol(symbol),
            category: .system,
            score: 2000,
            primary: ResultAction(title: "Set", perform: perform),
            learnsFromUsage: false
        )
    }

    private func browserItems(for query: Query) -> [ResultItem] {
        guard query.keyword.count >= 3, ["default", "browser"].contains(where: { $0.hasPrefix(query.keyword) }) else { return [] }
        let filter = SearchKey.fold(query.remainder)
        let current = DefaultBrowser.current()
        return browsers.all().compactMap { browser in
            let match = filter.isEmpty ? 0 : FuzzyMatcher.score(filter, browser.key)
            guard let match else { return nil }
            let isCurrent = browser.url == current
            return ResultItem(
                id: "system:browser:\(browser.url.path)",
                title: "Set Default Browser: \(browser.name)",
                subtitle: isCurrent ? "Current default browser" : "Open links in \(browser.name)",
                icon: .file(browser.url.path),
                category: .system,
                score: 800 + match * 0.1,
                primary: ResultAction(title: "Set Default") { DefaultBrowser.set(browser.url) }
            )
        }
    }
}

final class BrowserCatalog {
    private var cache: [Browser] = []
    private var loadedAt = Date.distantPast

    func all() -> [Browser] {
        if Date().timeIntervalSince(loadedAt) > 60 {
            cache = DefaultBrowser.installed()
            loadedAt = Date()
        }
        return cache
    }
}
