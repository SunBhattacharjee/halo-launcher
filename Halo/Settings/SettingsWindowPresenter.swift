import AppKit

final class SettingsWindowPresenter {
    static let shared = SettingsWindowPresenter()

    private static let identifier = "com_apple_SwiftUI_Settings_window"
    private var closeObserver: NSObjectProtocol?

    private init() {}

    func prepareToShow() {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
            self?.bringToFront()
        }
    }

    private func bringToFront() {
        guard let window = settingsWindow else { return }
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
