import Foundation

struct SystemCommand {
    let id: String
    let title: String
    let symbol: String
    let requiresConfirmation: Bool
    let keepsPanelOpen: Bool
    let isDisruptive: Bool
    let subtitle: () -> String
    let perform: () -> Void
    private let keys: [SearchKey]

    init(
        id: String,
        title: String,
        symbol: String,
        keywords: [String] = [],
        confirm: Bool = false,
        disruptive: Bool = false,
        keepsPanelOpen: Bool = false,
        subtitle: @escaping () -> String = { "" },
        perform: @escaping () -> Void
    ) {
        self.id = id
        self.title = title
        self.symbol = symbol
        self.requiresConfirmation = confirm
        self.keepsPanelOpen = keepsPanelOpen
        self.isDisruptive = disruptive || confirm
        self.subtitle = subtitle
        self.perform = perform
        self.keys = ([title] + keywords).map { SearchKey($0) }
    }

    static let weakMatchThreshold = 600.0

    func score(for term: [UInt8]) -> Double? {
        let best = keys.enumerated()
            .compactMap { index, key in
                index == 0
                    ? FuzzyMatcher.score(term, key, policy: .title)
                    : FuzzyMatcher.score(term, key, policy: .keyword).map { $0 - 10 }
            }
            .max()
        guard let best else { return nil }
        return isDisruptive && best < Self.weakMatchThreshold ? best * 0.5 : best
    }
}
