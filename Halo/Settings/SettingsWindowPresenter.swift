import AppKit

final class SettingsWindowPresenter {
    static let shared = SettingsWindowPresenter()

    private static let identifier = "com_apple_SwiftUI_Settings_window"
    private var closeObserver: NSObjectProtocol?

    /// SwiftUI's `openSettings`, captured from the menu bar scene where it is live.
    private var openAction: (() -> Void)?

    private init() {}

    func register(_ action: @escaping () -> Void) {
        openAction = action
    }

    /// Opens the Settings scene from AppKit code (the panel's ⌘,).
    func open() {
        prepareToShow()
        if let openAction {
            openAction()
        } else if !performAppMenuSettingsItem() {
            NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
        }
    }

    private func performAppMenuSettingsItem() -> Bool {
        guard let menu = NSApp.mainMenu?.items.first?.submenu,
              let index = menu.items.firstIndex(where: { $0.keyEquivalent == "," && $0.keyEquivalentModifierMask == .command }) else { return false }
        menu.performActionForItem(at: index)
        return true
    }

    func prepareToShow() {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate()
        bringToFront(attempt: 0)
    }

    private func bringToFront(attempt: Int) {
        guard let window = settingsWindow else {
            guard attempt < 20 else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
                self?.bringToFront(attempt: attempt + 1)
            }
            return
        }
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
        observeClose(of: window)
    }

    private var settingsWindow: NSWindow? {
        NSApp.windows.first { $0.identifier?.rawValue == Self.identifier }
            ?? NSApp.windows.first { $0.isVisible && $0.canBecomeMain && !($0 is NSPanel) }
    }

    private func observeClose(of window: NSWindow) {
        guard closeObserver == nil else { return }
        closeObserver = NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: window, queue: .main) { [weak self] _ in
            NSApp.setActivationPolicy(.accessory)
            self?.stopObservingClose()
        }
    }

    private func stopObservingClose() {
        if let closeObserver {
            NotificationCenter.default.removeObserver(closeObserver)
        }
        closeObserver = nil
    }
}
