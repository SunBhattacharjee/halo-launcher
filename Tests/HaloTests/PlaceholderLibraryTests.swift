import XCTest
@testable import Halo

final class PlaceholderLibraryTests: XCTestCase {
    private var allEntries: [PlaceholderEntry] {
        PlaceholderLibrary.words
            + PlaceholderLibrary.movieQuotes
            + PlaceholderLibrary.jokes
            + PlaceholderLibrary.quotes
            + PlaceholderLibrary.tips
    }

    func testAllCategoriesArePopulated() {
        XCTAssertFalse(PlaceholderLibrary.words.isEmpty)
        XCTAssertFalse(PlaceholderLibrary.movieQuotes.isEmpty)
        XCTAssertFalse(PlaceholderLibrary.jokes.isEmpty)
        XCTAssertFalse(PlaceholderLibrary.quotes.isEmpty)
        XCTAssertFalse(PlaceholderLibrary.tips.isEmpty)
    }

    func testEveryEntryFitsSingleLineAndWordLimit() {
        for entry in allEntries {
            XCTAssertFalse(entry.id.isEmpty, "Entry ID must not be empty")
            XCTAssertFalse(entry.source.isEmpty, "Entry \(entry.id) must credit its source")
            let words = entry.text.split(whereSeparator: \.isWhitespace).count
            XCTAssertGreaterThan(words, 0, "Entry \(entry.id) must not be blank")
            XCTAssertLessThanOrEqual(words, PlaceholderLibrary.maxWordCount, "Too many words (\(words)): \(entry.text)")
            XCTAssertLessThanOrEqual(entry.text.count, 74, "Too long (\(entry.text.count) chars): \(entry.text)")
        }
    }

    func testNoDuplicateIDsOrTexts() {
        var ids = Set<String>()
        var texts = Set<String>()
        for entry in allEntries {
            XCTAssertTrue(ids.insert(entry.id).inserted, "Duplicate entry id: \(entry.id)")
            XCTAssertTrue(texts.insert(entry.text.lowercased()).inserted, "Duplicate entry text: \(entry.text)")
        }
    }
}
