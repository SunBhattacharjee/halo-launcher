import Foundation

struct PanelNotice: Identifiable {
    let id = UUID()
    let message: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    static func folderAccessNeeded(_ folders: [String]) -> PanelNotice {
        PanelNotice(message: "Allow Halo to search \(folders.joined(separator: ", ")).", actionTitle: "Open Settings") {
            Permissions.openFilesAndFoldersSettings()
        }
    }

    static var noFileSearchFolders: PanelNotice {
        PanelNotice(message: "No folders to search. Add one in Halo Settings › Search.")
    }

    static func audioSwitchFailed(_ device: String) -> PanelNotice {
        PanelNotice(message: "Couldn't switch to \(device). Check that it's connected.", actionTitle: "Sound Settings") {
            SettingsPane.sound.open()
        }
    }

    static var accessibilityNeeded: PanelNotice {
        PanelNotice(message: "Copied. Allow Accessibility so Halo can paste for you.", actionTitle: "Open Settings") {
            Permissions.requestAccessibility()
            Permissions.openAccessibilitySettings()
        }
    }
}

final class NoticeRelay {
    var deliver: ((PanelNotice) -> Void)?

    func post(_ notice: PanelNotice) {
        deliver?(notice)
    }
}
