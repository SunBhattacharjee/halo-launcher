import XCTest
@testable import Halo

final class TimeConverterTests: XCTestCase {
    private let kolkata = TimeZone(identifier: "Asia/Kolkata")!
    private let english = Locale(identifier: "en_US")

    private func utc(_ text: String) -> Date {
        let formatter = ISO8601DateFormatter()
        return formatter.date(from: text)!
    }

    private var winter: Date { utc("2026-12-08T11:00:00Z") }
    private var summer: Date { utc("2026-07-01T11:00:00Z") }

    private func title(_ text: String, now: Date? = nil) -> String? {
        TimeProvider.answer(for: text, now: now ?? winter, base: kolkata, locale: english)?.title
    }

    func testConvertsToNamedZone() throws {
        let conversion = try XCTUnwrap(TimeConverter.convert("5pm utc to ist", now: winter, base: kolkata))
        XCTAssertEqual(conversion.instant, utc("2026-12-08T17:00:00Z"))
        XCTAssertEqual(conversion.to.identifier, "Asia/Kolkata")
        XCTAssertFalse(conversion.toIsBase)
        XCTAssertEqual(title("5pm utc to ist"), "10:30 PM IST")
        XCTAssertEqual(title("5pm utc to est"), "12:00 PM EST")
        XCTAssertEqual(title("5 PM UTC in PST"), "9:00 AM PST")
        XCTAssertEqual(title("3pm ist in pst"), "1:30 AM PST")
        XCTAssertEqual(title("17:30 utc to tokyo"), "2:30 AM JST (+1 day)")
        XCTAssertEqual(title("1am ist to utc"), "7:30 PM UTC (-1 day)")
        XCTAssertEqual(title("noon new york to london"), "5:00 PM GMT")
        XCTAssertEqual(title("5pm utc+5:30 to utc"), "11:30 AM UTC")
        XCTAssertEqual(title("5pm london time to ist"), "10:30 PM IST")
    }

    func testBareTimeWithZoneUsesBaseZone() throws {
        let conversion = try XCTUnwrap(TimeConverter.convert("5pm utc", now: winter, base: kolkata))
        XCTAssertEqual(conversion.to.identifier, "Asia/Kolkata")
        XCTAssertTrue(conversion.toIsBase)
        XCTAssertEqual(title("5pm utc"), "10:30 PM IST")
        XCTAssertEqual(title("9:15 am pst"), "10:45 PM IST")
        XCTAssertNil(TimeConverter.convert("5pm ist", now: winter, base: kolkata))
    }

    func testTimeWithoutSourceZoneStartsFromBase() {
        XCTAssertEqual(title("5pm to utc"), "11:30 AM UTC")
    }

    func testDaylightSavingLabels() {
        XCTAssertEqual(title("5pm utc to est", now: summer), "1:00 PM EDT")
        XCTAssertEqual(title("5pm utc to london", now: summer), "6:00 PM BST")
    }

    func testCurrentTimeQueries() throws {
        let inTokyo = try XCTUnwrap(TimeConverter.convert("time in tokyo", now: winter, base: kolkata))
        XCTAssertEqual(inTokyo.instant, winter)
        XCTAssertEqual(inTokyo.to.identifier, "Asia/Tokyo")
        XCTAssertEqual(title("london time"), "11:00 AM GMT")
        XCTAssertEqual(title("now in nyc"), "6:00 AM EST")
    }

    func testRejectsNonTimeQueries() {
        for text in ["12 inr to euro", "100 euro to inr", "12usd to inr", "5 utc", "25:00 utc to ist", "13pm utc",
                     "5:75 utc to ist", "screen time", "5 km to mi", "12 in to cm", "safari", "now", "5pm", "5pm to"] {
            XCTAssertNil(TimeConverter.convert(text, now: winter, base: kolkata), text)
        }
        XCTAssertNotNil(TimeConverter.convert("5 utc to ist", now: winter, base: kolkata))
    }

    func testResolvesZoneNames() {
        XCTAssertEqual(TimeZoneResolver.zone(named: "IST")?.identifier, "Asia/Kolkata")
        XCTAssertEqual(TimeZoneResolver.zone(named: "los angeles")?.identifier, "America/Los_Angeles")
        XCTAssertEqual(TimeZoneResolver.zone(named: "Europe/Berlin")?.identifier, "Europe/Berlin")
        XCTAssertEqual(TimeZoneResolver.zone(named: "gmt-4")?.secondsFromGMT(), -4 * 3600)
        XCTAssertNil(TimeZoneResolver.zone(named: "utc+15"))
        XCTAssertNil(TimeZoneResolver.zone(named: "usd"))
        XCTAssertEqual(TimeZoneResolver.zone(named: "America/Los_Angeles")?.identifier, "America/Los_Angeles")
        XCTAssertEqual(TimeZoneResolver.zone(named: "eastern time")?.identifier, "America/New_York")
        XCTAssertEqual(TimeZoneResolver.offsetLabel(19_800), "UTC+5:30")
        XCTAssertEqual(TimeZoneResolver.offsetLabel(-14_400), "UTC-4")
    }

    func testCalculatorIgnoresTimeQueries() {
        XCTAssertNil(CalculatorProvider.answer(for: "5pm utc to ist"))
        XCTAssertNil(CalculatorProvider.answer(for: "days until dec 25"))
    }
}
