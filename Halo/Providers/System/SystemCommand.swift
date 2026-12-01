import Foundation

struct SystemCommand {
    let id: String
    let title: String
    let symbol: String
    let requiresConfirmation: Bool
    let keepsPanelOpen: Bool
    let subtitle: () -> String
    let perform: () -> Void
    private let keys: [SearchKey]

    init(
        id: String,
        title: String,
        symbol: String,
        keywords: [String] = [],
        confirm: Bool = false,
        keepsPanelOpen: Bool = false,
        subtitle: @escaping () -> String = { "" },
        perform: @escaping () -> Void
    ) {
        self.id = id
        self.title = title
        self.symbol = symbol
        self.requiresConfirmation = confirm
        self.keepsPanelOpen = keepsPanelOpen
        self.subtitle = subtitle
        self.perform = perform
        self.keys = ([title] + keywords).map { SearchKey($0) }
    }

    func score(for term: [UInt8]) -> Double? {
        keys.enumerated()
            .compactMap { index, key in FuzzyMatcher.score(term, key).map { index == 0 ? $0 : $0 - 10 } }
            .max()
    }
}
