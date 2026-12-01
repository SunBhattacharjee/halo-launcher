import CoreGraphics

enum Layout {
    static let width: CGFloat = 700
    static let fieldHeight: CGFloat = 54
    static let rowHeight: CGFloat = 44
    static let listPadding: CGFloat = 6
    static let maxVisibleRows = 8
    static let cornerRadius: CGFloat = 20
    static let topOffsetRatio: CGFloat = 0.2

    static func panelHeight(rows: Int) -> CGFloat {
        guard rows > 0 else { return fieldHeight }
        return fieldHeight + 1 + CGFloat(min(rows, maxVisibleRows)) * rowHeight + listPadding * 2
    }
}
