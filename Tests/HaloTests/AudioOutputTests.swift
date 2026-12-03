import XCTest
@testable import Halo

final class AudioOutputTests: XCTestCase {
    private let speakers = AudioDevice(id: 1, uid: "speakers", name: "MacBook Air Speakers", transport: .builtIn)
    private let airpods = AudioDevice(id: 2, uid: "airpods", name: "Sun's AirPods Pro", transport: .bluetooth)
    private let display = AudioDevice(id: 3, uid: "display", name: "LG UltraFine", transport: .display)

    func testEmptyFilterListsCurrentFirstThenAlphabetical() {
        let ranked = AudioOutputProvider.rank([speakers, airpods, display], current: 3, term: [])
        XCTAssertEqual(ranked.map(\.device.uid), ["display", "speakers", "airpods"])
    }

    func testFilterMatchesByName() {
        let ranked = AudioOutputProvider.rank([speakers, airpods, display], current: 1, term: SearchKey.fold("air"))
        XCTAssertEqual(ranked.first?.device.uid, "airpods")
        XCTAssertFalse(ranked.contains { $0.device.uid == "display" })
    }

    func testAirPodsGetTheirOwnIcon() {
        XCTAssertEqual(airpods.symbol, "airpodspro")
        XCTAssertEqual(speakers.symbol, "speaker.wave.2")
    }
}
