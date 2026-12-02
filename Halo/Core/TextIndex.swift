import Foundation

final class TextIndex<ID: Hashable> {
    static var maxLength: Int { 200_000 }

    private var folded: [ID: Data] = [:]
    private let lock = NSLock()

    static func term(_ text: String) -> Data {
        Data(SearchKey.fold(text))
    }

    func contains(_ term: Data, id: ID, text: () -> String) -> Bool {
        guard !term.isEmpty else { return true }
        return foldedText(id: id, text: text).range(of: term) != nil
    }

    func prepare(id: ID, text: String) {
        guard cached(id) == nil else { return }
        store(Self.fold(text), for: id)
    }

    func invalidate(_ id: ID) {
        lock.lock()
        folded[id] = nil
        lock.unlock()
    }

    func removeAll() {
        lock.lock()
        folded.removeAll()
        lock.unlock()
    }

    static func firstMatchingLine(in text: String, term: Data, maxLength: Int = 140) -> String? {
        guard !term.isEmpty else { return nil }
        for line in text.split(whereSeparator: \.isNewline) {
            guard Data(SearchKey.fold(String(line))).range(of: term) != nil else { continue }
            return String(line.trimmingCharacters(in: .whitespaces).prefix(maxLength))
        }
        return nil
    }

    private static func fold(_ text: String) -> Data {
        term(String(text.prefix(maxLength)))
    }

    private func foldedText(id: ID, text: () -> String) -> Data {
        if let value = cached(id) { return value }
        let value = Self.fold(text())
        store(value, for: id)
        return value
    }

    private func cached(_ id: ID) -> Data? {
        lock.lock()
        defer { lock.unlock() }
        return folded[id]
    }

    private func store(_ value: Data, for id: ID) {
        lock.lock()
        folded[id] = value
        lock.unlock()
    }
}
