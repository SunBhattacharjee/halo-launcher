import AppKit
import SwiftUI
import Combine
import Carbon.HIToolbox

final class PanelController {
    var onShow: (() -> Void)?
    private let viewModel: SearchViewModel
    private let panel: SearchPanel
    private let fieldBridge: SearchFieldBridge
    private var keyMonitor: Any?
    private var cancellables = Set<AnyCancellable>()

    init(viewModel: SearchViewModel) {
        let bridge = SearchFieldBridge()
        let hosting = NSHostingView(rootView: SearchView(viewModel: viewModel, bridge: bridge))
        hosting.sizingOptions = []
        self.viewModel = viewModel
        self.fieldBridge = bridge
        panel = SearchPanel(contentRect: NSRect(x: 0, y: 0, width: Layout.width, height: Layout.fieldHeight))
        panel.contentView = PanelChrome.makeContentView(hosting: hosting)
        bind()
    }

    var isVisible: Bool { panel.isVisible }

    func prewarm() {
        panel.alphaValue = 0
        panel.setFrameOrigin(NSPoint(x: -10_000, y: -10_000))
        panel.orderFrontRegardless()
        panel.contentView?.layoutSubtreeIfNeeded()
        panel.orderOut(nil)
        panel.alphaValue = 1
    }

    func toggle(mode: SearchMode) {
        if panel.isVisible && viewModel.mode == mode {
            hide()
        } else {
            show(mode: mode)
        }
    }

    func show(mode: SearchMode, query: String = "") {
        onShow?()
        viewModel.reset(mode: mode, query: query)
        position()
        panel.makeKeyAndOrderFront(nil)
        panel.contentView?.layoutSubtreeIfNeeded()
        fieldBridge.focus()
        installKeyMonitor()
    }

    func hide() {
        removeKeyMonitor()
        guard panel.isVisible else { return }
        panel.orderOut(nil)
    }

    private func bind() {
        viewModel.onDismiss = { [weak self] in self?.hide() }
        viewModel.$results
            .map(\.count)
            .combineLatest(viewModel.$notice.map { $0 != nil })
            .removeDuplicates { $0 == $1 }
            .sink { [weak self] rows, hasNotice in self?.resize(rows: rows, hasNotice: hasNotice) }
            .store(in: &cancellables)
        NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification, object: panel)
            .sink { [weak self] _ in self?.hide() }
            .store(in: &cancellables)
    }

    private func position() {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main
        guard let area = screen?.visibleFrame else { return }
        let height = Layout.panelHeight(rows: viewModel.results.count, hasNotice: viewModel.notice != nil)
        let top = area.maxY - area.height * Layout.topOffsetRatio
        let frame = NSRect(x: area.midX - Layout.width / 2, y: top - height, width: Layout.width, height: height)
        panel.setFrame(frame, display: false)
    }

    private func resize(rows: Int, hasNotice: Bool) {
        let height = Layout.panelHeight(rows: rows, hasNotice: hasNotice)
        var frame = panel.frame
        guard frame.height != height else { return }
        frame.origin.y += frame.height - height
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
