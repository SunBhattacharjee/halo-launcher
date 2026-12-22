import Foundation
import Combine

enum DismissReason {
    case cancelled
    case performedAction
}

final class SearchViewModel: ObservableObject {
    @Published private(set) var query = ""
    @Published private(set) var results: [ResultItem] = []
    @Published private(set) var selectedIndex = 0
    @Published private(set) var mode: SearchMode = .all
    @Published private(set) var confirmingID: String?
    @Published private(set) var notice: PanelNotice?
    @Published private(set) var placeholderText = PlaceholderPicker.classicText
    @Published private(set) var placeholderGeneration = 0
    @Published private(set) var isCommandHeld = false

    var onDismiss: ((DismissReason) -> Void)?
    /// Writes plain text to the pasteboard (and resyncs the clipboard monitor) for ⌘C.
    var onCopyText: ((String) -> Void)?
    private let engine: QueryEngine
    private let usage: UsageStore
    private let preferences: Preferences
    private let weatherService: WeatherService
    private var placeholderPicker = PlaceholderPicker()
    private var preservesSelection = false

    init(
        engine: QueryEngine,
        usage: UsageStore,
        preferences: Preferences = .shared,
        weatherService: WeatherService = WeatherService()
    ) {
        self.engine = engine
        self.usage = usage
        self.preferences = preferences
        self.weatherService = weatherService
    }

    var placeholder: String { mode.placeholder }

    var usesOverlayPlaceholder: Bool {
        mode == .all && preferences.placeholderStyle == .living
    }

    var animatesPlaceholder: Bool {
        preferences.panelAnimationsEnabled
    }

    var selectedItem: ResultItem? {
        results.indices.contains(selectedIndex) ? results[selectedIndex] : nil
    }

    func reset(mode: SearchMode, query: String = "", commandHeld: Bool = false) {
        self.mode = mode
        isCommandHeld = commandHeld
        if mode == .all {
            let now = Date()
            let weather = weatherService.currentReading(for: preferences.weatherLocation, now: now)
            placeholderText = placeholderPicker.next(
                style: preferences.placeholderStyle,
                categories: preferences.placeholderCategories,
                now: now,
                weather: weather,
                unit: preferences.weatherUnit
            )
            placeholderGeneration &+= 1
            weatherService.refreshInBackgroundIfNeeded(
                style: preferences.placeholderStyle,
                categories: preferences.placeholderCategories,
                location: preferences.weatherLocation,
                now: now
            )
        }
        setQuery(query)
    }

    func post(_ notice: PanelNotice) {
        self.notice = notice
    }

    func performNoticeAction() {
        let action = notice?.action
        notice = nil
        onDismiss?(.performedAction)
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
                onDismiss?(.performedAction)
            } else {
                refresh()
            }
            return
        }
        let dismisses = action.dismissCheck?() ?? action.dismissesPanel
        if dismisses {
            onDismiss?(.performedAction)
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

    func setCommandHeld(_ held: Bool) {
        guard isCommandHeld != held else { return }
        isCommandHeld = held
    }

    func cancel() {
        if confirmingID != nil {
            confirmingID = nil
        } else if query.isEmpty {
            onDismiss?(.cancelled)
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

    /// ⌘C: copies the selected result's value without pasting, then closes the panel.
    func copySelected() -> Bool {
        guard let item = selectedItem else { return false }
        if let copy = item.copyAction {
            copy()
        } else if let text = item.copyText, let onCopyText {
            onCopyText(text)
        } else {
            return false
        }
        confirmingID = nil
        onDismiss?(.performedAction)
        return true
    }

    /// ⌘P: pins or unpins the selected clipboard entry, keeping it selected.
    func togglePinSelected() -> Bool {
        guard let pin = selectedItem?.pinAction else { return false }
        pin()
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
