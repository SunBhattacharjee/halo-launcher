import SwiftUI

struct PlaceholderOverlay: View {
    let text: String
    let generation: Int
    let animated: Bool

    @Environment(\.themeStyle) private var style
    @State private var isRevealed = false

    var body: some View {
        Text(text)
            .font(style.placeholderFont)
            .foregroundStyle(.secondary.opacity(0.8))
            .lineLimit(1)
            .truncationMode(.tail)
            .padding(.leading, 3)
            .opacity(animated ? (isRevealed ? 1 : 0) : 1)
            .offset(y: animated ? (isRevealed ? 0 : 2.5) : 0)
            .allowsHitTesting(false)
            .id(generation)
            .onAppear {
                guard animated else {
                    isRevealed = true
                    return
                }
                isRevealed = false
                withAnimation(.easeOut(duration: 0.14)) {
                    isRevealed = true
                }
            }
    }
}
