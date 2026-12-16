import Foundation
import AVFoundation
import CoreVideo
import ImageIO
import Metal

extension CupRecording {
    // Longer takes keep their original timing at a lower frame rate.
    func writeGIF(to url: URL, look overrideLook: LatteFluidEngine.CupLook? = nil) throws {
        guard let device = MTLCreateSystemDefaultDevice(), let player = CupPlayback(self, device: device)
        else { throw CocoaError(.featureUnsupported) }
        let seconds = steps.reduce(0) { $0 + Double($1.dt) }
        let intervals = max(1, min(480, Int(ceil(seconds * 12))))
        let delta = seconds / Double(intervals)
        var options = LatteFluidEngine.RenderOptions()
        options.cupRotation = LatteFluidEngine.servingRotation
        options.stageScale = 0.84
        options.look = overrideLook ?? look ?? .classic
        guard let writer = CGImageDestinationCreateWithURL(url as CFURL, "com.compuserve.gif" as CFString,
                                                          intervals + 1, nil) else { throw CocoaError(.fileWriteUnknown) }
        CGImageDestinationSetProperties(writer, [kCGImagePropertyGIFDictionary:
                                                [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
        do {
            for frame in 0...intervals {
                try Task.checkCancellation()
                try autoreleasepool {
                    if frame > 0 { player.advance(by: delta) }
                    guard let image = player.engine.snapshotImage(size: 480, options: options)
                    else { throw CocoaError(.fileWriteUnknown) }
                    // GIF delays have centisecond precision. Round endpoints, not each interval independently.
                    let cs = ((Double(frame+1)*delta*100).rounded() - (Double(frame)*delta*100).rounded()) / 100
                    let hold = frame == intervals ? 1.0 : max(0.02, cs)
                    CGImageDestinationAddImage(writer, image, [kCGImagePropertyGIFDictionary:
                                              [kCGImagePropertyGIFDelayTime: hold]] as CFDictionary)
                }
            }
            guard CGImageDestinationFinalize(writer) else { throw CocoaError(.fileWriteUnknown) }
        } catch {
            try? FileManager.default.removeItem(at: url)
            throw error
        }
    }

    /// Exports a standard H.264 square MP4 video of the full pour directly from the Metal solver.
    func writeMP4(to url: URL, size: Int = 720, fps: Int = 30, look overrideLook: LatteFluidEngine.CupLook? = nil) throws {
        guard let device = MTLCreateSystemDefaultDevice(), let player = CupPlayback(self, device: device)
        else { throw CocoaError(.featureUnsupported) }
        try? FileManager.default.removeItem(at: url)

        let writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
        let videoSettings: [String: Any] = [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: size,
            AVVideoHeightKey: size,
            AVVideoCompressionPropertiesKey: [
                AVVideoAverageBitRateKey: 4_500_000,
                AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel
            ]
        ]
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: videoSettings)
        input.expectsMediaDataInRealTime = false
        let attrs: [String: Any] = [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: size,
            kCVPixelBufferHeightKey as String: size,
            kCVPixelBufferCGImageCompatibilityKey as String: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey as String: true
        ]
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: attrs)
        guard writer.canAdd(input) else { throw CocoaError(.fileWriteUnknown) }
        writer.add(input)
        writer.shouldOptimizeForNetworkUse = true
        guard writer.startWriting() else { throw writer.error ?? CocoaError(.fileWriteUnknown) }
        writer.startSession(atSourceTime: .zero)

        let seconds = max(0.2, steps.reduce(0) { $0 + Double($1.dt) })
        let holdSeconds = 1.1
        let pourFrames = max(1, min(1800, Int(ceil(seconds * Double(fps)))))
        let holdFrames = Int(ceil(holdSeconds * Double(fps)))
        let delta = seconds / Double(pourFrames)

        var options = LatteFluidEngine.RenderOptions()
        options.cupRotation = LatteFluidEngine.servingRotation
        options.stageScale = 0.84
        options.look = overrideLook ?? look ?? .classic

        let cs = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue

        func appendFrame(_ cgImage: CGImage, index: Int) throws {
            while !input.isReadyForMoreMediaData {
                try Task.checkCancellation()
                Thread.sleep(forTimeInterval: 0.002)
            }
            var pixelBuffer: CVPixelBuffer?
            guard let pool = adaptor.pixelBufferPool,
                  CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, pool, &pixelBuffer) == kCVReturnSuccess,
                  let pb = pixelBuffer else { throw CocoaError(.fileWriteUnknown) }
            CVPixelBufferLockBaseAddress(pb, [])
            defer { CVPixelBufferUnlockBaseAddress(pb, []) }
            guard let base = CVPixelBufferGetBaseAddress(pb),
                  let ctx = CGContext(data: base, width: size, height: size, bitsPerComponent: 8,
                                      bytesPerRow: CVPixelBufferGetBytesPerRow(pb), space: cs,
                                      bitmapInfo: bitmapInfo) else { throw CocoaError(.fileWriteUnknown) }
            ctx.interpolationQuality = .high
            ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: size, height: size))
            let pts = CMTime(value: CMTimeValue(index), timescale: CMTimeScale(fps))
            guard adaptor.append(pb, withPresentationTime: pts) else {
                throw writer.error ?? CocoaError(.fileWriteUnknown)
            }
        }

        do {
            var lastImage: CGImage?
            for frame in 0...pourFrames {
                try Task.checkCancellation()
                try autoreleasepool {
                    if frame > 0 { player.advance(by: delta) }
                    guard let img = player.engine.snapshotImage(size: size, options: options)
                    else { throw CocoaError(.fileWriteUnknown) }
                    lastImage = img
                    try appendFrame(img, index: frame)
                }
            }
            if let final = lastImage {
                for h in 1...holdFrames {
                    try Task.checkCancellation()
                    try appendFrame(final, index: pourFrames + h)
                }
            }
            input.markAsFinished()
            let sem = DispatchSemaphore(value: 0)
            writer.finishWriting { sem.signal() }
            sem.wait()
            if writer.status != .completed {
                throw writer.error ?? CocoaError(.fileWriteUnknown)
            }
        } catch {
            writer.cancelWriting()
            try? FileManager.default.removeItem(at: url)
            throw error
        }
    }
}
