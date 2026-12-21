import AppKit
import SwiftUI
import Combine
import Carbon.HIToolbox

final class PanelController {
    var onShow: (() -> Void)?
    var onVisibilityChange: ((Bool, SearchMode) -> Void)?
    private let viewModel: SearchViewModel
    private let preferences: Preferences
    private let panel: SearchPanel
    private let animationView: NSVisualEffectView
    private let animator = PanelAnimator()
    private let fieldBridge: SearchFieldBridge
    private var keyMonitor: Any?
    private var isShowing = false
    private var restingTopY: CGFloat?
    private var cancellables = Set<AnyCancellable>()

    init(viewModel: SearchViewModel, preferences: Preferences = .shared) {
        let bridge = SearchFieldBridge()
        let hosting = NSHostingView(rootView: ThemedSearchView(viewModel: viewModel, preferences: preferences, bridge: bridge))
        hosting.sizingOptions = []
        let chrome = PanelChrome.makeContentView(hosting: hosting, style: .resolve(preferences.panelTheme))
        self.viewModel = viewModel
        self.preferences = preferences
        self.fieldBridge = bridge
        self.animationView = chrome.effect
        panel = SearchPanel(contentRect: NSRect(x: 0, y: 0, width: Layout.width, height: Layout.fieldHeight))
        panel.contentView = chrome.root
        bind()
    }

    var isVisible: Bool { isShowing && panel.isVisible }

    func prewarm() {
        panel.alphaValue = 0
        panel.setFrameOrigin(NSPoint(x: -10_000, y: -10_000))
        panel.orderFrontRegardless()
        panel.contentView?.layoutSubtreeIfNeeded()
        panel.orderOut(nil)
        panel.alphaValue = 1
    }

    func toggle(mode: SearchMode) {
        if isShowing && panel.isVisible && viewModel.mode == mode {
            hide(animated: true)
        } else {
            show(mode: mode)
        }
    }

    func show(mode: SearchMode, query: String = "") {
        onShow?()
        let animate = preferences.panelAnimationsEnabled
        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        isShowing = true
        viewModel.reset(mode: mode, query: query)
        let targetFrame = position(offsetY: (animate && !reduceMotion) ? 8 : 0)
        panel.contentView?.layoutSubtreeIfNeeded()
        animator.prepareForOpen(panel, layer: animationView.layer, enabled: animate, reduceMotion: reduceMotion)
        panel.makeKeyAndOrderFront(nil)
        fieldBridge.focus()
        installKeyMonitor()
        onVisibilityChange?(true, mode)
        if let targetFrame {
            animator.animateIn(
                panel,
                targetFrame: targetFrame,
                layer: animationView.layer,
                enabled: animate,
                reduceMotion: reduceMotion
            )
        }
    }

    func hide(animated: Bool = false) {
        removeKeyMonitor()
        guard isShowing || panel.isVisible else { return }
        isShowing = false
        onVisibilityChange?(false, viewModel.mode)
        animator.animateOut(
            panel,
            layer: animationView.layer,
            enabled: animated && preferences.panelAnimationsEnabled,
            reduceMotion: NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        ) { [weak panel] in
            panel?.orderOut(nil)
        }
    }

    private func bind() {
        viewModel.onDismiss = { [weak self] reason in
            self?.hide(animated: reason == .cancelled)
        }
        viewModel.$results
            .map(\.count)
            .combineLatest(viewModel.$notice.map { $0 != nil })
            .removeDuplicates { $0 == $1 }
            .sink { [weak self] rows, hasNotice in self?.resize(rows: rows, hasNotice: hasNotice) }
            .store(in: &cancellables)
        preferences.$panelTheme
            .dropFirst()
            .removeDuplicates()
            .sink { [weak self] theme in self?.applyTheme(theme) }
            .store(in: &cancellables)
        NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification, object: panel)
            .sink { [weak self] _ in
                guard let self, self.isShowing else { return }
                self.hide(animated: true)
            }
            .store(in: &cancellables)
    }

    private func applyTheme(_ theme: PanelTheme) {
        PanelChrome.apply(.resolve(theme), to: animationView)
        panel.invalidateShadow()
    }

    private func position(offsetY: CGFloat = 0) -> NSRect? {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main
        guard let area = screen?.visibleFrame else { return nil }
        let height = Layout.panelHeight(rows: viewModel.results.count, hasNotice: viewModel.notice != nil)
        let top = area.maxY - area.height * Layout.topOffsetRatio
        restingTopY = top
        let target = NSRect(x: area.midX - Layout.width / 2, y: top - height, width: Layout.width, height: height)
        panel.setFrame(target.offsetBy(dx: 0, dy: offsetY), display: false)
        return target
    }

    private func resize(rows: Int, hasNotice: Bool) {
        let height = Layout.panelHeight(rows: rows, hasNotice: hasNotice)
        var frame = panel.frame
        let top = restingTopY ?? frame.maxY
        let targetY = top - height
        guard frame.height != height || frame.origin.y != targetY else { return }
        animator.snapOpenIfAnimating(on: panel, layer: animationView.layer)
        frame.origin.y = targetY
        frame.size.height = height
        panel.setFrame(frame, display: true)
        panel.invalidateShadow()
    }

    private func installKeyMonitor() {
        guard keyMonitor == nil else { return }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, event.window === self.panel, self.handleShortcut(event) else { return event }
            return nil
        }
    }

    private func removeKeyMonitor() {
        if let keyMonitor {
            NSEvent.removeMonitor(keyMonitor)
        }
        keyMonitor = nil
    }

    private func handleShortcut(_ event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        guard flags.contains(.command) else { return false }
        if let characters = event.charactersIgnoringModifiers, let digit = Int(characters), (1...9).contains(digit) {
            viewModel.activate(at: digit - 1)
            return true
        }
        switch Int(event.keyCode) {
        case kVK_Return, kVK_ANSI_KeypadEnter:
            viewModel.activate(alternate: true)
            return true
        case kVK_Delete:
            return viewModel.deleteSelected()
        default:
            return false
        }
    }
}
