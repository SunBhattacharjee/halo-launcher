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
    /// The plain-text value ⌘C copies (a result, a path, a URL). Ignored when `copyAction` is set.
    var copyText: String? = nil
    /// Custom ⌘C behaviour, for values that aren't plain text (clipboard images and files).
    var copyAction: (() -> Void)? = nil
    /// ⌘P behaviour (pin / unpin a clipboard entry).
    var pinAction: (() -> Void)? = nil

    var canCopy: Bool { copyAction != nil || copyText != nil }
}
