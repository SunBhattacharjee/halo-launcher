import AppKit
import Combine
import SwiftUI

struct MenuBarState: Equatable {
    var isKeepAwakeActive = false
    var isPanelOpen = false
    var panelMode: SearchMode = .all
    var hasHotkeyError = false

    var isIdle: Bool {
        !isKeepAwakeActive && !isPanelOpen && !hasHotkeyError
    }

    var accessibilityLabel: String {
        var notes: [String] = []
        if isKeepAwakeActive {
            notes.append("Keep Awake On")
        }
        if isPanelOpen {
            notes.append(panelMode == .clipboard ? "Clipboard History Open" : "Search Open")
        }
        if hasHotkeyError {
            notes.append("Hotkey Unavailable")
        }
        return notes.isEmpty ? "Halo" : "Halo — " + notes.joined(separator: ", ")
    }
}

enum MenuBarIcon {
    static let size = NSSize(width: 18, height: 18)

    private static let center = CGPoint(x: 9, y: 9)
    private static let ringRadius: CGFloat = 5.6
    private static let idleRingWidth: CGFloat = 1.85
    private static let activeRingWidth: CGFloat = 2.05
    private static let panelGlowAlpha: CGFloat = 0.24
    private static let keepAwakeCoreRadius: CGFloat = 2.4
    /// Clear moat around the Keep Awake core so it stays distinct from the panel glow.
    private static let keepAwakeGapRadius: CGFloat = 3.4
    private static let warningBadgeCenter = CGPoint(x: 14.2, y: 3.8)
    private static let warningCutoutRadius: CGFloat = 4.0
    private static let warningBadgeRadius: CGFloat = 3.1

    static func image(for state: MenuBarState) -> NSImage {
        let image = NSImage(size: size, flipped: false) { _ in
            draw(state)
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = state.accessibilityLabel
        return image
    }

    private static func draw(_ state: MenuBarState) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        context.beginTransparencyLayer(auxiliaryInfo: nil)
        defer { context.endTransparencyLayer() }

        let ink = NSColor.black
        if state.isPanelOpen {
            fillCircle(center: center, radius: ringRadius, color: ink.withAlphaComponent(panelGlowAlpha))
        }

        strokeCircle(
            center: center,
            radius: ringRadius,
            lineWidth: state.isPanelOpen ? activeRingWidth : idleRingWidth,
            color: ink
        )

        if state.isKeepAwakeActive {
            context.setBlendMode(.clear)
            fillCircle(center: center, radius: keepAwakeGapRadius, color: ink)
            context.setBlendMode(.normal)
            fillCircle(center: center, radius: keepAwakeCoreRadius, color: ink)
        }

        if state.hasHotkeyError {
            drawWarningBadge(in: context, color: ink)
        }
    }

    private static func drawWarningBadge(in context: CGContext, color: NSColor) {
        context.setBlendMode(.clear)
        fillCircle(center: warningBadgeCenter, radius: warningCutoutRadius, color: color)

        context.setBlendMode(.normal)
        fillCircle(center: warningBadgeCenter, radius: warningBadgeRadius, color: color)

        context.setBlendMode(.clear)
        let stem = NSBezierPath(
            roundedRect: CGRect(
                x: warningBadgeCenter.x - 0.55,
                y: warningBadgeCenter.y - 0.15,
                width: 1.1,
                height: 2.25
            ),
            xRadius: 0.5,
            yRadius: 0.5
        )
        stem.fill()
        fillCircle(center: CGPoint(x: warningBadgeCenter.x, y: warningBadgeCenter.y - 1.35), radius: 0.6, color: color)
        context.setBlendMode(.normal)
    }

    private static func strokeCircle(center: CGPoint, radius: CGFloat, lineWidth: CGFloat, color: NSColor) {
        color.setStroke()
        let path = NSBezierPath(ovalIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
        path.lineWidth = lineWidth
        path.stroke()
    }

    private static func fillCircle(center: CGPoint, radius: CGFloat, color: NSColor) {
        color.setFill()
        NSBezierPath(ovalIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)).fill()
    }
}

final class MenuBarStatus: ObservableObject {
    @Published private(set) var state: MenuBarState
    @Published private(set) var icon: NSImage

    private var cancellables = Set<AnyCancellable>()

    init(keepAwake: KeepAwake, hotkeyStatus: HotkeyStatus) {
        let initial = MenuBarState(
            isKeepAwakeActive: keepAwake.isActive,
            isPanelOpen: false,
            panelMode: .all,
            hasHotkeyError: hotkeyStatus.hasErrors
        )
        state = initial
        icon = MenuBarIcon.image(for: initial)

        keepAwake.$isActive
            .removeDuplicates()
            .sink { [weak self] active in
                self?.update { $0.isKeepAwakeActive = active }
            }
            .store(in: &cancellables)

        hotkeyStatus.$errors
            .map { !$0.isEmpty }
            .removeDuplicates()
            .sink { [weak self] hasError in
                self?.update { $0.hasHotkeyError = hasError }
            }
            .store(in: &cancellables)
    }

    func setPanelVisible(_ visible: Bool, mode: SearchMode) {
        update {
            $0.isPanelOpen = visible
            $0.panelMode = visible ? mode : .all
        }
    }

    private func update(_ mutate: @escaping (inout MenuBarState) -> Void) {
        let apply = { [weak self] in
            guard let self else { return }
            var next = self.state
            mutate(&next)
            guard next != self.state else { return }
            self.state = next
            self.icon = MenuBarIcon.image(for: next)
        }
        if Thread.isMainThread {
            apply()
        } else {
            DispatchQueue.main.async(execute: apply)
        }
    }
}

struct MenuBarLabel: View {
    @ObservedObject var status: MenuBarStatus

    var body: some View {
        Image(nsImage: status.icon)
            .renderingMode(.template)
            .accessibilityLabel(status.state.accessibilityLabel)
    }
}
