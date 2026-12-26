import AppKit
import SwiftUI
import XCTest
@testable import Halo

final class SettingsSnapshotTests: XCTestCase {
    @MainActor
    func testRenderWebSearchSettings() throws {
        guard let path = ProcessInfo.processInfo.environment["HALO_SNAPSHOT_DIR"], !path.isEmpty else {
            throw XCTSkip("Set HALO_SNAPSHOT_DIR to render settings snapshots.")
        }
        let directory = URL(fileURLWithPath: path, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        _ = NSApplication.shared

        let list = WebSearchSettingsView(preferences: .shared, siteIcons: SiteIconStore(), isBuiltInKeyword: { _ in false })
        try render(list, size: NSSize(width: 620, height: 480), to: directory.appendingPathComponent("settings-web-search.png"))

        var draft = WebSearchDraft()
        draft.address = "https://www.reddit.com/search/?q=cats"
        draft.keyword = "yt"
        let sheet = WebSearchEditorSheet(draft: draft, engines: WebSearchEngine.defaults, isBuiltInKeyword: { _ in false }, onSave: { _ in })
        try render(sheet, size: NSSize(width: 480, height: 320), to: directory.appendingPathComponent("settings-web-search-add.png"))
    }

    @MainActor
    func testRenderSnippetsSettings() throws {
        guard let path = ProcessInfo.processInfo.environment["HALO_SNAPSHOT_DIR"], !path.isEmpty else {
            throw XCTSkip("Set HALO_SNAPSHOT_DIR to render settings snapshots.")
        }
        let directory = URL(fileURLWithPath: path, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        _ = NSApplication.shared

        let fileURL = FileManager.default.temporaryDirectory.appendingPathComponent("snippets-\(UUID().uuidString).json")
        let store = SnippetStore(fileURL: fileURL)
        store.upsert(Snippet(name: "Home address", keyword: "!ad", content: "12 Example Street\nSpringfield 12345"))
        store.upsert(Snippet(name: "Work address", keyword: "!address", content: "1 Office Park"))
        let view = SnippetsSettingsView(store: store, preferences: .shared)
        try render(view, size: NSSize(width: 680, height: 480), to: directory.appendingPathComponent("settings-snippets.png"))
    }

    @MainActor
    private func render(_ view: some View, size: NSSize, to url: URL) throws {
        let hosting = NSHostingView(rootView: view.frame(width: size.width, height: size.height))
        hosting.frame = NSRect(origin: .zero, size: size)
        let window = NSWindow(contentRect: hosting.frame, styleMask: .titled, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: .aqua)
        window.contentView = hosting
        hosting.layoutSubtreeIfNeeded()
        RunLoop.current.run(until: Date().addingTimeInterval(0.3))
        let rep = try XCTUnwrap(hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds))
        hosting.cacheDisplay(in: hosting.bounds, to: rep)
        window.close()
        try XCTUnwrap(rep.representation(using: .png, properties: [:])).write(to: url)
    }
}
