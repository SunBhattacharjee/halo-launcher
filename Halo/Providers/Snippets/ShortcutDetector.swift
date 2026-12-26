import AppKit
import Carbon.HIToolbox

struct ShortcutDetector {
    private static let extraCapacity = 16
    private let shortcuts: [[Character]]
    private let capacity: Int
    private var buffer: [Character] = []

    init(shortcuts: [String]) {
        self.shortcuts = shortcuts
            .map { Array($0.lowercased()) }
            .filter { !$0.isEmpty }
            .sorted { $0.count > $1.count }
        capacity = (self.shortcuts.first?.count ?? 0) + Self.extraCapacity
    }

    mutating func type(_ text: String) -> String? {
        for character in text.lowercased() {
            buffer.append(character)
            if buffer.count > capacity { buffer.removeFirst() }
            if let match = shortcuts.first(where: endsWithShortcut) {
                reset()
                return String(match)
            }
        }
        return nil
    }

    mutating func deleteBackward() {
        _ = buffer.popLast()
    }

    mutating func reset() {
        buffer.removeAll(keepingCapacity: true)
    }

    private func endsWithShortcut(_ shortcut: [Character]) -> Bool {
        guard buffer.count >= shortcut.count, buffer.suffix(shortcut.count).elementsEqual(shortcut) else { return false }
        guard let previous = buffer.dropLast(shortcut.count).last else { return true }
        return !previous.isLetter && !previous.isNumber
    }
}

enum TypingAction: Equatable {
    case type(String)
    case deleteBackward
    case reset
    case ignore

    static func from(characters: String, keyCode: Int, modifiers: NSEvent.ModifierFlags) -> TypingAction {
        if !modifiers.isDisjoint(with: [.command, .control]) { return .reset }
        if keyCode == kVK_Delete { return modifiers.contains(.option) ? .reset : .deleteBackward }
        if characters.isEmpty { return .ignore }
        return characters.unicodeScalars.allSatisfy(isPrintable) ? .type(characters) : .reset
    }

    private static func isPrintable(_ scalar: Unicode.Scalar) -> Bool {
        let isFunctionKey = (0xF700...0xF8FF).contains(scalar.value)
        return !isFunctionKey && !CharacterSet.controlCharacters.contains(scalar) && !CharacterSet.newlines.contains(scalar)
    }
}
