import AppKit
import Carbon.HIToolbox

enum MediaKey: Int32 {
    case soundUp = 0
    case soundDown = 1
    case brightnessUp = 2
    case brightnessDown = 3
    case mute = 7
    case playPause = 16
    case next = 17
    case previous = 18
}

enum MediaKeys {
    static func post(_ key: MediaKey) {
        send(key, down: true)
        send(key, down: false)
    }

    private static func send(_ key: MediaKey, down: Bool) {
        let flags = NSEvent.ModifierFlags(rawValue: down ? 0xa00 : 0xb00)
        let data1 = (Int(key.rawValue) << 16) | ((down ? 0xa : 0xb) << 8)
        let event = NSEvent.otherEvent(
            with: .systemDefined,
            location: .zero,
            modifierFlags: flags,
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            subtype: 8,
            data1: data1,
            data2: -1
        )
        event?.cgEvent?.post(tap: .cghidEventTap)
    }
}

enum KeyboardEvents {
    /// How many keys and mouse buttons have been pressed so far, in any app. Only useful for spotting a change.
    static var pressCount: UInt32 {
        [CGEventType.keyDown, .leftMouseDown, .rightMouseDown, .otherMouseDown].reduce(0) {
            $0 &+ CGEventSource.counterForEventType(.combinedSessionState, eventType: $1)
        }
    }

    static func press(_ keyCode: Int, flags: CGEventFlags, tag: Int64 = 0) {
        let source = CGEventSource(stateID: .combinedSessionState)
        let down = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(keyCode), keyDown: true)
        let up = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(keyCode), keyDown: false)
        down?.flags = flags
        up?.flags = flags
        [down, up].forEach { $0?.setIntegerValueField(.eventSourceUserData, value: tag) }
        down?.post(tap: .cgAnnotatedSessionEventTap)
        up?.post(tap: .cgAnnotatedSessionEventTap)
    }

    static func paste(tag: Int64 = 0) {
        press(kVK_ANSI_V, flags: .maskCommand, tag: tag)
    }
}
