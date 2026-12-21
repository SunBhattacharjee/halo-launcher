import XCTest
import AppKit
import Carbon.HIToolbox
@testable import Halo

final class PanelShortcutTests: XCTestCase {
    private func resolve(_ keyCode: Int, _ characters: String?, _ flags: NSEvent.ModifierFlags, selection: Bool = false) -> PanelShortcut? {
        PanelShortcut.resolve(keyCode: keyCode, characters: characters, flags: flags, fieldHasSelection: selection)
    }

    func testPlainCommandShortcuts() {
        XCTAssertEqual(resolve(kVK_ANSI_3, "3", .command), .activate(index: 2))
        XCTAssertEqual(resolve(kVK_Return, "\r", .command), .activateAlternate)
        XCTAssertEqual(resolve(kVK_ANSI_KeypadEnter, "\u{3}", [.command, .numericPad]), .activateAlternate)
        XCTAssertEqual(resolve(kVK_Delete, "\u{7f}", .command), .delete)
        XCTAssertEqual(resolve(kVK_ANSI_P, "p", .command), .togglePin)
        XCTAssertEqual(resolve(kVK_ANSI_C, "c", .command), .copy)
        XCTAssertEqual(resolve(kVK_ANSI_Comma, ",", .command), .openSettings)
    }

    func testExtraModifiersDoNotTriggerCommandActions() {
        XCTAssertNil(resolve(kVK_Return, "\r", [.command, .option]))
        XCTAssertNil(resolve(kVK_Delete, "\u{7f}", [.command, .shift]))
        XCTAssertNil(resolve(kVK_ANSI_C, "c", [.command, .control]))
        XCTAssertNil(resolve(kVK_ANSI_1, "1", [.command, .option]))
        XCTAssertNil(resolve(kVK_Return, "\r", []))
    }

    func testCapsLockIsIgnored() {
        XCTAssertEqual(resolve(kVK_ANSI_P, "p", [.command, .capsLock]), .togglePin)
    }

    func testCopyDefersToFieldSelection() {
        XCTAssertNil(resolve(kVK_ANSI_C, "c", .command, selection: true))
        XCTAssertEqual(resolve(kVK_ANSI_P, "p", .command, selection: true), .togglePin)
    }

    func testLettersFollowTheActiveLayout() {
        // Dvorak: the key in the US "I" position types "c".
        XCTAssertEqual(resolve(kVK_ANSI_I, "c", .command), .copy)
        XCTAssertNil(resolve(kVK_ANSI_C, "j", .command))
        // Cyrillic: fall back to the US key position.
        XCTAssertEqual(resolve(kVK_ANSI_C, "с", .command), .copy)
    }

    func testIsPlainCommand() {
        XCTAssertTrue(PanelShortcut.isPlainCommand(.command))
        XCTAssertTrue(PanelShortcut.isPlainCommand([.command, .function]))
        XCTAssertFalse(PanelShortcut.isPlainCommand([.command, .shift]))
        XCTAssertFalse(PanelShortcut.isPlainCommand([]))
    }
}

final class ActionHintTests: XCTestCase {
    func testSelectedRowShowsPrimaryAction() {
        let item = TestItems.item("file", primary: "Open", alternate: "Reveal in Finder")
        let hint = ResultRow.actionHint(for: item, commandHeld: false)
        XCTAssertEqual(hint.keys, "↩")
        XCTAssertEqual(hint.title, "Open")
    }

    func testHoldingCommandShowsAlternateAction() {
        let item = TestItems.item("file", primary: "Open", alternate: "Reveal in Finder")
        let hint = ResultRow.actionHint(for: item, commandHeld: true)
        XCTAssertEqual(hint.keys, "⌘↩")
        XCTAssertEqual(hint.title, "Reveal in Finder")
    }

    func testCommandWithoutAlternateFallsBackToPrimary() {
        let item = TestItems.item("cmd", primary: "Run")
        XCTAssertEqual(ResultRow.actionHint(for: item, commandHeld: true).title, "Run")
    }
}
