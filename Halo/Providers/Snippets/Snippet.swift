import Combine
import Foundation

struct Snippet: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var keyword: String
    var content: String
    var collection: String? = nil

    var preview: String {
        content.split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }

    var displayName: String {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        if !trimmed.isEmpty { return trimmed }
        return keyword.isEmpty ? preview : keyword
    }

    var isUsable: Bool {
        !content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var startsWithSymbol: Bool {
        guard let first = keyword.first else { return false }
        return !first.isLetter && !first.isNumber && !first.isWhitespace
    }

    var isExpandable: Bool {
        isUsable && startsWithSymbol && keyword.count >= 2 && !keyword.contains(where: \.isWhitespace)
    }

    func matchesShortcut(_ text: String) -> Bool {
        !keyword.isEmpty && keyword.lowercased() == text.lowercased()
    }
}

enum SnippetShortcut {
    static func issue(for snippet: Snippet, among snippets: [Snippet], expandsWhileTyping: Bool = false) -> String? {
        guard !snippet.keyword.isEmpty else { return nil }
        if snippet.keyword.contains(where: \.isWhitespace) {
            return "Shortcuts can't contain spaces."
        }
        if let clash = snippets.first(where: { $0.id != snippet.id && $0.matchesShortcut(snippet.keyword) }) {
            let owner = clash.name.isEmpty ? "another snippet" : clash.name
            return "“\(snippet.keyword)” is already used by \(owner)."
        }
        return expandsWhileTyping ? expansionIssue(for: snippet, among: snippets) : nil
    }

    private static func expansionIssue(for snippet: Snippet, among snippets: [Snippet]) -> String? {
        if !snippet.startsWithSymbol || snippet.keyword.count < 2 {
            return "To fill this in while you type, use a symbol followed by letters, such as !ad."
        }
        let others = snippets.filter { $0.id != snippet.id && $0.isExpandable }.map(\.keyword)
        var detector = ShortcutDetector(shortcuts: others)
        guard let blocker = detector.type(String(snippet.keyword.dropLast())) else { return nil }
        return "Typing this fills in “\(blocker)” first. Change one of the two shortcuts."
    }
}

final class SnippetStore: ObservableObject {
    @Published private(set) var snippets: [Snippet]
    private var keys: [UUID: (name: SearchKey, keyword: SearchKey)] = [:]
    private let debouncer = Debouncer(delay: 1)
    private let fileURL: URL

    init(fileURL: URL = AppPaths.support.appendingPathComponent("snippets.json")) {
        self.fileURL = fileURL
        snippets = JSONFile.read([Snippet].self, from: fileURL) ?? []
    }

    func upsert(_ snippet: Snippet) {
        keys[snippet.id] = nil
        if let index = snippets.firstIndex(where: { $0.id == snippet.id }) {
            snippets[index] = snippet
        } else {
            snippets.append(snippet)
        }
        scheduleSave()
    }

    func update(_ snippet: Snippet) {
        guard snippets.contains(where: { $0.id == snippet.id }) else { return }
        upsert(snippet)
    }

    func merge(_ imported: [Snippet]) {
        imported.forEach(upsert)
    }

    func remove(id: UUID) {
        keys[id] = nil
        snippets.removeAll { $0.id == id }
        scheduleSave()
    }

    func searchKeys(for snippet: Snippet) -> (name: SearchKey, keyword: SearchKey) {
        if let cached = keys[snippet.id] { return cached }
        let value = (name: SearchKey(snippet.name), keyword: SearchKey(snippet.keyword))
        keys[snippet.id] = value
        return value
    }

    func flush() {
        debouncer.flush()
    }

    private func scheduleSave() {
        debouncer.schedule { [weak self] in
            guard let self else { return }
            JSONFile.write(self.snippets, to: self.fileURL)
        }
    }
}
