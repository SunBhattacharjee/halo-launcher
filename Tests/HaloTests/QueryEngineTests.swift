import XCTest
@testable import Halo

final class QueryEngineTests: XCTestCase {
    private var updates: [[String]] = []

    private func search(_ engine: QueryEngine, _ text: String) {
        engine.search(Query(text, mode: .all)) { [weak self] items in
            self?.updates.append(items.map(\.id))
        }
    }

    func testOnlyAsyncProvidersDeferTheInitialEmptyUpdate() {
        let files = StubAsyncProvider(keywords: ["f"])
        let apps = StubSyncProvider(items: [TestItems.item("app")])
        let engine = QueryEngine(providers: [apps], asyncProviders: [files], usage: UsageStore())

        search(engine, "f report")
        XCTAssertTrue(updates.isEmpty, "the panel should keep its rows until files arrive")

        files.completions.last?([TestItems.item("file:a")])
        XCTAssertEqual(updates, [["file:a"]])
    }

    func testSyncProvidersStillUpdateImmediately() {
        let files = StubAsyncProvider(keywords: ["f"])
        let apps = StubSyncProvider(items: [TestItems.item("app")])
        let engine = QueryEngine(providers: [apps], asyncProviders: [files], usage: UsageStore())

        search(engine, "rep")
        XCTAssertEqual(updates, [["app"]])
        files.completions.last?([])
        XCTAssertEqual(updates.count, 1, "an empty async delivery after rows are shown changes nothing")
    }

    func testEmptyAsyncDeliverySettlesDeferredPanel() {
        let files = StubAsyncProvider(keywords: ["f"])
        let engine = QueryEngine(providers: [], asyncProviders: [files], usage: UsageStore())

        search(engine, "f zzz")
        XCTAssertTrue(updates.isEmpty)
        files.completions.last?([])
        XCTAssertEqual(updates, [[]])
    }

    func testLaterDeliveriesReplaceEarlierOnesFromTheSameProvider() {
        let files = StubAsyncProvider(keywords: ["f"])
        let engine = QueryEngine(providers: [], asyncProviders: [files], usage: UsageStore())

        search(engine, "f report")
        let completion = files.completions.last
        completion?([TestItems.item("file:a", score: 2)])
        completion?([TestItems.item("file:a", score: 2), TestItems.item("file:b", score: 1)])
        XCTAssertEqual(updates, [["file:a"], ["file:a", "file:b"]])
    }

    func testCancelledSearchDeliversNothing() {
        let files = StubAsyncProvider(keywords: ["f"])
        let engine = QueryEngine(providers: [], asyncProviders: [files], usage: UsageStore())

        search(engine, "f rep")
        let stale = files.completions.last
        search(engine, "f repo")
        stale?([TestItems.item("file:stale")])
        XCTAssertTrue(updates.isEmpty)
    }

    func testDefersOnlyWhenEveryActiveProviderIsAsync() {
        XCTAssertTrue(QueryEngine.defersInitialUpdate(syncCount: 0, asyncCount: 1))
        XCTAssertFalse(QueryEngine.defersInitialUpdate(syncCount: 1, asyncCount: 1))
        XCTAssertFalse(QueryEngine.defersInitialUpdate(syncCount: 0, asyncCount: 0))
    }
}
