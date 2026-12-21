import AppKit
import Carbon.HIToolbox
import Combine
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

final class KeepAwake: ObservableObject {
    static let shared = KeepAwake()

    typealias CreateAssertion = () -> IOPMAssertionID?
    typealias ReleaseAssertion = (IOPMAssertionID) -> Void

    private var assertionID: IOPMAssertionID = 0
    private let createAssertion: CreateAssertion
    private let releaseAssertion: ReleaseAssertion
    @Published private(set) var isActive = false

    init(
        createAssertion: @escaping CreateAssertion = KeepAwake.createSystemAssertion,
        releaseAssertion: @escaping ReleaseAssertion = KeepAwake.releaseSystemAssertion
    ) {
        self.createAssertion = createAssertion
        self.releaseAssertion = releaseAssertion
    }

    func toggle() {
        isActive ? stop() : start()
    }

    func start() {
        guard !isActive else { return }
        guard let id = createAssertion() else { return }
        assertionID = id
        isActive = true
    }

    func stop() {
        guard isActive else { return }
        releaseAssertion(assertionID)
        assertionID = 0
        isActive = false
    }

    func statusText() -> String {
        isActive ? "On — your Mac won't sleep" : "Off"
    }

    private static func createSystemAssertion() -> IOPMAssertionID? {
        var id: IOPMAssertionID = 0
        let result = IOPMAssertionCreateWithName(
            kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString,
            IOPMAssertionLevel(kIOPMAssertionLevelOn),
            "Halo Keep Awake" as CFString,
            &id
        )
        return result == kIOReturnSuccess ? id : nil
    }

    private static func releaseSystemAssertion(_ id: IOPMAssertionID) {
        IOPMAssertionRelease(id)
    }
}
