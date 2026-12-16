import Foundation
import CoreGraphics
import ImageIO

/// Present old shelf photos in the same orientation as new ones, preserving the printed caption.
enum StoredCupCard {
    static func presentationURL(for original: URL, cache: URL) -> URL {
        let result = cache.appendingPathComponent(original.lastPathComponent)
        if FileManager.default.fileExists(atPath: result.path) { return result }
        guard let source = CGImageSourceCreateWithURL(original as CFURL, nil),
              let card = CGImageSourceCreateImageAtIndex(source, 0, nil),
              card.width == 1200, card.height == 1420,
              let plate = card.cropping(to: CGRect(x: 60, y: 80, width: 1080, height: 1080)),
              let angle = handleAngle(in: plate), abs(angle) > .pi / 180 else { return original }
        guard let canvas = CGContext(data: nil, width: 1200, height: 1420, bitsPerComponent: 8,
                                     bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                     bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return original }
        canvas.draw(card, in: CGRect(x: 0, y: 0, width: 1200, height: 1420))
        let square = CGRect(x: 60, y: 260, width: 1080, height: 1080)
        canvas.clip(to: square)
        canvas.setFillColor(red: 24/255, green: 30/255, blue: 41/255, alpha: 1)
        canvas.fill(square)
        canvas.translateBy(x: square.midX, y: square.midY)
        canvas.rotate(by: angle)
        canvas.interpolationQuality = .high
        canvas.draw(plate, in: CGRect(x: -540, y: -540, width: 1080, height: 1080))
        guard let image = canvas.makeImage() else { return original }
        let data = NSMutableData()
        guard let writer = CGImageDestinationCreateWithData(data, "public.png" as CFString, 1, nil) else { return original }
        CGImageDestinationAddImage(writer, image, nil)
        guard CGImageDestinationFinalize(writer) else { return original }
        do {
            try FileManager.default.createDirectory(at: cache, withIntermediateDirectories: true)
            try (data as Data).write(to: result, options: .atomic)
            return result
        } catch { return original }
    }

    private static func handleAngle(in plate: CGImage) -> CGFloat? {
        // Between the outer rim and the tip of the handle only porcelain is bright.
        let side = 200
        var pixels = [UInt8](repeating: 0, count: side * side)
        return pixels.withUnsafeMutableBufferPointer { buffer in
            guard let context = CGContext(data: buffer.baseAddress, width: side, height: side,
                                          bitsPerComponent: 8, bytesPerRow: side,
                                          space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0) else { return nil }
            context.draw(plate, in: CGRect(x: 0, y: 0, width: side, height: side))
            var dx = 0.0, dy = 0.0, count = 0
            for y in 0..<side {
                for x in 0..<side where buffer[y * side + x] > 150 {
                    let u = Double(x) + 0.5 - 100, v = Double(y) + 0.5 - 100
                    guard (82 * 82 ... 89 * 89).contains(Int(u*u + v*v)) else { continue }
                    dx += u
                    dy += v
                    count += 1
                }
            }
            guard count > 12, hypot(dx, dy) > 75 * Double(count) else { return nil }
            return CGFloat(atan2(dy, dx))
        }
    }
}
