import XCTest
@testable import Halo

final class FileSearchTests: XCTestCase {
    func testPatternInterleavesWildcards() {
        XCTAssertEqual(SpotlightFileSearch.pattern(for: "rep"), "*r*e*p*")
    }

    func testPatternIgnoresSpacesAndEscapesWildcards() {
        XCTAssertEqual(SpotlightFileSearch.pattern(for: "a b"), "*a*b*")
        XCTAssertEqual(SpotlightFileSearch.pattern(for: "a*?"), "*a*\\**\\?*")
    }

    func testSubstringPatternKeepsSpacesTogether() {
        XCTAssertEqual(SpotlightFileSearch.substringPattern(for: "annual rep"), "*annual rep*")
        XCTAssertEqual(SpotlightFileSearch.substringPattern(for: "a*"), "*a\\**")
    }

    func testMergeKeepsSubstringResultsFirstWithoutDuplicates() {
        let a = URL(fileURLWithPath: "/x/report.txt")
        let b = URL(fileURLWithPath: "/x/r-e-p.txt")
        XCTAssertEqual(SpotlightFileSearch.merge([a], [b, a]), [a, b])
    }

    func testEmptyScopesReturnNothingWithoutSearching() {
        let search = SpotlightFileSearch(debounce: 0)
        var result: [URL]?
        search.search(term: "report", scopes: [], enough: 30) { result = $0 }
        XCTAssertEqual(result, [])
    }

    func testRankPrefersStrongerMatchesThenShorterNames() {
        let urls = ["/x/Annual Report.pdf", "/x/report.txt", "/x/report-final.txt", "/x/unrelated.png"].map { URL(fileURLWithPath: $0) }
        let ranked = FileSearchProvider.rank(urls, term: SearchKey.fold("report")).map(\.url.lastPathComponent)
        XCTAssertEqual(ranked.first, "report.txt")
        XCTAssertFalse(ranked.contains("unrelated.png"))
    }
}

final class SpotlightPassPlanTests: XCTestCase {
    func testNonEmptyFirstPassIsShownImmediatelyAndRefinedWhenShort() {
        let plan = SpotlightFileSearch.firstPassPlan(count: 3, enough: 30)
        XCTAssertTrue(plan.emitsNow)
        XCTAssertTrue(plan.runsSecondPass)
    }

    func testFullFirstPassSkipsSecondPass() {
        let plan = SpotlightFileSearch.firstPassPlan(count: 30, enough: 30)
        XCTAssertTrue(plan.emitsNow)
        XCTAssertFalse(plan.runsSecondPass)
    }

    func testEmptyFirstPassWaitsForSecondPass() {
        let plan = SpotlightFileSearch.firstPassPlan(count: 0, enough: 30)
        XCTAssertFalse(plan.emitsNow)
        XCTAssertTrue(plan.runsSecondPass)
    }

    func testFileItemsCopyTheirPath() {
        let urls = [URL(fileURLWithPath: "/x/report.txt")]
        let items = FileSearchProvider.items(for: urls, term: SearchKey.fold("report"), limit: 30)
        XCTAssertEqual(items.first?.copyText, "/x/report.txt")
    }
}
