import XCTest
@testable import Halo

final class KeywordSettingsTests: XCTestCase {
    func testDefaultsMatchPreviousRelease() {
        XCTAssertEqual(Set(KeywordFeature.clipboard.defaultRouted), ["clip", "clipboard", "cb"])
        XCTAssertEqual(Set(KeywordFeature.files.defaultRouted), ["f", "find"])
        XCTAssertEqual(Set(KeywordFeature.snippets.defaultRouted), ["snip", "snippet"])
        XCTAssertEqual(KeywordFeature.audioOutput.defaultRouted, ["out"])
    }

    func testResolveFallsBackToDefaults() {
        XCTAssertEqual(KeywordSettings.resolve([:], for: .files), ["f", "find"])
        XCTAssertEqual(KeywordSettings.resolve(["files": []], for: .files), ["f", "find"])
        XCTAssertEqual(KeywordSettings.resolve(["files": ["fs"]], for: .files), ["fs"])
    }

    func testParseSplitsLowercasesAndDeduplicates() {
        XCTAssertEqual(KeywordSettings.parse(" FS, find  x,fs "), ["fs", "find", "x"])
        XCTAssertEqual(KeywordSettings.parse(""), [])
    }

    func testValidateRequiresAKeyword() {
        XCTAssertEqual(KeywordSettings.validate([], for: .files, taken: [:]), "Add at least one keyword.")
    }

    func testValidateRejectsInvalidCharacters() {
        XCTAssertNotNil(KeywordSettings.validate(["f/s"], for: .files, taken: [:]))
        XCTAssertNil(KeywordSettings.validate(["sp+", "my-files"], for: .files, taken: [:]))
    }

    func testValidateRejectsWebSearchKeywords() {
        XCTAssertEqual(
            KeywordSettings.validate(["g", "f"], for: .files, taken: [:], webSearches: ["g": "Google"]),
            "“g” is already used by the Google web search."
        )
    }

    func testSanitizedDropsClashingOverrides() {
        let imported = ["files": ["snip"], "audioOutput": ["sound"], "futureFeature": ["x"]]
        let result = KeywordSettings.sanitized(imported)
        XCTAssertNil(result["files"])
        XCTAssertEqual(result["audioOutput"], ["sound"])
        XCTAssertEqual(result["futureFeature"], ["x"])
    }

    func testValidateRejectsKeywordsOfOtherFeatures() {
        let taken: [KeywordFeature: [String]] = [.files: ["f", "find"]]
        XCTAssertEqual(KeywordSettings.validate(["f"], for: .audioOutput, taken: taken), "“f” is already used by File search.")
        XCTAssertNil(KeywordSettings.validate(["f"], for: .files, taken: taken))
    }
}
