import Foundation

enum PanelTheme: String, Codable, CaseIterable, Identifiable {
    case spotlight
    case mono

    static let fallback: PanelTheme = .spotlight

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .spotlight: "Spotlight"
        case .mono: "Mono"
        }
    }

    var summary: String {
        switch self {
        case .spotlight: "Rounded, translucent and system-styled, like Spotlight."
        case .mono: "Square, flat and solid black or white, set in JetBrains Mono."
        }
    }

    init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = PanelTheme(rawValue: raw) ?? .fallback
    }
}
