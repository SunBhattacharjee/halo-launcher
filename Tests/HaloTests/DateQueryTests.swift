import XCTest
@testable import Halo

final class DateQueryTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Kolkata")!
        return calendar
    }

    private var now: Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 8, hour: 16, minute: 30))!
    }

    private func day(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day))!
    }

    private func evaluate(_ text: String) -> DateQuery.Answer? {
        DateQuery.evaluate(text, now: now, calendar: calendar)
    }

    func testDaysUntil() {
        XCTAssertEqual(evaluate("days until dec 25"), .countdown(days: 17, target: day(2026, 12, 25), inWeeks: false))
        XCTAssertEqual(evaluate("How many days until Christmas?"), .countdown(days: 17, target: day(2026, 12, 25), inWeeks: false))
        XCTAssertEqual(evaluate("days till 25th of December"), .countdown(days: 17, target: day(2026, 12, 25), inWeeks: false))
        XCTAssertEqual(evaluate("days until jan 1"), .countdown(days: 24, target: day(2027, 1, 1), inWeeks: false))
        XCTAssertEqual(evaluate("days until 2027-01-01"), .countdown(days: 24, target: day(2027, 1, 1), inWeeks: false))
        XCTAssertEqual(evaluate("days until sept 1, 2027"), .countdown(days: 267, target: day(2027, 9, 1), inWeeks: false))
        XCTAssertEqual(evaluate("days until today"), .countdown(days: 0, target: day(2026, 12, 8), inWeeks: false))
        XCTAssertEqual(evaluate("days until feb 29"), .countdown(days: 448, target: day(2028, 2, 29), inWeeks: false))
        XCTAssertEqual(evaluate("weeks until dec 25"), .countdown(days: 17, target: day(2026, 12, 25), inWeeks: true))
    }

    func testDaysSince() {
        XCTAssertEqual(evaluate("days since jan 1"), .countdown(days: -341, target: day(2026, 1, 1), inWeeks: false))
        XCTAssertEqual(evaluate("days since dec 25"), .countdown(days: -348, target: day(2025, 12, 25), inWeeks: false))
    }

    func testRelativeDates() {
        XCTAssertEqual(evaluate("30 days from now"), .date(day(2027, 1, 7)))
        XCTAssertEqual(evaluate("in 2 weeks"), .date(day(2026, 12, 22)))
        XCTAssertEqual(evaluate("3 days ago"), .date(day(2026, 12, 5)))
        XCTAssertEqual(evaluate("1 month from today"), .date(day(2027, 1, 8)))
    }

    func testRejectsInvalidDates() {
        for text in ["days until feb 30", "days until someday", "days until ma 3", "days", "in days", "safari", "5 days to hours"] {
            XCTAssertNil(evaluate(text), text)
        }
    }

    func testMonthNames() {
        XCTAssertEqual(DateQuery.monthNumber("sept"), 9)
        XCTAssertEqual(DateQuery.monthNumber("mar"), 3)
        XCTAssertNil(DateQuery.monthNumber("ju"))
    }

    func testFormatting() {
        XCTAssertEqual(TimeFormatting.weeksText(17), "2 weeks, 3 days")
        XCTAssertEqual(TimeFormatting.weeksText(14), "2 weeks")
        XCTAssertEqual(TimeFormatting.weeksText(1), "1 day")
        let answer = TimeFormatting.describe(.countdown(days: 17, target: day(2026, 12, 25), inWeeks: false),
                                             query: "days until dec 25", now: now, calendar: calendar,
                                             locale: Locale(identifier: "en_US"))
        XCTAssertEqual(answer.title, "17 days")
        XCTAssertEqual(answer.subtitle, "until Friday, December 25, 2026")
    }
}
