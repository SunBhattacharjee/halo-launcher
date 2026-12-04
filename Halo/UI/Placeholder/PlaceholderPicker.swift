import Foundation

struct PlaceholderPicker {
    static let classicText = "Halo Search"
    static let historyLimit = 25
    private static let singleEntryCooldown = 4

    private(set) var recentIDs: [String] = []

    mutating func next(
        style: PlaceholderStyle,
        categories: [PlaceholderCategory],
        now: Date = Date(),
        firstName: String? = VoiceLines.cachedFirstName,
        weather: WeatherSnapshot? = nil,
        unit: TemperatureUnit = .localeDefault,
        calendar: Calendar = .current
    ) -> String {
        var rng = SystemRandomNumberGenerator()
        return next(
            style: style,
            categories: categories,
            now: now,
            firstName: firstName,
            weather: weather,
            unit: unit,
            calendar: calendar,
            using: &rng
        )
    }

    mutating func next<R: RandomNumberGenerator>(
        style: PlaceholderStyle,
        categories: [PlaceholderCategory],
        now: Date,
        firstName: String?,
        weather: WeatherSnapshot?,
        unit: TemperatureUnit,
        calendar: Calendar = .current,
        using rng: inout R
    ) -> String {
        guard style == .living else { return Self.classicText }
        let uniqueCategories = Self.deduplicated(categories)
        guard !uniqueCategories.isEmpty else { return Self.classicText }

        let recentShortWindow = Set(recentIDs.suffix(Self.singleEntryCooldown))
        let preferredCategories = uniqueCategories.filter { category in
            guard let fixed = fixedEntry(for: category, now: now, firstName: firstName, weather: weather, unit: unit, calendar: calendar) else {
                return !pool(for: category).isEmpty
            }
            return !recentShortWindow.contains(fixed.id)
        }

        let candidateCategories = preferredCategories.isEmpty ? uniqueCategories : preferredCategories
        let chosenCategory = candidateCategories[Int.random(in: 0..<candidateCategories.count, using: &rng)]

        let entry = pickEntry(
            for: chosenCategory,
            now: now,
            firstName: firstName,
            weather: weather,
            unit: unit,
            calendar: calendar,
            using: &rng
        )
        guard let entry else { return Self.classicText }
        record(entry.id)
        return entry.text
    }

    static func wordOfTheDay(for date: Date, calendar: Calendar = .current) -> PlaceholderEntry? {
        let words = PlaceholderLibrary.words
        guard !words.isEmpty else { return nil }
        let start = calendar.startOfDay(for: date)
        let epoch = calendar.startOfDay(for: Date(timeIntervalSince1970: 0))
        let days = abs(calendar.dateComponents([.day], from: epoch, to: start).day ?? 0)
        return words[days % words.count]
    }

    // MARK: - Helpers

    private func fixedEntry(
        for category: PlaceholderCategory,
        now: Date,
        firstName: String?,
        weather: WeatherSnapshot?,
        unit: TemperatureUnit,
        calendar: Calendar
    ) -> PlaceholderEntry? {
        switch category {
        case .greeting:
            let morningWeather = WeatherService.isMorning(now, calendar: calendar) ? weather : nil
            return VoiceLines.greeting(now: now, firstName: firstName, weather: morningWeather, unit: unit, calendar: calendar)
        case .wordOfTheDay:
            return Self.wordOfTheDay(for: now, calendar: calendar)
        case .movieQuote, .joke, .quote, .tip:
            return nil
        }
    }

    private func pool(for category: PlaceholderCategory) -> [PlaceholderEntry] {
        switch category {
        case .greeting, .wordOfTheDay: []
        case .movieQuote: PlaceholderLibrary.movieQuotes
        case .joke: PlaceholderLibrary.jokes
        case .quote: PlaceholderLibrary.quotes
        case .tip: PlaceholderLibrary.tips
        }
    }

    private func pickEntry<R: RandomNumberGenerator>(
        for category: PlaceholderCategory,
        now: Date,
        firstName: String?,
        weather: WeatherSnapshot?,
        unit: TemperatureUnit,
        calendar: Calendar,
        using rng: inout R
    ) -> PlaceholderEntry? {
        if let fixed = fixedEntry(for: category, now: now, firstName: firstName, weather: weather, unit: unit, calendar: calendar) {
            return fixed
        }
        let entries = pool(for: category)
        guard !entries.isEmpty else { return nil }
        let recentSet = Set(recentIDs)
        let unseen = entries.filter { !recentSet.contains($0.id) }
        let source = unseen.isEmpty ? entries : unseen
        return source[Int.random(in: 0..<source.count, using: &rng)]
    }

    private mutating func record(_ id: String) {
        recentIDs.removeAll { $0 == id }
        recentIDs.append(id)
        if recentIDs.count > Self.historyLimit {
            recentIDs.removeFirst(recentIDs.count - Self.historyLimit)
        }
    }

    private static func deduplicated(_ categories: [PlaceholderCategory]) -> [PlaceholderCategory] {
        var seen = Set<PlaceholderCategory>()
        return categories.filter { seen.insert($0).inserted }
    }
}
