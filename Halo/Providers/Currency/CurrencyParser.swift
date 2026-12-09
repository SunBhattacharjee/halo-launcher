import Foundation

struct CurrencyRequest: Equatable {
    let amount: Double
    let from: String
    let to: String?
}

enum CurrencyParser {
    private static let separators = [" to ", " in ", " into ", " as ", " = ", " -> ", " → "]

    static func parse(_ text: String, isKnown: (String) -> Bool) -> CurrencyRequest? {
        let normalized = normalize(text)
        guard !normalized.isEmpty, normalized.count <= 64 else { return nil }
        if let (left, right) = split(normalized) {
            guard let to = CurrencyCatalog.code(for: right, allowAnyISO: true, isKnown: isKnown),
                  let source = amountAndCurrency(left, allowAnyISO: true, allowMissingAmount: true, isKnown: isKnown) else { return nil }
            return CurrencyRequest(amount: source.amount, from: source.code, to: to)
        }
        guard let source = amountAndCurrency(normalized, allowAnyISO: false, allowMissingAmount: false, isKnown: isKnown),
              !CurrencyCatalog.isAmbiguousWhenBare(source.token) else { return nil }
        return CurrencyRequest(amount: source.amount, from: source.code, to: nil)
    }

    static func normalize(_ text: String) -> String {
        text.lowercased()
            .replacingOccurrences(of: #"(?<=\d),(?=\d{3}(?!\d))"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
    }

    private static func split(_ text: String) -> (String, String)? {
        for separator in separators {
            guard let range = text.range(of: separator, options: .backwards) else { continue }
            let left = text[..<range.lowerBound].trimmingCharacters(in: .whitespaces)
            let right = text[range.upperBound...].trimmingCharacters(in: .whitespaces)
            guard !left.isEmpty, !right.isEmpty, !right.contains(" ") else { return nil }
            return (left, right)
        }
        return nil
    }

    private static func amountAndCurrency(
        _ text: String,
        allowAnyISO: Bool,
        allowMissingAmount: Bool,
        isKnown: (String) -> Bool
    ) -> (amount: Double, code: String, token: String)? {
        let chars = Array(text)
        var index = 0
        while index < chars.count, !chars[index].isNumber, !chars[index].isWhitespace { index += 1 }
        var prefix = String(chars[..<index])
        if prefix.hasSuffix("."), index < chars.count, chars[index].isNumber, CurrencyCatalog.code(for: prefix, allowAnyISO: false, isKnown: isKnown) == nil {
            prefix.removeLast()
            index -= 1
        }
        while index < chars.count, chars[index].isWhitespace { index += 1 }
        let numberStart = index
        while index < chars.count, chars[index].isNumber || chars[index] == "." { index += 1 }
        let numberText = String(chars[numberStart..<index])
        while index < chars.count, chars[index].isWhitespace { index += 1 }
        let suffix = String(chars[index...])
        guard !suffix.contains(" ") else { return nil }

        let amount: Double
        if numberText.isEmpty {
            guard allowMissingAmount, prefix.isEmpty || suffix.isEmpty else { return nil }
            amount = 1
        } else {
            guard let value = Double(numberText), value.isFinite, value >= 0 else { return nil }
            amount = value
        }

        let tokens = [prefix, suffix].filter { !$0.isEmpty }
        guard !tokens.isEmpty else { return nil }
        let codes = tokens.map { CurrencyCatalog.code(for: $0, allowAnyISO: allowAnyISO, isKnown: isKnown) }
        guard let first = codes[0], codes.allSatisfy({ $0 == first }) else { return nil }
        return (amount, first, tokens.last ?? "")
    }
}
