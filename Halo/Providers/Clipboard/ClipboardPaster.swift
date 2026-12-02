import AppKit

final class ClipboardPaster {
    private let store: ClipboardStore
    private let monitor: ClipboardMonitor
    private let pasteboard = NSPasteboard.general
    private var tiffProvider: TIFFDataProvider?
    private var promisedImage: (png: Data, changeCount: Int)?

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

    func resolvePromisedData() {
        guard let promised = promisedImage, pasteboard.changeCount == promised.changeCount,
              let tiff = NSBitmapImageRep(data: promised.png)?.tiffRepresentation else { return }
        let entry = NSPasteboardItem()
        entry.setData(promised.png, forType: .png)
        entry.setData(tiff, forType: .tiff)
        pasteboard.clearContents()
        pasteboard.writeObjects([entry])
        promisedImage = nil
        tiffProvider = nil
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
            let provider = TIFFDataProvider(png: png)
            tiffProvider = provider
            entry.setDataProvider(provider, forTypes: [.tiff])
            pasteboard.writeObjects([entry])
            promisedImage = (png, pasteboard.changeCount)
        case .files:
            let urls = (item.filePaths ?? []).map { NSURL(fileURLWithPath: $0) }
            pasteboard.writeObjects(urls)
        }
    }
}

final class TIFFDataProvider: NSObject, NSPasteboardItemDataProvider {
    private let png: Data

    init(png: Data) {
        self.png = png
    }

    func pasteboard(_ pasteboard: NSPasteboard?, item: NSPasteboardItem, provideDataForType type: NSPasteboard.PasteboardType) {
        guard type == .tiff, let tiff = NSBitmapImageRep(data: png)?.tiffRepresentation else { return }
        item.setData(tiff, forType: .tiff)
    }
}
