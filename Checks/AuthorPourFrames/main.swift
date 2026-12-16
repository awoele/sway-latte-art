import CoreGraphics
// Mac-only offscreen fixtures. Every frame is driven by .pour inputs.
// Usage: swiftc -O Core/LatteFluidEngine.swift Checks/AuthorPourFrames/main.swift -o /tmp/pourframes
import Foundation
import ImageIO
import simd

typealias V = SIMD2<Float>
typealias D = LatteFluidEngine.PourDirectionMode
typealias S = LatteFluidEngine.SpreadMode

struct StepSample {
  let p: V?
  let flow: Float
  let height: Float
  let dir: D
  let spread: S
}

let alignedWithSpout = CommandLine.arguments.count == 3 && CommandLine.arguments[2] == "--along-spout"
guard CommandLine.arguments.count == 2 || alignedWithSpout else { fatalError("Usage: PourFrames <output-directory> [--along-spout]") }
let outDir = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

guard let engine = LatteFluidEngine() else {
  fputs("Metal device unavailable\n", stderr)
  exit(1)
}

var opt = LatteFluidEngine.RenderOptions()
opt.backgroundColor = SIMD3(244.0 / 255.0, 239.0 / 255.0, 231.0 / 255.0)
opt.cupRotation = -.pi / 2
opt.stageScale = 0.88

func saveImage(_ cg: CGImage, to url: URL) {
  guard let dest = CGImageDestinationCreateWithURL(url as CFURL, "public.jpeg" as CFString, 1, nil)
  else {
    fatalError("Cannot open destination \(url)")
  }
  CGImageDestinationAddImage(
    dest, cg, [kCGImageDestinationLossyCompressionQuality: 0.95] as CFDictionary)
  precondition(CGImageDestinationFinalize(dest))
}

func lerp(_ a: V, _ b: V, _ t: Float) -> V { a + (b - a) * t }

struct PourBuilder {
  var steps: [StepSample] = []

  mutating func pause(_ frames: Int) {
    for _ in 0..<frames {
      steps.append(StepSample(p: nil, flow: 0, height: 1, dir: .straight, spread: .normal))
    }
  }

  mutating func integrateBase(frames: Int = 115) {
    for i in 0..<frames {
      let t = Float(i) / Float(max(1, frames - 1))
      let ang = t * Float.pi * 4.0
      let r: Float = 0.28 * (1 - 0.50 * t)
      steps.append(
        StepSample(
          p: V(r * sin(ang), -0.02 + r * cos(ang)), flow: 0.86, height: 0.94, dir: .straight,
          spread: .normal))
    }
    pause(6)
  }

  mutating func pushPetal(
    from a: V, to b: V, frames: Int, flow: Float = 0.86, height: Float = 0.04, spread: S = .normal,
    pauseAfter: Int = 9
  ) {
    for i in 0..<frames {
      let t = Float(i) / Float(max(1, frames - 1))
      steps.append(
        StepSample(p: lerp(a, b, t), flow: flow, height: height, dir: .straight, spread: spread))
    }
    if pauseAfter > 0 { pause(pauseAfter) }
  }

  mutating func wiggle(
    from a: V, to b: V, frames: Int, cycles: Float, amp0: Float, amp1: Float, flow: Float = 0.82,
    height: Float = 0.04, spread: S = .normal
  ) {
    for i in 0..<frames {
      let t = Float(i) / Float(max(1, frames - 1))
      let base = lerp(a, b, t)
      let amp = amp0 + (amp1 - amp0) * t
      let xOff = amp * sin(2 * Float.pi * cycles * t)
      steps.append(
        StepSample(p: base + V(xOff, 0), flow: flow, height: height, dir: .straight, spread: spread)
      )
    }
  }

}

struct CapturedPour {
  let id: String
  let build: () -> [StepSample]
  let captureIndices: [Int]
}
extension PourBuilder {
  mutating func liftLine(_ a: V, _ b: V, _ n: Int, _ q: Float, _ s: S) {
    for i in 0..<n {
      let t = Float(i) / Float(n - 1)
      let u = t * t * (3 - 2 * t)
      let high = min(1, t * 3)
      let h: Float = 0.06 + 0.92 * (high * high * (3 - 2 * high))
      let flow = q * (1 - 0.4 * t)
      steps.append(.init(p: lerp(a, b, u), flow: flow, height: h, dir: .straight, spread: s))
    }
    pause(10)
  }
}

let cases: [CapturedPour] = [
  CapturedPour(
    id: "heart",
    build: {
      var b = PourBuilder()
      b.integrateBase(frames: 105)
      b.pushPetal(
        from: V(0, -0.18), to: V(0, -0.01), frames: 28, flow: 0.64, spread: .normal, pauseAfter: 0)
      b.liftLine(V(0, -0.01), V(0, 0.76), 39, 0.88, .normal)
      return b.steps
    }, captureIndices: [104, 119, 138, 149, 187]),
  CapturedPour(
    id: "tulip",
    build: {
      var b = PourBuilder()
      b.integrateBase(frames: 105)
      b.wiggle(
        from: V(0, 0.07), to: V(0, 0.12), frames: 32, cycles: 2.5, amp0: 0.20, amp1: 0.14,
        flow: 0.68, spread: .normal)
      b.pause(9)
      b.pushPetal(from: V(0, -0.14), to: V(0, 0.00), frames: 27, flow: 0.68, spread: .normal)
      b.pushPetal(
        from: V(0, -0.36), to: V(0, -0.24), frames: 24, flow: 0.68, spread: .normal, pauseAfter: 0)
      b.liftLine(V(0, -0.24), V(0, 0.84), 40, 0.93, .normal)
      return b.steps
    }, captureIndices: [104, 142, 178, 211, 261]),
  CapturedPour(
    id: "rosetta",
    build: {
      var b = PourBuilder()
      b.integrateBase(frames: 105)
      b.wiggle(
        from: V(0, 0.13), to: V(0, -0.60), frames: 94, cycles: 6.5, amp0: 0.23, amp1: 0.03,
        flow: 0.66, spread: .normal)
      b.pushPetal(
        from: V(0, -0.60), to: V(0, -0.56), frames: 13, flow: 0.66, spread: .normal, pauseAfter: 0)
      b.liftLine(V(0, -0.56), V(0, 0.84), 41, 0.90, .normal)
      return b.steps
    }, captureIndices: [104, 140, 179, 217, 268]),
]
for c in cases {
  let steps = c.build()
  engine.reset(newSeed: false)
  let folder = outDir.appendingPathComponent(c.id, isDirectory: true)
  try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

  let captureIndices = c.captureIndices
  precondition(captureIndices == captureIndices.sorted() && captureIndices.last == steps.count - 1)
  var nextCap = 0
  let t0 = CFAbsoluteTimeGetCurrent()

  for (idx, s) in steps.enumerated() {
    let diskRel: V? = s.p.map { alignedWithSpout ? V(-$0.x,-$0.y) : V(-$0.y,$0.x) }
    engine.stepTouch(
      diskRel: diskRel,
      flow: s.flow,
      height: s.height,
      directionMode: s.dir,
      spreadMode: s.spread,
      dt: 1.0 / 60.0,
      recordUndo: false
    )
    while nextCap < captureIndices.count && idx == captureIndices[nextCap] {
      do {
        guard let img = engine.snapshotImage(size: 512, options: opt) else {
          fatalError("Could not read Metal frame")
        }
        saveImage(
          img, to: folder.appendingPathComponent(String(format: "step_%02d.jpg", nextCap + 1)))
      }
      nextCap += 1
    }
  }
  let elapsedMS = (CFAbsoluteTimeGetCurrent() - t0) * 1000.0
  do {
    guard let finalImg = engine.snapshotImage(size: 900, options: opt) else {
      fatalError("Could not read final image")
    }
    saveImage(finalImg, to: outDir.appendingPathComponent("\(c.id)_final.jpg"))
  }
  print(
    "\(c.id): \(steps.count) frames, \(String(format: "%.1f", engine.milkML)) mL, \(String(format: "%.2f", elapsedMS / Double(steps.count))) ms/frame"
  )
}
