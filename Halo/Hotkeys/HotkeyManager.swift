import Carbon.HIToolbox

final class HotkeyManager {
    static let shared = HotkeyManager()

    private let signature: OSType = 0x48414C4F
    private var handlers: [UInt32: () -> Void] = [:]
    private var references: [UInt32: EventHotKeyRef] = [:]
    private var eventHandler: EventHandlerRef?

    private init() {}

    @discardableResult
    func register(_ hotkey: Hotkey, id: UInt32, handler: @escaping () -> Void) -> Bool {
        installEventHandlerIfNeeded()
        var reference: EventHotKeyRef?
        let hotKeyID = EventHotKeyID(signature: signature, id: id)
        let status = RegisterEventHotKey(hotkey.keyCode, hotkey.modifiers, hotKeyID, GetApplicationEventTarget(), 0, &reference)
        guard status == noErr, let reference else { return false }
        if let previous = references[id] {
            UnregisterEventHotKey(previous)
        }
        references[id] = reference
        handlers[id] = handler
        return true
    }

    func isReservedBySystem(_ hotkey: Hotkey) -> Bool {
        if Self.inputSourceShortcuts.contains(hotkey) && Self.keyboardInputSourceCount < 2 { return false }
        var unmanaged: Unmanaged<CFArray>?
        guard CopySymbolicHotKeys(&unmanaged) == noErr,
              let entries = unmanaged?.takeRetainedValue() as? [[String: Any]] else { return false }
        let cocoaModifiers = Self.cocoaModifiers(for: hotkey.modifiers)
        return entries.contains { entry in
            guard (entry[kHISymbolicHotKeyEnabled as String] as? Bool) == true,
                  let code = entry[kHISymbolicHotKeyCode as String] as? Int,
                  let modifiers = entry[kHISymbolicHotKeyModifiers as String] as? Int,
                  UInt32(code) == hotkey.keyCode else { return false }
            let relevant = UInt32(modifiers)
            return relevant & Self.carbonMask == hotkey.modifiers || relevant & Self.cocoaMask == cocoaModifiers
        }
    }

    private static let inputSourceShortcuts: Set<Hotkey> = [.controlSpace, .controlOptionSpace]

    private static var keyboardInputSourceCount: Int {
        let filter = [
            kTISPropertyInputSourceCategory as String: kTISCategoryKeyboardInputSource as String,
            kTISPropertyInputSourceIsSelectCapable as String: true
        ] as CFDictionary
        guard let list = TISCreateInputSourceList(filter, false)?.takeRetainedValue() else { return 0 }
        return CFArrayGetCount(list)
    }

    private static let carbonMask = UInt32(cmdKey | shiftKey | optionKey | controlKey)
    private static let cocoaMask: UInt32 = (1 << 17) | (1 << 18) | (1 << 19) | (1 << 20)

    private static func cocoaModifiers(for carbon: UInt32) -> UInt32 {
        var result: UInt32 = 0
        if carbon & UInt32(shiftKey) != 0 { result |= 1 << 17 }
        if carbon & UInt32(controlKey) != 0 { result |= 1 << 18 }
        if carbon & UInt32(optionKey) != 0 { result |= 1 << 19 }
        if carbon & UInt32(cmdKey) != 0 { result |= 1 << 20 }
        return result
    }

    func unregister(id: UInt32) {
        if let reference = references.removeValue(forKey: id) {
            UnregisterEventHotKey(reference)
        }
        handlers.removeValue(forKey: id)
    }

    private func installEventHandlerIfNeeded() {
        guard eventHandler == nil else { return }
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
            guard let event else { return OSStatus(eventNotHandledErr) }
            var hotKeyID = EventHotKeyID()
            let status = GetEventParameter(
                event,
                EventParamName(kEventParamDirectObject),
                EventParamType(typeEventHotKeyID),
                nil,
                MemoryLayout<EventHotKeyID>.size,
                nil,
                &hotKeyID
            )
            guard status == noErr else { return status }
            HotkeyManager.shared.handle(id: hotKeyID.id)
            return noErr
        }, 1, &spec, nil, &eventHandler)
    }

    private func handle(id: UInt32) {
        handlers[id]?()
    }
}
