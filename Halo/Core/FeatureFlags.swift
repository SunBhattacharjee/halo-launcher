import Foundation

enum Feature: String, CaseIterable {
    case appLauncher
    case webSearch
    case systemCommands
    case clipboard
    case snippets
    case fileSearch
    case contextSearch
    case audioOutput
    case calculator
    case currency
}

enum FeatureFlags {
    static func isEnabled(_ feature: Feature) -> Bool {
        switch feature {
        case .appLauncher, .webSearch, .systemCommands, .clipboard, .calculator:
            return true
        case .fileSearch, .audioOutput, .currency:
            return flag(feature, default: true)
        case .snippets, .contextSearch:
            return flag(feature, default: false)
        }
    }

    private static func flag(_ feature: Feature, default value: Bool) -> Bool {
        UserDefaults.standard.object(forKey: "feature.\(feature.rawValue)") as? Bool ?? value
    }
}
