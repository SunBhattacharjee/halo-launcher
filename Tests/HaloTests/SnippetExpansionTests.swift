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
}
