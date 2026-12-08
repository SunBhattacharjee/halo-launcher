import Foundation

enum CurrencyCatalog {
    static let common = [
        "USD", "EUR", "INR", "GBP", "JPY", "CNY", "AUD", "CAD", "CHF", "SGD",
        "AED", "HKD", "NZD", "SEK", "NOK", "DKK", "KRW", "BRL", "MXN", "ZAR",
        "RUB", "THB", "MYR", "IDR", "PHP", "SAR", "TRY", "PLN", "BDT", "PKR",
        "LKR", "NPR"
    ]

    private static let aliases: [String: String] = {
        var map: [String: String] = [:]
        for code in common {
            map[code.lowercased()] = code
        }
        let extra: [String: [String]] = [
            "USD": ["$", "us$", "dollar", "dollars", "buck", "bucks"],
            "EUR": ["€", "euro", "euros"],
            "INR": ["₹", "rs", "rs.", "rupee", "rupees"],
            "GBP": ["£", "pound", "pounds", "quid"],
            "JPY": ["¥", "yen"],
            "CNY": ["rmb", "yuan"],
            "AUD": ["a$", "au$"],
            "CAD": ["c$", "ca$"],
            "SGD": ["s$"],
            "HKD": ["hk$"],
            "NZD": ["nz$"],
            "AED": ["dirham", "dirhams"],
            "KRW": ["₩", "won"],
            "ZAR": ["rand"],
            "RUB": ["₽", "ruble", "rubles", "rouble", "roubles"],
            "THB": ["฿", "baht"],
            "MYR": ["ringgit"],
            "IDR": ["rupiah"],
            "PHP": ["₱"],
            "SAR": ["riyal", "riyals"],
            "TRY": ["₺", "lira"],
            "PLN": ["zł", "zloty"],
            "BDT": ["৳", "taka"],
            "CHF": ["franc", "francs"]
        ]
        for (code, names) in extra {
            for name in names {
                map[name] = code
            }
        }
        return map
    }()

    private static let ambiguousWhenBare: Set<String> = ["pound", "pounds", "won", "rand", "lira"]

    static func code(for token: String, allowAnyISO: Bool, isKnown: (String) -> Bool) -> String? {
        let key = token.lowercased()
        if let code = aliases[key] {
            return code
        }
        guard allowAnyISO, key.count == 3, key.allSatisfy({ $0.isASCII && $0.isLetter }) else { return nil }
        let code = key.uppercased()
        return isKnown(code) ? code : nil
    }

    static func isAmbiguousWhenBare(_ token: String) -> Bool {
        ambiguousWhenBare.contains(token.lowercased())
    }

    static func resolveBase(preference: String, locale: Locale = .current) -> String {
        let trimmed = preference.trimmingCharacters(in: .whitespaces).uppercased()
        if isValidCode(trimmed) {
            return trimmed
        }
        if let identifier = locale.currency?.identifier.uppercased(), isValidCode(identifier) {
            return identifier
        }
        return "USD"
    }

    static func isValidCode(_ code: String) -> Bool {
        code.count == 3 && code.allSatisfy { $0.isASCII && $0.isUppercase }
    }

    static func displayName(for code: String, locale: Locale = .current) -> String {
        guard let name = locale.localizedString(forCurrencyCode: code) else { return code }
        return "\(code) – \(name)"
    }
}
