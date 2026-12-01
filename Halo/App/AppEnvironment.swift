import AppKit
import Combine

enum HotkeyID: UInt32 {
    case launcher = 1
    case clipboard = 2
    case context = 3
}

final class AppEnvironment {
    let preferences: Preferences
    let usage: UsageStore
    let appIndex: AppIndex
    let clipboardStore: ClipboardStore
    let clipboardMonitor: ClipboardMonitor
    let paster: ClipboardPaster
    let snippetStore: SnippetStore
    let viewModel: SearchViewModel
    let panelController: PanelController
    private var registeredHotkeys: [HotkeyID: Hotkey] = [:]
    private var cancellables = Set<AnyCancellable>()

    init() {
        let preferences = Preferences.shared
        let usage = UsageStore()
        let appIndex = AppIndex()
        let clipboardStore = ClipboardStore(limit: preferences.clipboardHistoryLimit)
        let clipboardMonitor = ClipboardMonitor(store: clipboardStore, preferences: preferences)
        let paster = ClipboardPaster(store: clipboardStore, monitor: clipboardMonitor)
        let snippetStore = SnippetStore()
        let engine = QueryEngine(
            providers: [
                AppsProvider(index: appIndex),
                SystemCommandsProvider(commands: SystemCommandCatalog.make(clipboardStore: clipboardStore)),
                ClipboardProvider(store: clipboardStore, paster: paster),
                SnippetsProvider(store: snippetStore, paster: paster),
                WebSearchProvider(preferences: preferences)
            ],
            asyncProviders: [FileSearchProvider()],
            usage: usage
        )
        let viewModel = SearchViewModel(engine: engine, usage: usage)

        self.preferences = preferences
        self.usage = usage
        self.appIndex = appIndex
        self.clipboardStore = clipboardStore
        self.clipboardMonitor = clipboardMonitor
        self.paster = paster
        self.snippetStore = snippetStore
        self.viewModel = viewModel
        self.panelController = PanelController(viewModel: viewModel)
    }

    func start() {
        appIndex.reload()
        panelController.onShow = { [weak self] in self?.appIndex.reloadIfStale() }
        panelController.prewarm()
        if FeatureFlags.isEnabled(.clipboard) {
            clipboardMonitor.start()
        }
        applyHotkeys()
        observePreferences()
        promptForAccessibilityIfNeeded()
    }

    func stop() {
        clipboardMonitor.stop()
        usage.flush()
        clipboardStore.flush()
        snippetStore.flush()
    }

    private func applyHotkeys() {
        bind(.launcher, preferences.launcherHotkey, enabled: FeatureFlags.isEnabled(.appLauncher)) { [weak self] in
            self?.panelController.toggle(mode: .all)
        }
        bind(.clipboard, preferences.clipboardHotkey, enabled: FeatureFlags.isEnabled(.clipboard)) { [weak self] in
            self?.panelController.toggle(mode: .clipboard)
        }
        bind(.context, preferences.contextHotkey, enabled: FeatureFlags.isEnabled(.contextSearch)) { [weak self] in
            self?.showContextSearch()
        }
    }

    private func bind(_ id: HotkeyID, _ hotkey: Hotkey, enabled: Bool, action: @escaping () -> Void) {
        guard enabled else {
            HotkeyManager.shared.unregister(id: id.rawValue)
            registeredHotkeys[id] = nil
            return
        }
        guard registeredHotkeys[id] != hotkey else { return }
        HotkeyManager.shared.register(hotkey, id: id.rawValue, handler: action)
        registeredHotkeys[id] = hotkey
    }

    private func observePreferences() {
        preferences.objectWillChange
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.applyPreferences() }
            .store(in: &cancellables)
    }

    private func applyPreferences() {
        applyHotkeys()
        if clipboardStore.limit != preferences.clipboardHistoryLimit {
            clipboardStore.limit = preferences.clipboardHistoryLimit
        }
    }

    private func showContextSearch() {
        let selection = SelectedTextReader.read() ?? ""
        panelController.show(mode: .all, query: selection)
    }

    private func promptForAccessibilityIfNeeded() {
        let key = "didPromptForAccessibility"
        guard !UserDefaults.standard.bool(forKey: key), !Permissions.isAccessibilityTrusted else { return }
        UserDefaults.standard.set(true, forKey: key)
        Permissions.requestAccessibility()
    }
}
