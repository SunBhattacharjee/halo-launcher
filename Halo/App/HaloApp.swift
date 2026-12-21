import SwiftUI

@main
struct HaloApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra {
            MenuBarContent(environment: appDelegate.environment)
        } label: {
            MenuBarLabel(status: appDelegate.environment.menuBarStatus)
        }
        Settings {
            SettingsView(environment: appDelegate.environment)
        }
    }
}
