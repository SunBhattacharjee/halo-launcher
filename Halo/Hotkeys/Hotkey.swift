import Carbon.HIToolbox

struct Hotkey: Codable, Hashable, Identifiable {
    let keyCode: UInt32
    let modifiers: UInt32

    var id: String { "\(keyCode)-\(modifiers)" }

    var displayString: String {
        var result = ""
        if modifiers & UInt32(controlKey) != 0 { result += "⌃" }
        if modifiers & UInt32(optionKey) != 0 { result += "⌥" }
        if modifiers & UInt32(shiftKey) != 0 { result += "⇧" }
        if modifiers & UInt32(cmdKey) != 0 { result += "⌘" }
        return result + Self.keyName(keyCode)
    }

    private static func keyName(_ code: UInt32) -> String {
        switch Int(code) {
        case kVK_Space: "Space"
        case kVK_ANSI_C: "C"
        case kVK_ANSI_V: "V"
        case kVK_ANSI_K: "K"
        case kVK_ANSI_S: "S"
        case kVK_ANSI_X: "X"
        default: "Key \(code)"
        }
    }

    private static func make(_ key: Int, _ modifiers: Int) -> Hotkey {
        Hotkey(keyCode: UInt32(key), modifiers: UInt32(modifiers))
    }

    static let optionSpace = make(kVK_Space, optionKey)
    static let commandSpace = make(kVK_Space, cmdKey)
    static let controlSpace = make(kVK_Space, controlKey)
    static let shiftCommandSpace = make(kVK_Space, shiftKey | cmdKey)
    static let controlOptionSpace = make(kVK_Space, controlKey | optionKey)
    static let optionCommandC = make(kVK_ANSI_C, optionKey | cmdKey)
    static let shiftCommandV = make(kVK_ANSI_V, shiftKey | cmdKey)
    static let optionCommandV = make(kVK_ANSI_V, optionKey | cmdKey)
    static let controlOptionS = make(kVK_ANSI_S, controlKey | optionKey)

    static let launcherPresets = [optionSpace, commandSpace, controlSpace, shiftCommandSpace, controlOptionSpace]
    static let clipboardPresets = [optionCommandC, shiftCommandV, optionCommandV]
    static let contextPresets = [controlOptionSpace, controlOptionS]
}
