import XCTest
@testable import Halo

final class KeywordRouterTests: XCTestCase {
    private struct Owner: KeywordRouting {
        var routedKeywords: Set<String> = ["clip"]
        var standaloneKeywords: Set<String> = ["sp+"]
    }

    private struct Silent: KeywordRouting {}

    private let owner = Owner()

    func testRoutesKeywordWithSeparator() {
        XCTAssertTrue(KeywordRouter.routes(Query("clip invoice", mode: .all), to: owner))
        XCTAssertTrue(KeywordRouter.routes(Query("clip ", mode: .all), to: owner))
    }

    func testBareKeywordIsNotRouted() {
        XCTAssertFalse(KeywordRouter.routes(Query("clip", mode: .all), to: owner))
    }

    func testStandaloneKeywordRoutesOnlyWhenAlone() {
        XCTAssertTrue(KeywordRouter.routes(Query("sp+", mode: .all), to: owner))
        XCTAssertTrue(KeywordRouter.routes(Query("sp+ ", mode: .all), to: owner))
        XCTAssertFalse(KeywordRouter.routes(Query("sp+ groceries", mode: .all), to: owner))
    }

    func testOtherModesAreNeverRouted() {
        XCTAssertFalse(KeywordRouter.routes(Query("clip invoice", mode: .clipboard), to: owner))
    }

    func testDefaultsRouteNothing() {
        XCTAssertFalse(KeywordRouter.routes(Query("clip invoice", mode: .all), to: Silent()))
    }

    private final class StubProvider: ResultProvider {
        let id: String
        let isEnabled: Bool
        let routedKeywords: Set<String>
        let usesCustomKeywords: Bool

        init(id: String, enabled: Bool, keywords: Set<String>, custom: Bool = false) {
            self.id = id
            self.isEnabled = enabled
            self.routedKeywords = keywords
            self.usesCustomKeywords = custom
        }

        func results(for query: Query) -> [ResultItem] { [] }
    }

    func testBuiltInKeywordsComeFromEnabledProvidersOnly() {
        let engine = QueryEngine(
            providers: [
                StubProvider(id: "clipboard", enabled: true, keywords: ["clip"]),
                StubProvider(id: "files", enabled: false, keywords: ["f"]),
                StubProvider(id: "web", enabled: true, keywords: ["g"], custom: true)
            ],
            asyncProviders: [],
            usage: UsageStore()
        )
        XCTAssertEqual(engine.builtInKeywords(), ["clip"])
    }
}
