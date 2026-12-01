import Foundation

struct AppEntry {
    let name: String
    let path: String
    let bundleIdentifier: String?
    let key: SearchKey
    let alternateKey: SearchKey?
}

final class AppIndex {
    private(set) var entries: [AppEntry] = []
    private var lastReload = Date.distantPast
    private var isReloading = false
    private let queue = DispatchQueue(label: "halo.app-index", qos: .userInitiated)

    func reload() {
        guard !isReloading else { return }
        isReloading = true
        queue.async { [weak self] in
            let entries = AppScanner.scan()
            DispatchQueue.main.async {
                self?.entries = entries
                self?.lastReload = Date()
                self?.isReloading = false
            }
            IconCache.shared.preload(paths: entries.map(\.path))
        }
    }

    func reloadIfStale(after interval: TimeInterval = 60) {
        guard Date().timeIntervalSince(lastReload) > interval else { return }
        reload()
    }
}

enum AppScanner {
    private static let rootPaths = [
        "/Applications",
        "/System/Applications",
        "/System/Library/CoreServices/Applications"
    ]
    private static let extraApps = ["/System/Library/CoreServices/Finder.app"]

    static func scan() -> [AppEntry] {
        var seen = Set<String>()
        var entries: [AppEntry] = []
        let home = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications")
        let roots = rootPaths.map { URL(fileURLWithPath: $0) } + [home]
        for root in roots {
            collect(in: root, depth: 0, seen: &seen, into: &entries)
        }
        for path in extraApps {
            add(URL(fileURLWithPath: path), seen: &seen, into: &entries)
        }
        return entries
    }

    private static func collect(in directory: URL, depth: Int, seen: inout Set<String>, into entries: inout [AppEntry]) {
        let keys: [URLResourceKey] = [.isDirectoryKey]
        guard let contents = try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles]) else { return }
        for url in contents {
            if url.pathExtension == "app" {
                add(url, seen: &seen, into: &entries)
            } else if depth < 2, (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true {
                collect(in: url, depth: depth + 1, seen: &seen, into: &entries)
            }
        }
    }

    private static func add(_ url: URL, seen: inout Set<String>, into entries: inout [AppEntry]) {
        let bundleIdentifier = readBundleIdentifier(url)
        let identity = bundleIdentifier ?? url.path
        guard !seen.contains(identity) else { return }
        seen.insert(identity)
        entries.append(makeEntry(url, bundleIdentifier: bundleIdentifier))
    }

    private static func readBundleIdentifier(_ url: URL) -> String? {
        let plist = NSDictionary(contentsOf: url.appendingPathComponent("Contents/Info.plist"))
        return plist?["CFBundleIdentifier"] as? String
    }

    private static func makeEntry(_ url: URL, bundleIdentifier: String?) -> AppEntry {
        let display = FileManager.default.displayName(atPath: url.path)
        let name = display.hasSuffix(".app") ? String(display.dropLast(4)) : display
        let fileName = url.deletingPathExtension().lastPathComponent
        return AppEntry(
            name: name,
            path: url.path,
            bundleIdentifier: bundleIdentifier,
            key: SearchKey(name),
            alternateKey: fileName == name ? nil : SearchKey(fileName)
        )
    }
}
