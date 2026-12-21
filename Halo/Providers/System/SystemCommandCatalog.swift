import AppKit

enum SystemCommandCatalog {
    static func make(clipboardStore: ClipboardStore, status: SystemStatusCache) -> [SystemCommand] {
        power + display(status) + sound(status) + media + network(status) + appearance(status) + finder(status) + apps + settingsPanes + clipboard(clipboardStore) + halo
    }

    private static var power: [SystemCommand] {
        [
            SystemCommand(id: "shutdown", title: "Shut Down", symbol: "power", keywords: ["turn off mac", "power off", "shutdown"], confirm: true, subtitle: { "Turn off your Mac" }, perform: Power.shutDown),
            SystemCommand(id: "restart", title: "Restart", symbol: "arrow.clockwise", keywords: ["reboot"], confirm: true, subtitle: { "Restart your Mac" }, perform: Power.restart),
            SystemCommand(id: "logout", title: "Log Out", symbol: "rectangle.portrait.and.arrow.right", keywords: ["sign out", "logout"], confirm: true, subtitle: { "Log out of your account" }, perform: Power.logOut),
            SystemCommand(id: "sleep", title: "Sleep", symbol: "moon.zzz", subtitle: { "Put your Mac to sleep" }, perform: Power.sleep),
            SystemCommand(id: "lock", title: "Lock Screen", symbol: "lock", keywords: ["lock mac"], perform: Power.lockScreen),
            SystemCommand(id: "screensaver", title: "Start Screen Saver", symbol: "sparkles.tv", keywords: ["screensaver"], perform: Power.startScreenSaver)
        ]
    }

    private static func display(_ status: SystemStatusCache) -> [SystemCommand] {
        [
            SystemCommand(id: "brightness-up", title: "Increase Brightness", symbol: "sun.max", keywords: ["brightness up", "brighter"], keepsPanelOpen: true, subtitle: { status.snapshot.brightness }) { Brightness.step(by: 1.0 / 16) },
            SystemCommand(id: "brightness-down", title: "Decrease Brightness", symbol: "sun.min", keywords: ["brightness down", "dimmer"], keepsPanelOpen: true, subtitle: { status.snapshot.brightness }) { Brightness.step(by: -1.0 / 16) },
            SystemCommand(id: "display-sleep", title: "Sleep Displays", symbol: "display", keywords: ["screen off", "turn off display"], perform: Power.sleepDisplays)
        ]
    }

    private static func sound(_ status: SystemStatusCache) -> [SystemCommand] {
        [
            SystemCommand(id: "volume-up", title: "Increase Volume", symbol: "speaker.wave.3", keywords: ["volume up", "louder"], keepsPanelOpen: true, subtitle: { status.snapshot.volume }) { Volume.step(by: 1.0 / 16) },
            SystemCommand(id: "volume-down", title: "Decrease Volume", symbol: "speaker.wave.1", keywords: ["volume down", "quieter"], keepsPanelOpen: true, subtitle: { status.snapshot.volume }) { Volume.step(by: -1.0 / 16) },
            SystemCommand(id: "mute", title: "Toggle Mute", symbol: "speaker.slash", keywords: ["mute", "unmute", "silence"], keepsPanelOpen: true, subtitle: { status.snapshot.volume }, perform: Volume.toggleMute)
        ]
    }

    private static var media: [SystemCommand] {
        [
            SystemCommand(id: "play-pause", title: "Play / Pause", symbol: "playpause", keywords: ["play", "pause", "music"]) { MediaKeys.post(.playPause) },
            SystemCommand(id: "next-track", title: "Next Track", symbol: "forward", keywords: ["skip"]) { MediaKeys.post(.next) },
            SystemCommand(id: "previous-track", title: "Previous Track", symbol: "backward", keywords: ["back"]) { MediaKeys.post(.previous) }
        ]
    }

    private static func network(_ status: SystemStatusCache) -> [SystemCommand] {
        [
            SystemCommand(id: "wifi-on", title: "Turn Wi-Fi On", symbol: "wifi", keywords: ["wifi on", "enable wifi"], subtitle: { status.snapshot.wifi }) { WiFi.setPower(true) },
            SystemCommand(id: "wifi-off", title: "Turn Wi-Fi Off", symbol: "wifi.slash", keywords: ["wifi off", "disable wifi"], disruptive: true, subtitle: { status.snapshot.wifi }) { WiFi.setPower(false) }
        ]
    }

    private static func appearance(_ status: SystemStatusCache) -> [SystemCommand] {
        [
            SystemCommand(id: "dark-mode", title: "Toggle Dark Mode", symbol: "circle.lefthalf.filled", keywords: ["dark mode", "light mode", "appearance", "theme"], subtitle: { status.snapshot.appearance }, perform: Appearance.toggleDarkMode),
            SystemCommand(id: "keep-awake", title: "Toggle Keep Awake", symbol: "cup.and.saucer", keywords: ["caffeinate", "prevent sleep", "awake"], keepsPanelOpen: true, subtitle: KeepAwake.shared.statusText) { KeepAwake.shared.toggle() }
        ]
    }

    private static func finder(_ status: SystemStatusCache) -> [SystemCommand] {
        [
            SystemCommand(id: "empty-trash", title: "Empty Trash", symbol: "trash", keywords: ["clear trash", "bin"], confirm: true, perform: FinderControl.emptyTrash),
            SystemCommand(id: "eject-all", title: "Eject All Disks", symbol: "eject", keywords: ["eject", "unmount"], perform: FinderControl.ejectAll),
            SystemCommand(id: "hidden-files", title: "Toggle Hidden Files", symbol: "eye", keywords: ["show hidden files", "hide hidden files", "dotfiles"], subtitle: { status.snapshot.hiddenFiles }, perform: FinderControl.toggleHiddenFiles)
        ]
    }

    private static var apps: [SystemCommand] {
        [
            SystemCommand(id: "quit-all", title: "Quit All Apps", symbol: "xmark.circle", keywords: ["close all apps"], confirm: true, perform: RunningApps.quitAll),
            SystemCommand(id: "hide-all", title: "Hide All Apps", symbol: "eye.slash", keywords: ["show desktop", "hide apps"], perform: RunningApps.hideAll)
        ]
    }

    private static var settingsPanes: [SystemCommand] {
        SettingsPane.allCases.map { pane in
            SystemCommand(
                id: "pane-\(pane.identifier)",
                title: "\(pane.title) Settings",
                symbol: pane.symbol,
                keywords: ["settings \(pane.title)", "preferences \(pane.title)"],
                subtitle: { "System Settings" },
                perform: pane.open
            )
        }
    }

    private static func clipboard(_ store: ClipboardStore) -> [SystemCommand] {
        [
            SystemCommand(id: "clear-clipboard", title: "Clear Clipboard History", symbol: "clear", keywords: ["delete clipboard"], confirm: true) { store.clear() }
        ]
    }

    private static var halo: [SystemCommand] {
        [
            SystemCommand(id: "quit-halo", title: "Quit Halo", symbol: "power.circle", keywords: ["exit halo"], disruptive: true) { NSApp.terminate(nil) }
        ]
    }
}
