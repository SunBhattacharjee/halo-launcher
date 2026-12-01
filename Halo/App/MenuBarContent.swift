import SwiftUI

struct MenuBarContent: View {
    let environment: AppEnvironment
    @ObservedObject private var preferences = Preferences.shared

    var body: some View {
        Button("Open Halo   \(preferences.launcherHotkey.displayString)") { show(.all) }
        if FeatureFlags.isEnabled(.clipboard) {
            Button("Clipboard History   \(preferences.clipboardHotkey.displayString)") { show(.clipboard) }
        }
        Divider()
        SettingsLink { Text("Settings…") }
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
}
