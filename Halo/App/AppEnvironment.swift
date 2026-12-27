import AppKit
import Combine

final class AppEnvironment {
    let preferences: Preferences
    let usage: UsageStore
    let appIndex: AppIndex
    let clipboardStore: ClipboardStore
    let clipboardMonitor: ClipboardMonitor
    let paster: ClipboardPaster
    let snippetStore: SnippetStore
    private let snippetExpander: SnippetExpander
    let weatherService: WeatherService
    let exchangeRates: ExchangeRateService
    let siteIcons: SiteIconStore
    let systemStatus: SystemStatusCache
    let viewModel: SearchViewModel
    let panelController: PanelController
    let keepAwake: KeepAwake
    let menuBarStatus: MenuBarStatus
    private let engine: QueryEngine
    let hotkeyStatus = HotkeyStatus()
    private let noticeRelay: NoticeRelay
    private var registeredHotkeys: [HotkeyID: Hotkey] = [:]
    private var fallbackNotes: [HotkeyID: String] = [:]
    private var cancellables = Set<AnyCancellable>()

    init() {
        LegacyDefaultsMigration.runIfNeeded()
        let preferences = Preferences.shared
        let usage = UsageStore()
        let appIndex = AppIndex()
        let clipboardStore = ClipboardStore(limit: preferences.clipboardHistoryLimit)
        let clipboardMonitor = ClipboardMonitor(store: clipboardStore, preferences: preferences)
        let paster = ClipboardPaster(store: clipboardStore, monitor: clipboardMonitor)
        let snippetStore = SnippetStore()
        let weatherService = WeatherService()
        let exchangeRates = ExchangeRateService()
        let siteIcons = SiteIconStore()
        let systemStatus = SystemStatusCache()
        let relay = NoticeRelay()
        let notify: (PanelNotice) -> Void = { relay.post($0) }
        let webSearch = WebSearchProvider(preferences: preferences, siteIcons: siteIcons)
        let engine = QueryEngine(
            providers: [
                AppsProvider(index: appIndex),
                SystemCommandsProvider(
                    commands: SystemCommandCatalog.make(clipboardStore: clipboardStore, status: systemStatus),
                    status: systemStatus
                ),
                ClipboardProvider(store: clipboardStore, paster: paster, keywords: preferences, notify: notify),
                SnippetsProvider(store: snippetStore, paster: paster, keywords: preferences, notify: notify),
                AudioOutputProvider(keywords: preferences, notify: notify),
                CalculatorProvider(paster: paster, notify: notify),
                TimeProvider(paster: paster, baseTimeZone: { preferences.baseTimeZone }, notify: notify),
                CurrencyProvider(service: exchangeRates, baseCurrency: { preferences.baseCurrency }, paster: paster, notify: notify),
                webSearch
            ],
            asyncProviders: [FileSearchProvider(preferences: preferences, notify: notify)],
            usage: usage
        )
        webSearch.builtInKeywords = { [weak engine] in engine?.builtInKeywords() ?? [] }
        let viewModel = SearchViewModel(engine: engine, usage: usage, preferences: preferences, weatherService: weatherService)
        relay.deliver = { [weak viewModel] notice in viewModel?.post(notice) }
        viewModel.onCopyText = { [paster] text in paster.copy(text: text) }

        self.noticeRelay = relay
        self.engine = engine
        self.preferences = preferences
        self.usage = usage
        self.appIndex = appIndex
        self.clipboardStore = clipboardStore
        self.clipboardMonitor = clipboardMonitor
        self.paster = paster
        self.snippetStore = snippetStore
        self.snippetExpander = SnippetExpander(inserter: SnippetInserter(monitor: clipboardMonitor))
        self.weatherService = weatherService
        self.exchangeRates = exchangeRates
        self.siteIcons = siteIcons
        self.systemStatus = systemStatus
        self.viewModel = viewModel
        let panelController = PanelController(viewModel: viewModel, preferences: preferences)
        let keepAwake = KeepAwake.shared
        let menuBarStatus = MenuBarStatus(keepAwake: keepAwake, hotkeyStatus: hotkeyStatus)
        panelController.onVisibilityChange = { [weak menuBarStatus] visible, mode in
            menuBarStatus?.setPanelVisible(visible, mode: mode)
        }
        self.panelController = panelController
        self.keepAwake = keepAwake
        self.menuBarStatus = menuBarStatus
        exchangeRates.onUpdate = { [weak self] in
            guard let self, self.panelController.isVisible else { return }
            self.viewModel.refresh()
        }
        systemStatus.onChange = { [weak self] in
            guard let self, self.panelController.isVisible,
                  self.viewModel.results.contains(where: { $0.category == .system }) else { return }
            self.viewModel.refresh()
        }
    }

    func start() {
        appIndex.reload()
        appIndex.startLiveUpdates()
        systemStatus.refresh()
        panelController.onShow = { [weak self] in
            self?.appIndex.reloadIfStale()
            self?.fetchSiteIcons()
            self?.systemStatus.refresh()
        }
        panelController.prewarm()
        if FeatureFlags.isEnabled(.clipboard) {
            clipboardMonitor.start()
        }
        applyHotkeys()
        observePreferences()
        observeSnippets()
        fetchSiteIcons()
        promptForAccessibilityIfNeeded()
    }

    func isBuiltInKeyword(_ keyword: String) -> Bool {
        engine.builtInKeywords().contains(keyword.lowercased())
    }

    func stop() {
        keepAwake.stop()
        snippetExpander.stop()
        snippetExpander.finishInsertion()
        paster.resolvePromisedData()
        clipboardMonitor.stop()
        usage.flush()
        clipboardStore.flush()
        snippetStore.flush()
    }

    private func applyHotkeys() {
        bind(.launcher, preferences.launcherHotkey, fallback: .optionSpace, enabled: FeatureFlags.isEnabled(.appLauncher), revert: { [weak self] in self?.preferences.launcherHotkey = $0 }) { [weak self] in
            self?.panelController.toggle(mode: .all)
        }
        bind(.clipboard, preferences.clipboardHotkey, fallback: .optionCommandC, enabled: FeatureFlags.isEnabled(.clipboard), revert: { [weak self] in self?.preferences.clipboardHotkey = $0 }) { [weak self] in
            self?.panelController.toggle(mode: .clipboard)
        }
        bind(.context, preferences.contextHotkey, fallback: .controlOptionSpace, enabled: FeatureFlags.isEnabled(.contextSearch), revert: { [weak self] in self?.preferences.contextHotkey = $0 }) { [weak self] in
            self?.showContextSearch()
        }
    }

    private func bind(_ id: HotkeyID, _ hotkey: Hotkey, fallback: Hotkey, enabled: Bool, revert: (Hotkey) -> Void, action: @escaping () -> Void) {
        guard enabled else {
            HotkeyManager.shared.unregister(id: id.rawValue)
            registeredHotkeys[id] = nil
            fallbackNotes[id] = nil
            hotkeyStatus.set(nil, for: id)
            return
        }
        guard registeredHotkeys[id] != hotkey else { return }
        if HotkeyManager.shared.isReservedBySystem(hotkey) {
            fail(id, hotkey, fallback: fallback, message: "\(hotkey.displayString) is used by a macOS shortcut (such as Spotlight). Turn it off in System Settings › Keyboard › Keyboard Shortcuts, or pick another.", revert: revert)
            return
        }
        if HotkeyManager.shared.register(hotkey, id: id.rawValue, handler: action) {
            registeredHotkeys[id] = hotkey
            hotkeyStatus.set(fallbackNotes.removeValue(forKey: id), for: id)
            return
        }
        fail(id, hotkey, fallback: fallback, message: "\(hotkey.displayString) couldn't be registered. It's probably used by macOS or another app.", revert: revert)
    }

    private func fail(_ id: HotkeyID, _ hotkey: Hotkey, fallback: Hotkey, message: String, revert: (Hotkey) -> Void) {
        hotkeyStatus.set(message, for: id)
        if let previous = registeredHotkeys[id] {
            revert(previous)
        } else if hotkey != fallback {
            fallbackNotes[id] = "\(message) Using \(fallback.displayString) instead."
            revert(fallback)
        }
    }

    private func observePreferences() {
        preferences.objectWillChange
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.applyPreferences() }
            .store(in: &cancellables)
    }

    private func observeSnippets() {
        snippetStore.$snippets
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.applySnippets() }
            .store(in: &cancellables)
    }

    private func applySnippets() {
        let isEnabled = FeatureFlags.isEnabled(.snippets) && preferences.snippetExpansionEnabled
        snippetExpander.update(snippets: snippetStore.snippets, isEnabled: isEnabled)
    }

    private func fetchSiteIcons() {
        siteIcons.fetchMissing(for: preferences.webSearchEngines)
    }

    private func applyPreferences() {
        applyHotkeys()
        applySnippets()
        fetchSiteIcons()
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
