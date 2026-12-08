import Foundation

enum UnitConverter {
    struct Result: Equatable {
        let value: Double
        let fromName: String
        let toName: String
    }

    private struct Unit {
        let name: String
        let aliases: [String]
        let toBase: (Double) -> Double
        let fromBase: (Double) -> Double
    }

    private static func linear(_ name: String, _ aliases: [String], _ factor: Double) -> Unit {
        Unit(name: name, aliases: aliases, toBase: { $0 * factor }, fromBase: { $0 / factor })
    }

    private static let categories: [[Unit]] = [
        [
            linear("m", ["m", "meter", "meters", "metre", "metres"], 1),
            linear("km", ["km", "kilometer", "kilometers", "kilometre", "kilometres"], 1000),
            linear("cm", ["cm", "centimeter", "centimeters"], 0.01),
            linear("mm", ["mm", "millimeter", "millimeters"], 0.001),
            linear("mi", ["mi", "mile", "miles"], 1609.344),
            linear("yd", ["yd", "yard", "yards"], 0.9144),
            linear("ft", ["ft", "foot", "feet"], 0.3048),
            linear("in", ["in", "inch", "inches"], 0.0254)
        ],
        [
            linear("kg", ["kg", "kilogram", "kilograms"], 1),
            linear("g", ["g", "gram", "grams"], 0.001),
            linear("mg", ["mg", "milligram", "milligrams"], 0.000001),
            linear("lb", ["lb", "lbs", "pound", "pounds"], 0.45359237),
            linear("oz", ["oz", "ounce", "ounces"], 0.028349523125)
        ],
        [
            linear("B", ["b", "byte", "bytes"], 1),
            linear("KB", ["kb", "kilobyte", "kilobytes"], 1_000),
            linear("MB", ["mb", "megabyte", "megabytes"], 1_000_000),
            linear("GB", ["gb", "gigabyte", "gigabytes"], 1_000_000_000),
            linear("TB", ["tb", "terabyte", "terabytes"], 1_000_000_000_000)
        ],
        [
            linear("L", ["l", "liter", "liters", "litre", "litres"], 1),
            linear("mL", ["ml", "milliliter", "milliliters"], 0.001),
            linear("gal", ["gal", "gallon", "gallons"], 3.785411784),
            linear("cup", ["cup", "cups"], 0.2365882365),
            linear("fl oz", ["floz", "fl oz"], 0.0295735295625)
        ],
        [
            linear("s", ["s", "sec", "secs", "second", "seconds"], 1),
            linear("min", ["min", "mins", "minute", "minutes"], 60),
            linear("h", ["h", "hr", "hrs", "hour", "hours"], 3600),
            linear("d", ["d", "day", "days"], 86400),
            linear("wk", ["wk", "week", "weeks"], 604800)
        ],
        [
            Unit(name: "°C", aliases: ["c", "celsius"], toBase: { $0 }, fromBase: { $0 }),
            Unit(name: "°F", aliases: ["f", "fahrenheit"], toBase: { ($0 - 32) * 5 / 9 }, fromBase: { $0 * 9 / 5 + 32 }),
            Unit(name: "K", aliases: ["k", "kelvin"], toBase: { $0 - 273.15 }, fromBase: { $0 + 273.15 })
        ]
    ]

    static func convert(_ text: String) -> Result? {
        let lowered = text.lowercased().replacingOccurrences(of: "°", with: "").replacingOccurrences(of: #"(?<=\d),(?=\d{3}(?!\d))"#, with: "", options: .regularExpression)
        let trimmed = lowered.trimmingCharacters(in: .whitespaces)
        let numberEnd = trimmed.firstIndex(where: { !($0.isNumber || $0 == "." || $0 == "-") }) ?? trimmed.endIndex
        guard numberEnd > trimmed.startIndex, let amount = Double(trimmed[..<numberEnd]) else { return nil }
        let words = trimmed[numberEnd...].split(separator: " ").map(String.init)
        guard let separator = words.indices.dropFirst().first(where: { ["in", "to", "as"].contains(words[$0]) }),
              separator < words.count - 1 else { return nil }
        let fromKey = words[..<separator].joined(separator: " ")
        let toKey = words[(separator + 1)...].joined(separator: " ")
        for units in categories {
            guard let from = units.first(where: { $0.aliases.contains(fromKey) }),
                  let to = units.first(where: { $0.aliases.contains(toKey) }) else { continue }
            return Result(value: to.fromBase(from.toBase(amount)), fromName: from.name, toName: to.name)
        }
        return nil
    }
}
