import SwiftUI

@main
struct HaloApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra("Halo", systemImage: "sparkle.magnifyingglass") {
            MenuBarContent(environment: appDelegate.environment)
        }
        Settings {
            SettingsView(environment: appDelegate.environment)
        }
    }
}
