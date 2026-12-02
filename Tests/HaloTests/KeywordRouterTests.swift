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

    func testReservedKeywordsAreCaseInsensitive() {
        XCTAssertTrue(ReservedKeywords.isReserved("CLIP"))
        XCTAssertTrue(ReservedKeywords.isReserved("sp+"))
        XCTAssertFalse(ReservedKeywords.isReserved("g"))
    }
}
