import SwiftUI

struct MenuBarContent: View {
    let environment: AppEnvironment
    @ObservedObject private var preferences = Preferences.shared
    @ObservedObject private var hotkeyStatus: HotkeyStatus
    @Environment(\.openSettings) private var openSettings

    init(environment: AppEnvironment) {
        self.environment = environment
        _hotkeyStatus = ObservedObject(wrappedValue: environment.hotkeyStatus)
    }

    var body: some View {
        let _ = SettingsWindowPresenter.shared.register { [openSettings] in openSettings() }
        Button("Open Halo   \(preferences.launcherHotkey.displayString)") { show(.all) }
        if FeatureFlags.isEnabled(.clipboard) {
            Button("Clipboard History   \(preferences.clipboardHotkey.displayString)") { show(.clipboard) }
        }
        if hotkeyStatus.hasErrors {
            Button("⚠︎ Hotkey unavailable — change it in Settings") {}
                .disabled(true)
        }
        Divider()
        Button("Settings…") { showSettings() }
            .keyboardShortcut(",")
        Divider()
        Button("Quit Halo") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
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
