import Foundation

final class TextIndex<ID: Hashable> {
    static var maxLength: Int { 1_000_000 }

    private var folded: [ID: Data] = [:]

    static func term(_ text: String) -> Data {
        Data(SearchKey.fold(text))
    }

    func contains(_ term: Data, id: ID, text: () -> String) -> Bool {
        guard !term.isEmpty else { return true }
        return foldedText(id: id, text: text).range(of: term) != nil
    }

    func invalidate(_ id: ID) {
        folded[id] = nil
    }

    func removeAll() {
        folded.removeAll()
    }

    static func firstMatchingLine(in text: String, term: Data, maxLength: Int = 140) -> String? {
        guard !term.isEmpty else { return nil }
        for line in text.split(whereSeparator: \.isNewline) {
            guard Data(SearchKey.fold(String(line))).range(of: term) != nil else { continue }
            return String(line.trimmingCharacters(in: .whitespaces).prefix(maxLength))
        }
        return nil
    }

    private func foldedText(id: ID, text: () -> String) -> Data {
        if let cached = folded[id] { return cached }
        let value = Self.term(String(text().prefix(Self.maxLength)))
        folded[id] = value
        return value
    }
}
