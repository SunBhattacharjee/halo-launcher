import Foundation

enum SearchMode: Equatable {
    case all
    case clipboard
    case snippets

    var placeholder: String {
        switch self {
        case .all: "Halo Search"
        case .clipboard: "Search Clipboard History"
        case .snippets: "Search Snippets"
        }
    }

    var symbol: String {
        switch self {
        case .all: "magnifyingglass"
        case .clipboard: "doc.on.clipboard"
        case .snippets: "text.quote"
        }
    }

    var badge: String? {
        switch self {
        case .all: nil
        case .clipboard: "Clipboard"
        case .snippets: "Snippets"
        }
    }
}

struct Query {
    let raw: String
    let text: String
    let folded: [UInt8]
    let keyword: String
    let remainder: String
    let hasKeywordSeparator: Bool
    let mode: SearchMode

    init(_ raw: String, mode: SearchMode) {
        let leading = String(raw.drop(while: { $0 == " " }))
        self.raw = raw
        self.mode = mode
        text = leading.trimmingCharacters(in: .whitespaces)
        folded = SearchKey.fold(text)
        if let space = leading.firstIndex(of: " ") {
            keyword = leading[..<space].lowercased()
            remainder = leading[leading.index(after: space)...].trimmingCharacters(in: .whitespaces)
            hasKeywordSeparator = true
        } else {
            keyword = leading.lowercased()
            remainder = ""
            hasKeywordSeparator = false
        }
    }

    var isEmpty: Bool { text.isEmpty }
}
