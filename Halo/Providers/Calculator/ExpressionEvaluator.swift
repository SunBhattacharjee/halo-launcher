import Foundation

enum ExpressionEvaluator {
    static func evaluate(_ text: String) -> Double? {
        let normalized = text
            .replacingOccurrences(of: "×", with: "*")
            .replacingOccurrences(of: "÷", with: "/")
            .replacingOccurrences(of: #"(?<=\d),(?=\d{3}(?!\d))"#, with: "", options: .regularExpression)
        guard normalized.contains(where: \.isNumber), isMathLike(normalized),
              normalized.range(of: #"[0-9.]\s+[0-9.]"#, options: .regularExpression) == nil else { return nil }
        var parser = Parser(Array(normalized.filter { !$0.isWhitespace }))
        guard let value = parser.parse(), value.isFinite else { return nil }
        return value
    }

    static func format(_ value: Double) -> String {
        if value == 0 { return "0" }
        let magnitude = abs(value)
        if magnitude >= 1e21 || magnitude < 1e-6 {
            return String(format: "%.10g", value)
        }
        if value == value.rounded() {
            return String(format: "%.0f", value)
        }
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = false
        formatter.maximumSignificantDigits = 10
        formatter.maximumFractionDigits = 10
        return formatter.string(from: NSNumber(value: value)) ?? "\(value)"
    }

    private static func isMathLike(_ text: String) -> Bool {
        let allowed = Set("0123456789.+-*/^%() ")
        guard text.allSatisfy({ allowed.contains($0) }) else { return false }
        return text.contains(where: { "+-*/^%()".contains($0) }) && text.dropFirst().contains(where: { !$0.isNumber && $0 != "." && $0 != " " })
    }

    private struct Parser {
        private let chars: [Character]
        private var index = 0
        private var depth = 0
        private var lastWasPercent = false
        private var termIsPercent = false
        private static let maxDepth = 256

        init(_ chars: [Character]) {
            self.chars = chars
        }

        mutating func parse() -> Double? {
            guard let value = expression(), index == chars.count else { return nil }
            return value
        }

        private var peek: Character? { index < chars.count ? chars[index] : nil }

        private mutating func expression() -> Double? {
            guard var result = term() else { return nil }
            while let op = peek, op == "+" || op == "-" {
                index += 1
                guard var rhs = term() else { return nil }
                if termIsPercent { rhs *= result }
                result = op == "+" ? result + rhs : result - rhs
            }
            return result
        }

        private mutating func term() -> Double? {
            guard var result = unary() else { return nil }
            var isPercent = lastWasPercent
            while let op = peek, op == "*" || op == "/" {
                index += 1
                guard let rhs = unary() else { return nil }
                result = op == "*" ? result * rhs : result / rhs
                isPercent = false
            }
            termIsPercent = isPercent
            return result
        }

        private mutating func unary() -> Double? {
            depth += 1
            defer { depth -= 1 }
            guard depth <= Self.maxDepth else { return nil }
            if peek == "-" {
                index += 1
                return unary().map { -$0 }
            }
            if peek == "+" {
                index += 1
                return unary()
            }
            return power()
        }

        private mutating func power() -> Double? {
            guard var base = postfix() else { return nil }
            if peek == "^" {
                index += 1
                guard let exponent = unary() else { return nil }
                base = pow(base, exponent)
                lastWasPercent = false
            }
            return base
        }

        private mutating func postfix() -> Double? {
            guard var value = primary() else { return nil }
            var isPercent = false
            while peek == "%" {
                index += 1
                value /= 100
                isPercent = true
            }
            lastWasPercent = isPercent
            return value
        }

        private mutating func primary() -> Double? {
            if peek == "(" {
                index += 1
                depth += 1
                defer { depth -= 1 }
                guard depth <= Self.maxDepth, let value = expression(), peek == ")" else { return nil }
                index += 1
                return value
            }
            let start = index
            while let c = peek, c.isNumber || c == "." { index += 1 }
            guard index > start else { return nil }
            return Double(String(chars[start..<index]))
        }
    }
}
