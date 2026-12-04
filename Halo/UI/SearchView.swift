import SwiftUI

struct SearchView: View {
    @ObservedObject var viewModel: SearchViewModel
    let bridge: SearchFieldBridge
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            header
            if let notice = viewModel.notice {
                Rectangle()
                    .fill(Color.primary.opacity(0.1))
                    .frame(height: 1)
                NoticeBanner(notice: notice, onAction: viewModel.performNoticeAction)
            }
            if !viewModel.results.isEmpty {
                Rectangle()
                    .fill(Color.primary.opacity(0.1))
                    .frame(height: 1)
                ResultsList(viewModel: viewModel)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .overlay(
            RoundedRectangle(cornerRadius: Layout.cornerRadius, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.12), lineWidth: 1)
        )
    }

    private var header: some View {
        HStack(spacing: 12) {
            Image(systemName: viewModel.mode.symbol)
                .font(.system(size: 20, weight: .medium))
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
                Text(badge)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(.quaternary))
            }
        }
        .padding(.horizontal, 18)
        .frame(height: Layout.fieldHeight)
    }
}

struct NoticeBanner: View {
    let notice: PanelNotice
    let onAction: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "info.circle")
                .foregroundStyle(.secondary)
            Text(notice.message)
                .font(.system(size: 12))
                .lineLimit(1)
            Spacer(minLength: 8)
            if let title = notice.actionTitle {
                Button(title, action: onAction)
                    .buttonStyle(.borderless)
                    .font(.system(size: 12, weight: .semibold))
            }
        }
        .padding(.horizontal, 18)
        .frame(height: Layout.noticeHeight)
        .background(Color.accentColor.opacity(0.08))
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
                            isConfirming: viewModel.confirmingID == item.id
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
