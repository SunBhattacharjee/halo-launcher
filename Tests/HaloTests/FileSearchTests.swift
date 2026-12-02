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

    func testRankPrefersStrongerMatchesThenShorterNames() {
        let urls = ["/x/Annual Report.pdf", "/x/report.txt", "/x/report-final.txt", "/x/unrelated.png"].map { URL(fileURLWithPath: $0) }
        let ranked = FileSearchProvider.rank(urls, term: SearchKey.fold("report")).map(\.url.lastPathComponent)
        XCTAssertEqual(ranked.first, "report.txt")
        XCTAssertFalse(ranked.contains("unrelated.png"))
    }
}
