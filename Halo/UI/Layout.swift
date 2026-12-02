import CoreGraphics

enum Layout {
    static let width: CGFloat = 700
    static let fieldHeight: CGFloat = 54
    static let noticeHeight: CGFloat = 36
    static let rowHeight: CGFloat = 44
    static let listPadding: CGFloat = 6
    static let maxVisibleRows = 8
    static let cornerRadius: CGFloat = 20
    static let topOffsetRatio: CGFloat = 0.2

    static func panelHeight(rows: Int, hasNotice: Bool = false) -> CGFloat {
        let notice = hasNotice ? noticeHeight + 1 : 0
        guard rows > 0 else { return fieldHeight + notice }
        return fieldHeight + notice + 1 + CGFloat(min(rows, maxVisibleRows)) * rowHeight + listPadding * 2
    }
}
