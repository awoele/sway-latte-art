import CoreGraphics
import Foundation
import ImageIO

struct Sample: Decodable {
    let x, y, h, q: Float
    let down: Bool
}

struct Tape: Decodable {
    let frames: [Sample]
    let fps: Float
    let spreadMode, directionMode: String
}

let args = CommandLine.arguments
precondition(args.count == 3, "usage: soft-pour <white-heart.json> <result.png>")
let input = URL(fileURLWithPath: args[1])
let output = URL(fileURLWithPath: args[2])
let tape = try JSONDecoder().decode(Tape.self, from: Data(contentsOf: input))
precondition(tape.fps == 60 && tape.directionMode == "straight" && tape.spreadMode == "soft")
guard let engine = LatteFluidEngine() else { fatalError("Metal is required") }
for s in tape.frames {
    let position: SIMD2<Float>? = s.down ? SIMD2(s.x, s.y) : nil
    engine.stepTouch(diskRel: position, flow: s.q, height: s.h, directionMode: .straight,
                     spreadMode: .soft, dt: 1 / tape.fps, recordUndo: false)
}
var options = LatteFluidEngine.RenderOptions()
options.stageScale = 0.88
options.cupRotation = .pi
options.backgroundColor = SIMD3(244.0 / 255, 239.0 / 255, 231.0 / 255)
guard let cup = engine.snapshotImage(size: 800, options: options),
      let destination = CGImageDestinationCreateWithURL(output as CFURL, "public.png" as CFString, 1, nil)
else { fatalError("Cannot export the cup") }
CGImageDestinationAddImage(destination, cup, nil)
precondition(CGImageDestinationFinalize(destination))
