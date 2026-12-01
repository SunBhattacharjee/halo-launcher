import SwiftUI

struct ResultRow: View {
    let item: ResultItem
    let index: Int
    let isSelected: Bool
    let isConfirming: Bool

    var body: some View {
        HStack(spacing: 10) {
            ResultIconView(icon: item.icon, isSelected: isSelected)
                .frame(width: 28, height: 28)
            VStack(alignment: .leading, spacing: 1) {
                Text(item.title)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(isSelected ? Color.white : Color.primary)
                    .lineLimit(1)
                if !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.system(size: 11.5))
                        .foregroundStyle(isSelected ? Color.white.opacity(0.8) : Color.secondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 8)
            if let hint {
                Text(hint)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(isSelected ? Color.white.opacity(0.85) : Color.secondary.opacity(0.8))
            }
        }
        .padding(.horizontal, 10)
        .frame(height: Layout.rowHeight)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(isSelected ? Color.accentColor : Color.clear)
        )
    }

    private var subtitle: String {
        isConfirming ? "Press ↩ again to confirm" : item.subtitle
    }

    private var hint: String? {
        if isSelected { return "↩" }
        return index < 9 ? "⌘\(index + 1)" : nil
    }
}

struct ResultIconView: View {
    let icon: ResultIcon
    let isSelected: Bool

    var body: some View {
        switch icon {
        case .file(let path):
            Image(nsImage: IconCache.shared.icon(forPath: path))
                .resizable()
                .interpolation(.high)
        case .symbol(let name):
            Image(systemName: name)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(isSelected ? Color.white : Color.primary)
                .frame(width: 28, height: 28)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(isSelected ? Color.white.opacity(0.2) : Color.primary.opacity(0.08))
                )
        case .image(let url):
            Image(nsImage: IconCache.shared.thumbnail(for: url))
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(width: 28, height: 28)
                .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
        }
    }
}
