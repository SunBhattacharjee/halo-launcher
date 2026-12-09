import AppKit
import XCTest
@testable import Halo

final class ThemeTests: XCTestCase {
    static let repoFontsDirectory = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .appendingPathComponent("Support/Fonts", isDirectory: true)

    func testThemeRoundTrips() throws {
        for theme in PanelTheme.allCases {
            let data = try JSONEncoder().encode(theme)
            XCTAssertEqual(try JSONDecoder().decode(PanelTheme.self, from: data), theme)
        }
    }

    func testUnknownThemeFallsBackToSpotlight() throws {
        let decoded = try JSONDecoder().decode(PanelTheme.self, from: Data("\"neon\"".utf8))
        XCTAssertEqual(decoded, .spotlight)
    }

    func testBackupCarriesThemeAndOldBackupsOmitIt() throws {
        var snapshot = PreferencesSnapshot(
            launcherHotkey: .optionSpace,
            clipboardHotkey: .optionCommandC,
            contextHotkey: .controlOptionSpace,
            clipboardEnabled: true,
            clipboardHistoryLimit: 200,
            ignoredClipboardApps: [],
            webSearchEngines: []
        )
        XCTAssertNil(try roundTrip(snapshot).panelTheme)
        snapshot.panelTheme = .mono
        XCTAssertEqual(try roundTrip(snapshot).panelTheme, .mono)
    }

    func testWeightsMapToBundledPostScriptNames() {
        XCTAssertEqual(MonoFont.postScriptName(for: .light), "JetBrainsMono-Regular")
        XCTAssertEqual(MonoFont.postScriptName(for: .regular), "JetBrainsMono-Regular")
        XCTAssertEqual(MonoFont.postScriptName(for: .medium), "JetBrainsMono-Medium")
        XCTAssertEqual(MonoFont.postScriptName(for: .semibold), "JetBrainsMono-SemiBold")
        XCTAssertEqual(MonoFont.postScriptName(for: .bold), "JetBrainsMono-Bold")
        XCTAssertEqual(MonoFont.postScriptName(for: .heavy), "JetBrainsMono-Bold")
    }

    func testBundledFontsShipWithLicenseAndResolve() {
        let directory = Self.repoFontsDirectory
        XCTAssertTrue(FileManager.default.fileExists(atPath: directory.appendingPathComponent("OFL.txt").path))
        XCTAssertEqual(BundledFonts.fontFiles(in: directory).count, 4)
        BundledFonts.register(directory: directory)
        for weight: NSFont.Weight in [.regular, .medium, .semibold, .bold] {
            XCTAssertTrue(MonoFont.isBundledFontAvailable(weight: weight), "\(MonoFont.postScriptName(for: weight)) missing")
            let font = MonoFont.nsFont(size: 13, weight: weight)
            XCTAssertEqual(font.fontName, MonoFont.postScriptName(for: weight))
            XCTAssertTrue(font.isFixedPitch)
        }
    }

    func testMonoThemeIsSquareAndSpotlightIsUnchanged() {
        let mono = ThemeStyle.makeMono()
        XCTAssertTrue(mono.isBoxy)
        XCTAssertEqual(mono.rowCornerRadius, 0)
        XCTAssertEqual(mono.iconCornerRadius, 0)
        XCTAssertNotNil(mono.background)
        XCTAssertTrue(mono.fieldFont.isFixedPitch)

        let spotlight = ThemeStyle.resolve(.spotlight)
        XCTAssertFalse(spotlight.isBoxy)
        XCTAssertEqual(spotlight.panelCornerRadius, Layout.cornerRadius)
        XCTAssertNil(spotlight.background)
        XCTAssertEqual(spotlight.fieldFont.pointSize, 22)
    }

    func testMonoBackgroundIsPureBlackOrWhite() {
        XCTAssertEqual(resolvedWhite(.darkAqua), 0)
        XCTAssertEqual(resolvedWhite(.aqua), 1)
    }

    private func resolvedWhite(_ name: NSAppearance.Name) -> CGFloat? {
        var white: CGFloat?
        NSAppearance(named: name)?.performAsCurrentDrawingAppearance {
            white = NSColor.haloMonoBackground.usingColorSpace(.deviceGray)?.whiteComponent
        }
        return white
    }

    private func roundTrip(_ snapshot: PreferencesSnapshot) throws -> PreferencesSnapshot {
        try JSONDecoder().decode(PreferencesSnapshot.self, from: JSONEncoder().encode(snapshot))
    }
}
