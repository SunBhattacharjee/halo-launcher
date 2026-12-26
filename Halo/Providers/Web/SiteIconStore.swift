import Combine
import Foundation

final class SiteIconStore: ObservableObject {
    static let missingRetry: TimeInterval = 24 * 3600
    static let unreachableRetry: TimeInterval = 900

    @Published private(set) var icons: [String: URL] = [:]

    private let directory: URL
    private let loader: SiteIconLoader
    private let ioQueue = DispatchQueue(label: "halo.site-icons.io", qos: .utility)
    private var isLoaded = false
    private var pending: [WebSearchEngine]?
    private var inFlight = Set<String>()
    private var retryAfter: [String: Date] = [:]

    init(directory: URL = AppPaths.directory("SiteIcons"), loader: SiteIconLoader = .live) {
        self.directory = directory
        self.loader = loader
        ioQueue.async { [weak self] in
            let files = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
            let saved = files.filter { $0.pathExtension == "png" }
                .reduce(into: [String: URL]()) { $0[$1.deletingPathExtension().lastPathComponent] = $1 }
            DispatchQueue.main.async { self?.finishLoading(saved) }
        }
    }

    func iconURL(for engine: WebSearchEngine) -> URL? {
        SiteIconSite(engine: engine).flatMap { icons[$0.host] }
    }

    func fetchMissing(for engines: [WebSearchEngine], now: Date = Date()) {
        guard isLoaded else {
            pending = engines
            return
        }
        for site in Set(engines.filter(\.isEnabled).compactMap(SiteIconSite.init)) where needsFetch(site, now: now) {
            fetch(site)
        }
    }

    private func needsFetch(_ site: SiteIconSite, now: Date) -> Bool {
        icons[site.host] == nil && !inFlight.contains(site.host) && now >= (retryAfter[site.host] ?? .distantPast)
    }

    private func finishLoading(_ saved: [String: URL]) {
        icons = saved
        isLoaded = true
        guard let engines = pending else { return }
        pending = nil
        fetchMissing(for: engines)
    }

    private func fetch(_ site: SiteIconSite) {
        inFlight.insert(site.host)
        let loader = loader
        let file = directory.appendingPathComponent("\(site.host).png")
        Task.detached(priority: .utility) { [weak self] in
            let outcome = await loader.load(site)
            var saved = false
            if case .found(let data) = outcome {
                saved = (try? data.write(to: file, options: .atomic)) != nil
            }
            let didSave = saved
            DispatchQueue.main.async { self?.finish(site, outcome: outcome, file: didSave ? file : nil) }
        }
    }

    private func finish(_ site: SiteIconSite, outcome: SiteIconOutcome, file: URL?) {
        inFlight.remove(site.host)
        if let file {
            icons[site.host] = file
            return
        }
        retryAfter[site.host] = Date().addingTimeInterval(outcome == .unreachable ? Self.unreachableRetry : Self.missingRetry)
    }
}
