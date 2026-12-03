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
        XCTAssertEqual(snapshot.clipboardHistoryLimit, 200)
    }
}
