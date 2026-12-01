import AppKit
import ImageIO

final class IconCache {
    static let shared = IconCache()

    private let icons = NSCache<NSString, NSImage>()
    private let thumbnails = NSCache<NSString, NSImage>()

    private init() {
        icons.countLimit = 2000
        thumbnails.countLimit = 300
    }

    func icon(forPath path: String) -> NSImage {
        if let cached = icons.object(forKey: path as NSString) { return cached }
        let image = loadIcon(path)
        icons.setObject(image, forKey: path as NSString)
        return image
    }

    func preload(paths: [String]) {
        for path in paths where icons.object(forKey: path as NSString) == nil {
            icons.setObject(loadIcon(path), forKey: path as NSString)
        }
    }

    func thumbnail(for url: URL) -> NSImage {
        let key = url.path as NSString
        if let cached = thumbnails.object(forKey: key) { return cached }
        let image = Self.makeThumbnail(url, maxPixel: 96) ?? NSImage()
        thumbnails.setObject(image, forKey: key)
        return image
    }

    private func loadIcon(_ path: String) -> NSImage {
        let image = NSWorkspace.shared.icon(forFile: path)
        image.size = NSSize(width: 32, height: 32)
        return image
    }

    private static func makeThumbnail(_ url: URL, maxPixel: Int) -> NSImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel,
            kCGImageSourceCreateThumbnailWithTransform: true
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return NSImage(cgImage: image, size: NSSize(width: image.width, height: image.height))
    }
}
