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
