import Foundation

final class ClipboardProvider: ResultProvider {
    let id = "clipboard"
    var isEnabled: Bool { FeatureFlags.isEnabled(.clipboard) }
    private let store: ClipboardStore
    private let paster: ClipboardPaster
    private let notify: (PanelNotice) -> Void
    var routedKeywords: Set<String> { Set(keywordSource.keywords(for: .clipboard)) }
    private let keywordSource: KeywordSource
    private let limit = 100

    private static let relativeFormatter: RelativeDateTimeFormatter = {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .short
        return formatter
    }()

    init(store: ClipboardStore, paster: ClipboardPaster, keywords: KeywordSource, notify: @escaping (PanelNotice) -> Void) {
        self.store = store
        self.keywordSource = keywords
        self.paster = paster
        self.notify = notify
    }

    func results(for query: Query) -> [ResultItem] {
        guard let term = searchTerm(for: query) else { return [] }
        var items: [ResultItem] = []
        for (index, clip) in store.items.enumerated() {
            guard let score = score(clip, term: term, index: index) else { continue }
            items.append(makeItem(clip, score: score))
            if items.count >= limit { break }
        }
        return items
    }

    private func searchTerm(for query: Query) -> Data? {
        switch query.mode {
        case .clipboard:
            return Data(query.folded)
        case .all where routedKeywords.contains(query.keyword):
            return TextIndex<UUID>.term(query.remainder)
        default:
            return nil
        }
    }

    private func score(_ clip: ClipboardItem, term: Data, index: Int) -> Double? {
        let recency = 3000 - Double(index)
        let pinBonus = clip.isPinned ? 1000.0 : 0
        guard term.isEmpty || store.matches(clip, term: term) else { return nil }
        return recency + pinBonus
    }

    private func makeItem(_ clip: ClipboardItem, score: Double) -> ResultItem {
        let paster = self.paster
        let store = self.store
        let isText = clip.kind == .text
        return ResultItem(
            id: "clip:\(clip.id.uuidString)",
            title: clip.title,
            subtitle: subtitle(for: clip),
            icon: icon(for: clip),
            category: .clipboard,
            score: score,
            primary: pasteAction("Paste", paste: { paster.paste(clip) }, copy: { paster.copy(clip) }),
            alternate: isText
                ? pasteAction("Paste as Plain Text", paste: { paster.paste(clip, plainText: true) }, copy: { paster.copy(clip, plainText: true) })
                : ResultAction(title: "Copy") { paster.copy(clip) },
            learnsFromUsage: false,
            deleteAction: { store.remove(id: clip.id) }
        )
    }

    private func pasteAction(_ title: String, paste: @escaping () -> Void, copy: @escaping () -> Void) -> ResultAction {
        let paster = self.paster
        let notify = self.notify
        return ResultAction(title: title, dismissCheck: { paster.canAutoPaste }) {
            if paster.canAutoPaste {
                paste()
            } else {
                copy()
                notify(.accessibilityNeeded)
            }
        }
    }

    private func subtitle(for clip: ClipboardItem) -> String {
        let time = Self.relativeFormatter.localizedString(for: clip.date, relativeTo: Date())
        var parts = [clip.sourceAppName, time].compactMap { $0 }
        if clip.isPinned { parts.insert("Pinned", at: 0) }
        if clip.kind == .text, let text = clip.text {
            let lines = text.split(whereSeparator: \.isNewline).count
            if lines > 1 { parts.append("\(lines) lines") }
        }
        return parts.joined(separator: " · ")
    }

    private func icon(for clip: ClipboardItem) -> ResultIcon {
        switch clip.kind {
        case .image:
            guard let name = clip.imageName else { return .symbol("photo") }
            return .image(store.imageURL(for: name))
        case .files:
            guard let path = clip.filePaths?.first else { return .symbol("doc") }
            return .file(path)
        case .text:
            guard let path = clip.sourceAppPath else { return .symbol("doc.text") }
            return .file(path)
        }
    }
}
