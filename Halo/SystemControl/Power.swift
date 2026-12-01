import AppKit
import Carbon.HIToolbox
import IOKit.pwr_mgt

enum Power {
    static func shutDown() {
        AppleScriptRunner.run("tell application \"System Events\" to shut down")
    }

    static func restart() {
        AppleScriptRunner.run("tell application \"System Events\" to restart")
    }

    static func logOut() {
        AppleScriptRunner.run("tell application \"System Events\" to log out")
    }

    static func sleep() {
        ProcessRunner.run("/usr/bin/pmset", ["sleepnow"])
    }

    static func sleepDisplays() {
        ProcessRunner.run("/usr/bin/pmset", ["displaysleepnow"])
    }

    static func lockScreen() {
        typealias LockFunction = @convention(c) () -> Int32
        let path = "/System/Library/PrivateFrameworks/login.framework/Versions/Current/login"
        if let lock = PrivateSymbol.load("SACLockScreenImmediate", from: path, as: LockFunction.self) {
            _ = lock()
            return
        }
        KeyboardEvents.press(kVK_ANSI_Q, flags: [.maskCommand, .maskControl])
    }

    static func startScreenSaver() {
        let url = URL(fileURLWithPath: "/System/Library/CoreServices/ScreenSaverEngine.app")
        NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration(), completionHandler: nil)
    }
}

final class KeepAwake {
    static let shared = KeepAwake()

    private var assertionID: IOPMAssertionID = 0
    private(set) var isActive = false

    private init() {}

    func toggle() {
        isActive ? stop() : start()
    }

    func start() {
        guard !isActive else { return }
        let result = IOPMAssertionCreateWithName(
            kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString,
            IOPMAssertionLevel(kIOPMAssertionLevelOn),
            "Halo Keep Awake" as CFString,
            &assertionID
        )
        isActive = result == kIOReturnSuccess
    }

    func stop() {
        guard isActive else { return }
        IOPMAssertionRelease(assertionID)
        isActive = false
    }

    func statusText() -> String {
        isActive ? "On — your Mac won't sleep" : "Off"
    }
}
