import Foundation

enum ResultIcon {
    case file(String)
    case symbol(String)
    case image(URL)
}

enum ResultCategory: Int {
    case app
    case system
    case clipboard
    case snippet
    case file
    case web
    case fallback
}

struct ResultAction {
    let title: String
    var dismissesPanel = true
    var dismissCheck: (() -> Bool)? = nil
    var completesQuery: String? = nil
    var tryPerform: (() -> Bool)? = nil
    let perform: () -> Void
}

struct ResultItem: Identifiable {
    let id: String
    let title: String
    var subtitle: String = ""
    let icon: ResultIcon
    let category: ResultCategory
    var score: Double
    let primary: ResultAction
    var alternate: ResultAction? = nil
    var autocompletion: String? = nil
    var requiresConfirmation: Bool = false
    var learnsFromUsage: Bool = true
    var deleteAction: (() -> Void)? = nil
}
