import XCTest
@testable import Halo

final class SystemStatusTests: XCTestCase {
    private final class Reader {
        var reads = 0
        var next = SystemStatusSnapshot(wifi: "Wi-Fi is on", brightness: "Brightness 50%")
    }

    private let reader = Reader()
    private var reads: Int { reader.reads }
    private var next: SystemStatusSnapshot {
        get { reader.next }
        set { reader.next = newValue }
    }

    private func makeCache() -> SystemStatusCache {
        let reader = self.reader
        return SystemStatusCache(read: {
            reader.reads += 1
            return reader.next
        })
    }

    private func refresh(_ cache: SystemStatusCache) {
        let done = expectation(description: "refresh")
        cache.refresh { done.fulfill() }
        wait(for: [done], timeout: 2)
    }

    func testReadingTheSnapshotNeverCallsTheSystem() {
        let cache = makeCache()
        for _ in 0..<50 { _ = cache.snapshot.wifi }
        XCTAssertEqual(reads, 0)
    }

    func testRefreshReadsOnceAndPublishesOnChange() {
        let cache = makeCache()
        var changes = 0
        cache.onChange = { changes += 1 }
        refresh(cache)
        XCTAssertEqual(reads, 1)
        XCTAssertEqual(cache.snapshot.wifi, "Wi-Fi is on")
        XCTAssertEqual(changes, 1)

        refresh(cache)
        XCTAssertEqual(changes, 1, "identical values don't trigger a results refresh")

        next.wifi = "Wi-Fi is off"
        refresh(cache)
        XCTAssertEqual(cache.snapshot.wifi, "Wi-Fi is off")
        XCTAssertEqual(changes, 2)
    }

    func testProviderSubtitlesComeFromTheCache() {
        let cache = makeCache()
        refresh(cache)
        let wifi = SystemCommand(id: "wifi-on", title: "Turn Wi-Fi On", symbol: "wifi", keywords: ["wifi on"], subtitle: { cache.snapshot.wifi }) {}
        let provider = SystemCommandsProvider(commands: [wifi], status: cache, browsers: BrowserCatalog(load: { [] }))
        for text in ["turn", "turn wi", "wifi", "wifi on"] {
            XCTAssertEqual(provider.results(for: Query(text, mode: .all)).first?.subtitle, "Wi-Fi is on")
        }
        XCTAssertEqual(reads, 1, "typing must not re-read system state")
    }

    func testDefaultBrowserComesFromTheCache() {
        let safari = URL(fileURLWithPath: "/Applications/Safari.app")
        let firefox = URL(fileURLWithPath: "/Applications/Firefox.app")
        next.defaultBrowser = safari
        let cache = makeCache()
        refresh(cache)
        let browsers = BrowserCatalog(load: {
            [Browser(name: "Safari", url: safari, key: SearchKey("Safari")), Browser(name: "Firefox", url: firefox, key: SearchKey("Firefox"))]
        })
        let provider = SystemCommandsProvider(commands: [], status: cache, browsers: browsers)
        let items = provider.results(for: Query("default ", mode: .all))
        XCTAssertEqual(items.first { $0.title.hasSuffix("Safari") }?.subtitle, "Current default browser")
        XCTAssertEqual(items.first { $0.title.hasSuffix("Firefox") }?.subtitle, "Open links in Firefox")
        XCTAssertEqual(reads, 1)
    }

    func testRunningACommandRefreshesTheCache() {
        let cache = makeCache()
        let refreshed = expectation(description: "refreshed after run")
        refreshed.assertForOverFulfill = false
        cache.onChange = { refreshed.fulfill() }
        var ran = false
        let command = SystemCommand(id: "wifi-on", title: "Turn Wi-Fi On", symbol: "wifi") { ran = true }
        let provider = SystemCommandsProvider(commands: [command], status: cache, browsers: BrowserCatalog(load: { [] }))
        provider.results(for: Query("turn wi", mode: .all)).first?.primary.perform()
        XCTAssertTrue(ran)
        wait(for: [refreshed], timeout: 2)
        XCTAssertEqual(cache.snapshot.wifi, "Wi-Fi is on")
    }
}
