import Foundation

enum LegacyDefaultsMigration {
    private static let legacyDomain = "com.example.halo"
    private static let flag = "migratedFromLegacyDomain"
    private static let skippedKeys: Set<String> = ["didPromptForAccessibility"]

    static func runIfNeeded(defaults: UserDefaults = .standard) {
        guard !defaults.bool(forKey: flag) else { return }
        defer { defaults.set(true, forKey: flag) }
        guard Bundle.main.bundleIdentifier != legacyDomain,
              let legacy = defaults.persistentDomain(forName: legacyDomain) else { return }
        for (key, value) in legacy where !skippedKeys.contains(key) && defaults.object(forKey: key) == nil {
            defaults.set(value, forKey: key)
        }
    }
}
