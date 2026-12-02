import XCTest
@testable import Halo

final class SystemCommandTests: XCTestCase {
    private func command(disruptive: Bool) -> SystemCommand {
        SystemCommand(id: "wifi-off", title: "Turn Wi-Fi Off", symbol: "wifi.slash", keywords: ["wifi off", "disable wifi"], disruptive: disruptive) {}
    }

    func testScatteredKeywordLettersDoNotMatch() {
        XCTAssertNil(command(disruptive: true).score(for: SearchKey.fold("saf")))
    }

    func testStrongMatchesAreUnaffected() throws {
        let score = try XCTUnwrap(command(disruptive: true).score(for: SearchKey.fold("turn wi")))
        XCTAssertGreaterThanOrEqual(score, SystemCommand.weakMatchThreshold)
    }

    func testDisruptiveWeakMatchesRankLower() throws {
        let calm = try XCTUnwrap(command(disruptive: false).score(for: SearchKey.fold("tnwf")))
        let disruptive = try XCTUnwrap(command(disruptive: true).score(for: SearchKey.fold("tnwf")))
        XCTAssertLessThan(disruptive, calm)
    }

    func testConfirmationImpliesDisruptive() {
        let command = SystemCommand(id: "shutdown", title: "Shut Down", symbol: "power", confirm: true) {}
        XCTAssertTrue(command.isDisruptive)
    }
}
