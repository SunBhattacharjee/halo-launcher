import ApplicationServices
import Carbon.HIToolbox

enum SecureInput {
    private static let timeout: Float = 0.15

    static var isActive: Bool {
        IsSecureEventInputEnabled()
    }

    /// Also true when the app is too busy to answer, because the field could be a password field.
    /// Apps that expose no accessibility info fail right away and count as not secure.
    static func isFocusedFieldSecure() -> Bool {
        let system = AXUIElementCreateSystemWide()
        // On the system-wide element this timeout applies to the whole process, so put the default back.
        AXUIElementSetMessagingTimeout(system, timeout)
        defer { AXUIElementSetMessagingTimeout(system, 0) }
        let focused = read(kAXFocusedUIElementAttribute, of: system)
        guard let element = focused.value, CFGetTypeID(element) == AXUIElementGetTypeID() else { return focused.timedOut }
        let subrole = read(kAXSubroleAttribute, of: element as! AXUIElement)
        return subrole.timedOut || isSecure(subrole: subrole.value as? String)
    }

    static func isSecure(subrole: String?) -> Bool {
        subrole == kAXSecureTextFieldSubrole
    }

    static func isTimeout(_ error: AXError, elapsed: TimeInterval) -> Bool {
        error == .cannotComplete && elapsed >= TimeInterval(timeout) * 0.9
    }

    private static func read(_ name: String, of element: AXUIElement) -> (value: CFTypeRef?, timedOut: Bool) {
        let start = ProcessInfo.processInfo.systemUptime
        var value: CFTypeRef?
        let error = AXUIElementCopyAttributeValue(element, name as CFString, &value)
        let elapsed = ProcessInfo.processInfo.systemUptime - start
        return (error == .success ? value : nil, isTimeout(error, elapsed: elapsed))
    }
}
