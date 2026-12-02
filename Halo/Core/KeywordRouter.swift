import Foundation

enum ReservedKeywords {
    static let clipboard: Set<String> = ["clip", "clipboard", "cb"]
    static let snippets: Set<String> = ["snip", "snippet"]
    static let files: Set<String> = ["f", "find"]
    static let scratchpad: Set<String> = ["sp"]
    static let scratchpadNew: Set<String> = ["sp+"]
}

enum KeywordRouter {
    static func routes(_ query: Query, to owner: KeywordRouting) -> Bool {
        guard query.mode == .all, !query.keyword.isEmpty else { return false }
        if query.hasKeywordSeparator && owner.routedKeywords.contains(query.keyword) { return true }
        return query.remainder.isEmpty && owner.standaloneKeywords.contains(query.keyword)
    }
}
