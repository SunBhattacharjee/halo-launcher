import XCTest
@testable import Halo

final class WeatherServiceTests: XCTestCase {
    private let london = WeatherLocation(query: "London", displayName: "London, England, United Kingdom", latitude: 51.5072, longitude: -0.1276)

    private func date(hour: Int, minute: Int = 0) -> (Date, Calendar) {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        let components = DateComponents(year: 2026, month: 12, day: 5, hour: hour, minute: minute)
        return (cal.date(from: components)!, cal)
    }

    func testMorningWindow() {
        let (early, cal) = date(hour: 4, minute: 59)
        let (start, _) = date(hour: 5, minute: 0)
        let (lateMorning, _) = date(hour: 11, minute: 59)
        let (noon, _) = date(hour: 12, minute: 0)

        XCTAssertFalse(WeatherService.isMorning(early, calendar: cal))
        XCTAssertTrue(WeatherService.isMorning(start, calendar: cal))
        XCTAssertTrue(WeatherService.isMorning(lateMorning, calendar: cal))
        XCTAssertFalse(WeatherService.isMorning(noon, calendar: cal))
    }

    func testShouldFetchRespectsMorningCooldownLocationAndSettings() {
        let (morning, cal) = date(hour: 8)
        let (afternoon, _) = date(hour: 15)
        let fresh = WeatherSnapshot(temperatureCelsius: 14, weatherCode: 0, fetchedAt: morning.addingTimeInterval(-3600), latitude: london.latitude, longitude: london.longitude)
        let stale = WeatherSnapshot(temperatureCelsius: 14, weatherCode: 0, fetchedAt: morning.addingTimeInterval(-4 * 3600), latitude: london.latitude, longitude: london.longitude)

        XCTAssertTrue(WeatherService.shouldFetch(style: .living, categories: [.greeting], location: london, snapshot: nil, now: morning, calendar: cal))
        XCTAssertFalse(WeatherService.shouldFetch(style: .living, categories: [.greeting], location: london, snapshot: fresh, now: morning, calendar: cal))
        XCTAssertTrue(WeatherService.shouldFetch(style: .living, categories: [.greeting], location: london, snapshot: stale, now: morning, calendar: cal))
        XCTAssertFalse(WeatherService.shouldFetch(style: .living, categories: [.greeting], location: london, snapshot: nil, now: afternoon, calendar: cal))
        XCTAssertFalse(WeatherService.shouldFetch(style: .classic, categories: [.greeting], location: london, snapshot: nil, now: morning, calendar: cal))
        XCTAssertFalse(WeatherService.shouldFetch(style: .living, categories: [.joke], location: london, snapshot: nil, now: morning, calendar: cal))
        XCTAssertFalse(WeatherService.shouldFetch(style: .living, categories: [.greeting], location: nil, snapshot: nil, now: morning, calendar: cal))
    }

    func testConditionMappingAndTemperatureFormatting() {
        XCTAssertEqual(WeatherService.conditionDescription(for: 0), "clear")
        XCTAssertEqual(WeatherService.conditionDescription(for: 2), "partly cloudy")
        XCTAssertEqual(WeatherService.conditionDescription(for: 3), "overcast")
        XCTAssertEqual(WeatherService.conditionDescription(for: 45), "foggy")
        XCTAssertEqual(WeatherService.conditionDescription(for: 53), "drizzling")
        XCTAssertEqual(WeatherService.conditionDescription(for: 63), "raining")
        XCTAssertEqual(WeatherService.conditionDescription(for: 73), "snowing")
        XCTAssertEqual(WeatherService.conditionDescription(for: 95), "stormy")

        XCTAssertEqual(TemperatureUnit.celsius.format(celsius: 20.4), "20°C")
        XCTAssertEqual(TemperatureUnit.fahrenheit.format(celsius: 20.0), "68°F")
    }

    func testDecodeForecastSample() throws {
        let json = """
        {
          "latitude": 51.51,
          "longitude": -0.13,
          "current": {
            "time": "2026-12-05T08:00",
            "interval": 900,
            "temperature_2m": 11.6,
            "weather_code": 45
          }
        }
        """
        let now = Date(timeIntervalSince1970: 1_796_457_600)
        let snapshot = try XCTUnwrap(WeatherService.decodeForecast(Data(json.utf8), location: london, now: now))
        XCTAssertEqual(snapshot.temperatureCelsius, 11.6, accuracy: 0.01)
        XCTAssertEqual(snapshot.weatherCode, 45)
        XCTAssertEqual(snapshot.fetchedAt, now)
    }

    func testDecodeGeocodingSampleDeduplicatesAdminName() throws {
        let json = """
        {
          "results": [
            {
              "name": "Berlin",
              "latitude": 52.52437,
              "longitude": 13.41053,
              "country": "Germany",
              "admin1": "Berlin"
            }
          ]
        }
        """
        let location = try XCTUnwrap(WeatherService.decodeGeocoding(Data(json.utf8), originalQuery: "10967"))
        XCTAssertEqual(location.query, "10967")
        XCTAssertEqual(location.displayName, "Berlin, Germany")
        XCTAssertEqual(location.latitude, 52.52437, accuracy: 0.0001)
    }

    func testDecodeNominatimResolvesSixDigitPINCode() throws {
        let json = """
        [
          {
            "lat": "28.6328027",
            "lon": "77.2197713",
            "display_name": "110001, New Delhi, Delhi, India",
            "address": {
              "postcode": "110001",
              "city": "New Delhi",
              "state": "Delhi",
              "country": "India"
            }
          }
        ]
        """
        let location = try XCTUnwrap(WeatherService.decodeNominatim(Data(json.utf8), originalQuery: "110001"))
        XCTAssertEqual(location.query, "110001")
        XCTAssertEqual(location.displayName, "New Delhi, Delhi, India")
        XCTAssertEqual(location.latitude, 28.6328, accuracy: 0.001)
        XCTAssertEqual(location.longitude, 77.2198, accuracy: 0.001)
    }

    func testParseDirectCoordinates() throws {
        let location = try XCTUnwrap(WeatherService.parseCoordinates("51.5072, -0.1276"))
        XCTAssertEqual(location.latitude, 51.5072, accuracy: 0.0001)
        XCTAssertEqual(location.longitude, -0.1276, accuracy: 0.0001)
        XCTAssertNil(WeatherService.parseCoordinates("999, -0.12"))
        XCTAssertNil(WeatherService.parseCoordinates("London"))
    }
}
