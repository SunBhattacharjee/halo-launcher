import SwiftUI

struct SearchView: View {
    @ObservedObject var viewModel: SearchViewModel
    let bridge: SearchFieldBridge

    var body: some View {
        VStack(spacing: 0) {
            header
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
            SearchField(viewModel: viewModel, bridge: bridge)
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
