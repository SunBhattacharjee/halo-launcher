import Foundation

struct WebSearchDraft: Identifiable, Equatable {
    let id: UUID
    let isNew: Bool
    var name: String
    var keyword: String
    var address: String
    var isFallback: Bool
    private let isEnabled: Bool
    private let originalAddress: String?

    init() {
        id = UUID()
        isNew = true
        name = ""
        keyword = ""
        address = ""
        isFallback = false
        isEnabled = true
        originalAddress = nil
    }

    init(editing engine: WebSearchEngine) {
        id = engine.id
        isNew = false
        name = engine.name
        keyword = engine.keyword
        address = engine.urlTemplate
        isFallback = engine.isFallback
        isEnabled = engine.isEnabled
        originalAddress = engine.urlTemplate
    }

    var template: String? {
        guard let originalAddress else { return WebSearchTemplate.make(from: address) }
        if address == originalAddress { return originalAddress }
        let hadPlaceholder = originalAddress.contains(WebSearchTemplate.placeholder)
        return WebSearchTemplate.make(from: address, requiresPlaceholder: hadPlaceholder)
    }

    var suggestedName: String {
        template.flatMap(WebSearchTemplate.siteName) ?? ""
    }

    private var resolvedName: String {
        let typed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return typed.isEmpty ? suggestedName : typed
    }

    private var resolvedKeyword: String {
        keyword.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    var addressIssue: String? {
        guard template == nil else { return nil }
        return "Paste the link of a search results page, or put {query} where the search text goes."
    }

    var nameIssue: String? {
        template != nil && resolvedName.isEmpty ? "Add a name for this search." : nil
    }

    func keywordIssue(others: [WebSearchEngine], isBuiltIn: (String) -> Bool) -> String? {
        let keyword = resolvedKeyword
        if keyword.isEmpty {
            return isFallback ? nil : "Add a keyword, such as “y” for YouTube."
        }
        if keyword.contains(where: \.isWhitespace) {
            return "Keywords can't contain spaces."
        }
        if isBuiltIn(keyword) {
            return "“\(keyword)” is a built-in Halo keyword. Pick another one."
        }
        if let clash = others.first(where: { $0.id != id && $0.keyword.lowercased() == keyword }) {
            return "“\(keyword)” is already used by \(clash.name)."
        }
        return nil
    }

    func makeEngine(others: [WebSearchEngine], isBuiltIn: (String) -> Bool) -> WebSearchEngine? {
        guard let template, !resolvedName.isEmpty,
              keywordIssue(others: others, isBuiltIn: isBuiltIn) == nil else { return nil }
        return WebSearchEngine(
            id: id,
            name: resolvedName,
            keyword: resolvedKeyword,
            urlTemplate: template,
            isEnabled: isEnabled,
            isFallback: isFallback
        )
    }
}
