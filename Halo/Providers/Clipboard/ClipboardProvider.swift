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
        guard let terms = searchTerms(for: query) else { return [] }
        var items: [ResultItem] = []
        for (index, clip) in store.items.enumerated() {
            guard let score = score(clip, terms: terms, index: index) else { continue }
            items.append(makeItem(clip, score: score, terms: terms))
            if items.count >= limit { break }
        }
        return items
    }

    /// Whitespace-separated words; every word must appear in the entry (`clip git main`).
    static func searchTerms(for query: Query, routedKeywords: Set<String>) -> [Data]? {
        switch query.mode {
        case .clipboard:
            return TextIndex<UUID>.terms(query.text)
        case .all where routedKeywords.contains(query.keyword):
            return TextIndex<UUID>.terms(query.remainder)
        default:
            return nil
        }
    }

    /// For multi-line text, the title is the line that matched rather than the first line.
    static func title(for clip: ClipboardItem, terms: [Data]) -> String {
        guard clip.kind == .text, !terms.isEmpty, let text = clip.text,
              text.contains(where: \.isNewline),
              let line = TextIndex<UUID>.firstMatchingLine(in: text, terms: terms) else { return clip.title }
        return line
    }

    private func searchTerms(for query: Query) -> [Data]? {
        Self.searchTerms(for: query, routedKeywords: routedKeywords)
    }

    private func score(_ clip: ClipboardItem, terms: [Data], index: Int) -> Double? {
        let recency = 3000 - Double(index)
        let pinBonus = clip.isPinned ? 1000.0 : 0
        guard terms.isEmpty || store.matches(clip, terms: terms) else { return nil }
        return recency + pinBonus
    }

    private func makeItem(_ clip: ClipboardItem, score: Double, terms: [Data]) -> ResultItem {
        let paster = self.paster
        let store = self.store
        let isText = clip.kind == .text
        return ResultItem(
            id: "clip:\(clip.id.uuidString)",
            title: Self.title(for: clip, terms: terms),
            subtitle: subtitle(for: clip),
            icon: icon(for: clip),
            category: .clipboard,
            score: score,
            primary: pasteAction("Paste", paste: { paster.paste(clip) }, copy: { paster.copy(clip) }),
            alternate: isText
                ? pasteAction("Paste as Plain Text", paste: { paster.paste(clip, plainText: true) }, copy: { paster.copy(clip, plainText: true) })
                : ResultAction(title: "Copy") { paster.copy(clip) },
            learnsFromUsage: false,
            deleteAction: { store.remove(id: clip.id) },
            copyAction: { paster.copy(clip) },
            pinAction: { store.togglePin(id: clip.id) }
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
