import Foundation

enum KeywordFeature: String, Codable, CaseIterable, Identifiable {
    case clipboard
    case files
    case audioOutput
    case snippets

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .clipboard: "Clipboard history"
        case .files: "File search"
        case .audioOutput: "Audio output"
        case .snippets: "Snippets"
        }
    }

    var defaultRouted: [String] {
        switch self {
        case .clipboard: ["clip", "clipboard", "cb"]
        case .files: ["f", "find"]
        case .audioOutput: ["out"]
        case .snippets: ["snip", "snippet"]
        }
    }

    var defaultStandalone: [String] {
        []
    }

    var isAvailable: Bool {
        switch self {
        case .clipboard: FeatureFlags.isEnabled(.clipboard)
        case .files: FeatureFlags.isEnabled(.fileSearch)
        case .audioOutput: FeatureFlags.isEnabled(.audioOutput)
        case .snippets: FeatureFlags.isEnabled(.snippets)
        }
    }
}

protocol KeywordSource: AnyObject {
    func keywords(for feature: KeywordFeature) -> [String]
}

enum KeywordSettings {
    static func resolve(_ overrides: [String: [String]], for feature: KeywordFeature) -> [String] {
        guard let custom = overrides[feature.rawValue], !custom.isEmpty else { return feature.defaultRouted }
        return custom
    }

    static func parse(_ text: String) -> [String] {
        var seen = Set<String>()
        return text.lowercased()
            .split { $0 == "," || $0.isWhitespace }
            .map(String.init)
            .filter { seen.insert($0).inserted }
    }

    static func validate(_ keywords: [String], for feature: KeywordFeature, taken: [KeywordFeature: [String]], webSearches: [String: String] = [:]) -> String? {
        guard !keywords.isEmpty else { return "Add at least one keyword." }
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "+-"))
        if keywords.contains(where: { !$0.unicodeScalars.allSatisfy(allowed.contains) }) {
            return "Keywords can only use letters, numbers, + and -."
        }
        for (other, otherKeywords) in taken where other != feature {
            if let clash = keywords.first(where: otherKeywords.contains) {
                return "“\(clash)” is already used by \(other.displayName)."
            }
        }
        if let clash = keywords.first(where: { webSearches[$0] != nil }), let name = webSearches[clash] {
            return "“\(clash)” is already used by the \(name) web search."
        }
        return nil
    }

    static func sanitized(_ overrides: [String: [String]]) -> [String: [String]] {
        var result = overrides.filter { KeywordFeature(rawValue: $0.key) == nil }
        for feature in KeywordFeature.allCases {
            guard let custom = overrides[feature.rawValue], !custom.isEmpty else { continue }
            let taken = Dictionary(uniqueKeysWithValues: KeywordFeature.allCases
                .filter { $0 != feature }
                .map { ($0, resolve(result, for: $0)) })
            if validate(custom, for: feature, taken: taken) == nil {
                result[feature.rawValue] = custom
            }
        }
        return result
    }
}

enum KeywordRouter {
    static func routes(_ query: Query, to owner: KeywordRouting) -> Bool {
        guard query.mode == .all, !query.keyword.isEmpty else { return false }
        if query.hasKeywordSeparator && owner.routedKeywords.contains(query.keyword) { return true }
        return query.remainder.isEmpty && owner.standaloneKeywords.contains(query.keyword)
    }
}
