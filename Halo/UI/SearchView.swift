import SwiftUI

struct ThemedSearchView: View {
    @ObservedObject var viewModel: SearchViewModel
    @ObservedObject var preferences: Preferences
    let bridge: SearchFieldBridge

    var body: some View {
        SearchView(viewModel: viewModel, bridge: bridge)
            .environment(\.themeStyle, ThemeStyle.resolve(preferences.panelTheme))
    }
}

struct SearchView: View {
    @ObservedObject var viewModel: SearchViewModel
    let bridge: SearchFieldBridge
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.themeStyle) private var style

    var body: some View {
        VStack(spacing: 0) {
            header
            if let notice = viewModel.notice {
                Hairline(color: style.divider)
                NoticeBanner(notice: notice, onAction: viewModel.performNoticeAction)
            }
            if !viewModel.results.isEmpty {
                Hairline(color: style.divider)
                ResultsList(viewModel: viewModel)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background {
            if let background = style.background {
                Rectangle().fill(background)
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: style.panelCornerRadius, style: .continuous)
                .strokeBorder(style.border, lineWidth: 1)
        )
    }

    private var header: some View {
        HStack(spacing: 12) {
            Image(systemName: viewModel.mode.symbol)
                .font(style.modeIconFont)
                .foregroundStyle(.secondary)
                .frame(width: 24)
            ZStack(alignment: .leading) {
                SearchField(viewModel: viewModel, bridge: bridge)
                if viewModel.usesOverlayPlaceholder && viewModel.query.isEmpty {
                    PlaceholderOverlay(
                        text: viewModel.placeholderText,
                        generation: viewModel.placeholderGeneration,
                        animated: viewModel.animatesPlaceholder && !reduceMotion
                    )
                    .transition(.identity)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let badge = viewModel.mode.badge {
                ModeBadge(text: badge)
            }
        }
        .padding(.horizontal, 18)
        .frame(height: Layout.fieldHeight)
    }

    private struct Hairline: View {
        let color: Color

        var body: some View {
            Rectangle()
                .fill(color)
                .frame(height: 1)
        }
    }
}

struct ModeBadge: View {
    let text: String
    @Environment(\.themeStyle) private var style

    var body: some View {
        Text(style.badgeUppercased ? text.uppercased() : text)
            .font(style.badgeFont)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background { badgeShape }
    }

    @ViewBuilder
    private var badgeShape: some View {
        if style.isBoxy {
            Rectangle().strokeBorder(style.border, lineWidth: 1)
        } else {
            Capsule().fill(.quaternary)
        }
    }
}

struct NoticeBanner: View {
    let notice: PanelNotice
    let onAction: () -> Void
    @Environment(\.themeStyle) private var style

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "info.circle")
                .foregroundStyle(.secondary)
            Text(notice.message)
                .font(style.noticeFont)
                .lineLimit(1)
            Spacer(minLength: 8)
            if let title = notice.actionTitle {
                Button(title, action: onAction)
                    .buttonStyle(.borderless)
                    .font(style.noticeActionFont)
            }
        }
        .padding(.horizontal, 18)
        .frame(height: Layout.noticeHeight)
        .background(style.noticeBackground)
    }
}

struct ResultsList: View {
    @ObservedObject var viewModel: SearchViewModel

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.vertical) {
                LazyVStack(spacing: 0) {
                    ForEach(Array(viewModel.results.enumerated()), id: \.element.id) { index, item in
                        ResultRow(
                            item: item,
                            index: index,
                            isSelected: index == viewModel.selectedIndex,
                            isConfirming: viewModel.confirmingID == item.id,
                            isCommandHeld: viewModel.isCommandHeld
                        )
                        .id(item.id)
                        .contentShape(Rectangle())
                        .onTapGesture { viewModel.activate(at: index) }
                    }
                }
                .padding(Layout.listPadding)
            }
            .scrollIndicators(.never)
            .onChange(of: viewModel.selectedIndex) { _, newValue in
                guard viewModel.results.indices.contains(newValue) else { return }
                proxy.scrollTo(viewModel.results[newValue].id)
            }
        }
    }
}
