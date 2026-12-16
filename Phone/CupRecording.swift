import Foundation
import Metal
import ImageIO

struct RecordedStep: Codable {
    var diskRel: SIMD2<Float>?
    var flow, height: Float
    let dirMode: LatteFluidEngine.PourDirectionMode
    let spread: LatteFluidEngine.SpreadMode
    let tool: LatteFluidEngine.CraftTool
    var dt: Float
    var touchTarget = false
    var flowFollowsHeight = false
    var quietIdle: Bool?
    var controls: LatteFluidEngine.PourControls?
}

extension RecordedStep {
    func apply(to engine: LatteFluidEngine, duration: Float) {
        if self.dt == 0 {
            if self.touchTarget { engine.releaseTouch() } else { engine.lift() }
        } else if self.touchTarget {
            engine.stepTouch(diskRel: self.diskRel, flow: self.flow, height: self.height,
                             directionMode: self.dirMode, spreadMode: self.spread, dt: duration,
                             recordUndo: false, flowFollowsHeight: self.flowFollowsHeight, controls: self.controls ?? .standard)
        } else {
            engine.step(diskRel: self.diskRel, flow: self.flow, height: self.height,
                        directionMode: self.dirMode, spreadMode: self.spread, tool: self.tool,
                        dt: duration, recordUndo: false, controls: self.controls ?? .standard)
        }
    }
}

struct CupRecording: Codable {
    let version: Int
    let seed, rotation: Float
    let steps: [RecordedStep]
    let look: LatteFluidEngine.CupLook?

    init(seed: Float, rotation: Float, steps: [RecordedStep], look: LatteFluidEngine.CupLook? = nil) {
        let usesExtendedFeatures = (look != nil && look != .classic)
            || steps.contains(where: { $0.tool.rawValue > 1 || $0.controls?.lockLiquidLevel == true })
        if usesExtendedFeatures {
            self.version = 5
        } else if steps.contains(where: { $0.controls?.strokeFillLimitML != nil }) {
            self.version = 4
        } else {
            self.version = steps.contains { $0.controls?.fingerBearing != nil } ? 3 : (steps.contains { $0.spread == .still || ($0.controls ?? .standard) != .standard } ? 2 : 1)
        }
        self.seed = seed
        self.rotation = rotation
        self.steps = steps
        self.look = look == .classic ? nil : look
    }

    var totalDuration: Double {
        steps.reduce(0) { $0 + Double($1.dt) }
    }

    func pathSamples() -> [ReplayPathSample] {
        var out: [ReplayPathSample] = []
        out.reserveCapacity(min(steps.count, 2000))
        var t = 0.0
        var stroke = 0
        var open = false
        var lastTool: LatteFluidEngine.CraftTool = .pour
        for step in steps {
            t += Double(step.dt)
            if let pos = step.diskRel, step.dt > 0 {
                if !open || step.tool != lastTool {
                    stroke += 1
                    open = true
                    lastTool = step.tool
                }
                out.append(ReplayPathSample(time: t, position: pos, height: step.height,
                                            flow: step.flow, tool: step.tool, stroke: stroke))
            } else if step.dt == 0 || step.diskRel == nil {
                open = false
            }
        }
        return out
    }

    func validate() throws {
        guard (1...5).contains(version), !steps.isEmpty, seed.isFinite, rotation.isFinite,
              steps.allSatisfy({ step in
                  let validTime = (0...(step.diskRel == nil ? 12.01 : 0.051)).contains(step.dt)
                  return validTime && (step.controls?.valid ?? true) && (0...1).contains(step.flow) && (0...1).contains(step.height)
                      && (step.diskRel.map { $0.x.isFinite && $0.y.isFinite } ?? true)
              }) else { throw CocoaError(.fileReadCorruptFile) }
    }
}

struct SavedPour: Codable {
    let recording: CupRecording
    let cardPNG: Data

    static func read(from url: URL) throws -> Self {
        let source = try Data(contentsOf: url, options: .mappedIfSafe)
        let saved = try JSONDecoder().decode(Self.self, from: source)
        try saved.recording.validate()
        guard let png = CGImageSourceCreateWithData(saved.cardPNG as CFData, nil),
              CGImageSourceGetType(png) as String? == "public.png",
              let info = CGImageSourceCopyPropertiesAtIndex(png, 0, nil) as? [CFString: Any],
              info[kCGImagePropertyPixelWidth] as? Int == 1200,
              info[kCGImagePropertyPixelHeight] as? Int == 1420,
              CGImageSourceCreateImageAtIndex(png, 0, nil) != nil
        else { throw CocoaError(.fileReadCorruptFile) }
        return saved
    }

    func store(in directory: URL) throws -> URL {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let name = "Cup-\(Int(Date().timeIntervalSince1970 * 1000))-\(UUID().uuidString)"
        let archive = directory.appendingPathComponent(name + ".swaypour")
        let image = directory.appendingPathComponent(name + ".png")
        try JSONEncoder().encode(self).write(to: archive, options: .atomic)
        do { try cardPNG.write(to: image, options: .atomic) }
        catch {
            try? FileManager.default.removeItem(at: archive)
            throw error
        }
        return image
    }
}

struct ShelfBackupBundle: Codable {
    let version: Int
    let exportedAt: Date
    let items: [SavedPour]

    static func exportData(from directory: URL) throws -> Data {
        let files = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        let archives = files
            .filter { $0.pathExtension.lowercased() == "swaypour" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
        var saved: [SavedPour] = []
        for url in archives {
            if let item = try? SavedPour.read(from: url) {
                saved.append(item)
            }
        }
        guard !saved.isEmpty else { throw CocoaError(.fileReadNoSuchFile) }
        let bundle = ShelfBackupBundle(version: 1, exportedAt: Date(), items: saved)
        return try JSONEncoder().encode(bundle)
    }

    static func restore(from data: Data, into directory: URL) throws -> Int {
        let bundle = try JSONDecoder().decode(ShelfBackupBundle.self, from: data)
        guard bundle.version == 1, !bundle.items.isEmpty else { throw CocoaError(.fileReadCorruptFile) }
        var count = 0
        for item in bundle.items {
            try item.recording.validate()
            _ = try item.store(in: directory)
            count += 1
        }
        return count
    }
}

// Wall time determines which samples are due. The solver receives the recorded dt
// at every playback speed, including the live nozzle's release and idle samples.
final class CupPlayback {
    let engine: LatteFluidEngine
    let recording: CupRecording
    let totalDuration: Double
    let pathSamples: [ReplayPathSample]
    private var index = 0
    private var elapsed: Double = 0
    private var consumed: Double = 0
    private(set) var lastStep: RecordedStep?
    private(set) var playedTime: Double = 0
    private(set) var strokeNumber = 0
    private var landedAt = -Double.infinity
    private var raisedAt = -Double.infinity
    private var reducedAt = -Double.infinity
    var finished: Bool { index == recording.steps.count }

    var studyAction: String {
        guard !finished else { return "已倒完" }
        guard let step = lastStep else { return "准备落壶" }
        guard step.diskRel != nil, step.dt > 0 else { return "停流换位" }
        if step.tool != .pour { return step.tool.title }
        let raising = playedTime - raisedAt < 0.10
        let closing = playedTime - reducedAt < 0.10
        if raising && closing { return "抬壶收流" }
        if closing || step.flow == 0 { return "收流" }
        if raising { return "抬壶" }
        if playedTime - landedAt < 0.12 { return "落壶" }
        return step.height > 0.7 ? "高位融合" : (step.height < 0.28 ? "贴面出奶" : "出奶")
    }

    private(set) var height: Float = 0.04
    private(set) var pouring = false

    init?(_ recording: CupRecording, device: MTLDevice) {
        guard let engine = LatteFluidEngine(device: device, seed: recording.seed) else { return nil }
        self.recording = recording
        self.engine = engine
        self.totalDuration = max(0.01, recording.totalDuration)
        self.pathSamples = recording.pathSamples()
    }

    var progress: Double {
        min(1, max(0, playedTime / totalDuration))
    }

    func seek(to targetSeconds: Double) {
        let clamped = min(totalDuration, max(0, targetSeconds))
        engine.reset(seed: recording.seed)
        index = 0
        elapsed = 0
        consumed = 0
        lastStep = nil
        playedTime = 0
        strokeNumber = 0
        landedAt = -.infinity
        raisedAt = -.infinity
        reducedAt = -.infinity
        height = 0.04
        pouring = false
        if clamped > 0 {
            advance(by: clamped)
        }
    }

    func advance(by interval: Double) {
        elapsed += interval
        while !finished {
            let step = recording.steps[index]
            let remaining = max(0, Double(step.dt) - consumed)
            let period = step.touchTarget ? 1.0 / 60 : 0.05
            let part = step.diskRel == nil ? min(period, remaining) : remaining
            guard elapsed + 1e-7 >= part else { return }
            elapsed = max(0, elapsed - part)
            if step.diskRel != nil, step.dt > 0 {
                if lastStep?.diskRel == nil || lastStep?.dt == 0 || lastStep?.tool != step.tool {
                    strokeNumber += 1
                    landedAt = playedTime
                    raisedAt = -.infinity
                    reducedAt = -.infinity
                } else if let previous = lastStep {
                    if step.height > previous.height + 0.0001 { raisedAt = playedTime }
                    if step.flow < previous.flow - 0.0001 { reducedAt = playedTime }
                }
            }
            playedTime += part
            lastStep = step
            height = step.height
            pouring = step.diskRel != nil && step.flow > 0
            step.apply(to: engine, duration: Float(part))
            consumed += part
            if remaining - part < 1e-7 {
                consumed = 0
                index += 1
            }
        }
    }
}
