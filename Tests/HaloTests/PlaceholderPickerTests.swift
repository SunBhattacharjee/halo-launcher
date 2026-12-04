import XCTest
@testable import Halo

final class PlaceholderPickerTests: XCTestCase {
    private struct SeededRNG: RandomNumberGenerator {
        private var state: UInt64

        init(seed: UInt64 = 42) {
            state = seed
        }

        mutating func next() -> UInt64 {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return state
        }
    }

    private func makeDate(year: Int = 2026, month: Int = 12, day: Int = 4, hour: Int, minute: Int = 0) -> (Date, Calendar) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let components = DateComponents(year: year, month: month, day: day, hour: hour, minute: minute)
        return (calendar.date(from: components)!, calendar)
    }

    func testClassicStyleAlwaysReturnsHaloSearch() {
        var picker = PlaceholderPicker()
        var rng = SeededRNG()
        let (now, cal) = makeDate(hour: 9)
        let text = picker.next(
            style: .classic,
            categories: PlaceholderCategory.allCases,
            now: now,
            firstName: "Sun",
            weather: nil,
            unit: .celsius,
            calendar: cal,
            using: &rng
        )
        XCTAssertEqual(text, "Halo Search")
    }

    func testEmptyCategoriesFallBackToHaloSearch() {
        var picker = PlaceholderPicker()
        var rng = SeededRNG()
        let (now, cal) = makeDate(hour: 9)
        let text = picker.next(
            style: .living,
            categories: [],
            now: now,
            firstName: "Sun",
            weather: nil,
            unit: .celsius,
            calendar: cal,
            using: &rng
        )
        XCTAssertEqual(text, "Halo Search")
    }

    func testWordOfTheDayIsStableWithinDayAndChangesNextDay() {
        let (morning, cal) = makeDate(day: 4, hour: 8)
        let (night, _) = makeDate(day: 4, hour: 23)
        let (nextDay, _) = makeDate(day: 5, hour: 8)
        XCTAssertEqual(
            PlaceholderPicker.wordOfTheDay(for: morning, calendar: cal),
            PlaceholderPicker.wordOfTheDay(for: night, calendar: cal)
        )
        XCTAssertNotEqual(
            PlaceholderPicker.wordOfTheDay(for: morning, calendar: cal),
            PlaceholderPicker.wordOfTheDay(for: nextDay, calendar: cal)
        )
    }

    func testSingleCategoryDoesNotRepeatWithinHistoryWindow() {
        var picker = PlaceholderPicker()
        var rng = SeededRNG(seed: 99)
        let (now, cal) = makeDate(hour: 15)
        var seen = Set<String>()
        for _ in 0..<PlaceholderPicker.historyLimit {
            let line = picker.next(
                style: .living,
                categories: [.joke],
                now: now,
                firstName: nil,
                weather: nil,
                unit: .celsius,
                calendar: cal,
                using: &rng
            )
            XCTAssertTrue(seen.insert(line).inserted, "Repeated joke within history window: \(line)")
        }
    }

    func testMorningGreetingIncludesWeatherAndEveningSkipsWeather() {
        let (morning, cal) = makeDate(hour: 8)
        let (evening, _) = makeDate(hour: 20)
        let weather = WeatherSnapshot(temperatureCelsius: 18.2, weatherCode: 45, fetchedAt: morning, latitude: 51.51, longitude: -0.13)

        var picker = PlaceholderPicker()
        var rng = SeededRNG()
        let morningLine = picker.next(
            style: .living,
            categories: [.greeting],
            now: morning,
            firstName: "Ada",
            weather: weather,
            unit: .celsius,
            calendar: cal,
            using: &rng
        )
        XCTAssertTrue(morningLine.contains("Good morning, Ada"))
        XCTAssertTrue(morningLine.contains("18°C"))
        XCTAssertTrue(morningLine.contains("foggy"))
        XCTAssertLessThanOrEqual(morningLine.split(whereSeparator: \.isWhitespace).count, PlaceholderLibrary.maxWordCount)

        let eveningLine = picker.next(
            style: .living,
            categories: [.greeting],
            now: evening,
            firstName: "Ada",
            weather: weather,
            unit: .celsius,
            calendar: cal,
            using: &rng
        )
        XCTAssertTrue(eveningLine.contains("Good evening, Ada"))
        XCTAssertFalse(eveningLine.contains("18°C"))
        XCTAssertLessThanOrEqual(eveningLine.split(whereSeparator: \.isWhitespace).count, PlaceholderLibrary.maxWordCount)
    }

    func testFirstNameExtraction() {
        XCTAssertEqual(VoiceLines.extractFirstName(from: "Ada Lovelace"), "Ada")
        XCTAssertEqual(VoiceLines.extractFirstName(from: "  Ada  "), "Ada")
        XCTAssertNil(VoiceLines.extractFirstName(from: "   "))
    }
}
