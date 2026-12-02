import XCTest
@testable import Halo

final class QueryTests: XCTestCase {
    func testPlainTextHasNoSeparator() {
        let query = Query("safari", mode: .all)
        XCTAssertEqual(query.keyword, "safari")
        XCTAssertEqual(query.remainder, "")
        XCTAssertFalse(query.hasKeywordSeparator)
    }

    func testKeywordAndRemainder() {
        let query = Query("  Clip  invoice 42 ", mode: .all)
        XCTAssertEqual(query.keyword, "clip")
        XCTAssertEqual(query.remainder, "invoice 42")
        XCTAssertTrue(query.hasKeywordSeparator)
        XCTAssertEqual(query.text, "Clip  invoice 42")
    }

    func testTrailingSpaceCountsAsSeparator() {
        let query = Query("sp ", mode: .all)
        XCTAssertEqual(query.keyword, "sp")
        XCTAssertEqual(query.remainder, "")
        XCTAssertTrue(query.hasKeywordSeparator)
    }
}
