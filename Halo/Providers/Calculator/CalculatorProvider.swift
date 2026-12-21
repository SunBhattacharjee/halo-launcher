import Foundation

final class CalculatorProvider: ResultProvider {
    let id = "calculator"
    var isEnabled: Bool { FeatureFlags.isEnabled(.calculator) }

    private let paster: ClipboardPaster
    private let notify: (PanelNotice) -> Void

    init(paster: ClipboardPaster, notify: @escaping (PanelNotice) -> Void) {
        self.paster = paster
        self.notify = notify
    }

    static func answer(for text: String) -> (result: String, subtitle: String)? {
        if let conversion = UnitConverter.convert(text) {
            return (ExpressionEvaluator.format(conversion.value) + " " + conversion.toName, text)
        }
        if let value = ExpressionEvaluator.evaluate(text) {
            return (ExpressionEvaluator.format(value), text + " =")
        }
        return nil
    }

    func results(for query: Query) -> [ResultItem] {
        guard query.mode == .all, !query.isEmpty, let answer = Self.answer(for: query.text) else { return [] }
        return [ResultItem(
            id: "calculator:result",
            title: answer.result,
            subtitle: answer.subtitle,
            icon: .symbol("equal.circle"),
            category: .system,
            score: 10_000,
            primary: copyAction(answer.result),
            alternate: pasteAction(answer.result),
            learnsFromUsage: false,
            copyText: answer.result
        )]
    }

    private func copyAction(_ text: String) -> ResultAction {
        let paster = self.paster
        return ResultAction(title: "Copy Result") { paster.copy(text: text) }
    }

    private func pasteAction(_ text: String) -> ResultAction {
        let paster = self.paster
        let notify = self.notify
        return ResultAction(title: "Paste Result", dismissCheck: { paster.canAutoPaste }) {
            if paster.canAutoPaste {
                paster.paste(text: text)
            } else {
                paster.copy(text: text)
                notify(.accessibilityNeeded)
            }
        }
    }
}
