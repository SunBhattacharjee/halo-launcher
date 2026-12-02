import Foundation
import Combine

enum HotkeyID: UInt32 {
    case launcher = 1
    case clipboard = 2
    case context = 3
}

final class HotkeyStatus: ObservableObject {
    @Published private(set) var errors: [HotkeyID: String] = [:]

    var hasErrors: Bool { !errors.isEmpty }

    func error(for id: HotkeyID) -> String? {
        errors[id]
    }

    func set(_ message: String?, for id: HotkeyID) {
        guard errors[id] != message else { return }
        errors[id] = message
    }
}
