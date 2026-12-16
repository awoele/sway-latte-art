import SwiftUI
import MetalKit

struct WorkPourReplay: View {
    let workID: String
    let title: String
    let excerpt: CupRecording?
    let startTime: Double
    let strokeSelection: ClosedRange<Int>?
    let practiceVersion: Bool
    @Environment(\.scenePhase) private var scenePhase
    @State private var playing = false
    @State private var finished = false
    @State private var revision = 0
    @State private var unavailable = false
    @State private var guide = true
    @AppStorage("sway.pourMarkerStyle") private var markerStyleRaw = 0
    @State private var speed = 1.0
    @State private var cue = StrokeCue()

    init(workID: String, title: String, excerpt: CupRecording? = nil, startTime: Double = 0,
         strokeSelection: ClosedRange<Int>? = nil, practiceVersion: Bool = false) {
        self.workID = workID
        self.title = title
        self.excerpt = excerpt
        self.startTime = startTime
        self.strokeSelection = strokeSelection
        self.practiceVersion = PracticeReferenceAssets.supports(workID) && (practiceVersion || strokeSelection != nil)
        _speed = State(initialValue: strokeSelection == nil ? 1.0 : 0.5)
    }

    var body: some View {
        GeometryReader { geometry in
            if unavailable {
                ContentUnavailableView("这杯的回放暂不可用", systemImage: "cup.and.saucer")
            } else {
                let wide = geometry.size.width > geometry.size.height
                let layout = wide ? AnyLayout(HStackLayout(spacing: 16)) : AnyLayout(VStackLayout(spacing: 12))
                layout {
                    WorkSurface(id: workID, practiceVersion: practiceVersion, excerpt: excerpt, strokeSelection: strokeSelection, startTime: startTime, running: playing && scenePhase == .active, revision: revision,
                                guide: guide, markerStyle: PourMarkerStyle(rawValue: markerStyleRaw) ?? .pointer, speed: speed, onCue: { cue = $0 },
                                onEnd: { finished = true; playing = false },
                                onUnavailable: { unavailable = true })
                        .aspectRatio(1, contentMode: .fit)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(title + "杯面")
                        .accessibilityIdentifier("workReplaySurface")
                    VStack(spacing: 12) {
                        if practiceVersion, excerpt == nil {
                            Text("练习版 · 保留前笔底图，图鉴整杯原作不变")
                                .font(.caption).foregroundStyle(StudioTheme.amber)
                        }
                        VStack(spacing: 3) {
                            Text(cue.label).font(.headline)
                            Text("壶高 \(cue.height)%　流量 \(cue.flow)%")
                                .font(.subheadline.monospacedDigit()).foregroundStyle(StudioTheme.muted)
                        }
                        .opacity(guide ? 1 : 0)
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("workReplayCue")
                        .accessibilityHidden(!guide)
                        Toggle("落点提示", isOn: $guide)
                            .accessibilityIdentifier("workReplayGuide")
                        Picker("回放速度", selection: $speed) {
                            Text("¼ 速").tag(0.25)
                            Text("半速").tag(0.5)
                            Text("原速").tag(1.0)
                        }
                        .pickerStyle(.segmented)
                        Button {
                            if finished { revision += 1; finished = false; cue = StrokeCue() }
                            playing.toggle()
                        } label: {
                            Label(finished ? "再倒一次" : (playing ? "暂停" : "播放这杯"), systemImage: playing ? "pause.fill" : "play.fill")
                                .padding(.horizontal, 24).frame(minHeight: 44)
                                .background(StudioTheme.glass, in: Capsule())
                        }
                        .accessibilityIdentifier("workReplayPlay")
                        .accessibilityValue(finished ? "已倒完" : (playing ? "播放中" : "暂停"))
                    }
                    .padding(.horizontal, 22)
                    .frame(maxWidth: 440)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .foregroundStyle(StudioTheme.cream)
        .background(StudioTheme.slate)
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear { playing = false }
    }
}

private struct StrokeCue: Equatable {
    var label = "准备落壶"
    var height = 0, flow = 0
}

private struct WorkSurface: UIViewRepresentable {
    let id: String
    let practiceVersion: Bool
    let excerpt: CupRecording?
    let strokeSelection: ClosedRange<Int>?
    let startTime: Double
    let running: Bool
    let revision: Int
    let guide: Bool
    let markerStyle: PourMarkerStyle
    let speed: Double
    let onCue: (StrokeCue) -> Void
    let onEnd: () -> Void
    let onUnavailable: () -> Void

    func makeCoordinator() -> Renderer { Renderer() }
    func makeUIView(context: Context) -> MTKView {
        let view = MTKView(frame: .zero, device: MTLCreateSystemDefaultDevice())
        view.colorPixelFormat = .bgra8Unorm
        view.framebufferOnly = false
        view.preferredFramesPerSecond = 60
        view.enableSetNeedsDisplay = true
        view.isPaused = true
        view.delegate = context.coordinator
        context.coordinator.cursor = PitcherCursor(on: view.layer)
        let record = excerpt ?? NSDataAsset(name: practiceVersion ? PracticeReferenceAssets.name("Pour", workID: id) : "Pour_" + id).flatMap { try? JSONDecoder().decode(CupRecording.self, from: $0.data) }
        let renderer = context.coordinator
        if var record, (try? record.validate()) != nil, let device = view.device {
            renderer.startTime = startTime
            if let selection = strokeSelection {
                let ranges = RecordedPracticeSession.ranges(record.steps)
                guard selection.lowerBound >= 1, selection.upperBound <= ranges.count else {
                    DispatchQueue.main.async { onUnavailable() }
                    return view
                }
                let first = ranges[selection.lowerBound - 1].lowerBound
                let end = ranges[selection.upperBound - 1].upperBound
                renderer.startTime = record.steps[..<first].reduce(0) { $0 + Double($1.dt) }
                record = CupRecording(seed: record.seed, rotation: record.rotation, steps: Array(record.steps[..<end]))
            }
            renderer.rotation = excerpt != nil || strokeSelection != nil ? record.rotation : LatteFluidEngine.servingRotation
            renderer.player = CupPlayback(record, device: device)
            if renderer.startTime > 0 { renderer.player?.advance(by: renderer.startTime) }
        }
        if context.coordinator.player == nil { DispatchQueue.main.async { onUnavailable() } }
        return view
    }
    func updateUIView(_ view: MTKView, context: Context) {
        let renderer = context.coordinator
        renderer.onEnd = onEnd
        renderer.onCue = onCue
        if renderer.revision != revision, let existing = renderer.player, let device = view.device {
            renderer.player = CupPlayback(existing.recording, device: device)
            if renderer.startTime > 0 { renderer.player?.advance(by: renderer.startTime) }
            renderer.revision = revision
            renderer.lastCue = nil
            renderer.cursor?.hide()
            renderer.lastTime = nil
        }
        if renderer.running != running || renderer.speed != speed { renderer.lastTime = nil }
        renderer.markerStyle = markerStyle
        renderer.cursor?.markerStyle = markerStyle
        if !guide { renderer.cursor?.hide() }
        renderer.guide = guide
        renderer.speed = speed
        renderer.running = running
        view.enableSetNeedsDisplay = !running
        view.isPaused = !running
        if !running { view.setNeedsDisplay() }
    }

    final class Renderer: NSObject, MTKViewDelegate {
        var startTime: Double = 0
        var rotation = LatteFluidEngine.servingRotation
        var player: CupPlayback?
        var cursor: PitcherCursor?
        var running = false, guide = true
        var markerStyle: PourMarkerStyle = .pointer
        var speed = 1.0
        var revision = 0
        var lastTime: CFTimeInterval?
        var onEnd: (() -> Void)?
        var onCue: ((StrokeCue) -> Void)?
        var lastCue: StrokeCue?
        private let scale: Float = 0.84
        private var lastCueTime = -Double.infinity

        func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) { view.setNeedsDisplay() }
        func draw(in view: MTKView) {
            guard let player, let drawable = view.currentDrawable else { return }
            let now = CACurrentMediaTime()
            if running {
                player.advance(by: (lastTime.map { min(0.1, max(0, now - $0)) } ?? 0) * speed)
                lastTime = now
            }
            guard let command = player.engine.displayCommandBuffer() else { return }
            var options = LatteFluidEngine.RenderOptions()
            options.cupRotation = rotation
            options.stageScale = scale
            player.engine.encodeDisplay(into: drawable.texture, commandBuffer: command, options: options)
            command.present(drawable)
            command.commit()
            updateGuide(player, in: view.bounds, now: now)
            if running && player.finished {
                running = false
                DispatchQueue.main.async { [weak self] in self?.onEnd?() }
            }
        }

        private func updateGuide(_ player: CupPlayback, in bounds: CGRect, now: CFTimeInterval) {
            guard guide else { cursor?.hide(); return }
            let step = player.lastStep
            let reading = step?.touchTarget == true ? player.engine.nozzleReading : nil
            let flow = reading?.flow ?? (player.pouring && step?.tool != .etch ? step?.flow ?? 0 : 0)
            let height = reading?.height ?? step?.height ?? 0
            if player.finished || step == nil {
                cursor?.hide()
            } else if let target = step?.diskRel, step?.dt != 0 {
                let local = FingerPourInput.rotate(reading?.position ?? target, by: rotation)
                let r = min(bounds.width, bounds.height) * CGFloat(scale * player.engine.currentLiquidRadius)
                let point = CGPoint(x: bounds.midX + CGFloat(local.x) * r, y: bounds.midY + CGFloat(local.y) * r)
                let axis = FingerPourInput.onScreen(hydraulicAxis: player.engine.retainedHydraulicAxis, rotation: rotation)
                // Non-pouring tools retain their target guide, never a milk/jug overlay.
                let isMilk = step?.tool == .pour
                cursor?.markerStyle = isMilk ? markerStyle : .pointer
                cursor?.showGuide(at: point, axis: axis, height: CGFloat(height), flow: isMilk ? CGFloat(flow) : 0)
                cursor?.pour(at: point, axis: axis, height: CGFloat(height), flow: isMilk ? CGFloat(flow) : 0, now: now)
            } else {
                // Playback can pause on a release frame; do not freeze a fading tail there.
                cursor?.hide()
            }
            let action = player.studyAction
            let label = player.strokeNumber > 0 && !player.finished ? "第\(player.strokeNumber)笔 · \(action)" : action
            let cue = StrokeCue(label: label, height: Int((height * 100).rounded()), flow: Int((flow * 100).rounded()))
            if cue != lastCue && (label != lastCue?.label || !running || now - lastCueTime >= 0.08) {
                lastCue = cue
                lastCueTime = now
                DispatchQueue.main.async { [weak self] in self?.onCue?(cue) }
            }
        }
    }
}
