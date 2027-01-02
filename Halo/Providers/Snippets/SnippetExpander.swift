import AppKit

final class SnippetExpander {
    private static let permissionCheckInterval: TimeInterval = 3
    private let inserter: SnippetInserter
    private let isSecureInputActive: () -> Bool
    private let isFocusedFieldSecure: () -> Bool
    private let pressCount: () -> UInt32
    private var snippets: [Snippet] = []
    private var detector = ShortcutDetector(shortcuts: [])
    private var eventMonitor: Any?
    private var appObserver: NSObjectProtocol?
    private var permissionTimer: Timer?

    init(
        inserter: SnippetInserter,
        isSecureInputActive: @escaping () -> Bool = { SecureInput.isActive },
        isFocusedFieldSecure: @escaping () -> Bool = SecureInput.isFocusedFieldSecure,
        pressCount: @escaping () -> UInt32 = { KeyboardEvents.pressCount }
    ) {
        self.inserter = inserter
        self.isSecureInputActive = isSecureInputActive
        self.isFocusedFieldSecure = isFocusedFieldSecure
        self.pressCount = pressCount
    }

    func update(snippets: [Snippet], isEnabled: Bool) {
        let expandable = isEnabled ? snippets.filter(\.isExpandable) : []
        guard expandable != self.snippets else { return }
        let shortcuts = expandable.map(\.keyword)
        if shortcuts != self.snippets.map(\.keyword) {
            detector = ShortcutDetector(shortcuts: shortcuts)
        }
        self.snippets = expandable
        if expandable.isEmpty {
            stop()
        } else {
            startPermissionChecks()
            syncMonitoring()
        }
    }

    func stop() {
        permissionTimer?.invalidate()
        permissionTimer = nil
        stopMonitoring()
    }

    func finishInsertion() {
        inserter.finish()
    }

    private func startPermissionChecks() {
        guard permissionTimer == nil else { return }
        let timer = Timer(timeInterval: Self.permissionCheckInterval, repeats: true) { [weak self] _ in self?.syncMonitoring() }
        timer.tolerance = 1
        RunLoop.main.add(timer, forMode: .common)
        permissionTimer = timer
    }

    private func syncMonitoring() {
        if Permissions.isAccessibilityTrusted {
            startMonitoring()
        } else {
            stopMonitoring()
        }
    }

    private func startMonitoring() {
        guard eventMonitor == nil else { return }
        eventMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.keyDown, .leftMouseDown, .rightMouseDown, .otherMouseDown]) { [weak self] event in
            self?.handle(event)
        }
        appObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in self?.detector.reset() }
    }

    private func stopMonitoring() {
        guard let eventMonitor else { return }
        NSEvent.removeMonitor(eventMonitor)
        if let appObserver { NSWorkspace.shared.notificationCenter.removeObserver(appObserver) }
        self.eventMonitor = nil
        appObserver = nil
        detector.reset()
    }

    private func handle(_ event: NSEvent) {
        guard !SnippetKeystrokes.isOwn(event) else { return }
        guard event.type == .keyDown else {
            detector.reset()
            return
        }
        process(.from(characters: event.characters ?? "", keyCode: Int(event.keyCode), modifiers: event.modifierFlags))
    }

    func process(_ action: TypingAction) {
        guard !isSecureInputActive() else {
            detector.reset()
            return
        }
        switch action {
        case .type(let text):
            if let shortcut = detector.type(text) { expand(shortcut) }
        case .deleteBackward:
            detector.deleteBackward()
        case .reset:
            detector.reset()
        case .ignore:
            break
        }
    }

    private func expand(_ shortcut: String) {
        // After another key press or click, the backspaces would delete something other than the shortcut.
        let count = pressCount()
        guard let snippet = snippets.first(where: { $0.matchesShortcut(shortcut) }), !isFocusedFieldSecure() else { return }
        inserter.replace(characterCount: shortcut.count, with: snippet.content) { pressCount() == count }
    }
}
