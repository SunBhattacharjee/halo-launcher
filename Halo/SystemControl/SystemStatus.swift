import Foundation

/// Status strings shown as system command subtitles. Reading them means XPC/OS calls
/// (CoreWLAN, DisplayServices, CoreAudio, LaunchServices, cfprefsd), so they are read
/// off the main thread when the panel opens or a command runs, never per keystroke.
struct SystemStatusSnapshot: Equatable {
    var wifi = ""
    var brightness = ""
    var volume = ""
    var appearance = ""
    var hiddenFiles = ""
    var defaultBrowser: URL?

    static func readLive() -> SystemStatusSnapshot {
        SystemStatusSnapshot(
            wifi: WiFi.statusText(),
            brightness: Brightness.statusText(),
            volume: Volume.statusText(),
            appearance: Appearance.statusText(),
            hiddenFiles: FinderControl.showsHiddenFiles ? "Hidden files are visible" : "Hidden files are hidden",
            defaultBrowser: DefaultBrowser.current()
        )
    }
}

final class SystemStatusCache {
    /// Called on the main thread when a refresh produced different values.
    var onChange: (() -> Void)?
    private(set) var snapshot = SystemStatusSnapshot()
    private let read: () -> SystemStatusSnapshot
    private let queue: DispatchQueue
    private var generation = 0

    init(
        read: @escaping () -> SystemStatusSnapshot = SystemStatusSnapshot.readLive,
        queue: DispatchQueue = DispatchQueue(label: "halo.system-status", qos: .userInitiated)
    ) {
        self.read = read
        self.queue = queue
    }

    /// Re-reads every status off the main thread; the cached snapshot is replaced on main.
    func refresh(completion: (() -> Void)? = nil) {
        generation &+= 1
        let current = generation
        let read = self.read
        queue.async { [weak self] in
            let fresh = read()
            DispatchQueue.main.async {
                guard let self else { return }
                if current == self.generation, fresh != self.snapshot {
                    self.snapshot = fresh
                    self.onChange?()
                }
                completion?()
            }
        }
    }

    /// Refreshes now and once more shortly after, for commands whose effect lands
    /// asynchronously (AppleScript appearance toggles, Wi-Fi power changes).
    func refreshAfterCommand(settleDelay: TimeInterval = 0.75) {
        refresh()
        DispatchQueue.main.asyncAfter(deadline: .now() + settleDelay) { [weak self] in
            self?.refresh()
        }
    }
}
