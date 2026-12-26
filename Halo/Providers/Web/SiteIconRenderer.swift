import Foundation
import ImageIO
import UniformTypeIdentifiers

enum SiteIconRenderer {
    static let pixelSize = 128
    static let sharpEnough = 48
    private static let maxSourcePixels = 4096

    static func decode(_ data: Data) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let sizes = (0..<CGImageSourceGetCount(source)).compactMap { index -> (index: Int, width: Int)? in
            guard let properties = CGImageSourceCopyPropertiesAtIndex(source, index, nil) as? [CFString: Any],
                  let width = properties[kCGImagePropertyPixelWidth] as? Int,
                  let height = properties[kCGImagePropertyPixelHeight] as? Int,
                  (8...maxSourcePixels).contains(width), (8...maxSourcePixels).contains(height) else { return nil }
            return (index, width)
        }
        guard let best = sizes.max(by: { $0.width < $1.width }) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, best.index, nil)
    }

    static func tile(_ image: CGImage) -> Data? {
        guard let context = makeContext() else { return nil }
        let full = CGRect(x: 0, y: 0, width: pixelSize, height: pixelSize)
        if image.width == image.height && hasOpaqueCorners(image) {
            context.draw(image, in: full)
        } else {
            let shade: CGFloat = isLight(image) ? 0.13 : 1
            context.setFillColor(CGColor(srgbRed: shade, green: shade, blue: shade, alpha: 1))
            context.fill(full)
            context.draw(image, in: fit(image, in: full.insetBy(dx: 16, dy: 16)))
        }
        return context.makeImage().flatMap(png)
    }

    static func hasOpaqueCorners(_ image: CGImage) -> Bool {
        guard let context = makeContext(drawing: image), let data = context.data else { return false }
        let near = 2, far = pixelSize - 3
        return [(near, near), (far, near), (near, far), (far, far)].allSatisfy { x, y in
            data.load(fromByteOffset: y * context.bytesPerRow + x * 4 + 3, as: UInt8.self) > 250
        }
    }

    static func isLight(_ image: CGImage) -> Bool {
        guard let context = makeContext(drawing: image), let data = context.data else { return false }
        var alpha = 0.0
        var luminance = 0.0
        for y in 0..<pixelSize {
            for x in 0..<pixelSize {
                let pixel = data.advanced(by: y * context.bytesPerRow + x * 4).assumingMemoryBound(to: UInt8.self)
                luminance += 0.2126 * Double(pixel[0]) + 0.7152 * Double(pixel[1]) + 0.0722 * Double(pixel[2])
                alpha += Double(pixel[3])
            }
        }
        return alpha > 0 && luminance / alpha > 0.9
    }

    private static func makeContext(drawing image: CGImage) -> CGContext? {
        let context = makeContext()
        context?.draw(image, in: CGRect(x: 0, y: 0, width: pixelSize, height: pixelSize))
        return context
    }

    private static func fit(_ image: CGImage, in rect: CGRect) -> CGRect {
        let scale = min(rect.width / CGFloat(image.width), rect.height / CGFloat(image.height))
        let size = CGSize(width: CGFloat(image.width) * scale, height: CGFloat(image.height) * scale)
        return CGRect(x: rect.midX - size.width / 2, y: rect.midY - size.height / 2, width: size.width, height: size.height)
    }

    private static func makeContext() -> CGContext? {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        let context = CGContext(
            data: nil, width: pixelSize, height: pixelSize, bitsPerComponent: 8, bytesPerRow: 0,
            space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )
        context?.interpolationQuality = .high
        return context
    }

    private static func png(_ image: CGImage) -> Data? {
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(destination, image, nil)
        return CGImageDestinationFinalize(destination) ? data as Data : nil
    }
}
