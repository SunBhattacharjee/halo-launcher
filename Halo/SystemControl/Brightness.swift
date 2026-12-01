import CoreGraphics
import Foundation

enum Brightness {
    private typealias Getter = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32
    private typealias Setter = @convention(c) (CGDirectDisplayID, Float) -> Int32

    private static let frameworkPath = "/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices"
    private static let getter = PrivateSymbol.load("DisplayServicesGetBrightness", from: frameworkPath, as: Getter.self)
    private static let setter = PrivateSymbol.load("DisplayServicesSetBrightness", from: frameworkPath, as: Setter.self)

    static func current() -> Float? {
        guard let getter else { return nil }
        var value: Float = 0
        return getter(builtInDisplay, &value) == 0 ? value : nil
    }

    @discardableResult
    static func set(_ value: Float) -> Bool {
        guard let setter else { return false }
        return setter(builtInDisplay, min(max(value, 0), 1)) == 0
    }

    static func step(by delta: Float) {
        if let value = current(), set(value + delta) { return }
        MediaKeys.post(delta > 0 ? .brightnessUp : .brightnessDown)
    }

    static func statusText() -> String {
        guard let value = current() else { return "Built-in display" }
        return "Brightness \(Int((value * 100).rounded()))%"
    }

    private static var builtInDisplay: CGDirectDisplayID {
        var count: UInt32 = 0
        var displays = [CGDirectDisplayID](repeating: 0, count: 16)
        guard CGGetActiveDisplayList(16, &displays, &count) == .success else { return CGMainDisplayID() }
        return displays.prefix(Int(count)).first { CGDisplayIsBuiltin($0) != 0 } ?? CGMainDisplayID()
    }
}
