import Foundation

struct PreferencesSnapshot: Codable {
    var launcherHotkey: Hotkey
    var clipboardHotkey: Hotkey
    var contextHotkey: Hotkey
    var clipboardEnabled: Bool
    var clipboardHistoryLimit: Int
    var ignoredClipboardApps: [String]
    var webSearchEngines: [WebSearchEngine]
    var fileSearchEnabled: Bool?
    var fileSearchFolders: [String]?
    var keywordOverrides: [String: [String]]?
    var placeholderStyle: PlaceholderStyle?
    var placeholderCategories: [PlaceholderCategory]?
    var weatherLocation: WeatherLocation?
    var weatherUnit: TemperatureUnit?
    var panelAnimationsEnabled: Bool?
    var panelTheme: PanelTheme?
    var baseTimeZoneID: String?
    var baseCurrency: String?
    var snippetExpansionEnabled: Bool?
}

struct SettingsBackup: Codable {
    static let currentVersion = 1

    var version = SettingsBackup.currentVersion
    var exportedAt = Date()
    var appVersion: String
    var preferences: PreferencesSnapshot
    var usage: Data?
    var snippets: [Snippet]?
}

enum SettingsBackupError: LocalizedError {
    case unreadable
    case unsupportedVersion(Int)

    var errorDescription: String? {
        switch self {
        case .unreadable:
            "This file isn't a Halo settings backup."
        case .unsupportedVersion(let version):
            "This backup (format \(version)) was made by a newer Halo. Update Halo and try again."
        }
    }
}

enum SettingsBackupService {
    static func export(preferences: Preferences, usage: UsageStore, snippets: SnippetStore, includeUsage: Bool, to url: URL) throws {
        let backup = SettingsBackup(
            appVersion: appVersion,
            preferences: preferences.snapshot(),
            usage: includeUsage ? usage.exportData() : nil,
            snippets: snippets.snippets
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        try encoder.encode(backup).write(to: url, options: .atomic)
    }

    static func restore(from url: URL, preferences: Preferences, usage: UsageStore, snippets: SnippetStore) throws {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let data = try? Data(contentsOf: url),
              let backup = try? decoder.decode(SettingsBackup.self, from: data) else {
            throw SettingsBackupError.unreadable
        }
        guard backup.version <= SettingsBackup.currentVersion else {
            throw SettingsBackupError.unsupportedVersion(backup.version)
        }
        preferences.apply(backup.preferences)
        if let usageData = backup.usage {
            usage.importData(usageData)
        }
        if let imported = backup.snippets {
            snippets.merge(imported)
        }
    }

    private static var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "unknown"
    }
}
