import ApplicationServices
import Carbon.HIToolbox

enum SecureInput {
    private static let timeout: Float = 0.15

    static var isActive: Bool {
        IsSecureEventInputEnabled()
    }

    static func isFocusedFieldSecure() -> Bool {
        let system = AXUIElementCreateSystemWide()
        AXUIElementSetMessagingTimeout(system, timeout)
        guard let focused = attribute(kAXFocusedUIElementAttribute, of: system),
              CFGetTypeID(focused) == AXUIElementGetTypeID() else { return false }
        let element = focused as! AXUIElement
        AXUIElementSetMessagingTimeout(element, timeout)
        return isSecure(subrole: attribute(kAXSubroleAttribute, of: element) as? String)
    }

    static func isSecure(subrole: String?) -> Bool {
        subrole == kAXSecureTextFieldSubrole
    }

    private static func attribute(_ name: String, of element: AXUIElement) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
        return value
    }
}
