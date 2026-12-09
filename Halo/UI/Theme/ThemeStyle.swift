import AppKit
import SwiftUI

struct ThemeStyle {
    let theme: PanelTheme
    let panelCornerRadius: CGFloat
    let rowCornerRadius: CGFloat
    let iconCornerRadius: CGFloat
    let thumbnailCornerRadius: CGFloat
    let background: Color?
    let border: Color
    let divider: Color
    let selectionFill: Color
    let selectionMarker: Color?
    let selectedTitle: Color
    let selectedSubtitle: Color
    let selectedHint: Color
    let hint: Color
    let iconTile: Color
    let selectedIconTile: Color
    let iconTileBorder: Color?
    let selectedIconForeground: Color
    let noticeBackground: Color
    let fieldFont: NSFont
    let placeholderFont: Font
    let modeIconFont: Font
    let titleFont: Font
    let subtitleFont: Font
    let hintFont: Font
    let hintSymbolFont: Font
    let symbolFont: Font
    let badgeFont: Font
    let badgeUppercased: Bool
    let noticeFont: Font
    let noticeActionFont: Font

    var isBoxy: Bool { panelCornerRadius == 0 }

    static func resolve(_ theme: PanelTheme) -> ThemeStyle {
        switch theme {
        case .spotlight: spotlight
        case .mono: mono
        }
    }

    static let spotlight = ThemeStyle(
        theme: .spotlight,
        panelCornerRadius: Layout.cornerRadius,
        rowCornerRadius: 9,
        iconCornerRadius: 7,
        thumbnailCornerRadius: 5,
        background: nil,
        border: Color.primary.opacity(0.12),
        divider: Color.primary.opacity(0.1),
        selectionFill: Color.accentColor,
        selectionMarker: nil,
        selectedTitle: .white,
        selectedSubtitle: Color.white.opacity(0.8),
        selectedHint: Color.white.opacity(0.85),
        hint: Color.secondary.opacity(0.8),
        iconTile: Color.primary.opacity(0.08),
        selectedIconTile: Color.white.opacity(0.2),
        iconTileBorder: nil,
        selectedIconForeground: .white,
        noticeBackground: Color.accentColor.opacity(0.08),
        fieldFont: .systemFont(ofSize: 22, weight: .regular),
        placeholderFont: .system(size: 17.5, weight: .regular),
        modeIconFont: .system(size: 20, weight: .medium),
        titleFont: .system(size: 14, weight: .medium),
        subtitleFont: .system(size: 11.5),
        hintFont: .system(size: 12, weight: .medium),
        hintSymbolFont: .system(size: 12, weight: .medium),
        symbolFont: .system(size: 15, weight: .medium),
        badgeFont: .system(size: 11, weight: .semibold),
        badgeUppercased: false,
        noticeFont: .system(size: 12),
        noticeActionFont: .system(size: 12, weight: .semibold)
    )

    static let mono: ThemeStyle = {
        BundledFonts.registerAppFonts()
        return makeMono()
    }()

    static func makeMono() -> ThemeStyle {
        ThemeStyle(
            theme: .mono,
            panelCornerRadius: 0,
            rowCornerRadius: 0,
            iconCornerRadius: 0,
            thumbnailCornerRadius: 0,
            background: Color(nsColor: .haloMonoBackground),
            border: Color.primary.opacity(0.22),
            divider: Color.primary.opacity(0.14),
            selectionFill: Color.primary.opacity(0.09),
            selectionMarker: .primary,
            selectedTitle: .primary,
            selectedSubtitle: .secondary,
            selectedHint: .primary,
            hint: .secondary,
            iconTile: .clear,
            selectedIconTile: .clear,
            iconTileBorder: Color.primary.opacity(0.2),
            selectedIconForeground: .primary,
            noticeBackground: Color.primary.opacity(0.05),
            fieldFont: MonoFont.nsFont(size: 19),
            placeholderFont: mono(15),
            modeIconFont: .system(size: 16, weight: .regular),
            titleFont: mono(13, .medium),
            subtitleFont: mono(11),
            hintFont: mono(11),
            hintSymbolFont: .system(size: 11, weight: .regular),
            symbolFont: .system(size: 13, weight: .regular),
            badgeFont: mono(10, .bold),
            badgeUppercased: true,
            noticeFont: mono(11.5),
            noticeActionFont: mono(11.5, .semibold)
        )
    }

    private static func mono(_ size: CGFloat, _ weight: NSFont.Weight = .regular) -> Font {
        Font(MonoFont.nsFont(size: size, weight: weight))
    }
}

extension NSColor {
    static let haloMonoBackground = NSColor(name: "HaloMonoBackground") { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? .black : .white
    }
}

private struct ThemeStyleKey: EnvironmentKey {
    static let defaultValue = ThemeStyle.spotlight
}

extension EnvironmentValues {
    var themeStyle: ThemeStyle {
        get { self[ThemeStyleKey.self] }
        set { self[ThemeStyleKey.self] = newValue }
    }
}
