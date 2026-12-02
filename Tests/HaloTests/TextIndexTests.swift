import XCTest
@testable import Halo

final class TextIndexTests: XCTestCase {
    func testFindsTextBeyondOldLimit() {
        let index = TextIndex<Int>()
        let text = String(repeating: "filler ", count: 500) + "needle"
        XCTAssertTrue(index.contains(TextIndex<Int>.term("Needle"), id: 1) { text })
    }

    func testDiacriticInsensitive() {
        let index = TextIndex<Int>()
        XCTAssertTrue(index.contains(TextIndex<Int>.term("creme brulee"), id: 1) { "Crème Brûlée recipe" })
    }

    func testEmptyTermMatchesEverything() {
        let index = TextIndex<Int>()
        XCTAssertTrue(index.contains(Data(), id: 1) { "anything" })
    }

    func testCachesUntilInvalidated() {
        let index = TextIndex<Int>()
        var calls = 0
        let text = { () -> String in calls += 1; return "alpha" }
        _ = index.contains(TextIndex<Int>.term("alpha"), id: 1, text: text)
        _ = index.contains(TextIndex<Int>.term("beta"), id: 1, text: text)
        XCTAssertEqual(calls, 1)
        index.invalidate(1)
        _ = index.contains(TextIndex<Int>.term("alpha"), id: 1, text: text)
        XCTAssertEqual(calls, 2)
    }

    func testPreparedTextIsUsedWithoutRefolding() {
        let index = TextIndex<Int>()
        index.prepare(id: 1, text: "prepared needle")
        var calls = 0
        XCTAssertTrue(index.contains(TextIndex<Int>.term("needle"), id: 1) { calls += 1; return "" })
        XCTAssertEqual(calls, 0)
    }

    func testFirstMatchingLine() {
        let text = "Groceries\n- [ ] milk\n- [ ] Bread"
        XCTAssertEqual(TextIndex<Int>.firstMatchingLine(in: text, term: TextIndex<Int>.term("bread")), "- [ ] Bread")
        XCTAssertNil(TextIndex<Int>.firstMatchingLine(in: text, term: TextIndex<Int>.term("eggs")))
    }
}
