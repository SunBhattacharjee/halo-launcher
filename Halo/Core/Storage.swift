import Foundation

enum AppPaths {
    static let support: URL = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Halo", isDirectory: true)
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        return base
    }()

    static func directory(_ name: String) -> URL {
        let url = support.appendingPathComponent(name, isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
}

enum JSONFile {
    static func read<T: Decodable>(_ type: T.Type, from url: URL) -> T? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }

    static func write<T: Encodable>(_ value: T, to url: URL, on queue: DispatchQueue? = nil) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        let work: () -> Void = { _ = try? data.write(to: url, options: .atomic) }
        if let queue {
            queue.async(execute: work)
        } else {
            work()
        }
    }
}

final class Debouncer {
    private let delay: TimeInterval
    private var pending: (() -> Void)?
    private var generation = 0

    init(delay: TimeInterval) {
        self.delay = delay
    }

    func schedule(_ block: @escaping () -> Void) {
        pending = block
        generation += 1
        let current = generation
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
            guard let self, self.generation == current else { return }
            self.flush()
        }
    }

    func flush() {
        let block = pending
        pending = nil
        block?()
    }
}
