import CoreAudio
import Foundation

final class AudioOutputProvider: ResultProvider {
    let id = "audio-output"
    var isEnabled: Bool { FeatureFlags.isEnabled(.audioOutput) }
    var routedKeywords: Set<String> { Set(keywordSource.keywords(for: .audioOutput)) }

    private let keywordSource: KeywordSource
    private let notify: (PanelNotice) -> Void
    private let cacheLifetime: TimeInterval = 2
    private var cache: (devices: [AudioDevice], current: AudioDeviceID?, loadedAt: Date)?

    static let entryTitle = "Switch Audio Output…"
    private static let entryKeys = [entryTitle, "audio output", "sound output", "speakers", "headphones", "airpods"].map { SearchKey($0) }
    private static let minimumEntryQueryLength = 3

    init(keywords: KeywordSource, notify: @escaping (PanelNotice) -> Void) {
        self.keywordSource = keywords
        self.notify = notify
    }

    func results(for query: Query) -> [ResultItem] {
        guard query.mode == .all, !query.folded.isEmpty else { return [] }
        if KeywordRouter.routes(query, to: self) {
            return deviceItems(filter: SearchKey.fold(query.remainder))
        }
        return entryItem(for: query.folded).map { [$0] } ?? []
    }

    static func rank(_ devices: [AudioDevice], current: AudioDeviceID?, term: [UInt8]) -> [(device: AudioDevice, score: Double)] {
        let scored: [(device: AudioDevice, score: Double)] = devices.compactMap { device -> (device: AudioDevice, score: Double)? in
            let isCurrent = device.id == current
            guard !term.isEmpty else { return (device, isCurrent ? 1 : 0) }
            guard let match = FuzzyMatcher.score(term, SearchKey(device.name)) else { return nil }
            return (device, match + (isCurrent ? 0.5 : 0))
        }
        return scored.sorted { lhs, rhs in
            lhs.score != rhs.score ? lhs.score > rhs.score : lhs.device.name.localizedStandardCompare(rhs.device.name) == .orderedAscending
        }
    }

    private func deviceItems(filter: [UInt8]) -> [ResultItem] {
        let snapshot = devices()
        let ranked = Self.rank(snapshot.devices, current: snapshot.current, term: filter)
        return ranked.enumerated().map { index, entry in
            makeItem(entry.device, isCurrent: entry.device.id == snapshot.current, score: 3000 - Double(index))
        }
    }

    private func entryItem(for term: [UInt8]) -> ResultItem? {
        guard term.count >= Self.minimumEntryQueryLength,
              let keyword = keywordSource.keywords(for: .audioOutput).first else { return nil }
        let scores = Self.entryKeys.enumerated().compactMap { index, key in
            FuzzyMatcher.score(term, key, policy: index == 0 ? .title : .keyword)
        }
        guard let score = scores.max() else { return nil }
        return ResultItem(
            id: "audio-output:entry",
            title: Self.entryTitle,
            subtitle: "Type “\(keyword)” and a space to pick an output",
            icon: .symbol("speaker.wave.2.circle"),
            category: .system,
            score: score,
            primary: ResultAction(title: "Choose Output", dismissesPanel: false, completesQuery: "\(keyword) ") {},
            autocompletion: "\(keyword) "
        )
    }

    private func makeItem(_ device: AudioDevice, isCurrent: Bool, score: Double) -> ResultItem {
        let deviceID = device.id
        let name = device.name
        let notify = self.notify
        return ResultItem(
            id: "audio-output:\(device.uid)",
            title: device.name,
            subtitle: isCurrent ? "✓ Current output" : device.transport.label,
            icon: .symbol(device.symbol),
            category: .system,
            score: score,
            primary: ResultAction(title: "Switch Output", tryPerform: { [weak self] in
                let switched = AudioDevices.setDefault(deviceID, scope: .output)
                self?.cache = nil
                if !switched { notify(.audioSwitchFailed(name)) }
                return switched
            }) {},
            alternate: ResultAction(title: "Sound Settings") { SettingsPane.sound.open() },
            learnsFromUsage: false
        )
    }

    private func devices() -> (devices: [AudioDevice], current: AudioDeviceID?) {
        if let cache, Date().timeIntervalSince(cache.loadedAt) < cacheLifetime {
            return (cache.devices, cache.current)
        }
        let fresh = (devices: AudioDevices.list(scope: .output), current: AudioDevices.currentID(scope: .output))
        cache = (fresh.devices, fresh.current, Date())
        return fresh
    }
}
