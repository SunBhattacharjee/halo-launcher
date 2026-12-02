import Foundation
import os

struct AppEntry {
    let name: String
    let path: String
    let bundleIdentifier: String?
    let key: SearchKey
    let alternateKey: SearchKey?
}

final class AppIndex {
    private(set) var entries: [AppEntry] = []
    private var scanned: [AppEntry] = []
    private var discovered: [AppEntry] = []
    private var spotlightCache: [String: AppEntry] = [:]
    private var lastReload = Date.distantPast
    private var isReloading = false
    private let queue = DispatchQueue(label: "halo.app-index", qos: .userInitiated)
    private let logger = Logger(subsystem: "com.sunbhattacharjee.halo", category: "AppIndex")
    private lazy var spotlight = SpotlightAppQuery { [weak self] urls in self?.ingest(urls) }

    func reload() {
        guard !isReloading else { return }
        isReloading = true
        queue.async { [weak self] in
            let entries = AppScanner.scan()
            DispatchQueue.main.async {
                guard let self else { return }
                self.scanned = entries
                self.lastReload = Date()
                self.isReloading = false
                self.rebuild()
            }
            IconCache.shared.preload(paths: entries.map(\.path))
        }
    }

    func startLiveUpdates() {
        spotlight.start()
    }

    func reloadIfStale(after interval: TimeInterval = 300) {
        guard Date().timeIntervalSince(lastReload) > interval else { return }
        reload()
    }

    private func ingest(_ urls: [URL]) {
        queue.async { [weak self] in
            guard let self else { return }
            var cache: [String: AppEntry] = [:]
            var fresh: [String] = []
            for url in urls {
                if let cached = self.spotlightCache[url.path] {
                    cache[url.path] = cached
                } else if let entry = AppScanner.makeEntry(url) {
                    cache[url.path] = entry
                    fresh.append(entry.path)
                }
            }
            self.spotlightCache = cache
            let entries = AppScanner.merge(urls.compactMap { cache[$0.path] })
            DispatchQueue.main.async {
                self.discovered = entries
                self.rebuild()
            }
            IconCache.shared.preload(paths: fresh)
        }
    }

    private func rebuild() {
        entries = AppScanner.merge(scanned + discovered)
        let hasSafari = entries.contains { $0.bundleIdentifier == "com.apple.Safari" }
        logger.info("Indexed \(self.entries.count) apps (scan: \(self.scanned.count), spotlight: \(self.discovered.count)); Safari present: \(hasSafari)")
    }
}

final class SpotlightAppQuery {
    private let query = NSMetadataQuery()
    private let onUpdate: ([URL]) -> Void
    private var observers: [NSObjectProtocol] = []

    init(onUpdate: @escaping ([URL]) -> Void) {
        self.onUpdate = onUpdate
        query.predicate = NSPredicate(format: "%K == %@", NSMetadataItemContentTypeKey, "com.apple.application-bundle")
        query.searchScopes = [NSMetadataQueryLocalComputerScope]
        query.notificationBatchingInterval = 1
    }

    func start() {
        guard !query.isStarted else { return }
        let center = NotificationCenter.default
        for name in [Notification.Name.NSMetadataQueryDidFinishGathering, Notification.Name.NSMetadataQueryDidUpdate] {
            let observer = center.addObserver(forName: name, object: query, queue: .main) { [weak self] _ in
                self?.publish()
            }
            observers.append(observer)
        }
        query.start()
    }

    func stop() {
        query.stop()
        for observer in observers {
            NotificationCenter.default.removeObserver(observer)
        }
        observers = []
    }

    private func publish() {
        query.disableUpdates()
        let paths = query.results.compactMap { ($0 as? NSMetadataItem)?.value(forAttribute: NSMetadataItemPathKey) as? String }
        query.enableUpdates()
        onUpdate(paths.map { URL(fileURLWithPath: $0) }.filter(AppScanner.isUserFacing))
    }
}

enum AppScanner {
    private static let homeApplications = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications").path
    private static let rootPaths = [
        "/Applications",
        "/System/Applications",
        "/System/Library/CoreServices/Applications",
        "/System/Cryptexes/App/System/Applications",
        "/System/Volumes/Preboot/Cryptexes/App/System/Applications"
    ]
    private static let extraApps = ["/System/Library/CoreServices/Finder.app"]

    static func scan() -> [AppEntry] {
        var entries: [AppEntry] = []
        let roots = (rootPaths + [homeApplications]).map { URL(fileURLWithPath: $0) }
        for root in roots {
            collect(in: root, depth: 0, into: &entries)
        }
        entries += extraApps.compactMap { makeEntry(URL(fileURLWithPath: $0)) }
        return merge(entries)
    }

    static func isUserFacing(_ url: URL) -> Bool {
        let path = url.path
        guard path.hasSuffix(".app"), !path.dropLast(4).contains(".app/") else { return false }
        if extraApps.contains(path) { return true }
        let roots = rootPaths + [homeApplications]
        let candidates = [path, url.resolvingSymlinksInPath().path]
        return candidates.contains { candidate in roots.contains { candidate.hasPrefix($0 + "/") } }
    }

    static func merge(_ entries: [AppEntry]) -> [AppEntry] {
        var best: [String: AppEntry] = [:]
        var order: [String] = []
        for entry in entries {
            let identity = entry.bundleIdentifier ?? entry.path
            if let existing = best[identity] {
                if rank(entry.path) < rank(existing.path) {
                    best[identity] = entry
                }
            } else {
                best[identity] = entry
                order.append(identity)
            }
        }
        return order.compactMap { best[$0] }
    }

    private static func rank(_ path: String) -> Int {
        if path.hasPrefix("/Applications/") { return 0 }
        if path.hasPrefix(homeApplications + "/") { return 1 }
        if path.hasPrefix("/System/Applications/") { return 2 }
        return 3
    }

    private static func collect(in directory: URL, depth: Int, into entries: inout [AppEntry]) {
        let keys: [URLResourceKey] = [.isDirectoryKey]
        guard let contents = try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles]) else { return }
        for url in contents {
            if url.pathExtension == "app" {
                if let entry = makeEntry(url) {
                    entries.append(entry)
                }
            } else if depth < 2, (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true {
                collect(in: url, depth: depth + 1, into: &entries)
            }
        }
    }

    static func makeEntry(_ url: URL) -> AppEntry? {
        let resolved = url.resolvingSymlinksInPath()
        guard FileManager.default.fileExists(atPath: resolved.path) else { return nil }
        let display = FileManager.default.displayName(atPath: url.path)
        let name = display.hasSuffix(".app") ? String(display.dropLast(4)) : display
        let fileName = url.deletingPathExtension().lastPathComponent
        return AppEntry(
            name: name,
            path: url.path,
            bundleIdentifier: readBundleIdentifier(resolved),
            key: SearchKey(name),
            alternateKey: fileName == name ? nil : SearchKey(fileName)
        )
    }

    private static func readBundleIdentifier(_ url: URL) -> String? {
        let plist = NSDictionary(contentsOf: url.appendingPathComponent("Contents/Info.plist"))
        return plist?["CFBundleIdentifier"] as? String
    }
}
