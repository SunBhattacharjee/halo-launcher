import XCTest
@testable import Halo

final class SettingsBackupTests: XCTestCase {
    func testOldBackupWithoutFileSearchFieldsStillDecodes() throws {
        let json = """
        {
          "launcherHotkey": {"keyCode": 49, "modifiers": 2048},
          "clipboardHotkey": {"keyCode": 8, "modifiers": 2304},
          "contextHotkey": {"keyCode": 49, "modifiers": 6144},
          "clipboardEnabled": true,
          "clipboardHistoryLimit": 200,
          "ignoredClipboardApps": [],
          "webSearchEngines": []
        }
        """
        let snapshot = try JSONDecoder().decode(PreferencesSnapshot.self, from: Data(json.utf8))
        XCTAssertNil(snapshot.fileSearchEnabled)
        XCTAssertNil(snapshot.fileSearchFolders)
        XCTAssertNil(snapshot.keywordOverrides)
        XCTAssertNil(snapshot.placeholderStyle)
        XCTAssertNil(snapshot.placeholderCategories)
        XCTAssertNil(snapshot.weatherLocation)
        XCTAssertNil(snapshot.weatherUnit)
        XCTAssertNil(snapshot.panelAnimationsEnabled)
        XCTAssertEqual(snapshot.clipboardHistoryLimit, 200)
    }

    func testAppearanceFieldsRoundTrip() throws {
        let original = PreferencesSnapshot(
            launcherHotkey: .optionSpace,
            clipboardHotkey: .optionCommandC,
            contextHotkey: .controlOptionSpace,
            clipboardEnabled: true,
            clipboardHistoryLimit: 200,
            ignoredClipboardApps: [],
            webSearchEngines: [],
            fileSearchEnabled: true,
            fileSearchFolders: [],
            keywordOverrides: [:],
            placeholderStyle: .living,
            placeholderCategories: [.greeting, .movieQuote],
            weatherLocation: WeatherLocation(query: "London", displayName: "London, England, United Kingdom", latitude: 51.5072, longitude: -0.1276),
            weatherUnit: .celsius,
            panelAnimationsEnabled: true
        )
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(PreferencesSnapshot.self, from: data)
        XCTAssertEqual(decoded.placeholderStyle, .living)
        XCTAssertEqual(decoded.placeholderCategories, [.greeting, .movieQuote])
        XCTAssertEqual(decoded.weatherLocation, original.weatherLocation)
        XCTAssertEqual(decoded.weatherUnit, .celsius)
        XCTAssertEqual(decoded.panelAnimationsEnabled, true)
    }
}
