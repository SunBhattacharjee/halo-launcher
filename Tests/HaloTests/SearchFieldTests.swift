import AppKit
import XCTest
@testable import Halo

final class SearchFieldTests: XCTestCase {
    func testLineBreaksBecomeSpacesAndKeepLength() {
        XCTAssertEqual(SearchFieldText.singleLine("a\nb"), "a b")
        XCTAssertEqual(SearchFieldText.singleLine("a\r\nb\u{2028}c"), "a  b c")
        XCTAssertEqual(SearchFieldText.singleLine("tab\tstays"), "tab\tstays")
        XCTAssertEqual(SearchFieldText.singleLine("plain"), "plain")
        let mixed = "x\r\ny\nz"
        XCTAssertEqual((SearchFieldText.singleLine(mixed) as NSString).length, (mixed as NSString).length)
    }

    @MainActor
    func testPlaceholderAndUnfocusedTextSitOnTheTypingLine() throws {
        _ = NSApplication.shared
        BundledFonts.register(directory: ThemeTests.repoFontsDirectory)
        let fonts = [ThemeStyle.spotlight.fieldFont, ThemeStyle.makeMono().fieldFont, NSFont(name: "Menlo-Regular", size: 19)].compactMap { $0 }
        for font in fonts {
            let typed = try inkBounds(font: font, text: "Search Clipboard", placeholder: "", focus: true)
            let placeholder = try inkBounds(font: font, text: "", placeholder: "Search Clipboard", focus: true)
            let unfocused = try inkBounds(font: font, text: "Search Clipboard", placeholder: "", focus: false)
            XCTAssertEqual(placeholder.top, typed.top, accuracy: 1, "placeholder top for \(font.fontName)")
            XCTAssertEqual(placeholder.bottom, typed.bottom, accuracy: 1, "placeholder bottom for \(font.fontName)")
            XCTAssertEqual(unfocused.top, typed.top, accuracy: 1, "unfocused top for \(font.fontName)")
            XCTAssertEqual(unfocused.bottom, typed.bottom, accuracy: 1, "unfocused bottom for \(font.fontName)")
        }
    }

    @MainActor
    func testPastedLineBreaksAreFlattened() throws {
        _ = NSApplication.shared
        let usage = UsageStore()
        let engine = QueryEngine(providers: [], asyncProviders: [], usage: usage)
        let viewModel = SearchViewModel(engine: engine, usage: usage, weatherService: WeatherService(loadCached: false))
        let field = SearchField.makeField(font: .systemFont(ofSize: 22))
        let coordinator = SearchField.Coordinator(viewModel: viewModel)
        field.delegate = coordinator
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 300, height: 60), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        field.frame = NSRect(x: 0, y: 0, width: 280, height: 26)
        window.contentView?.addSubview(field)
        window.makeFirstResponder(field)
        let editor = try XCTUnwrap(field.currentEditor() as? SingleLineFieldEditor)
        XCTAssertTrue(field.cell is SearchFieldCell)
        editor.insertText("first\nsecond", replacementRange: editor.selectedRange())
        XCTAssertEqual(field.stringValue, "first second")
        XCTAssertEqual(viewModel.query, "first second")
        XCTAssertEqual(editor.selectedRange().location, 12)
        editor.undoManager?.undo()
        XCTAssertEqual(field.stringValue, "")
        editor.undoManager?.redo()
        XCTAssertEqual(field.stringValue, "first second")
        editor.doCommand(by: #selector(NSResponder.insertNewlineIgnoringFieldEditor(_:)))
        XCTAssertEqual(field.stringValue, "first second")
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString("a\r\nb", forType: .string)
        editor.paste(nil)
        XCTAssertEqual(field.stringValue, "first seconda  b")
        XCTAssertEqual(viewModel.query, "first seconda  b")
        XCTAssertFalse(editor.isRichText)
        editor.insertText(String(repeating: "long ", count: 80), replacementRange: editor.selectedRange())
        XCTAssertEqual(field.stringValue.count, 16 + 400)
        RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        XCTAssertGreaterThan(editor.visibleRect.minX, 0)
        window.close()
    }

    @MainActor
    private func inkBounds(font: NSFont, text: String, placeholder: String, focus: Bool) throws -> (top: Double, bottom: Double) {
        let field = SearchField.makeField(font: font)
        field.placeholderAttributedString = NSAttributedString(
            string: placeholder,
            attributes: [.font: font, .foregroundColor: NSColor.black]
        )
        field.stringValue = text
        let height = field.intrinsicContentSize.height
        let container = NSView(frame: NSRect(x: 0, y: 0, width: 300, height: 60))
        field.frame = NSRect(x: 10, y: (60 - height) / 2, width: 280, height: height)
        container.addSubview(field)
        let window = NSWindow(contentRect: container.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: .aqua)
        window.contentView = container
        if focus {
            window.makeFirstResponder(field)
            field.currentEditor()?.selectedRange = NSRange(location: (text as NSString).length, length: 0)
        }
        RunLoop.current.run(until: Date().addingTimeInterval(0.15))
        let rep = try XCTUnwrap(container.bitmapImageRepForCachingDisplay(in: container.bounds))
        container.cacheDisplay(in: container.bounds, to: rep)
        window.close()
        var top = Int.max
        var bottom = -1
        for y in 0..<rep.pixelsHigh {
            for x in (rep.pixelsWide / 10)..<rep.pixelsWide {
                guard let color = rep.colorAt(x: x, y: y), color.alphaComponent > 0.3 else { continue }
                top = min(top, y)
                bottom = max(bottom, y)
            }
        }
        XCTAssertLessThan(top, Int.max, "no text drawn for \(font.fontName)")
        let scale = Double(rep.pixelsHigh) / 60
        return (Double(top) / scale, Double(bottom) / scale)
    }
}
