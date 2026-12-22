import Foundation

final class TimeProvider: ResultProvider {
    let id = "time"
    var isEnabled: Bool { FeatureFlags.isEnabled(.calculator) }

    private let paster: ClipboardPaster
    private let notify: (PanelNotice) -> Void
    private let baseTimeZone: () -> TimeZone

    init(paster: ClipboardPaster, baseTimeZone: @escaping () -> TimeZone, notify: @escaping (PanelNotice) -> Void) {
        self.paster = paster
        self.baseTimeZone = baseTimeZone
        self.notify = notify
    }

    static func answer(for text: String, now: Date, base: TimeZone, locale: Locale = .current) -> TimeFormatting.Answer? {
        if let conversion = TimeConverter.convert(text, now: now, base: base) {
            return TimeFormatting.describe(conversion, locale: locale)
        }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = base
        if let answer = DateQuery.evaluate(text, now: now, calendar: calendar) {
            return TimeFormatting.describe(answer, query: text, now: now, calendar: calendar, locale: locale)
        }
        return nil
    }

    func results(for query: Query) -> [ResultItem] {
        guard query.mode == .all, !query.isEmpty, query.text.count <= 60,
              let answer = Self.answer(for: query.text, now: Date(), base: baseTimeZone()) else { return [] }
        return [ResultItem(
            id: "time:result",
            title: answer.title,
            subtitle: answer.subtitle,
            icon: .symbol("clock"),
            category: .system,
            score: 10_000,
            primary: copyAction(answer.title),
            alternate: pasteAction(answer.title),
            learnsFromUsage: false,
            copyText: answer.title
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
