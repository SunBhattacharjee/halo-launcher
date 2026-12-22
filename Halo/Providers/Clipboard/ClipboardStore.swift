import Foundation

final class ClipboardStore {
    private static let fileURL = AppPaths.support.appendingPathComponent("clipboard.json")

    private(set) var items: [ClipboardItem]
    var limit: Int {
        didSet {
            trim()
            scheduleSave()
        }
    }

    let imagesDirectory: URL
    private let textIndex = TextIndex<UUID>()
    private let debouncer = Debouncer(delay: 1)
    private let ioQueue = DispatchQueue(label: "halo.clipboard.io", qos: .utility)
    private let indexQueue = DispatchQueue(label: "halo.clipboard.index", qos: .utility)

    init(limit: Int) {
        self.limit = limit
        imagesDirectory = AppPaths.directory("ClipboardImages")
        items = JSONFile.read([ClipboardItem].self, from: Self.fileURL) ?? []
        prepareSearch(for: items)
    }

    func add(_ item: ClipboardItem) {
        if let index = items.firstIndex(where: { $0.hasSameContent(as: item) }) {
            var existing = items.remove(at: index)
            existing.date = item.date
            existing.sourceAppName = item.sourceAppName
            existing.sourceBundleID = item.sourceBundleID
            existing.sourceAppPath = item.sourceAppPath
            items.insert(existing, at: 0)
        } else {
            items.insert(item, at: 0)
            prepareSearch(for: [item])
        }
        trim()
        scheduleSave()
    }

    func promote(id: UUID) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        var item = items.remove(at: index)
        item.date = Date()
        items.insert(item, at: 0)
        scheduleSave()
    }

    func remove(id: UUID) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        discard(items.remove(at: index))
        scheduleSave()
    }

    func togglePin(id: UUID) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].isPinned.toggle()
        scheduleSave()
    }

    func clear() {
        items.filter { !$0.isPinned }.forEach(discard)
        items.removeAll { !$0.isPinned }
        scheduleSave()
    }

    func matches(_ item: ClipboardItem, terms: [Data]) -> Bool {
        textIndex.containsAll(terms, id: item.id) { item.searchableText }
    }

    func imageURL(for name: String) -> URL {
        imagesDirectory.appendingPathComponent(name)
    }

    func saveImage(_ data: Data) -> String? {
        let name = "\(UUID().uuidString).png"
        do {
            try data.write(to: imageURL(for: name), options: .atomic)
            return name
        } catch {
            return nil
        }
    }

    func flush() {
        debouncer.flush()
    }

    private func prepareSearch(for items: [ClipboardItem]) {
        let index = textIndex
        indexQueue.async {
            for item in items {
                index.prepare(id: item.id, text: item.searchableText)
            }
        }
    }

    private func trim() {
        while items.count > limit, let index = items.lastIndex(where: { !$0.isPinned }) {
            discard(items.remove(at: index))
        }
    }

    private func discard(_ item: ClipboardItem) {
        textIndex.invalidate(item.id)
        guard let name = item.imageName else { return }
        let url = imageURL(for: name)
        ioQueue.async {
            try? FileManager.default.removeItem(at: url)
        }
    }

    private func scheduleSave() {
        debouncer.schedule { [weak self] in
            guard let self else { return }
            JSONFile.write(self.items, to: Self.fileURL, on: self.ioQueue)
        }
    }
}
