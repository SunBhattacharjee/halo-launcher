import AppKit
import SwiftUI

final class SearchFieldBridge {
    weak var field: NSTextField?

    func focus() {
        guard let field, let window = field.window else { return }
        window.makeFirstResponder(field)
        moveCaretToEnd()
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
        let field = NSTextField()
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.font = context.environment.themeStyle.fieldFont
        field.placeholderString = effectivePlaceholder
        field.cell?.usesSingleLineMode = true
        field.cell?.wraps = false
        field.cell?.isScrollable = true
        field.delegate = context.coordinator
        bridge.field = field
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
            default:
                return false
            }
            return true
        }
    }
}
