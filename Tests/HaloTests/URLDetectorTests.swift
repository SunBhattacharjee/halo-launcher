import XCTest
@testable import Halo

final class URLDetectorTests: XCTestCase {
    func testExplicitURLs() throws {
        let https = try XCTUnwrap(URLDetector.detect("https://x.dev/path"))
        XCTAssertTrue(https.isExplicit)
        let www = try XCTUnwrap(URLDetector.detect("www.apple.com"))
        XCTAssertTrue(www.isExplicit)
        XCTAssertEqual(www.url.absoluteString, "https://www.apple.com")
    }

    func testBareDomainIsNotExplicit() throws {
        let bare = try XCTUnwrap(URLDetector.detect("apple.com"))
        XCTAssertFalse(bare.isExplicit)
    }

    func testFileNamesAreIgnored() {
        XCTAssertNil(URLDetector.detect("node.js"))
        XCTAssertNil(URLDetector.detect("notes.md"))
    }

    func testTextWithSpacesIsIgnored() {
        XCTAssertNil(URLDetector.detect("apple .com"))
    }
}
