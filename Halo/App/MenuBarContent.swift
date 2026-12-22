import SwiftUI

struct MenuBarContent: View {
    let environment: AppEnvironment
    @ObservedObject private var preferences = Preferences.shared
    @ObservedObject private var hotkeyStatus: HotkeyStatus
    @ObservedObject private var keepAwake: KeepAwake
    @Environment(\.openSettings) private var openSettings

    init(environment: AppEnvironment) {
        self.environment = environment
        _hotkeyStatus = ObservedObject(wrappedValue: environment.hotkeyStatus)
        _keepAwake = ObservedObject(wrappedValue: environment.keepAwake)
    }

    var body: some View {
        let _ = SettingsWindowPresenter.shared.register { [openSettings] in openSettings() }
        Button("Open Halo   \(preferences.launcherHotkey.displayString)") { show(.all) }
        if FeatureFlags.isEnabled(.clipboard) {
            Button("Clipboard History   \(preferences.clipboardHotkey.displayString)") { show(.clipboard) }
        }
        Divider()
        Toggle("Keep Awake", isOn: keepAwakeBinding)
        if hotkeyStatus.hasErrors {
            Divider()
            Button("⚠︎ Hotkey unavailable — Open Settings") { showSettings() }
        }
        Divider()
        Button("Settings…") { showSettings() }
            .keyboardShortcut(",")
        Divider()
        Button("Quit Halo") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }

    private var keepAwakeBinding: Binding<Bool> {
        Binding(
            get: { keepAwake.isActive },
            set: { active in active ? keepAwake.start() : keepAwake.stop() }
        )
    }

    private func show(_ mode: SearchMode) {
        DispatchQueue.main.async {
            environment.panelController.show(mode: mode)
        }
    }

    private func showSettings() {
        SettingsWindowPresenter.shared.prepareToShow()
        openSettings()
    }
}
