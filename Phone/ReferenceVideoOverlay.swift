import SwiftUI
import AVFoundation
import CoreTransferable
import UniformTypeIdentifiers

struct ReferenceVideoTransferable: Transferable {
    let url: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie) { movie in
            SentTransferredFile(movie.url)
        } importing: { received in
            let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("SwayReferenceVideo", isDirectory: true)
            try FileManager.default.createDirectory(at: caches, withIntermediateDirectories: true)
            let ext = received.file.pathExtension.isEmpty ? "mp4" : received.file.pathExtension
            let dest = caches.appendingPathComponent("ref-\(UUID().uuidString).\(ext)")
            try? FileManager.default.removeItem(at: dest)
            try FileManager.default.copyItem(at: received.file, to: dest)
            return Self(url: dest)
        }
    }
}

/// GPU-composited muted looping video overlay placed over the live cup for tracing real barista videos.
struct ReferenceVideoOverlay: View {
    let url: URL
    let opacity: Double
    let speed: Double
    let startTime: Double
    let scale: Double
    let offsetX: Double
    let offsetY: Double
    let rotationDegrees: Double
    let clipToCup: Bool
    let isPlaying: Bool

    var body: some View {
        GeometryReader { geo in
            let isPortrait = geo.size.height >= geo.size.width
            let stageScale: CGFloat = isPortrait ? 0.95 : 0.92
            let cupDiameter = min(geo.size.width, geo.size.height) * stageScale * CGFloat(LatteFluidEngine.fullLiquidRadius * 2.0)

            LoopingVideoPlayerView(
                url: url,
                speed: speed,
                startTime: startTime,
                isPlaying: isPlaying
            )
            .scaleEffect(scale)
            .rotationEffect(.degrees(rotationDegrees))
            .offset(x: offsetX, y: offsetY)
            .frame(width: clipToCup ? cupDiameter : geo.size.width,
                   height: clipToCup ? cupDiameter : geo.size.height)
            .clipShape(clipToCup ? AnyShape(Circle()) : AnyShape(Rectangle()))
            .opacity(opacity)
            .position(x: geo.size.width * 0.5, y: geo.size.height * 0.5)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct LoopingVideoPlayerView: UIViewRepresentable {
    let url: URL
    let speed: Double
    let startTime: Double
    let isPlaying: Bool

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> PlayerHostView {
        let view = PlayerHostView()
        context.coordinator.configure(view: view, url: url, speed: speed, startTime: startTime, isPlaying: isPlaying)
        return view
    }

    func updateUIView(_ uiView: PlayerHostView, context: Context) {
        context.coordinator.configure(view: uiView, url: url, speed: speed, startTime: startTime, isPlaying: isPlaying)
    }

    final class PlayerHostView: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }
        var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
    }

    final class Coordinator {
        private var player: AVPlayer?
        private var currentURL: URL?
        private var currentStart: Double = 0
        private var endObserver: NSObjectProtocol?

        func configure(view: PlayerHostView, url: URL, speed: Double, startTime: Double, isPlaying: Bool) {
            if currentURL != url {
                if let obs = endObserver { NotificationCenter.default.removeObserver(obs) }
                let item = AVPlayerItem(url: url)
                let p = AVPlayer(playerItem: item)
                p.isMuted = true
                p.actionAtItemEnd = .none
                view.playerLayer.player = p
                view.playerLayer.videoGravity = .resizeAspectFill
                endObserver = NotificationCenter.default.addObserver(
                    forName: .AVPlayerItemDidPlayToEndTime,
                    object: item,
                    queue: .main
                ) { [weak self, weak p] _ in
                    guard let self, let p else { return }
                    let target = CMTime(seconds: max(0, self.currentStart), preferredTimescale: 600)
                    p.seek(to: target, toleranceBefore: .zero, toleranceAfter: .zero) { _ in
                        if p.rate > 0 { p.play() }
                    }
                }
                player = p
                currentURL = url
                currentStart = startTime
                if startTime > 0.01 {
                    p.seek(to: CMTime(seconds: startTime, preferredTimescale: 600))
                }
            } else if abs(currentStart - startTime) > 0.05 {
                currentStart = startTime
                player?.seek(to: CMTime(seconds: max(0, startTime), preferredTimescale: 600),
                             toleranceBefore: .zero, toleranceAfter: .zero)
            }

            if isPlaying {
                let targetRate = Float(max(0.1, min(2.0, speed)))
                if abs((player?.rate ?? 0) - targetRate) > 0.01 {
                    player?.rate = targetRate
                }
            } else {
                if (player?.rate ?? 0) != 0 {
                    player?.pause()
                }
            }
        }

        deinit {
            if let obs = endObserver { NotificationCenter.default.removeObserver(obs) }
            player?.pause()
        }
    }
}
