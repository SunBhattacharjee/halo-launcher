import XCTest
@testable import Halo

final class SearchViewModelTests: XCTestCase {
    private func makeViewModel(_ items: [ResultItem]) -> SearchViewModel {
        let usage = UsageStore()
        let engine = QueryEngine(providers: [StubSyncProvider(items: items)], asyncProviders: [], usage: usage)
        let viewModel = SearchViewModel(engine: engine, usage: usage, weatherService: WeatherService(loadCached: false))
        viewModel.setQuery("shut")
        return viewModel
    }

    func testEscapeClearsPendingConfirmationBeforeQuery() {
        let viewModel = makeViewModel([TestItems.item("shutdown", primary: "Run", confirm: true)])
        var dismissed: DismissReason?
        viewModel.onDismiss = { dismissed = $0 }

        viewModel.activate()
        XCTAssertEqual(viewModel.confirmingID, "shutdown")

        viewModel.cancel()
        XCTAssertNil(viewModel.confirmingID)
        XCTAssertEqual(viewModel.query, "shut", "Esc only backs out of the confirmation")

        viewModel.cancel()
        XCTAssertEqual(viewModel.query, "")
        viewModel.cancel()
        XCTAssertEqual(dismissed, .cancelled)
    }

    func testCopyUsesCopyTextAndDismisses() {
        let viewModel = makeViewModel([TestItems.item("calc", copyText: "42")])
        var copied: [String] = []
        var dismissed: DismissReason?
        viewModel.onCopyText = { copied.append($0) }
        viewModel.onDismiss = { dismissed = $0 }

        XCTAssertTrue(viewModel.copySelected())
        XCTAssertEqual(copied, ["42"])
        XCTAssertEqual(dismissed, .performedAction)
    }

    func testCopyPrefersCustomCopyAction() {
        var custom = 0
        let viewModel = makeViewModel([TestItems.item("clip", copyText: "x", copyAction: { custom += 1 })])
        var copied: [String] = []
        viewModel.onCopyText = { copied.append($0) }

        XCTAssertTrue(viewModel.copySelected())
        XCTAssertEqual(custom, 1)
        XCTAssertTrue(copied.isEmpty)
    }

    func testCopyWithoutValueIsIgnored() {
        let viewModel = makeViewModel([TestItems.item("cmd")])
        var dismissed: DismissReason?
        viewModel.onCopyText = { _ in XCTFail("nothing to copy") }
        viewModel.onDismiss = { dismissed = $0 }

        XCTAssertFalse(viewModel.copySelected())
        XCTAssertNil(dismissed)
    }

    func testTogglePinRunsPinActionAndKeepsPanelOpen() {
        var pins = 0
        let viewModel = makeViewModel([TestItems.item("clip", pinAction: { pins += 1 })])
        var dismissed: DismissReason?
        viewModel.onDismiss = { dismissed = $0 }

        XCTAssertTrue(viewModel.togglePinSelected())
        XCTAssertEqual(pins, 1)
        XCTAssertNil(dismissed)
        XCTAssertEqual(viewModel.selectedItem?.id, "clip")
    }

    func testTogglePinWithoutPinActionIsIgnored() {
        let viewModel = makeViewModel([TestItems.item("app")])
        XCTAssertFalse(viewModel.togglePinSelected())
    }

    func testCommandHeldStateResetsOnShow() {
        let viewModel = makeViewModel([TestItems.item("app")])
        viewModel.setCommandHeld(true)
        XCTAssertTrue(viewModel.isCommandHeld)
        viewModel.reset(mode: .clipboard)
        XCTAssertFalse(viewModel.isCommandHeld)
        viewModel.reset(mode: .clipboard, commandHeld: true)
        XCTAssertTrue(viewModel.isCommandHeld)
    }
}
