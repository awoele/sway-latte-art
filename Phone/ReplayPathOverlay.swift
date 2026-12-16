import SwiftUI
import simd

struct ReplayPathSample {
    let time: Double
    let position: SIMD2<Float>
    let height: Float
    let flow: Float
    let tool: LatteFluidEngine.CraftTool
    let stroke: Int
}

/// Visualizes a take's pouring & etching trajectory right over the cup.
/// Color encodes pitcher height (warm gold low -> amber mid -> cool cyan high)
/// and stroke width encodes milk flow rate.
struct ReplayPathOverlay: View {
    let samples: [ReplayPathSample]
    let currentTime: Double
    let showWholePath: Bool
    let cupRotation: Float
    let liquidRadius: Float

    var body: some View {
        Canvas { ctx, size in
            guard samples.count >= 2 else { return }
            let isPortrait = size.height >= size.width
            let stageScale: CGFloat = isPortrait ? 0.95 : 0.92
            let minDim = min(size.width, size.height) * stageScale
            let liqR = CGFloat(liquidRadius) * minDim
            let center = CGPoint(x: size.width * 0.5, y: size.height * 0.5)
            let cr = cos(cupRotation), sr = sin(cupRotation)

            func screenPt(_ rel: SIMD2<Float>) -> CGPoint {
                let rx = rel.x * cr - rel.y * sr
                let ry = rel.x * sr + rel.y * cr
                return CGPoint(x: center.x + CGFloat(rx) * liqR, y: center.y + CGFloat(ry) * liqR)
            }

            func colorFor(_ s: ReplayPathSample, alpha: Double) -> Color {
                switch s.tool {
                case .pour:
                    let h = Double(min(1, max(0, s.height)))
                    if h < 0.35 {
                        let t = h / 0.35
                        return Color(red: 1.0, green: 0.90 - 0.14 * t, blue: 0.54 - 0.24 * t).opacity(alpha)
                    } else if h < 0.72 {
                        let t = (h - 0.35) / 0.37
                        return Color(red: 1.0 - 0.16 * t, green: 0.76 - 0.18 * t, blue: 0.30 + 0.32 * t).opacity(alpha)
                    } else {
                        let t = (h - 0.72) / 0.28
                        return Color(red: 0.84 - 0.44 * t, green: 0.58 + 0.26 * t, blue: 0.62 + 0.36 * t).opacity(alpha)
                    }
                case .etch, .etchFoam, .etchCrema:
                    return Color(red: 0.98, green: 0.52, blue: 0.64).opacity(alpha)
                case .spoon:
                    return Color(red: 0.95, green: 0.94, blue: 0.90).opacity(alpha)
                case .chocolateSauce, .caramelSauce:
                    return Color(red: 0.92, green: 0.62, blue: 0.26).opacity(alpha)
                case .cocoaDust, .cinnamonDust:
                    return Color(red: 0.78, green: 0.60, blue: 0.45).opacity(alpha)
                }
            }

            for i in 1..<samples.count {
                let a = samples[i - 1], b = samples[i]
                guard a.stroke == b.stroke else { continue }
                let future = b.time > currentTime + 0.001
                if future && !showWholePath { continue }
                let alpha = future ? 0.24 : 0.88
                let width: CGFloat = b.tool == .pour
                    ? CGFloat(1.4 + 3.8 * min(1, max(0, b.flow)))
                    : 2.0
                var seg = Path()
                seg.move(to: screenPt(a.position))
                seg.addLine(to: screenPt(b.position))
                ctx.stroke(seg, with: .color(colorFor(b, alpha: alpha)),
                           style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
            }

            if let head = samples.last(where: { $0.time <= currentTime + 0.001 }) {
                let pt = screenPt(head.position)
                let ring = Path(ellipseIn: CGRect(x: pt.x - 5.5, y: pt.y - 5.5, width: 11, height: 11))
                ctx.fill(ring, with: .color(colorFor(head, alpha: 0.96)))
                ctx.stroke(ring, with: .color(.black.opacity(0.45)), lineWidth: 1.0)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - Practice review (isolated from the live studio)
import Metal

struct PracticeReviewView: View {
    let title: String
    let reference: CupRecording
    let actual: CupRecording
    let startIndex: Int
    let manual: Bool
    let mixed: Bool
    let whole: Bool
    let skipped: Bool

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @State private var result: PracticeReviewResult?
    @State private var failure: String?
    @State private var loading = false
    @State private var showPath = false
    @State private var progress = 1.0
    @State private var wholePath = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var mode: String { mixed ? "混合跟练" : (manual ? "纯实操" : "纯领航") }
    private var canCoach: Bool { manual && !mixed && !skipped }
    private var hasBase: Bool {
        reference.steps.prefix(max(0, startIndex)).contains { $0.diskRel != nil && $0.dt > 0 }
    }
    private var scope: String {
        if !whole { return "单项复盘" }
        if hasBase { return "分段复盘" }
        return skipped ? "过程复盘" : "整杯复盘"
    }
    private var contextLine: String {
        if skipped { return "本次未完整按顺序练完，只对照已留下的轨迹。" }
        if mixed { return "这杯包含领航和实操，不能单独判断你的手法。" }
        if manual && hasBase { return "两杯从相同的底图开始。只比较你接手后的动作，不计入预铺部分。" }
        return manual ? "两杯从同一起点开始。看看哪一步先有了变化。" : "你掌握路线，系统控制壶高与流量。成品不代表实操水平。"
    }

    var body: some View {
        NavigationStack {
            ScrollViewReader { reader in
                reviewContents
                    .onChange(of: showPath) { _, visible in
                        guard visible else { return }
                        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.24)) {
                            reader.scrollTo("reviewPathHeader", anchor: .top)
                        }
                    }
            }
            .background(StudioTheme.surface(colorScheme))
            .navigationTitle("练习复盘")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                        .fontWeight(.semibold)
                        .accessibilityIdentifier("practiceReviewClose")
                }
            }
        }
        .foregroundStyle(StudioTheme.activeBg(colorScheme))
        .tint(StudioTheme.accent(colorScheme))
        .task { await prepare() }
    }

    private var reviewContents: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 10) {
                    Text(title).font(.title2.weight(.semibold))
                    HStack(spacing: 8) {
                        Label(mode, systemImage: manual && !mixed ? "hand.draw" : "location")
                        Text(scope)
                    }
                    .font(.caption.weight(.medium)).foregroundStyle(.secondary)
                    Text(contextLine).font(.subheadline).foregroundStyle(.secondary)
                }
                comparison
                if let result {
                    Button {
                        showPath.toggle()
                    } label: {
                        HStack {
                            Label(showPath ? "收起轨迹对照" : "打开轨迹对照", systemImage: "point.topleft.down.to.point.bottomright.curvepath")
                            Spacer()
                            Image(systemName: showPath ? "chevron.up" : "chevron.down")
                        }
                        .font(.subheadline.weight(.semibold)).padding(16)
                        .background(StudioTheme.pillFill(colorScheme), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("practiceReviewPath")
                    .id("reviewPathHeader")
                    if showPath { pathPanel(result) }
                    findings(result)
                }
                if hasBase && !canCoach {
                    Text("杯面保留了预铺的底图，轨迹和数据只看你开始练习之后的部分。")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            .padding(18)
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
    }

    private var comparison: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(skipped ? "当前杯面对照" : (whole ? "成品对照" : "单项杯面对照")).font(.headline)
            HStack(alignment: .top, spacing: 12) {
                cupCard("示范", image: result?.referenceImage)
                cupCard("你这杯", image: result?.actualImage)
            }
            if result == nil {
                if let failure {
                    Text(failure).font(.footnote).foregroundStyle(.secondary)
                    Button("重新生成结杯") { Task { await prepare() } }
                        .disabled(loading)
                } else {
                    HStack(spacing: 8) {
                        ProgressView()
                        Text("正在独立重放两杯，请稍候…").font(.footnote).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private func cupCard(_ name: String, image: CGImage?) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Group {
                if let image {
                    Image(decorative: image, scale: 1).resizable().scaledToFit()
                } else {
                    Rectangle().fill(StudioTheme.pillFill(colorScheme))
                        .overlay(Image(systemName: "cup.and.saucer").font(.largeTitle).foregroundStyle(.tertiary))
                }
            }
            .aspectRatio(1, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .accessibilityLabel("\(name)结杯图")
            Text(name).font(.subheadline.weight(.semibold))
        }
        .frame(maxWidth: .infinity)
    }

    private func pathPanel(_ result: PracticeReviewResult) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("轨迹叠合").font(.headline)
            PracticeReviewPaths(reference: result.referenceSamples, actual: result.actualSamples,
                                progress: progress, showWhole: wholePath, rotation: result.rotation)
                .aspectRatio(1, contentMode: .fit)
                .background(StudioTheme.pillFill(colorScheme), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            HStack {
                Label("示范 · 虚线", systemImage: "line.diagonal")
                Spacer()
                Label("你这杯 · 实线", systemImage: "line.diagonal")
            }.font(.caption).foregroundStyle(.secondary)
            HStack(spacing: 6) {
                Circle().fill(Color.yellow).frame(width: 8, height: 8)
                Text("低壶")
                Circle().fill(Color.orange).frame(width: 8, height: 8)
                Text("中壶")
                Circle().fill(Color.cyan).frame(width: 8, height: 8)
                Text("高壶 · 越粗流量越大")
            }.font(.caption2).foregroundStyle(.secondary)
            Slider(value: $progress, in: 0...1)
                .accessibilityLabel("轨迹相对进度")
                .accessibilityValue("\(Int(progress * 100))%")
            HStack {
                Text("相对进度 \(Int(progress * 100))%")
                Spacer()
                Text("示范 \(result.referenceSeconds, specifier: "%.1f") 秒 / 这杯 \(result.actualSeconds, specifier: "%.1f") 秒")
            }.font(.caption).foregroundStyle(.secondary)
            Toggle("淡显后续路线", isOn: $wholePath).font(.subheadline)
            Text("两条线按各自的练习进度对齐。粉色表示刻花。")
                .font(.footnote).foregroundStyle(.secondary)
            if result.referenceSamples.isEmpty || result.actualSamples.isEmpty {
                Text("至少一杯没有有效的跟练轨迹，当前只显示可用数据。")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .background(StudioTheme.pillFill(colorScheme), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func findings(_ result: PracticeReviewResult) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(canCoach ? "下一杯，先改这一点" : "倒奶记录", systemImage: canCoach ? "lightbulb" : "waveform.path")
                .font(.headline)
            if let tip = result.tip {
                Text(tip).font(.subheadline).fixedSize(horizontal: false, vertical: true)
            }
            if !result.notes.isEmpty {
                Grid(horizontalSpacing: 12, verticalSpacing: 8) {
                    GridRow {
                        Text("有效倒奶段").gridColumnAlignment(.leading)
                        Text("示范").gridColumnAlignment(.trailing)
                        Text("你这杯").gridColumnAlignment(.trailing)
                    }.font(.caption).foregroundStyle(.secondary)
                    ForEach(result.notes, id: \.heading) { note in
                        GridRow {
                            Text(note.heading).frame(maxWidth: .infinity, alignment: .leading)
                            Text(note.demo).foregroundStyle(.secondary)
                            Text(note.mine).fontWeight(.semibold)
                        }
                    }
                }.font(.subheadline.monospacedDigit())
                Text("壶高和流量按出奶时间加权，百分比对应滑条刻度。停流、刻花不计入均值。")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .padding(16).background(StudioTheme.pillFill(colorScheme), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    @MainActor private func prepare() async {
        guard !loading, result == nil else { return }
        loading = true
        failure = nil
        defer { loading = false }
        do {
            let value = try await PracticeReviewRenderer.shared.render(reference: reference, actual: actual,
                                                                       start: startIndex, whole: whole, coach: canCoach)
            try Task.checkCancellation()
            result = value
        } catch is CancellationError {
            // Dismissal must never publish an old or partial result.
        } catch {
            failure = "离屏结杯暂时未完成。现场练习不受影响，请重试。"
        }
    }
}

private struct PracticeReviewNote {
    let heading: String
    let demo: String
    let mine: String
}

private struct PracticeReviewResult {
    let referenceImage: CGImage
    let actualImage: CGImage
    let referenceSamples: [ReplayPathSample]
    let actualSamples: [ReplayPathSample]
    let referenceSeconds: Double
    let actualSeconds: Double
    let rotation: Float
    let tip: String?
    let notes: [PracticeReviewNote]
}

/// Actor ownership serializes all review renders. Engines are local and never shared with StudioModel.
private actor PracticeReviewRenderer {
    static let shared = PracticeReviewRenderer()

    func render(reference: CupRecording, actual: CupRecording, start: Int, whole: Bool, coach: Bool) throws -> PracticeReviewResult {
        try Task.checkCancellation()
        try reference.validate()
        try actual.validate()
        guard let device = MTLCreateSystemDefaultDevice() else { throw CocoaError(.featureUnsupported) }
        let rotation = whole ? LatteFluidEngine.servingRotation : reference.rotation
        let look = actual.look ?? .classic
        func image(_ recording: CupRecording) throws -> CGImage {
            try autoreleasepool {
                guard let player = CupPlayback(recording, device: device) else { throw CocoaError(.featureUnsupported) }
                // Bounded time chunks let dismissal interrupt long replay work between solver batches.
                var remaining = recording.totalDuration + 0.1
                while !player.finished && remaining > 0 {
                    try Task.checkCancellation()
                    let delta = min(0.25, remaining)
                    player.advance(by: delta)
                    remaining -= delta
                }
                try Task.checkCancellation()
                guard player.finished else { throw CocoaError(.fileReadCorruptFile) }
                var options = LatteFluidEngine.RenderOptions()
                options.cupRotation = rotation
                options.look = look
                options.stageScale = 0.84
                guard let output = player.engine.snapshotImage(size: 600, options: options) else {
                    throw CocoaError(.fileReadUnknown)
                }
                return output
            }
        }
        let referenceImage = try image(reference)
        let actualImage = try image(actual)
        let a = PracticeReviewTrack(recording: reference, start: start)
        let b = PracticeReviewTrack(recording: actual, start: start)
        return PracticeReviewResult(referenceImage: referenceImage, actualImage: actualImage,
                                    referenceSamples: a.samples, actualSamples: b.samples,
                                    referenceSeconds: a.seconds, actualSeconds: b.seconds,
                                    rotation: rotation, tip: Self.tip(a, b, coach: coach), notes: Self.notes(a, b))
    }

    private static func notes(_ a: PracticeReviewTrack, _ b: PracticeReviewTrack) -> [PracticeReviewNote] {
        guard a.hasData && b.hasData else { return [] }
        func percent(_ x: Double) -> String { "\(Int((100 * x).rounded()))%" }
        func seconds(_ x: Double) -> String { String(format: "%.1f 秒", x) }
        return [.init(heading: "平均壶高", demo: percent(a.meanHeight), mine: percent(b.meanHeight)),
                .init(heading: "平均流量", demo: percent(a.meanFlow), mine: percent(b.meanFlow)),
                .init(heading: "出奶时长", demo: seconds(a.pourSeconds), mine: seconds(b.pourSeconds))]
    }

    private static func tip(_ a: PracticeReviewTrack, _ b: PracticeReviewTrack, coach: Bool) -> String? {
        guard a.hasData && b.hasData else { return "这一段有效倒奶时间太短，先看轨迹，不判断壶高和流量。" }
        guard coach else { return nil }
        let height = b.meanHeight - a.meanHeight, flow = b.meanFlow - a.meanFlow
        let ratio = b.pourSeconds / a.pourSeconds
        if abs(height) >= 0.06 {
            return height > 0 ? "这次平均壶位偏高。先保持流量不变，对照轨迹里示范贴面的位置，试着把壶放低一些。" : "这次平均壶位偏低。先保持流量不变，留意示范轨迹变蓝的位置，在那里提壶。"
        }
        if abs(flow) >= 0.06 {
            return flow > 0 ? "平均流量比示范大。找出实线明显变粗的地方，下次在这里把右侧流量调小一点。" : "平均流量比示范小。先保持壶高，在实线明显偏细的地方加一点流量。"
        }
        if ratio < 0.8 { return "这笔出奶时间偏短。下一次保持流量，沿同一段路线慢一点走。" }
        if ratio > 1.25 { return "这次出奶时间较长。看看哪些位置停得最久，试着缩短那里的停留。" }
        return "平均壶高、流量和时间都接近示范。展开轨迹，看抬壶和收细奶流的位置是否也一致。"
    }
}

private struct PracticeReviewTrack {
    var samples: [ReplayPathSample] = []
    var seconds = 0.0
    var pourSeconds = 0.0
    var pourCount = 0
    var hasData: Bool { pourCount >= 12 && pourSeconds >= 0.25 }
    private var heightSum = 0.0
    private var flowSum = 0.0
    var meanHeight: Double { heightSum / max(0.0001, pourSeconds) }
    var meanFlow: Double { flowSum / max(0.0001, pourSeconds) }

    init(recording: CupRecording, start: Int) {
        var stroke = 0
        var open = false
        var lastTool: LatteFluidEngine.CraftTool?
        for step in recording.steps.dropFirst(min(recording.steps.count, max(0, start))) {
            guard step.dt.isFinite, step.dt >= 0 else { open = false; continue }
            seconds += Double(step.dt)
            guard step.dt > 0, let position = step.diskRel,
                  position.x.isFinite, position.y.isFinite,
                  simd_length_squared(position) <= 1.0001,
                  step.height.isFinite, step.flow.isFinite,
                  (0...1).contains(step.height), (0...1).contains(step.flow),
                  step.tool != .pour || step.flow > 0 else { open = false; continue }
            if !open || lastTool != step.tool { stroke += 1 }
            open = true
            lastTool = step.tool
            samples.append(ReplayPathSample(time: seconds, position: position, height: step.height,
                                            flow: step.flow, tool: step.tool, stroke: stroke))
            if step.tool == .pour {
                let dt = Double(step.dt)
                pourCount += 1
                pourSeconds += dt
                heightSum += Double(step.height) * dt
                flowSum += Double(step.flow) * dt
            }
        }
        // Do not charge time spent reading the result before opening this sheet.
        seconds = samples.last?.time ?? 0
        if seconds > 0 {
            samples = samples.map { ReplayPathSample(time: $0.time / seconds, position: $0.position,
                                                     height: $0.height, flow: $0.flow, tool: $0.tool, stroke: $0.stroke) }
        }
    }
}

private struct PracticeReviewPaths: View {
    let reference: [ReplayPathSample]
    let actual: [ReplayPathSample]
    let progress: Double
    let showWhole: Bool
    let rotation: Float

    var body: some View {
        Canvas { context, size in
            let radius = min(size.width, size.height) * 0.40
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let circle = Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius,
                                               width: radius * 2, height: radius * 2))
            context.fill(circle, with: .color(Color.brown.opacity(0.08)))
            context.stroke(circle, with: .color(Color.secondary.opacity(0.3)), lineWidth: 1)
            let c = cos(rotation), s = sin(rotation)
            func point(_ sample: ReplayPathSample) -> CGPoint {
                let p = sample.position
                return CGPoint(x: center.x + CGFloat(p.x * c - p.y * s) * radius,
                               y: center.y + CGFloat(p.x * s + p.y * c) * radius)
            }
            func color(_ sample: ReplayPathSample) -> Color {
                if sample.tool != .pour {
                    switch sample.tool {
                    case .etch, .etchFoam, .etchCrema: return .pink
                    case .spoon: return .gray
                    default: return .brown
                    }
                }
                let h = Double(sample.height)
                if h < 0.28 { return Color(red: 1, green: 0.85, blue: 0.3) }
                if h < 0.72 { return .orange }
                return .cyan
            }
            func draw(_ samples: [ReplayPathSample], dashed: Bool) {
                guard !samples.isEmpty else { return }
                var phase: CGFloat = 0
                for index in 1..<samples.count {
                    let a = samples[index - 1], b = samples[index]
                    guard a.stroke == b.stroke else { phase = 0; continue }
                    let future = b.time > progress + 0.0001
                    if future && !showWhole { continue }
                    var segment = Path()
                    segment.move(to: point(a))
                    segment.addLine(to: point(b))
                    let width = b.tool == .pour ? CGFloat(1.4 + 4 * b.flow) : 2
                    let distance = CGFloat(simd_distance(a.position, b.position)) * radius
                    let opacity = future ? 0.18 : (dashed ? 0.82 : 0.95)
                    if distance < 0.02 {
                        let p = point(b), r = width / 2
                        context.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: 2*r, height: 2*r)),
                                     with: .color(color(b).opacity(opacity)))
                    } else if dashed {
                        let style = StrokeStyle(lineWidth: width + 1.5, lineCap: .butt, dash: [5, 4], dashPhase: phase)
                        context.stroke(segment, with: .color(color(b).opacity(opacity)), style: style)
                    } else {
                        context.stroke(segment, with: .color(color(b).opacity(opacity)), style: StrokeStyle(lineWidth: width, lineCap: .round))
                    }
                    phase = (phase + distance).truncatingRemainder(dividingBy: 9)
                }
                if let head = samples.last(where: { $0.time <= progress + 0.0001 }) {
                    let p = point(head)
                    let mark = Path(ellipseIn: CGRect(x: p.x - 5, y: p.y - 5, width: 10, height: 10))
                    if dashed { context.stroke(mark, with: .color(color(head)), lineWidth: 2) }
                    else { context.fill(mark, with: .color(color(head))) }
                }
            }
            draw(reference, dashed: true)
            draw(actual, dashed: false)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("同杯面轨迹对照，示范虚线，你这杯实线；颜色为壶高、粗细为流量")
        .accessibilityValue("进度 \(Int(progress * 100))%")
    }
}
