import SwiftUI

struct ResultRow: View {
    let item: ResultItem
    let index: Int
    let isSelected: Bool
    let isConfirming: Bool
    @Environment(\.themeStyle) private var style

    var body: some View {
        HStack(spacing: 10) {
            ResultIconView(icon: item.icon, isSelected: isSelected)
                .frame(width: 28, height: 28)
            VStack(alignment: .leading, spacing: 1) {
                Text(item.title)
                    .font(style.titleFont)
                    .foregroundStyle(isSelected ? style.selectedTitle : Color.primary)
                    .lineLimit(1)
                if !subtitle.isEmpty {
                    Text(subtitle)
                        .font(style.subtitleFont)
                        .foregroundStyle(isSelected ? style.selectedSubtitle : Color.secondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 8)
            if let hint = hintText {
                hint.foregroundStyle(isSelected ? style.selectedHint : style.hint)
            }
        }
        .padding(.horizontal, 10)
        .frame(height: Layout.rowHeight)
        .background(selectionBackground)
    }

    private var selectionBackground: some View {
        RoundedRectangle(cornerRadius: style.rowCornerRadius, style: .continuous)
            .fill(isSelected ? style.selectionFill : Color.clear)
            .overlay(alignment: .leading) {
                if isSelected, let marker = style.selectionMarker {
                    Rectangle()
                        .fill(marker)
                        .frame(width: 2)
                }
            }
    }

    private var subtitle: String {
        isConfirming ? "Press ↩ again to confirm" : item.subtitle
    }

    private var hintText: Text? {
        if isSelected { return Text("↩").font(style.hintSymbolFont) }
        guard index < 9 else { return nil }
        let symbol = Text("⌘").font(style.hintSymbolFont)
        let digit = Text(verbatim: "\(index + 1)").font(style.hintFont)
        return Text("\(symbol)\(digit)")
    }
}

struct ResultIconView: View {
    let icon: ResultIcon
    let isSelected: Bool
    @Environment(\.themeStyle) private var style

    var body: some View {
        switch icon {
        case .file(let path):
            Image(nsImage: IconCache.shared.icon(forPath: path))
                .resizable()
                .interpolation(.high)
        case .symbol(let name):
            Image(systemName: name)
                .font(style.symbolFont)
                .foregroundStyle(isSelected ? style.selectedIconForeground : Color.primary)
                .frame(width: 28, height: 28)
                .background(symbolTile)
        case .image(let url):
            Image(nsImage: IconCache.shared.thumbnail(for: url))
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(width: 28, height: 28)
                .clipShape(RoundedRectangle(cornerRadius: style.thumbnailCornerRadius, style: .continuous))
        }
    }

    private var symbolTile: some View {
        RoundedRectangle(cornerRadius: style.iconCornerRadius, style: .continuous)
            .fill(isSelected ? style.selectedIconTile : style.iconTile)
            .overlay {
                if let border = style.iconTileBorder {
                    RoundedRectangle(cornerRadius: style.iconCornerRadius, style: .continuous)
                        .strokeBorder(border, lineWidth: 1)
                }
            }
    }
}
