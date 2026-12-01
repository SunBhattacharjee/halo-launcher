import Foundation

enum Feature: String, CaseIterable {
    case appLauncher
    case webSearch
    case systemCommands
    case clipboard
    case snippets
    case fileSearch
    case contextSearch
}

enum FeatureFlags {
    static func isEnabled(_ feature: Feature) -> Bool {
        switch feature {
        case .appLauncher, .webSearch, .systemCommands, .clipboard:
            return true
        case .snippets, .fileSearch, .contextSearch:
            return UserDefaults.standard.bool(forKey: "feature.\(feature.rawValue)")
        }
    }
}
