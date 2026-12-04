import Foundation

enum VoiceLines {
    /// Cached once at first access so reading the placeholder never queries Directory Services repeatedly.
    static let cachedFirstName: String? = extractFirstName(from: NSFullUserName())

    /// Optional user-editable quips keyed by WMO condition label ("clear", "raining", "foggy", "overcast", etc.).
    /// Kept empty by default so zero AI-authored jokes are shipped; add your own lines (`<= 6` words) anytime.
    static let customConditionQuips: [String: [String]] = [:]

    static func extractFirstName(from fullName: String) -> String? {
        let token = fullName
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .split(whereSeparator: \.isWhitespace)
            .first
            .map(String.init)
        guard let token, !token.isEmpty, token.count <= 18 else { return nil }
        return token
    }

    static func greeting(
        now: Date,
        firstName: String?,
        weather: WeatherSnapshot?,
        unit: TemperatureUnit,
        calendar: Calendar = .current
    ) -> PlaceholderEntry {
        let hour = calendar.component(.hour, from: now)
        let bucket = TimeBucket(hour: hour)
        let salutation = firstName.map { "\(bucket.salutation), \($0)" } ?? bucket.salutation

        if bucket == .morning, let weather {
            let temp = unit.format(celsius: weather.temperatureCelsius)
            let condition = WeatherService.conditionDescription(for: weather.weatherCode)
            let base = "\(salutation) · \(temp) and \(condition)"
            if let quip = customConditionQuips[condition]?.first,
               (base + ". " + quip).split(whereSeparator: \.isWhitespace).count <= PlaceholderLibrary.maxWordCount {
                return PlaceholderEntry(id: "greeting-morning-weather", text: "\(base). \(quip)", source: "Open-Meteo")
            }
            return PlaceholderEntry(id: "greeting-morning-weather", text: "\(base).", source: "Open-Meteo")
        }

        return PlaceholderEntry(
            id: "greeting-\(bucket.rawValue)",
            text: "\(salutation) — \(bucket.prompt)",
            source: "Halo"
        )
    }

    private enum TimeBucket: String {
        case morning
        case afternoon
        case evening
        case lateNight

        init(hour: Int) {
            switch hour {
            case 5..<12: self = .morning
            case 12..<17: self = .afternoon
            case 17..<23: self = .evening
            default: self = .lateNight
            }
        }

        var salutation: String {
            switch self {
            case .morning: "Good morning"
            case .afternoon: "Good afternoon"
            case .evening: "Good evening"
            case .lateNight: "Up late"
            }
        }

        var prompt: String {
            switch self {
            case .morning: "what are we opening first?"
            case .afternoon: "type to launch anything."
            case .evening: "type to launch anything."
            case .lateNight: "type to launch anything."
            }
        }
    }
}
