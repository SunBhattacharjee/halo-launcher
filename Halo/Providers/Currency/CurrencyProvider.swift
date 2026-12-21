import Foundation

final class CurrencyProvider: ResultProvider {
    let id = "currency"
    var isEnabled: Bool { FeatureFlags.isEnabled(.currency) }

    struct Answer: Equatable {
        let value: Double
        let title: String
        let subtitle: String
        let copyText: String
    }

    private let service: ExchangeRateService
    private let baseCurrency: () -> String
    private let paster: ClipboardPaster
    private let notify: (PanelNotice) -> Void

    init(service: ExchangeRateService, baseCurrency: @escaping () -> String, paster: ClipboardPaster, notify: @escaping (PanelNotice) -> Void) {
        self.service = service
        self.baseCurrency = baseCurrency
        self.paster = paster
        self.notify = notify
    }

    static func request(for text: String, rates: ExchangeRates?, base: String) -> CurrencyRequest? {
        guard let parsed = CurrencyParser.parse(text, isKnown: { rates?.knows($0) ?? false }) else { return nil }
        guard parsed.to == nil || UnitConverter.convert(text) == nil else { return nil }
        let to = parsed.to ?? base
        guard parsed.to != nil || parsed.from != to else { return nil }
        return CurrencyRequest(amount: parsed.amount, from: parsed.from, to: to)
    }

    static func answer(for request: CurrencyRequest, rates: ExchangeRates, now: Date = Date()) -> Answer? {
        guard let to = request.to, let rate = rates.rate(from: request.from, to: to) else { return nil }
        let value = request.amount * rate
        guard value.isFinite else { return nil }
        let source = "\(CurrencyFormat.amount(request.amount)) \(request.from) · 1 \(request.from) = \(CurrencyFormat.rate(rate)) \(to)"
        return Answer(
            value: value,
            title: "\(CurrencyFormat.amount(value)) \(to)",
            subtitle: "\(source) · \(age(of: rates, now: now))",
            copyText: CurrencyFormat.amount(value, grouping: false)
        )
    }

    static func age(of rates: ExchangeRates, now: Date) -> String {
        let minutes = Int(max(0, now.timeIntervalSince(rates.fetchedAt)) / 60)
        switch minutes {
        case ..<1: return "rates updated just now"
        case ..<60: return "rates updated \(minutes)m ago"
        case ..<(48 * 60): return "rates updated \(minutes / 60)h ago"
        default: return "rates updated \(minutes / 1440)d ago"
        }
    }

    func results(for query: Query) -> [ResultItem] {
        guard query.mode == .all, !query.isEmpty else { return [] }
        let rates = service.rates
        let base = CurrencyCatalog.resolveBase(preference: baseCurrency())
        guard let request = Self.request(for: query.text, rates: rates, base: base) else { return [] }
        service.refreshIfNeeded()
        guard let rates else { return [placeholder(for: request)] }
        guard let answer = Self.answer(for: request, rates: rates) else { return [] }
        return [ResultItem(
            id: "currency:result",
            title: answer.title,
            subtitle: answer.subtitle,
            icon: .symbol("dollarsign.arrow.circlepath"),
            category: .system,
            score: 10_000,
            primary: copyAction(answer.copyText),
            alternate: pasteAction(answer.copyText),
            learnsFromUsage: false,
            copyText: answer.copyText
        )]
    }

    private func placeholder(for request: CurrencyRequest) -> ResultItem {
        let unavailable = service.status == .unavailable
        return ResultItem(
            id: "currency:result",
            title: unavailable ? "Exchange rates unavailable" : "Fetching exchange rates…",
            subtitle: unavailable ? "Check your connection. Halo will try again in a few minutes." : "\(CurrencyFormat.amount(request.amount)) \(request.from) → \(request.to ?? "")",
            icon: .symbol("dollarsign.arrow.circlepath"),
            category: .system,
            score: 10_000,
            primary: ResultAction(title: "Retry", dismissesPanel: false) { [service] in service.retryNow() },
            learnsFromUsage: false
        )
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
