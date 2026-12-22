import XCTest
@testable import Halo

final class ClipboardSearchTests: XCTestCase {
    private let keywords: Set<String> = ["clip"]

    func testTermsSplitOnWhitespace() {
        XCTAssertEqual(TextIndex<Int>.terms("  git   Main "), [TextIndex<Int>.term("git"), TextIndex<Int>.term("main")])
        XCTAssertEqual(TextIndex<Int>.terms("   "), [])
    }

    func testAllWordsMustMatch() {
        let index = TextIndex<Int>()
        let text = { "git rebase origin/main" }
        XCTAssertTrue(index.containsAll(TextIndex<Int>.terms("git main"), id: 1, text: text))
        XCTAssertTrue(index.containsAll(TextIndex<Int>.terms("main git"), id: 1, text: text))
        XCTAssertFalse(index.containsAll(TextIndex<Int>.terms("git develop"), id: 1, text: text))
        XCTAssertTrue(index.containsAll([], id: 1, text: text))
    }

    func testFirstMatchingLinePrefersLineWithEveryWord() {
        let text = "notes\ngit fetch\ngit rebase origin/main\nmain branch"
        let line = TextIndex<Int>.firstMatchingLine(in: text, terms: TextIndex<Int>.terms("git main"))
        XCTAssertEqual(line, "git rebase origin/main")
    }

    func testFirstMatchingLineFallsBackToAnyWord() {
        let text = "header\n  git fetch  \nmain branch"
        XCTAssertEqual(TextIndex<Int>.firstMatchingLine(in: text, terms: TextIndex<Int>.terms("git main")), "git fetch")
        XCTAssertNil(TextIndex<Int>.firstMatchingLine(in: text, terms: TextIndex<Int>.terms("zzz")))
    }

    func testRoutedQuerySplitsRemainder() {
        let terms = ClipboardProvider.searchTerms(for: Query("clip git main", mode: .all), routedKeywords: keywords)
        XCTAssertEqual(terms, TextIndex<UUID>.terms("git main"))
        XCTAssertEqual(ClipboardProvider.searchTerms(for: Query("clip ", mode: .all), routedKeywords: keywords), [])
    }

    func testClipboardModeSplitsWholeQuery() {
        let terms = ClipboardProvider.searchTerms(for: Query("git main", mode: .clipboard), routedKeywords: keywords)
        XCTAssertEqual(terms, TextIndex<UUID>.terms("git main"))
    }

    func testUnroutedQueryDoesNotSearchClipboard() {
        XCTAssertNil(ClipboardProvider.searchTerms(for: Query("git main", mode: .all), routedKeywords: keywords))
    }

    func testMultiLineTitleShowsMatchingLine() {
        let clip = ClipboardItem(kind: .text, text: "cd repo\ngit rebase origin/main\ngit push")
        XCTAssertEqual(ClipboardProvider.title(for: clip, terms: TextIndex<UUID>.terms("rebase")), "git rebase origin/main")
        XCTAssertEqual(ClipboardProvider.title(for: clip, terms: []), "cd repo")
    }

    func testSingleLineTitleIsUnchanged() {
        let clip = ClipboardItem(kind: .text, text: "git rebase origin/main")
        XCTAssertEqual(ClipboardProvider.title(for: clip, terms: TextIndex<UUID>.terms("main")), clip.title)
    }
}
