import Foundation

struct ExchangeRates: Codable, Equatable {
    var base: String
    var rates: [String: Double]
    var fetchedAt: Date
    var source: String

    func knows(_ code: String) -> Bool {
        rates[code] != nil
    }

    func rate(from: String, to: String) -> Double? {
        guard let fromRate = rates[from], let toRate = rates[to], fromRate > 0 else { return nil }
        let value = toRate / fromRate
        return value.isFinite ? value : nil
    }

    func convert(_ amount: Double, from: String, to: String) -> Double? {
        rate(from: from, to: to).map { amount * $0 }
    }

    func isStale(now: Date, maxAge: TimeInterval) -> Bool {
        let age = now.timeIntervalSince(fetchedAt)
        return age < -300 || age >= maxAge
    }
}

enum ExchangeRateDecoder {
    static func openExchangeRateAPI(_ data: Data, now: Date = Date()) -> ExchangeRates? {
        struct Response: Decodable {
            let result: String
            let base_code: String
            let rates: [String: Double]
        }
        guard let decoded = try? JSONDecoder().decode(Response.self, from: data), decoded.result == "success" else { return nil }
        return make(base: decoded.base_code, rates: decoded.rates, now: now, source: "ExchangeRate-API")
    }

    static func frankfurter(_ data: Data, now: Date = Date()) -> ExchangeRates? {
        struct Response: Decodable {
            let base: String
            let rates: [String: Double]
        }
        guard let decoded = try? JSONDecoder().decode(Response.self, from: data) else { return nil }
        return make(base: decoded.base, rates: decoded.rates, now: now, source: "Frankfurter")
    }

    private static func make(base: String, rates: [String: Double], now: Date, source: String) -> ExchangeRates? {
        let base = base.uppercased()
        guard CurrencyCatalog.isValidCode(base) else { return nil }
        var clean: [String: Double] = [:]
        for (code, value) in rates {
            let upper = code.uppercased()
            guard CurrencyCatalog.isValidCode(upper), value.isFinite, value > 0 else { continue }
            clean[upper] = value
        }
        clean[base] = 1
        guard clean.count > 1 else { return nil }
        return ExchangeRates(base: base, rates: clean, fetchedAt: now, source: source)
    }
}

enum CurrencyFormat {
    static func amount(_ value: Double, grouping: Bool = true) -> String {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = grouping
        formatter.groupingSeparator = ","
        formatter.groupingSize = 3
        let magnitude = abs(value)
        if magnitude == 0 || magnitude >= 1 {
            formatter.minimumFractionDigits = 2
            formatter.maximumFractionDigits = 2
        } else {
            formatter.usesSignificantDigits = true
            formatter.maximumSignificantDigits = 4
        }
        return formatter.string(from: NSNumber(value: value)) ?? String(value)
    }

    static func rate(_ value: Double) -> String {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = true
        formatter.groupingSeparator = ","
        formatter.groupingSize = 3
        formatter.usesSignificantDigits = true
        formatter.maximumSignificantDigits = value >= 1 ? 6 : 4
        return formatter.string(from: NSNumber(value: value)) ?? String(value)
    }
}
