import AppKit
import XCTest
@testable import Halo

final class MenuBarStatusTests: XCTestCase {
    func testStateIdleAndAccessibilityLabels() {
        let idle = MenuBarState()
        XCTAssertTrue(idle.isIdle)
        XCTAssertEqual(idle.accessibilityLabel, "Halo")

        let awake = MenuBarState(isKeepAwakeActive: true)
        XCTAssertFalse(awake.isIdle)
        XCTAssertEqual(awake.accessibilityLabel, "Halo — Keep Awake On")

        let searchOpen = MenuBarState(isPanelOpen: true, panelMode: .all)
        XCTAssertEqual(searchOpen.accessibilityLabel, "Halo — Search Open")

        let clipboardOpen = MenuBarState(isPanelOpen: true, panelMode: .clipboard)
        XCTAssertEqual(clipboardOpen.accessibilityLabel, "Halo — Clipboard History Open")

        let warning = MenuBarState(hasHotkeyError: true)
        XCTAssertEqual(warning.accessibilityLabel, "Halo — Hotkey Unavailable")

        let combined = MenuBarState(isKeepAwakeActive: true, isPanelOpen: true, panelMode: .all, hasHotkeyError: true)
        XCTAssertEqual(combined.accessibilityLabel, "Halo — Keep Awake On, Search Open, Hotkey Unavailable")
    }

    func testKeepAwakeLifecycleWithInjectedAssertion() {
        var created = 0
        var released: [UInt32] = []
        let keepAwake = KeepAwake(
            createAssertion: {
                created += 1
                return 42
            },
            releaseAssertion: { id in
                released.append(id)
            }
        )

        XCTAssertFalse(keepAwake.isActive)
        XCTAssertEqual(keepAwake.statusText(), "Off")

        keepAwake.start()
        keepAwake.start() // Idempotent while active
        XCTAssertTrue(keepAwake.isActive)
        XCTAssertEqual(created, 1)
        XCTAssertEqual(keepAwake.statusText(), "On — your Mac won't sleep")

        keepAwake.toggle()
        XCTAssertFalse(keepAwake.isActive)
        XCTAssertEqual(released, [42])
        XCTAssertEqual(keepAwake.statusText(), "Off")
    }

    func testKeepAwakeStaysInactiveWhenAssertionFails() {
        let keepAwake = KeepAwake(createAssertion: { nil }, releaseAssertion: { _ in })
        keepAwake.start()
        XCTAssertFalse(keepAwake.isActive)
    }

    func testMenuBarStatusReactsToKeepAwakePanelAndHotkeyChanges() {
        let keepAwake = KeepAwake(createAssertion: { 7 }, releaseAssertion: { _ in })
        let hotkeyStatus = HotkeyStatus()
        let status = MenuBarStatus(keepAwake: keepAwake, hotkeyStatus: hotkeyStatus)

        XCTAssertEqual(status.state, MenuBarState())
        let idleIcon = status.icon

        keepAwake.toggle()
        XCTAssertTrue(status.state.isKeepAwakeActive)
        XCTAssertTrue(status.icon !== idleIcon)
        let awakeIcon = status.icon

        status.setPanelVisible(true, mode: .clipboard)
        XCTAssertTrue(status.state.isPanelOpen)
        XCTAssertEqual(status.state.panelMode, .clipboard)
        XCTAssertTrue(status.icon !== awakeIcon)

        hotkeyStatus.set("Conflict", for: .launcher)
        XCTAssertTrue(status.state.hasHotkeyError)

        status.setPanelVisible(false, mode: .clipboard)
        XCTAssertFalse(status.state.isPanelOpen)
        XCTAssertEqual(status.state.panelMode, .all)

        keepAwake.stop()
        hotkeyStatus.set(nil, for: .launcher)
        XCTAssertEqual(status.state, MenuBarState())
    }

    func testRenderedIconsAreTemplateSizedAndReflectVisualStates() throws {
        let idle = MenuBarIcon.image(for: MenuBarState())
        let panelOpen = MenuBarIcon.image(for: MenuBarState(isPanelOpen: true))
        let awake = MenuBarIcon.image(for: MenuBarState(isKeepAwakeActive: true))
        let warning = MenuBarIcon.image(for: MenuBarState(hasHotkeyError: true))
        let awakeWarning = MenuBarIcon.image(for: MenuBarState(isKeepAwakeActive: true, hasHotkeyError: true))
        let awakePanel = MenuBarIcon.image(for: MenuBarState(isKeepAwakeActive: true, isPanelOpen: true))

        for image in [idle, panelOpen, awake, warning, awakeWarning, awakePanel] {
            XCTAssertTrue(image.isTemplate)
            XCTAssertEqual(image.size, MenuBarIcon.size)
        }
        XCTAssertEqual(awake.accessibilityDescription, "Halo — Keep Awake On")

        let idleBitmap = try rasterize(idle)
        let panelBitmap = try rasterize(panelOpen)
        let awakeBitmap = try rasterize(awake)
        let warningBitmap = try rasterize(warning)
        let awakeWarningBitmap = try rasterize(awakeWarning)
        let awakePanelBitmap = try rasterize(awakePanel)

        // Idle: hollow center, solid ring, empty badge corner.
        XCTAssertLessThan(alpha(in: idleBitmap, atPoint: CGPoint(x: 9, y: 9)), 0.05)
        XCTAssertGreaterThan(alpha(in: idleBitmap, atPoint: CGPoint(x: 9, y: 14.6)), 0.8)
        XCTAssertLessThan(alpha(in: idleBitmap, atPoint: CGPoint(x: 14.2, y: 3.8)), 0.05)

        // Panel open: soft translucent glow in center, solid ring.
        let panelCenterAlpha = alpha(in: panelBitmap, atPoint: CGPoint(x: 9, y: 9))
        XCTAssertGreaterThan(panelCenterAlpha, 0.15)
        XCTAssertLessThan(panelCenterAlpha, 0.4)
        XCTAssertGreaterThan(alpha(in: panelBitmap, atPoint: CGPoint(x: 9, y: 14.6)), 0.8)

        // Keep Awake: solid lit center core with a clean gap before the ring.
        XCTAssertGreaterThan(alpha(in: awakeBitmap, atPoint: CGPoint(x: 9, y: 9)), 0.9)
        XCTAssertLessThan(alpha(in: awakeBitmap, atPoint: CGPoint(x: 9, y: 12.6)), 0.05)
        XCTAssertGreaterThan(alpha(in: awakeBitmap, atPoint: CGPoint(x: 9, y: 14.6)), 0.8)

        // Warning: hollow center, opaque badge rim around the knocked-out exclamation mark.
        XCTAssertLessThan(alpha(in: warningBitmap, atPoint: CGPoint(x: 9, y: 9)), 0.05)
        XCTAssertGreaterThan(alpha(in: warningBitmap, atPoint: CGPoint(x: 16.0, y: 3.8)), 0.8)
        XCTAssertLessThan(alpha(in: warningBitmap, atPoint: CGPoint(x: 14.2, y: 4.5)), 0.1)

        // Combined Keep Awake + Warning: both lit core and warning badge are present.
        XCTAssertGreaterThan(alpha(in: awakeWarningBitmap, atPoint: CGPoint(x: 9, y: 9)), 0.9)
        XCTAssertGreaterThan(alpha(in: awakeWarningBitmap, atPoint: CGPoint(x: 16.0, y: 3.8)), 0.8)

        // Combined Keep Awake + Panel open: core stays separated from the glow by a clear gap.
        XCTAssertGreaterThan(alpha(in: awakePanelBitmap, atPoint: CGPoint(x: 9, y: 9)), 0.9)
        XCTAssertLessThan(alpha(in: awakePanelBitmap, atPoint: CGPoint(x: 9, y: 11.6)), 0.05)
        XCTAssertGreaterThan(alpha(in: awakePanelBitmap, atPoint: CGPoint(x: 9, y: 12.6)), 0.15)
        XCTAssertGreaterThan(alpha(in: awakePanelBitmap, atPoint: CGPoint(x: 9, y: 14.6)), 0.8)
    }

    private func rasterize(_ image: NSImage, scale: CGFloat = 2) throws -> NSBitmapImageRep {
        let rep = try XCTUnwrap(
            NSBitmapImageRep(
                bitmapDataPlanes: nil,
                pixelsWide: Int(image.size.width * scale),
                pixelsHigh: Int(image.size.height * scale),
                bitsPerSample: 8,
                samplesPerPixel: 4,
                hasAlpha: true,
                isPlanar: false,
                colorSpaceName: .deviceRGB,
                bytesPerRow: 0,
                bitsPerPixel: 0
            )
        )
        rep.size = image.size
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        image.draw(in: NSRect(origin: .zero, size: image.size))
        NSGraphicsContext.restoreGraphicsState()
        return rep
    }

    private func alpha(in rep: NSBitmapImageRep, atPoint point: CGPoint, scale: CGFloat = 2) -> CGFloat {
        let px = Int((point.x * scale).rounded())
        let py = rep.pixelsHigh - 1 - Int((point.y * scale).rounded())
        return rep.colorAt(x: px, y: py)?.alphaComponent ?? 0
    }
}
