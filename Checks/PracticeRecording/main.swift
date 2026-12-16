import CoreGraphics
import Foundation
import ImageIO
import Metal

func snapshot(_ engine: LatteFluidEngine) -> Data {
    engine.snapshotImage(size: 256)!.dataProvider!.data! as Data
}

let live = LatteFluidEngine(seed: 12)!
var steps = [RecordedStep]()
let dt: Float = 1 / 60
for index in 0..<124 {
    let u = Float(index) / 123
    let p = SIMD2<Float>(0.26*sin(u * .pi), 0.4 - 0.8*u)
    let h = max(0, (u - 0.5) * 2)
    live.stepTouch(diskRel: p, flow: 0.8, height: h, dt: dt, flowFollowsHeight: true)
    steps.append(RecordedStep(diskRel: p, flow: 0.8, height: h, dirMode: .straight,
                              spread: .normal, tool: .pour, dt: dt, touchTarget: true, flowFollowsHeight: true))
}
live.releaseTouch()
steps.append(RecordedStep(diskRel: nil, flow: 0, height: 1, dirMode: .straight,
                          spread: .normal, tool: .pour, dt: 0, touchTarget: true))
for _ in 0..<18 { live.stepTouch(diskRel: nil, flow: 0, height: 1, dt: dt) }
steps.append(RecordedStep(diskRel: nil, flow: 0, height: 1, dirMode: .straight,
                          spread: .normal, tool: .pour, dt: 18*dt, touchTarget: true))
let recording = CupRecording(seed: live.seed, rotation: .pi/3, steps: steps)
let pixels = snapshot(live)
for speed in [1.0, 0.5, 0.25] {
    let replay = CupPlayback(recording, device: live.device)!
    var frames = 0
    while !replay.finished {
        replay.advance(by: speed / 60)
        frames += 1
        precondition(frames < 600)
    }
    precondition(abs(Double(frames) * speed - 142) < 1)
    precondition(snapshot(replay.engine) == pixels && abs(replay.engine.milkML - live.milkML) < 0.00001)
}
precondition(live.canUndo && live.undo() && live.milkML == 0)
for height: Float in [0, 0.5, 1] {
    func volume(_ linked: Bool) -> Double {
        let engine = LatteFluidEngine()!
        for _ in 0..<60 { engine.stepTouch(diskRel: .zero, flow: 0.8, height: height, dt: dt, flowFollowsHeight: linked) }
        return engine.milkML
    }
    precondition(abs(volume(true) / volume(false) - Double(1 - 0.5*height)) < 0.001)
}
let cup = CGContext(data: nil, width: 1200, height: 1420, bitsPerComponent: 8, bytesPerRow: 0,
                    space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
let data = NSMutableData()
let dest = CGImageDestinationCreateWithData(data, "public.png" as CFString, 1, nil)!
CGImageDestinationAddImage(dest, cup.makeImage()!, nil)
precondition(CGImageDestinationFinalize(dest))
let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
defer { try? FileManager.default.removeItem(at: folder) }
let saved = SavedPour(recording: recording, cardPNG: data as Data)
let path = try saved.store(in: folder)
let recovered = try SavedPour.read(from: path.deletingPathExtension().appendingPathExtension("swaypour"))
let restored = try recovered.store(in: folder.appendingPathComponent("restored"))
let restoredPNG = try Data(contentsOf: restored)
precondition(restoredPNG == saved.cardPNG && recovered.recording.steps.count == steps.count && recovered.recording.seed == 12)
let imported = CupPlayback(recovered.recording, device: live.device)!
imported.advance(by: 3)
precondition(imported.finished && snapshot(imported.engine) == pixels)
print("PASS height-linked flow, independent 1×/0.5×/0.25× rendering, original undo, export/import with identical card and replay")

// Roundtrip both a v18 free-heading file (no optional flag) and the v19 turning model.
for enable: Bool? in [nil,true] {
    let engine=LatteFluidEngine(seed:21)!, c=LatteFluidEngine.PourControls(continuousFollow:enable)
    var path=[RecordedStep]()
    for i in 0..<72 {
        let t=Float(i)/71, p=SIMD2<Float>(0.38*sin(t*4.0), -0.42+t*0.88)
        engine.stepTouch(diskRel:p,flow:0.78,height:0.05,directionMode:.free,dt:dt,recordUndo:false,controls:c)
        path.append(RecordedStep(diskRel:p,flow:0.78,height:0.05,dirMode:.free,spread:.normal,tool:.pour,dt:dt,touchTarget:true,controls:c))
    }
    let archive=try JSONEncoder().encode(CupRecording(seed:21,rotation:0,steps:path))
    let recovered=try JSONDecoder().decode(CupRecording.self,from:archive);try recovered.validate()
    let replay=CupPlayback(recovered,device:engine.device)!;replay.advance(by:2)
    precondition(replay.finished && snapshot(replay.engine)==snapshot(engine))
}
print("PASS v18/v19 free-heading encoded recordings each reproduce live pixels")
