import AppKit
import CoreWLAN

enum Appearance {
    static var isDark: Bool {
        UserDefaults.standard.string(forKey: "AppleInterfaceStyle") == "Dark"
    }

    static func toggleDarkMode() {
        AppleScriptRunner.run("tell application \"System Events\" to tell appearance preferences to set dark mode to not dark mode")
    }

    static func statusText() -> String {
        isDark ? "Currently Dark" : "Currently Light"
    }
}

enum WiFi {
    private static var interface: CWInterface? {
        CWWiFiClient.shared().interface()
    }

    static var isOn: Bool {
        interface?.powerOn() ?? false
    }

    static func setPower(_ on: Bool) {
        do {
            try interface?.setPower(on)
        } catch {
            NSLog("Halo: Wi-Fi power change failed: \(error.localizedDescription)")
        }
    }

    static func statusText() -> String {
        guard interface != nil else { return "No Wi-Fi interface" }
        return isOn ? "Wi-Fi is on" : "Wi-Fi is off"
    }
}

enum FinderControl {
    static func emptyTrash() {
        AppleScriptRunner.run("tell application \"Finder\" to empty trash")
    }

    static func ejectAll() {
        AppleScriptRunner.run("tell application \"Finder\" to eject (every disk whose ejectable is true)")
    }

    static var showsHiddenFiles: Bool {
        UserDefaults(suiteName: "com.apple.finder")?.bool(forKey: "AppleShowAllFiles") ?? false
    }

    static func toggleHiddenFiles() {
        let value = showsHiddenFiles ? "false" : "true"
        ProcessRunner.run("/usr/bin/defaults", ["write", "com.apple.finder", "AppleShowAllFiles", "-bool", value]) {
            ProcessRunner.run("/usr/bin/killall", ["Finder"])
        }
    }
}

enum RunningApps {
    private static var userApps: [NSRunningApplication] {
        let ownPID = ProcessInfo.processInfo.processIdentifier
        return NSWorkspace.shared.runningApplications.filter {
            $0.activationPolicy == .regular && $0.processIdentifier != ownPID && $0.bundleIdentifier != "com.apple.finder"
        }
    }

    static func quitAll() {
        for app in userApps {
            _ = app.terminate()
        }
    }

    static func hideAll() {
        for app in userApps {
            _ = app.hide()
        }
    }
}

struct Browser {
    let name: String
    let url: URL
    let key: SearchKey
}

enum DefaultBrowser {
    private static let probeURL = URL(string: "https://example.com")!

    static func installed() -> [Browser] {
        var seen = Set<String>()
        return NSWorkspace.shared.urlsForApplications(toOpen: probeURL).compactMap { url in
            guard seen.insert(url.path).inserted else { return nil }
            let display = FileManager.default.displayName(atPath: url.path)
            let name = display.hasSuffix(".app") ? String(display.dropLast(4)) : display
            return Browser(name: name, url: url, key: SearchKey(name))
        }
    }

    static func current() -> URL? {
        NSWorkspace.shared.urlForApplication(toOpen: probeURL)
    }

    static func set(_ appURL: URL) {
        NSWorkspace.shared.setDefaultApplication(at: appURL, toOpenURLsWithScheme: "http") { error in
            if let error {
                NSLog("Halo: default browser change failed: \(error.localizedDescription)")
            }
        }
    }
}

enum SettingsPane: CaseIterable {
    case general, appearance, wifi, bluetooth, network, displays, sound, battery, keyboard, trackpad
    case notifications, focus, privacy, desktopDock, wallpaper, users, softwareUpdate, accessibility

    var title: String {
        switch self {
        case .general: "General"
        case .appearance: "Appearance"
        case .wifi: "Wi-Fi"
        case .bluetooth: "Bluetooth"
        case .network: "Network"
        case .displays: "Displays"
        case .sound: "Sound"
        case .battery: "Battery"
        case .keyboard: "Keyboard"
        case .trackpad: "Trackpad"
        case .notifications: "Notifications"
        case .focus: "Focus"
        case .privacy: "Privacy & Security"
        case .desktopDock: "Desktop & Dock"
        case .wallpaper: "Wallpaper"
        case .users: "Users & Groups"
        case .softwareUpdate: "Software Update"
        case .accessibility: "Accessibility"
        }
    }

    var identifier: String {
        switch self {
        case .general: "com.apple.systempreferences.GeneralSettings"
        case .appearance: "com.apple.Appearance-Settings.extension"
        case .wifi: "com.apple.wifi-settings-extension"
        case .bluetooth: "com.apple.BluetoothSettings"
        case .network: "com.apple.Network-Settings.extension"
        case .displays: "com.apple.Displays-Settings.extension"
        case .sound: "com.apple.Sound-Settings.extension"
        case .battery: "com.apple.Battery-Settings.extension"
        case .keyboard: "com.apple.Keyboard-Settings.extension"
        case .trackpad: "com.apple.Trackpad-Settings.extension"
        case .notifications: "com.apple.Notifications-Settings.extension"
        case .focus: "com.apple.Focus-Settings.extension"
        case .privacy: "com.apple.settings.PrivacySecurity.extension"
        case .desktopDock: "com.apple.Desktop-Settings.extension"
        case .wallpaper: "com.apple.Wallpaper-Settings.extension"
        case .users: "com.apple.Users-Groups-Settings.extension"
        case .softwareUpdate: "com.apple.Software-Update-Settings.extension"
        case .accessibility: "com.apple.Accessibility-Settings.extension"
        }
    }

    var symbol: String {
        switch self {
        case .general: "gearshape"
        case .appearance: "circle.lefthalf.filled"
        case .wifi: "wifi"
        case .bluetooth: "antenna.radiowaves.left.and.right"
        case .network: "network"
        case .displays: "display"
        case .sound: "speaker.wave.2"
        case .battery: "battery.100"
        case .keyboard: "keyboard"
        case .trackpad: "hand.point.up.left"
        case .notifications: "bell.badge"
        case .focus: "moon"
        case .privacy: "hand.raised"
        case .desktopDock: "dock.rectangle"
        case .wallpaper: "photo"
        case .users: "person.2"
        case .softwareUpdate: "arrow.down.circle"
        case .accessibility: "accessibility"
        }
    }

    func open() {
        guard let url = URL(string: "x-apple.systempreferences:\(identifier)") else { return }
        NSWorkspace.shared.open(url)
    }
}
