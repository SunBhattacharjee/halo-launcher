import AppKit
import SwiftUI

final class SearchFieldBridge {
    weak var field: NSTextField?

    func focus() {
        guard let field, let window = field.window else { return }
        window.makeFirstResponder(field)
        moveCaretToEnd()
    }

    var hasTextSelection: Bool {
        (field?.currentEditor()?.selectedRange.length ?? 0) > 0
    }

    func moveCaretToEnd() {
        guard let editor = field?.currentEditor() else { return }
        editor.selectedRange = NSRange(location: (editor.string as NSString).length, length: 0)
    }
}

struct SearchField: NSViewRepresentable {
    @ObservedObject var viewModel: SearchViewModel
    let bridge: SearchFieldBridge

    func makeCoordinator() -> Coordinator {
        Coordinator(viewModel: viewModel)
    }

    func makeNSView(context: Context) -> NSTextField {
        let field = Self.makeField(font: context.environment.themeStyle.fieldFont)
        field.placeholderString = effectivePlaceholder
        field.delegate = context.coordinator
        bridge.field = field
        return field
    }

    static func makeField(font: NSFont) -> NSTextField {
        let field = SearchTextField()
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.font = font
        field.cell?.usesSingleLineMode = false
        field.cell?.wraps = false
        field.cell?.isScrollable = true
        return field
    }

    func updateNSView(_ field: NSTextField, context: Context) {
        let font = context.environment.themeStyle.fieldFont
        if field.font != font {
            field.font = font
        }
        if field.stringValue != viewModel.query {
            field.stringValue = viewModel.query
            bridge.moveCaretToEnd()
        }
        let placeholder = effectivePlaceholder
        if field.placeholderString != placeholder {
            field.placeholderString = placeholder
        }
    }

    private var effectivePlaceholder: String {
        viewModel.usesOverlayPlaceholder ? "" : viewModel.placeholder
    }

    final class Coordinator: NSObject, NSTextFieldDelegate {
        private let viewModel: SearchViewModel

        init(viewModel: SearchViewModel) {
            self.viewModel = viewModel
        }

        func controlTextDidChange(_ notification: Notification) {
            guard let field = notification.object as? NSTextField else { return }
            viewModel.setQuery(field.stringValue)
        }

        func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
            switch commandSelector {
            case #selector(NSResponder.moveUp(_:)):
                viewModel.moveSelection(by: -1)
            case #selector(NSResponder.moveDown(_:)):
                viewModel.moveSelection(by: 1)
            case #selector(NSResponder.insertNewline(_:)):
                viewModel.activate()
            case #selector(NSResponder.cancelOperation(_:)):
                viewModel.cancel()
            case #selector(NSResponder.insertTab(_:)):
                viewModel.autocomplete()
            case #selector(NSResponder.insertNewlineIgnoringFieldEditor(_:)),
                 #selector(NSResponder.insertLineBreak(_:)),
                 #selector(NSResponder.insertParagraphSeparator(_:)):
                break
            default:
                return false
            }
            return true
        }
    }
}

final class SearchTextField: NSTextField {
    override class var cellClass: AnyClass? {
        get { SearchFieldCell.self }
        set {}
    }

    lazy var lineEditor: SingleLineFieldEditor = {
        let editor = SingleLineFieldEditor()
        editor.isFieldEditor = true
        editor.isRichText = false
        editor.importsGraphics = false
        editor.allowsUndo = true
        return editor
    }()
}

final class SearchFieldCell: NSTextFieldCell {
    override func fieldEditor(for controlView: NSView) -> NSTextView? {
        (controlView as? SearchTextField)?.lineEditor ?? super.fieldEditor(for: controlView)
    }
}

final class SingleLineFieldEditor: NSTextView {
    override func shouldChangeText(in range: NSRange, replacementString: String?) -> Bool {
        guard let replacementString, SearchFieldText.containsLineBreak(replacementString) else {
            return super.shouldChangeText(in: range, replacementString: replacementString)
        }
        let flattened = SearchFieldText.singleLine(replacementString)
        guard super.shouldChangeText(in: range, replacementString: flattened) else { return false }
        replaceCharacters(in: range, with: flattened)
        setSelectedRange(NSRange(location: range.location + (flattened as NSString).length, length: 0))
        didChangeText()
        return false
    }
}

enum SearchFieldText {
    static func containsLineBreak(_ text: String) -> Bool {
        text.unicodeScalars.contains(where: isLineBreak)
    }

    static func singleLine(_ text: String) -> String {
        guard containsLineBreak(text) else { return text }
        var scalars = String.UnicodeScalarView()
        for scalar in text.unicodeScalars {
            scalars.append(isLineBreak(scalar) ? " " : scalar)
        }
        return String(scalars)
    }

    private static func isLineBreak(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar {
        case "\n", "\r", "\u{0B}", "\u{0C}", "\u{85}", "\u{2028}", "\u{2029}": true
        default: false
        }
    }
}
