import Foundation
import ImageIO

// Build twice with each edition's own engine. Define PREVIOUS for the previous edition.
struct Tape: Decodable {
    struct Sample: Decodable { let x, y, h, q: Float; let down: Bool }
    let frames: [Sample]
    let fps: Float
}

let args = CommandLine.arguments
let tape = try JSONDecoder().decode(Tape.self, from: Data(contentsOf: URL(fileURLWithPath: args[1])))
let output = URL(fileURLWithPath: args[2])
let mode = args[3]
let engine = LatteFluidEngine(seed: 0)!
let dt = 1 / tape.fps
var options = LatteFluidEngine.RenderOptions()
options.cupRotation = .pi
options.stageScale = 0.90
var csv = "frame,wallSeconds,ml,angleDegrees\n"
#if !PREVIOUS
var steps = [RecordedStep]()
#endif
for (i, sample) in tape.frames.enumerated() {
    let location: SIMD2<Float>? = sample.down ? SIMD2(sample.x, sample.y) : nil
    var angle: Float = 0
    #if PREVIOUS
    engine.stepTouch(diskRel: location, flow: sample.q, height: sample.h,
                     directionMode: .straight, spreadMode: .soft, dt: dt, recordUndo: false)
    #else
    if mode == "angle" { angle = 80 * min(1, max(0, Float(i - 224) / 92)) }
    let controls = LatteFluidEngine.PourControls(angleDegrees: angle, pace: mode == "slow" ? 0.5 : 1)
    let spread: LatteFluidEngine.SpreadMode = mode == "still" ? .still : .soft
    engine.stepTouch(diskRel: location, flow: sample.q, height: sample.h,
                     directionMode: .straight, spreadMode: spread, dt: dt, recordUndo: false, controls: controls)
    steps.append(RecordedStep(diskRel: location, flow: sample.q, height: sample.h, dirMode: .straight,
                              spread: spread, tool: .pour, dt: dt, touchTarget: true, controls: controls))
    #endif
    if i % 5 == 0 || i == tape.frames.count - 1 {
        csv += "\(i),\(Float(i+1)*dt),\(engine.milkML),\(angle)\n"
        let file = output.appendingPathComponent(String(format: "%@-%04d.png", mode, i))
        let image = engine.snapshotImage(size: 300, options: options)!
        let writer = CGImageDestinationCreateWithURL(file as CFURL, "public.png" as CFString, 1, nil)!
        CGImageDestinationAddImage(writer, image, nil)
        precondition(CGImageDestinationFinalize(writer))
    }
}
#if !PREVIOUS
let take = CupRecording(seed: engine.seed, rotation: .pi, steps: steps)
let decoded = try JSONDecoder().decode(CupRecording.self, from: JSONEncoder().encode(take))
try decoded.validate()
precondition(decoded.version == (mode == "default" ? 1 : 2))
let playback = CupPlayback(decoded, device: engine.device)!
for _ in 0..<(steps.count * 2 + 2) { playback.advance(by: Double(dt) * 0.5) }
precondition(playback.finished && playback.engine.milkML == engine.milkML)
precondition(playback.engine.snapshotImage(size: 300)!.dataProvider!.data! as Data ==
             engine.snapshotImage(size: 300)!.dataProvider!.data! as Data)
#endif
try csv.write(to: output.appendingPathComponent(mode + ".csv"), atomically: true, encoding: .utf8)
print(mode, engine.milkML)
