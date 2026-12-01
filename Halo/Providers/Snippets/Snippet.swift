import Foundation

struct Snippet: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var keyword: String
    var content: String
    var collection: String? = nil
}

protocol TextExpander: AnyObject {
    func start(snippets: [Snippet])
    func stop()
}

final class SnippetStore {
    private static let fileURL = AppPaths.support.appendingPathComponent("snippets.json")

    private(set) var snippets: [Snippet]
    private var keys: [UUID: (name: SearchKey, keyword: SearchKey)] = [:]
    private let debouncer = Debouncer(delay: 1)

    init() {
        snippets = JSONFile.read([Snippet].self, from: Self.fileURL) ?? []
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
            JSONFile.write(self.snippets, to: Self.fileURL)
        }
    }
}
