import XCTest
@testable import Halo

final class WebSearchDraftTests: XCTestCase {
    private let engines = [
        WebSearchEngine(name: "YouTube", keyword: "yt", urlTemplate: "https://www.youtube.com/results?search_query={query}")
    ]

    private func draft(address: String = "https://www.reddit.com/search/?q=cats", keyword: String = "r", name: String = "") -> WebSearchDraft {
        var draft = WebSearchDraft()
        draft.address = address
        draft.keyword = keyword
        draft.name = name
        return draft
    }

    private func make(_ draft: WebSearchDraft) -> WebSearchEngine? {
        draft.makeEngine(others: engines, isBuiltIn: { $0 == "clip" })
    }

    func testTemplateFromPastedResultsPage() {
        XCTAssertEqual(WebSearchTemplate.make(from: "https://www.reddit.com/search/?q=cats"), "https://www.reddit.com/search/?q={query}")
        XCTAssertEqual(
            WebSearchTemplate.make(from: " https://www.youtube.com/results?search_query=lofi+beats&sp=abc%3D "),
            "https://www.youtube.com/results?search_query={query}&sp=abc%3D"
        )
        XCTAssertEqual(WebSearchTemplate.make(from: "https://www.amazon.in/s?k=usb+c&ref=nb"), "https://www.amazon.in/s?k={query}&ref=nb")
        XCTAssertEqual(WebSearchTemplate.make(from: "https://example.com/?s=1&q=cats"), "https://example.com/?s=1&q={query}")
    }

    func testTemplateKeepsExplicitPlaceholders() {
        XCTAssertEqual(WebSearchTemplate.make(from: "https://example.com/find/{query}?q=x"), "https://example.com/find/{query}?q=x")
        XCTAssertEqual(WebSearchTemplate.make(from: "https://example.com/?q=%s"), "https://example.com/?q={query}")
        XCTAssertEqual(WebSearchTemplate.make(from: "https://example.com/?q=%7Bquery%7D"), "https://example.com/?q={query}")
        XCTAssertEqual(WebSearchTemplate.make(from: "spotify:search:{query}"), "spotify:search:{query}")
    }

    func testTemplateAddsMissingScheme() {
        XCTAssertEqual(WebSearchTemplate.make(from: "example.com/?q={query}"), "https://example.com/?q={query}")
        XCTAssertEqual(WebSearchTemplate.make(from: "localhost:3000/?q=x"), "http://localhost:3000/?q={query}")
        XCTAssertEqual(WebSearchTemplate.make(from: "192.168.1.4/?q=x"), "http://192.168.1.4/?q={query}")
        XCTAssertEqual(WebSearchTemplate.make(from: "nas.local/?q=x"), "http://nas.local/?q={query}")
    }

    func testTemplateRejectsAddressesItCannotSearch() {
        for address in ["", "reddit.com", "https://example.com/search/cats", "https://example.com/?page=2", "two words {query}"] {
            XCTAssertNil(WebSearchTemplate.make(from: address), address)
        }
    }

    func testSiteNames() {
        XCTAssertEqual(WebSearchTemplate.siteName(for: "https://www.reddit.com/search/?q={query}"), "Reddit")
        XCTAssertEqual(WebSearchTemplate.siteName(for: "https://www.bbc.co.uk/search?q={query}"), "Bbc")
        XCTAssertEqual(WebSearchTemplate.siteName(for: "https://192.168.1.4/?q={query}"), "192.168.1.4")
    }

    func testNewSearchUsesSuggestedNameAndNormalizedKeyword() throws {
        let engine = try XCTUnwrap(make(draft(keyword: " R ")))
        XCTAssertEqual(engine.name, "Reddit")
        XCTAssertEqual(engine.keyword, "r")
        XCTAssertTrue(engine.isEnabled)
        XCTAssertEqual(engine.url(for: "a&b c")?.absoluteString, "https://www.reddit.com/search/?q=a%26b%20c")
    }

    func testKeywordConflictsBlockSaving() {
        XCTAssertNil(make(draft(keyword: "YT")))
        XCTAssertNil(make(draft(keyword: "clip")))
        XCTAssertNil(make(draft(keyword: "a b")))
        XCTAssertNil(make(draft(keyword: "")))
        XCTAssertEqual(
            draft(keyword: "yt").keywordIssue(others: engines, isBuiltIn: { _ in false }),
            "“yt” is already used by YouTube."
        )
    }

    func testFallbackDoesNotNeedAKeyword() {
        var fallback = draft(keyword: "")
        fallback.isFallback = true
        XCTAssertNotNil(make(fallback))
    }

    func testEditingKeepsIdentityAndEnabledState() throws {
        var engine = engines[0]
        engine.isEnabled = false
        var draft = WebSearchDraft(editing: engine)
        draft.keyword = "y"
        let saved = try XCTUnwrap(make(draft))
        XCTAssertEqual(saved.id, engine.id)
        XCTAssertEqual(saved.keyword, "y")
        XCTAssertFalse(saved.isEnabled)
        XCTAssertEqual(saved.urlTemplate, engine.urlTemplate)
    }

    func testEditingKeepsAnExistingAddressWithoutPlaceholder() {
        let bookmark = WebSearchEngine(name: "Mail", keyword: "mail", urlTemplate: "https://mail.example.com")
        XCTAssertEqual(make(WebSearchDraft(editing: bookmark))?.urlTemplate, "https://mail.example.com")
        var moved = WebSearchDraft(editing: bookmark)
        moved.address = "https://mail.example.org"
        XCTAssertEqual(make(moved)?.urlTemplate, "https://mail.example.org")
    }

    func testMissingNameIsReportedWhenNoneCanBeSuggested() {
        let app = draft(address: "spotify:search:{query}", keyword: "sp")
        XCTAssertNil(make(app))
        XCTAssertNotNil(app.nameIssue)
        XCTAssertNil(draft().nameIssue)
    }
}
