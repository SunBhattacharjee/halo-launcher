import Foundation
import Combine

final class SearchViewModel: ObservableObject {
    @Published private(set) var query = ""
    @Published private(set) var results: [ResultItem] = []
    @Published private(set) var selectedIndex = 0
    @Published private(set) var mode: SearchMode = .all
    @Published private(set) var confirmingID: String?
    @Published private(set) var notice: PanelNotice?

    var onDismiss: (() -> Void)?
    private let engine: QueryEngine
    private let usage: UsageStore
    private var preservesSelection = false

    init(engine: QueryEngine, usage: UsageStore) {
        self.engine = engine
        self.usage = usage
    }

    var placeholder: String { mode.placeholder }

    var selectedItem: ResultItem? {
        results.indices.contains(selectedIndex) ? results[selectedIndex] : nil
    }

    func reset(mode: SearchMode, query: String = "") {
        self.mode = mode
        setQuery(query)
    }

    func post(_ notice: PanelNotice) {
        self.notice = notice
    }

    func performNoticeAction() {
        let action = notice?.action
        notice = nil
        onDismiss?()
        action?()
    }

    func setQuery(_ text: String) {
        query = text
        confirmingID = nil
        notice = nil
        preservesSelection = false
        run()
    }

    func refresh() {
        preservesSelection = true
        run()
    }

    func moveSelection(by delta: Int) {
        guard !results.isEmpty else { return }
        selectedIndex = min(max(selectedIndex + delta, 0), results.count - 1)
        confirmingID = nil
    }

    func activate(at index: Int? = nil, alternate: Bool = false) {
        let target = index ?? selectedIndex
        guard results.indices.contains(target) else { return }
        let item = results[target]
        selectedIndex = target
        if item.requiresConfirmation && confirmingID != item.id {
            confirmingID = item.id
            return
        }
        confirmingID = nil
        let action = alternate ? (item.alternate ?? item.primary) : item.primary
        if item.learnsFromUsage {
            usage.record(id: item.id, query: query)
        }
        if let completion = action.completesQuery {
            setQuery(completion)
            return
        }
        if let tryPerform = action.tryPerform {
            if tryPerform() {
                onDismiss?()
            } else {
                refresh()
            }
            return
        }
        let dismisses = action.dismissCheck?() ?? action.dismissesPanel
        if dismisses {
            onDismiss?()
        }
        action.perform()
        if !dismisses {
            refresh()
        }
    }

    func autocomplete() {
        guard let completion = selectedItem?.autocompletion, completion != query else { return }
        setQuery(completion)
    }

    func cancel() {
        if query.isEmpty {
            onDismiss?()
        } else {
            setQuery("")
        }
    }

    func deleteSelected() -> Bool {
        guard let delete = selectedItem?.deleteAction else { return false }
        delete()
        refresh()
        return true
    }

    private func run() {
        engine.search(Query(query, mode: mode)) { [weak self] items in
            self?.apply(items)
        }
    }

    private func apply(_ items: [ResultItem]) {
        let previousID = preservesSelection ? selectedItem?.id : nil
        let previousIndex = selectedIndex
        results = items
        if let previousID, let index = items.firstIndex(where: { $0.id == previousID }) {
            selectedIndex = index
        } else if preservesSelection {
            selectedIndex = min(previousIndex, max(items.count - 1, 0))
        } else {
            selectedIndex = 0
        }
        preservesSelection = true
    }
}
