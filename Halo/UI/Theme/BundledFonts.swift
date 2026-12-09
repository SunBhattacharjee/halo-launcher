import AppKit
import CoreText

enum BundledFonts {
    static let directoryName = "Fonts"
    static let fileExtension = "ttf"

    private static let lock = NSLock()
    private static var registeredDirectories = Set<URL>()

    static var appFontsDirectory: URL? {
        Bundle.main.resourceURL?.appendingPathComponent(directoryName, isDirectory: true)
    }

    static func registerAppFonts() {
        guard let directory = appFontsDirectory else { return }
        register(directory: directory)
    }

    static func register(directory: URL) {
        let key = directory.standardizedFileURL
        lock.lock()
        defer { lock.unlock() }
        guard !registeredDirectories.contains(key) else { return }
        registeredDirectories.insert(key)
        for url in fontFiles(in: key) {
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }

    static func fontFiles(in directory: URL) -> [URL] {
        let contents = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        return contents
            .filter { $0.pathExtension.lowercased() == fileExtension }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
    }
}

enum MonoFont {
    static func postScriptName(for weight: NSFont.Weight) -> String {
        let value = weight.rawValue
        if value < NSFont.Weight.medium.rawValue { return "JetBrainsMono-Regular" }
        if value < NSFont.Weight.semibold.rawValue { return "JetBrainsMono-Medium" }
        if value < NSFont.Weight.bold.rawValue { return "JetBrainsMono-SemiBold" }
        return "JetBrainsMono-Bold"
    }

    static func nsFont(size: CGFloat, weight: NSFont.Weight = .regular) -> NSFont {
        NSFont(name: postScriptName(for: weight), size: size)
            ?? .monospacedSystemFont(ofSize: size, weight: weight)
    }

    static func isBundledFontAvailable(weight: NSFont.Weight = .regular) -> Bool {
        NSFont(name: postScriptName(for: weight), size: 12) != nil
    }
}
