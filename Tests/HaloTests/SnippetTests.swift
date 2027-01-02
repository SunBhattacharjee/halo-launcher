import XCTest
@testable import Halo

final class SnippetTests: XCTestCase {
    private var fileURL: URL!

    override func setUp() {
        fileURL = FileManager.default.temporaryDirectory.appendingPathComponent("snippets-\(UUID().uuidString).json")
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: fileURL)
    }

    private func snippet(_ name: String, _ keyword: String, _ content: String = "text") -> Snippet {
        Snippet(name: name, keyword: keyword, content: content)
    }

    private func provider(_ snippets: [Snippet]) -> SnippetsProvider {
        let store = SnippetStore(fileURL: fileURL)
        snippets.forEach(store.upsert)
        let clipboard = ClipboardStore(limit: 10)
        let monitor = ClipboardMonitor(store: clipboard, preferences: .shared)
        let paster = ClipboardPaster(store: clipboard, monitor: monitor)
        return SnippetsProvider(store: store, paster: paster, keywords: DefaultKeywords(), notify: { _ in })
    }

    func testStoreSavesAndReloads() {
        let store = SnippetStore(fileURL: fileURL)
        let address = snippet("Home", "!ad", "1 Main St\nTown")
        store.upsert(address)
        store.flush()
        XCTAssertEqual(SnippetStore(fileURL: fileURL).snippets, [address])
    }

    func testUpdateDoesNotReviveADeletedSnippet() {
        let store = SnippetStore(fileURL: fileURL)
        let address = snippet("Home", "!ad")
        store.upsert(address)
        store.remove(id: address.id)
        store.update(address)
        XCTAssertTrue(store.snippets.isEmpty)
    }

    func testMergeReplacesMatchingAndKeepsOthers() {
        let store = SnippetStore(fileURL: fileURL)
        var home = snippet("Home", "!ad", "old")
        let mail = snippet("Mail", "!em")
        store.upsert(home)
        store.upsert(mail)
        home.content = "new"
        store.merge([home])
        XCTAssertEqual(store.snippets, [home, mail])
    }

    func testShortcutIssues() {
        let home = snippet("Home", "!ad")
        XCTAssertNil(SnippetShortcut.issue(for: home, among: [home, snippet("Mail", "!em")]))
        XCTAssertNil(SnippetShortcut.issue(for: snippet("A", ""), among: [snippet("B", "")]))
        XCTAssertEqual(SnippetShortcut.issue(for: snippet("A", "! ad"), among: []), "Shortcuts can't contain spaces.")
        XCTAssertEqual(SnippetShortcut.issue(for: snippet("Work", "!AD"), among: [home]), "“!AD” is already used by Home.")
        XCTAssertEqual(SnippetShortcut.issue(for: home, among: [snippet("", "!ad")]), "“!ad” is already used by another snippet.")
    }

    func testDisplayNameFallsBack() {
        XCTAssertEqual(snippet("Home", "!ad").displayName, "Home")
        XCTAssertEqual(snippet(" ", "!ad").displayName, "!ad")
        XCTAssertEqual(snippet("", "", "1 Main St\n\nTown").displayName, "1 Main St Town")
    }

    func testSnipKeywordFindsByNameAndShortcut() {
        let provider = provider([snippet("Home address", "!ad"), snippet("Email", "!em")])
        XCTAssertEqual(provider.results(for: Query("snip home", mode: .all)).map(\.title), ["Home address"])
        XCTAssertEqual(provider.results(for: Query("snip !em", mode: .all)).map(\.title), ["Email"])
        XCTAssertEqual(provider.results(for: Query("snip ", mode: .all)).count, 2)
    }

    func testExactShortcutMatchesInNormalSearchBelowApps() {
        let provider = provider([snippet("Home address", "!ad")])
        let items = provider.results(for: Query("!AD", mode: .all))
        XCTAssertEqual(items.map(\.title), ["Home address"])
        XCTAssertLessThan(items[0].score, 1000)
        XCTAssertTrue(provider.results(for: Query("!a", mode: .all)).isEmpty)
        XCTAssertTrue(provider.results(for: Query("home", mode: .all)).isEmpty)
        XCTAssertTrue(provider.results(for: Query("!ad", mode: .clipboard)).isEmpty)
    }

    func testUnfinishedSnippetsAreHidden() {
        let provider = provider([snippet("Home", "!ad", " \n")])
        XCTAssertTrue(provider.results(for: Query("!ad", mode: .all)).isEmpty)
        XCTAssertTrue(provider.results(for: Query("snip ", mode: .all)).isEmpty)
    }

    func testExpandableNeedsSymbolLengthAndText() {
        XCTAssertTrue(snippet("A", "!ad").isExpandable)
        XCTAssertFalse(snippet("A", "ad").isExpandable)
        XCTAssertFalse(snippet("A", "!").isExpandable)
        XCTAssertFalse(snippet("A", "! ad").isExpandable)
        XCTAssertFalse(snippet("A", "!ad", " ").isExpandable)
        XCTAssertTrue(snippet("A", "!caf\u{E9}").isExpandable)
        XCTAssertTrue(snippet("A", "!cafe\u{301}").isExpandable)
        XCTAssertFalse(snippet("A", "!पता").isExpandable)
        XCTAssertFalse(snippet("A", "--sig").isExpandable)
        XCTAssertFalse(snippet("A", "...sig").isExpandable)
        XCTAssertTrue(snippet("A", "-sig").isExpandable)
    }

    func testExpansionIssues() {
        let home = snippet("Home", "!ad")
        let long = snippet("Long", "!address")
        let all = [home, long]
        XCTAssertNil(SnippetShortcut.issue(for: home, among: all, expandsWhileTyping: true))
        XCTAssertNil(SnippetShortcut.issue(for: long, among: all))
        XCTAssertEqual(
            SnippetShortcut.issue(for: long, among: all, expandsWhileTyping: true),
            "Typing this fills in “!ad” first. Change one of the two shortcuts."
        )
        XCTAssertNotNil(SnippetShortcut.issue(for: snippet("Plain", "ad"), among: [], expandsWhileTyping: true))
        XCTAssertNotNil(SnippetShortcut.issue(for: snippet("Dash", "--sig"), among: [], expandsWhileTyping: true))
        XCTAssertNotNil(SnippetShortcut.issue(for: snippet("Hindi", "!पता"), among: [], expandsWhileTyping: true))
        XCTAssertNil(SnippetShortcut.issue(for: snippet("Dash", "--sig"), among: []))
    }

    func testBackupRoundTripsSnippetsAndOldBackupsDecode() throws {
        let home = snippet("Home", "!ad")
        let backup = SettingsBackup(appVersion: "1", preferences: Preferences.shared.snapshot(), usage: nil, snippets: [home])
        let data = try JSONEncoder().encode(backup)
        XCTAssertEqual(try JSONDecoder().decode(SettingsBackup.self, from: data).snippets, [home])

        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        json["snippets"] = nil
        let old = try JSONSerialization.data(withJSONObject: json)
        XCTAssertNil(try JSONDecoder().decode(SettingsBackup.self, from: old).snippets)
    }

    func testExpansionSwitchSurvivesBackupAndIsOptional() throws {
        var preferences = Preferences.shared.snapshot()
        preferences.snippetExpansionEnabled = false
        let data = try JSONEncoder().encode(preferences)
        XCTAssertEqual(try JSONDecoder().decode(PreferencesSnapshot.self, from: data).snippetExpansionEnabled, false)

        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        json["snippetExpansionEnabled"] = nil
        let old = try JSONSerialization.data(withJSONObject: json)
        XCTAssertNil(try JSONDecoder().decode(PreferencesSnapshot.self, from: old).snippetExpansionEnabled)
    }
}

private final class DefaultKeywords: KeywordSource {
    func keywords(for feature: KeywordFeature) -> [String] { feature.defaultRouted }
}
