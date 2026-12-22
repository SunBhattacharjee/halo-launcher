import AppKit
import Carbon.HIToolbox

/// The panel's ⌘ shortcuts, resolved from a key event without touching UI state so the
/// mapping can be unit tested.
enum PanelShortcut: Equatable {
    case activate(index: Int)
    case activateAlternate
    case delete
    case togglePin
    case copy
    case openSettings

    /// Only plain ⌘ counts: ⌥⌘↩ or ⇧⌘⌫ must not trigger the ⌘ action. Caps Lock and the
    /// keypad / fn flags carry no intent and are ignored.
    static func isPlainCommand(_ flags: NSEvent.ModifierFlags) -> Bool {
        flags.intersection([.command, .option, .control, .shift]) == .command
    }

    /// `fieldHasSelection`: ⌘C with text selected in the search field copies that text instead.
    static func resolve(
        keyCode: Int,
        characters: String?,
        flags: NSEvent.ModifierFlags,
        fieldHasSelection: Bool
    ) -> PanelShortcut? {
        guard isPlainCommand(flags) else { return nil }
        if let characters, let digit = Int(characters), (1...9).contains(digit) {
            return .activate(index: digit - 1)
        }
        switch keyCode {
        case kVK_Return, kVK_ANSI_KeypadEnter:
            return .activateAlternate
        case kVK_Delete:
            return .delete
        default:
            break
        }
        switch character(keyCode: keyCode, characters: characters) {
        case "p":
            return .togglePin
        case "c":
            return fieldHasSelection ? nil : .copy
        case ",":
            return .openSettings
        default:
            return nil
        }
    }

    /// Letters follow the active layout (Dvorak ⌘C is where the C is); layouts that don't
    /// type ASCII (Cyrillic, Greek) fall back to the key's US position, like menu shortcuts.
    private static func character(keyCode: Int, characters: String?) -> String? {
        if let characters, characters.count == 1, characters.unicodeScalars.allSatisfy(\.isASCII) {
            return characters.lowercased()
        }
        switch keyCode {
        case kVK_ANSI_P: return "p"
        case kVK_ANSI_C: return "c"
        case kVK_ANSI_Comma: return ","
        default: return nil
        }
    }
}
