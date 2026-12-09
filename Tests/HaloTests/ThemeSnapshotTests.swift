import AppKit
import SwiftUI
import XCTest
@testable import Halo

final class ThemeSnapshotTests: XCTestCase {
    @MainActor
    func testRenderThemeSnapshots() throws {
        guard let path = ProcessInfo.processInfo.environment["HALO_SNAPSHOT_DIR"], !path.isEmpty else {
            throw XCTSkip("Set HALO_SNAPSHOT_DIR to render theme snapshots.")
        }
        let directory = URL(fileURLWithPath: path, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        _ = NSApplication.shared
        BundledFonts.register(directory: ThemeTests.repoFontsDirectory)

        let styles: [ThemeStyle] = [.spotlight, .makeMono()]
        let appearances: [(String, NSAppearance.Name)] = [("dark", .darkAqua), ("light", .aqua)]
        let modes: [(String, SearchMode, String)] = [("launcher", .all, "term"), ("clipboard", .clipboard, "git"), ("empty", .all, "")]

        for style in styles {
            for (appearanceName, appearance) in appearances {
                for (modeName, mode, query) in modes {
                    let png = try render(style: style, appearance: appearance, mode: mode, query: query)
                    let name = "\(style.theme.rawValue)-\(modeName)-\(appearanceName).png"
                    try png.write(to: directory.appendingPathComponent(name))
                }
            }
        }
    }

    @MainActor
    private func render(style: ThemeStyle, appearance: NSAppearance.Name, mode: SearchMode, query: String) throws -> Data {
        let usage = UsageStore()
        let engine = QueryEngine(providers: [SnapshotProvider()], asyncProviders: [], usage: usage)
        let viewModel = SearchViewModel(engine: engine, usage: usage, weatherService: WeatherService(loadCached: false))
        viewModel.reset(mode: mode, query: query)
        viewModel.moveSelection(by: 1)

        let size = NSSize(width: Layout.width, height: Layout.panelHeight(rows: viewModel.results.count))
        let bridge = SearchFieldBridge()
        let root = SearchView(viewModel: viewModel, bridge: bridge)
            .environment(\.themeStyle, style)
            .background(style.background == nil ? Color(nsColor: .windowBackgroundColor) : Color.clear)
            .clipShape(RoundedRectangle(cornerRadius: style.panelCornerRadius, style: .continuous))
            .frame(width: size.width, height: size.height)

        let hosting = NSHostingView(rootView: root)
        hosting.frame = NSRect(origin: .zero, size: size)
        let window = NSWindow(contentRect: hosting.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: appearance)
        window.contentView = hosting
        hosting.layoutSubtreeIfNeeded()
        RunLoop.current.run(until: Date().addingTimeInterval(0.3))
        bridge.focus()
        RunLoop.current.run(until: Date().addingTimeInterval(0.2))

        let scale: CGFloat = 2
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: Int(size.width * scale),
            pixelsHigh: Int(size.height * scale),
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else {
            throw XCTSkip("Couldn't allocate a bitmap.")
        }
        rep.size = size
        hosting.cacheDisplay(in: hosting.bounds, to: rep)
        window.close()
        guard let png = rep.representation(using: .png, properties: [:]) else {
            throw XCTSkip("Couldn't encode PNG.")
        }
        return png
    }
}

private final class SnapshotProvider: ResultProvider {
    let id = "snapshot"
    let isEnabled = true

    func results(for query: Query) -> [ResultItem] {
        let rows: [(String, String, ResultIcon)] = [
            ("Terminal", "/System/Applications/Utilities/Terminal.app", .file("/System/Applications/Utilities/Terminal.app")),
            ("git status --short", "Snippet · copied 2 min ago", .symbol("doc.on.clipboard")),
            ("Toggle Dark Mode", "System command", .symbol("circle.lefthalf.filled")),
            ("12 USD to INR", "₹1,018.44 · ↩ to copy", .symbol("dollarsign.circle")),
            ("Search Google for “term”", "Web search", .symbol("globe"))
        ]
        return rows.enumerated().map { index, row in
            ResultItem(
                id: "snapshot.\(index)",
                title: row.0,
                subtitle: row.1,
                icon: row.2,
                category: .app,
                score: Double(1000 - index),
                primary: ResultAction(title: "Open", perform: {}),
                learnsFromUsage: false
            )
        }
    }
}
