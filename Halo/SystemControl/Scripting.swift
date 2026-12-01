import Foundation

enum AppleScriptRunner {
    @discardableResult
    static func run(_ source: String) -> Bool {
        var error: NSDictionary?
        NSAppleScript(source: source)?.executeAndReturnError(&error)
        if let error {
            NSLog("Halo: AppleScript failed: \(error)")
        }
        return error == nil
    }
}

enum ProcessRunner {
    static func run(_ path: String, _ arguments: [String], completion: (() -> Void)? = nil) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments
        if let completion {
            process.terminationHandler = { _ in DispatchQueue.main.async(execute: completion) }
        }
        do {
            try process.run()
        } catch {
            NSLog("Halo: failed to run \(path): \(error.localizedDescription)")
        }
    }
}

enum PrivateSymbol {
    static func load<T>(_ name: String, from path: String, as type: T.Type) -> T? {
        guard let handle = dlopen(path, RTLD_LAZY), let pointer = dlsym(handle, name) else { return nil }
        return unsafeBitCast(pointer, to: type)
    }
}
