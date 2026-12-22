import Foundation

final class TextIndex<ID: Hashable> {
    static var maxLength: Int { 200_000 }

    private var folded: [ID: Data] = [:]
    private let lock = NSLock()

    static func term(_ text: String) -> Data {
        Data(SearchKey.fold(text))
    }

    /// Splits a query on whitespace into folded terms, so `git main` must match both words.
    static func terms(_ text: String) -> [Data] {
        text.split(whereSeparator: \.isWhitespace).map { term(String($0)) }.filter { !$0.isEmpty }
    }

    func contains(_ term: Data, id: ID, text: () -> String) -> Bool {
        guard !term.isEmpty else { return true }
        return foldedText(id: id, text: text).range(of: term) != nil
    }

    func containsAll(_ terms: [Data], id: ID, text: () -> String) -> Bool {
        guard !terms.isEmpty else { return true }
        let folded = foldedText(id: id, text: text)
        return terms.allSatisfy { $0.isEmpty || folded.range(of: $0) != nil }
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
        firstMatchingLine(in: text, terms: [term], maxLength: maxLength)
    }

    /// The first line containing every term, else the first line containing any of them.
    static func firstMatchingLine(in text: String, terms: [Data], maxLength: Int = 140) -> String? {
        let terms = terms.filter { !$0.isEmpty }
        guard !terms.isEmpty else { return nil }
        var partial: Substring?
        for line in text.prefix(Self.maxLength).split(whereSeparator: \.isNewline) {
            let folded = Data(SearchKey.fold(String(line)))
            let hits = terms.filter { folded.range(of: $0) != nil }.count
            if hits == terms.count { return trimmed(line, maxLength) }
            if hits > 0, partial == nil { partial = line }
        }
        return partial.map { trimmed($0, maxLength) }
    }

    private static func trimmed(_ line: Substring, _ maxLength: Int) -> String {
        String(line.trimmingCharacters(in: .whitespaces).prefix(maxLength))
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
