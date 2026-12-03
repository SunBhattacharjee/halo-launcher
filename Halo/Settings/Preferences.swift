import Foundation
import Combine

final class Preferences: ObservableObject, KeywordSource {
    static let shared = Preferences()

    @Published var launcherHotkey: Hotkey { didSet { save(launcherHotkey, .launcherHotkey) } }
    @Published var clipboardHotkey: Hotkey { didSet { save(clipboardHotkey, .clipboardHotkey) } }
    @Published var contextHotkey: Hotkey { didSet { save(contextHotkey, .contextHotkey) } }
    @Published var clipboardEnabled: Bool { didSet { save(clipboardEnabled, .clipboardEnabled) } }
    @Published var clipboardHistoryLimit: Int { didSet { save(clipboardHistoryLimit, .clipboardHistoryLimit) } }
    @Published var ignoredClipboardApps: [String] { didSet { save(ignoredClipboardApps, .ignoredClipboardApps) } }
    @Published var webSearchEngines: [WebSearchEngine] { didSet { save(webSearchEngines, .webSearchEngines) } }
    @Published var fileSearchEnabled: Bool { didSet { save(fileSearchEnabled, .fileSearchEnabled) } }
    @Published var fileSearchFolders: [String] { didSet { save(fileSearchFolders, .fileSearchFolders) } }
    @Published var keywordOverrides: [String: [String]] { didSet { save(keywordOverrides, .keywordOverrides) } }

    private enum Key: String {
        case launcherHotkey
        case clipboardHotkey
        case contextHotkey
        case clipboardEnabled
        case clipboardHistoryLimit
        case ignoredClipboardApps
        case webSearchEngines
        case fileSearchEnabled
        case fileSearchFolders
        case keywordOverrides
    }

    static let defaultIgnoredApps = [
        "com.1password.1password",
        "com.agilebits.onepassword7",
        "com.bitwarden.desktop",
        "com.apple.keychainaccess",
        "com.apple.Passwords"
    ]

    static var defaultFileSearchFolders: [String] {
        let home = FileManager.default.homeDirectoryForCurrentUser
        return ["Desktop", "Documents", "Downloads"].map { home.appendingPathComponent($0).path }
    }

    private init() {
        launcherHotkey = Self.load(.launcherHotkey) ?? .optionSpace
        clipboardHotkey = Self.load(.clipboardHotkey) ?? .optionCommandC
        contextHotkey = Self.load(.contextHotkey) ?? .controlOptionSpace
        clipboardEnabled = Self.load(.clipboardEnabled) ?? true
        clipboardHistoryLimit = Self.load(.clipboardHistoryLimit) ?? 200
        ignoredClipboardApps = Self.load(.ignoredClipboardApps) ?? Self.defaultIgnoredApps
        webSearchEngines = Self.load(.webSearchEngines) ?? WebSearchEngine.defaults
        fileSearchEnabled = Self.load(.fileSearchEnabled) ?? true
        fileSearchFolders = Self.load(.fileSearchFolders) ?? Self.defaultFileSearchFolders
        keywordOverrides = Self.load(.keywordOverrides) ?? [:]
    }

    func keywords(for feature: KeywordFeature) -> [String] {
        KeywordSettings.resolve(keywordOverrides, for: feature)
    }

    func setKeywords(_ keywords: [String], for feature: KeywordFeature) {
        keywordOverrides[feature.rawValue] = keywords == feature.defaultRouted ? nil : keywords
    }

    func resetKeywords(for feature: KeywordFeature) {
        keywordOverrides[feature.rawValue] = nil
    }

    func snapshot() -> PreferencesSnapshot {
        PreferencesSnapshot(
            launcherHotkey: launcherHotkey,
            clipboardHotkey: clipboardHotkey,
            contextHotkey: contextHotkey,
            clipboardEnabled: clipboardEnabled,
            clipboardHistoryLimit: clipboardHistoryLimit,
            ignoredClipboardApps: ignoredClipboardApps,
            webSearchEngines: webSearchEngines,
            fileSearchEnabled: fileSearchEnabled,
            fileSearchFolders: fileSearchFolders,
            keywordOverrides: keywordOverrides
        )
    }

    func apply(_ snapshot: PreferencesSnapshot) {
        launcherHotkey = snapshot.launcherHotkey
        clipboardHotkey = snapshot.clipboardHotkey
        contextHotkey = snapshot.contextHotkey
        clipboardEnabled = snapshot.clipboardEnabled
        clipboardHistoryLimit = snapshot.clipboardHistoryLimit
        ignoredClipboardApps = snapshot.ignoredClipboardApps
        webSearchEngines = snapshot.webSearchEngines
        if let enabled = snapshot.fileSearchEnabled {
            fileSearchEnabled = enabled
        }
        if let folders = snapshot.fileSearchFolders {
            fileSearchFolders = folders
        }
        if let overrides = snapshot.keywordOverrides {
            keywordOverrides = KeywordSettings.sanitized(overrides)
        }
    }

    private static func load<T: Decodable>(_ key: Key) -> T? {
        guard let data = UserDefaults.standard.data(forKey: key.rawValue) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }

    private func save<T: Encodable>(_ value: T, _ key: Key) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        UserDefaults.standard.set(data, forKey: key.rawValue)
    }
}
