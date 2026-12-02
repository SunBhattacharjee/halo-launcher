import AppKit

final class ClipboardPaster {
    private let store: ClipboardStore
    private let monitor: ClipboardMonitor
    private let pasteboard = NSPasteboard.general

    init(store: ClipboardStore, monitor: ClipboardMonitor) {
        self.store = store
        self.monitor = monitor
    }

    var canAutoPaste: Bool {
        Permissions.isAccessibilityTrusted
    }

    func paste(_ item: ClipboardItem, plainText: Bool = false) {
        copy(item, plainText: plainText)
        sendPasteKeystroke()
    }

    func copy(_ item: ClipboardItem, plainText: Bool = false) {
        write(item, plainText: plainText)
        monitor.syncChangeCount()
        store.promote(id: item.id)
    }

    func paste(text: String) {
        copy(text: text)
        sendPasteKeystroke()
    }

    func copy(text: String) {
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        monitor.syncChangeCount()
    }

    private func sendPasteKeystroke() {
        guard canAutoPaste else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) {
            KeyboardEvents.paste()
        }
    }

    private func write(_ item: ClipboardItem, plainText: Bool) {
        pasteboard.clearContents()
        switch item.kind {
        case .text:
            let entry = NSPasteboardItem()
            if !plainText, let rtf = item.rtf {
                entry.setData(rtf, forType: .rtf)
            }
            entry.setString(item.text ?? "", forType: .string)
            pasteboard.writeObjects([entry])
        case .image:
            guard let name = item.imageName, let png = try? Data(contentsOf: store.imageURL(for: name)) else { return }
            let entry = NSPasteboardItem()
            entry.setData(png, forType: .png)
            if let tiff = NSBitmapImageRep(data: png)?.tiffRepresentation {
                entry.setData(tiff, forType: .tiff)
            }
            pasteboard.writeObjects([entry])
        case .files:
            let urls = (item.filePaths ?? []).map { NSURL(fileURLWithPath: $0) }
            pasteboard.writeObjects(urls)
        }
    }
}
