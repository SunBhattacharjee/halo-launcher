import Foundation

final class UsageStore {
    private struct Snapshot: Codable {
        var counts: [String: Int] = [:]
        var lastUsed: [String: Date] = [:]
        var picks: [String: String] = [:]
    }

    private static let fileURL = AppPaths.support.appendingPathComponent("usage.json")
    private var snapshot: Snapshot
    private let debouncer = Debouncer(delay: 2)

    init() {
        snapshot = JSONFile.read(Snapshot.self, from: Self.fileURL) ?? Snapshot()
    }

    func boost(for id: String, query: String) -> Double {
        var value = 0.0
        if let count = snapshot.counts[id] {
            value += min(150, log2(Double(count) + 1) * 30)
        }
        if let date = snapshot.lastUsed[id] {
            value += max(0, 40 - (-date.timeIntervalSinceNow / 3600))
        }
        let key = normalize(query)
        if !key.isEmpty, snapshot.picks[key] == id {
            value += 400
        }
        return value
    }

    func record(id: String, query: String) {
        snapshot.counts[id, default: 0] += 1
        snapshot.lastUsed[id] = Date()
        var prefix = ""
        for character in normalize(query).prefix(24) {
            prefix.append(character)
            snapshot.picks[prefix] = id
        }
        debouncer.schedule { [weak self] in self?.save() }
    }

    func exportData() -> Data? {
        try? JSONEncoder().encode(snapshot)
    }

    func importData(_ data: Data) {
        guard let imported = try? JSONDecoder().decode(Snapshot.self, from: data) else { return }
        snapshot = imported
        save()
    }

    func flush() {
        debouncer.flush()
    }

    private func save() {
        JSONFile.write(snapshot, to: Self.fileURL)
    }

    private func normalize(_ query: String) -> String {
        query.trimmingCharacters(in: .whitespaces).lowercased()
    }
}
