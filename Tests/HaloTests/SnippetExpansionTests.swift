import AppKit
import Carbon.HIToolbox
import XCTest
@testable import Halo

final class SnippetExpansionTests: XCTestCase {
    private func matches(_ text: String, _ shortcuts: [String]) -> [String] {
        var detector = ShortcutDetector(shortcuts: shortcuts)
        return text.compactMap { detector.type(String($0)) }
    }

    func testMatchesAsSoonAsShortcutIsTyped() {
        XCTAssertEqual(matches("!ad", ["!ad"]), ["!ad"])
        XCTAssertEqual(matches("Send to !AD and !em", ["!ad", "!em"]), ["!ad", "!em"])
        XCTAssertEqual(matches("(!ad", ["!ad"]), ["!ad"])
        XCTAssertEqual(matches("!a d", ["!ad"]), [])
    }

    func testIgnoresShortcutInsideAWord() {
        XCTAssertEqual(matches("wow!add", ["!ad"]), [])
        XCTAssertEqual(matches(String(repeating: "x", count: 100) + "!ad", ["!ad"]), [])
    }

    func testLongestShortcutWinsWhenSeveralEndTogether() {
        XCTAssertEqual(matches("!!ad", ["!ad", "!!ad"]), ["!!ad"])
    }

    func testBackspaceAndResetEditTheBuffer() {
        var detector = ShortcutDetector(shortcuts: ["!ad"])
        XCTAssertNil(detector.type("!ax"))
        detector.deleteBackward()
        XCTAssertEqual(detector.type("d"), "!ad")
        XCTAssertNil(detector.type("!a"))
        detector.reset()
        XCTAssertNil(detector.type("d"))
    }

    func testTypingActions() {
        XCTAssertEqual(TypingAction.from(characters: "!", keyCode: kVK_ANSI_1, modifiers: .shift), .type("!"))
        XCTAssertEqual(TypingAction.from(characters: "é", keyCode: kVK_ANSI_E, modifiers: .option), .type("é"))
        XCTAssertEqual(TypingAction.from(characters: "v", keyCode: kVK_ANSI_V, modifiers: .command), .reset)
        XCTAssertEqual(TypingAction.from(characters: "\u{7F}", keyCode: kVK_Delete, modifiers: []), .deleteBackward)
        XCTAssertEqual(TypingAction.from(characters: "\u{7F}", keyCode: kVK_Delete, modifiers: .option), .reset)
        XCTAssertEqual(TypingAction.from(characters: "\r", keyCode: kVK_Return, modifiers: []), .reset)
        XCTAssertEqual(TypingAction.from(characters: "\u{F702}", keyCode: kVK_LeftArrow, modifiers: []), .reset)
        XCTAssertEqual(TypingAction.from(characters: "", keyCode: kVK_ANSI_E, modifiers: .option), .ignore)
    }

    func testTemporaryClipboardRestoresTheOriginal() {
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        let item = NSPasteboardItem()
        item.setString("original", forType: .string)
        item.setData(Data([1, 2]), forType: .rtf)
        pasteboard.clearContents()
        pasteboard.writeObjects([item])

        let clipboard = TemporaryClipboard(pasteboard: pasteboard)
        clipboard.put("first")
        clipboard.put("second")
        XCTAssertEqual(pasteboard.string(forType: .string), "second")
        XCTAssertTrue(pasteboard.types?.contains(NSPasteboard.PasteboardType("org.nspasteboard.TransientType")) == true)
        clipboard.restore()
        XCTAssertEqual(pasteboard.string(forType: .string), "original")
        XCTAssertEqual(pasteboard.data(forType: .rtf), Data([1, 2]))
    }

    func testTemporaryClipboardKeepsSomethingCopiedMeanwhile() {
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        pasteboard.clearContents()
        pasteboard.setString("original", forType: .string)
        let clipboard = TemporaryClipboard(pasteboard: pasteboard)
        clipboard.put("snippet")
        pasteboard.clearContents()
        pasteboard.setString("new copy", forType: .string)
        clipboard.restore()
        XCTAssertEqual(pasteboard.string(forType: .string), "new copy")
    }

    func testTemporaryClipboardRestoresAnEmptyClipboard() {
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        pasteboard.clearContents()
        let clipboard = TemporaryClipboard(pasteboard: pasteboard)
        clipboard.put("snippet")
        clipboard.restore()
        XCTAssertNil(pasteboard.string(forType: .string))
    }

    func testReplaceDeletesThenPastesWithTheSnippetOnTheClipboard() {
        let harness = InsertionHarness()
        harness.inserter.replace(characterCount: 3, with: "1 Main St")
        XCTAssertEqual(harness.log, ["delete", "delete", "delete", "paste 1 Main St"])
    }

    func testClipboardComesBackAfterTheDelay() {
        let harness = InsertionHarness(restoreDelay: 0.05)
        harness.inserter.replace(characterCount: 1, with: "snippet")
        RunLoop.main.run(until: Date().addingTimeInterval(0.4))
        XCTAssertEqual(harness.contents, "original")
    }

    func testOverlappingInsertionsRestoreTheOriginal() {
        let harness = InsertionHarness()
        harness.inserter.replace(characterCount: 1, with: "first")
        harness.inserter.replace(characterCount: 1, with: "second")
        harness.inserter.finish()
        XCTAssertEqual(harness.log, ["delete", "paste first", "delete", "paste second"])
        XCTAssertEqual(harness.contents, "original")
    }

    func testFinishWithoutAnInsertionLeavesTheClipboardAlone() {
        let harness = InsertionHarness()
        harness.inserter.finish()
        XCTAssertEqual(harness.contents, "original")
        XCTAssertTrue(harness.log.isEmpty)
    }

    func testExpanderFillsInTypedShortcut() {
        let harness = InsertionHarness()
        let expander = harness.expander()
        harness.type("to !ad", into: expander)
        XCTAssertEqual(harness.log.last, "paste 1 Main St")
        XCTAssertEqual(harness.log.count, 4)
    }

    func testStoppingRightAfterAnExpansionKeepsThePaste() {
        let harness = InsertionHarness()
        let expander = harness.expander()
        harness.type("!ad", into: expander)
        expander.update(snippets: [], isEnabled: false)
        XCTAssertEqual(harness.log.last, "paste 1 Main St")
        XCTAssertEqual(harness.contents, "1 Main St")
        expander.finishInsertion()
        XCTAssertEqual(harness.contents, "original")
    }

    func testDisabledExpanderDoesNothing() {
        let harness = InsertionHarness()
        let expander = harness.expander()
        expander.update(snippets: [harness.snippet], isEnabled: false)
        harness.type("!ad", into: expander)
        XCTAssertTrue(harness.log.isEmpty)
    }

    func testSecureInputClearsWhatWasTyped() {
        let harness = InsertionHarness()
        var isSecure = false
        let expander = harness.expander(isSecureInputActive: { isSecure })
        harness.type("!a", into: expander)
        isSecure = true
        harness.type("x", into: expander)
        isSecure = false
        harness.type("d", into: expander)
        XCTAssertTrue(harness.log.isEmpty)
    }

    func testSecureFieldsAreSkipped() {
        let harness = InsertionHarness()
        harness.type("!ad", into: harness.expander(isFocusedFieldSecure: { true }))
        XCTAssertTrue(harness.log.isEmpty)
        XCTAssertTrue(SecureInput.isSecure(subrole: "AXSecureTextField"))
        XCTAssertFalse(SecureInput.isSecure(subrole: "AXSearchField"))
        XCTAssertFalse(SecureInput.isSecure(subrole: nil))
    }

    func testEditingSnippetTextKeepsTheTypedBuffer() {
        let harness = InsertionHarness()
        let expander = harness.expander()
        harness.type("!a", into: expander)
        var edited = harness.snippet
        edited.content = "2 New St"
        expander.update(snippets: [edited], isEnabled: true)
        harness.type("d", into: expander)
        XCTAssertEqual(harness.log.last, "paste 2 New St")
    }
}

private final class InsertionHarness {
    let snippet = Snippet(name: "Home", keyword: "!ad", content: "1 Main St")
    private(set) var log: [String] = []
    private(set) var inserter: SnippetInserter!
    private let pasteboard = NSPasteboard.withUniqueName()
    private var expanders: [SnippetExpander] = []

    init(restoreDelay: TimeInterval = 60) {
        pasteboard.clearContents()
        pasteboard.setString("original", forType: .string)
        inserter = SnippetInserter(
            monitor: ClipboardMonitor(store: ClipboardStore(limit: 10), preferences: .shared),
            clipboard: TemporaryClipboard(pasteboard: pasteboard),
            keystrokes: SnippetKeystrokes(
                deleteBackward: { [unowned self] in self.log.append("delete") },
                paste: { [unowned self] in self.log.append("paste \(self.contents ?? "")") }
            ),
            restoreDelay: restoreDelay
        )
    }

    deinit {
        expanders.forEach { $0.stop() }
        pasteboard.releaseGlobally()
    }

    var contents: String? { pasteboard.string(forType: .string) }

    func expander(
        isSecureInputActive: @escaping () -> Bool = { false },
        isFocusedFieldSecure: @escaping () -> Bool = { false }
    ) -> SnippetExpander {
        let expander = SnippetExpander(
            inserter: inserter,
            isSecureInputActive: isSecureInputActive,
            isFocusedFieldSecure: isFocusedFieldSecure
        )
        expander.update(snippets: [snippet], isEnabled: true)
        expanders.append(expander)
        return expander
    }

    func type(_ text: String, into expander: SnippetExpander) {
        text.forEach { expander.process(.type(String($0))) }
    }
}
