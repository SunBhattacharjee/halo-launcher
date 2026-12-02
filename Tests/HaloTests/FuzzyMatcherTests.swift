import XCTest
@testable import Halo

final class FuzzyMatcherTests: XCTestCase {
    private func score(_ query: String, _ target: String, policy: MatchPolicy = .title) -> Double? {
        FuzzyMatcher.score(SearchKey.fold(query), SearchKey(target), policy: policy)
    }

    func testExactBeatsPrefixBeatsInitials() throws {
        let exact = try XCTUnwrap(score("safari", "Safari"))
        let prefix = try XCTUnwrap(score("saf", "Safari"))
        let initials = try XCTUnwrap(score("vsc", "Visual Studio Code"))
        XCTAssertGreaterThan(exact, prefix)
        XCTAssertGreaterThan(prefix, initials)
    }

    func testCamelCaseInitials() {
        XCTAssertNotNil(score("fcp", "Final Cut Pro"))
        XCTAssertNotNil(score("vb", "VirtualBox"))
    }

    func testDiacriticsAndCaseAreIgnored() {
        XCTAssertNotNil(score("cafe", "Café Menu"))
        XCTAssertNotNil(score("CAFE", "café menu"))
    }

    func testKeywordPolicyRejectsScatteredLetters() {
        XCTAssertNil(score("saf", "disable wifi", policy: .keyword))
        XCTAssertNil(score("dsbl", "disable wifi", policy: .keyword))
        XCTAssertNotNil(score("dsbl", "disable wifi", policy: .title))
    }

    func testKeywordPolicyKeepsSubstringMatches() {
        XCTAssertNotNil(score("wifi", "disable wifi", policy: .keyword))
        XCTAssertNotNil(score("dis", "disable wifi", policy: .keyword))
    }

    func testShortScatteredMatchMustStartAtWordStart() {
        XCTAssertNil(score("fr", "Safari"))
        XCTAssertNotNil(score("sfr", "Safari"))
    }

    func testLongerScatteredMatchStillWorks() {
        XCTAssertNotNil(score("sttngs", "System Settings"))
    }

    func testNoMatch() {
        XCTAssertNil(score("xyz", "Safari"))
        XCTAssertNil(score("safarixx", "Safari"))
    }
}
