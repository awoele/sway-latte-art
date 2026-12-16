// Inspect the first visible milk in the rendered cup, independently of the cursor overlay.
import Foundation
import simd

let engine = LatteFluidEngine(seed: 7)!
let viewSide: Float = 390
let imageScale: Float = 1.5
let pixels = Int(viewSide * imageScale)
typealias Point = SIMD2<Float>

func pixelsOfCup(_ options: LatteFluidEngine.RenderOptions) -> Data {
    engine.snapshotImage(size: pixels, options: options)!.dataProvider!.data! as Data
}

func milkOffset(from center: Point, baseline: Data, current: Data) -> Point? {
    var offset = Point.zero
    var weight: Float = 0
    for y in Int(center.y)-32...Int(center.y)+32 {
        for x in Int(center.x)-32...Int(center.x)+32 {
            let green = (y * pixels + x) * 4 + 1
            let change = Float(Int(current[green]) - Int(baseline[green]))
            if change > 25 {
                offset += (Point(Float(x) + 0.5, Float(y) + 0.5) - center) * change
                weight += change
            }
        }
    }
    return weight > 150 ? offset / (weight * imageScale) : nil
}

print("touchX,touchY,bearing,rotation,tick,whiteDX,whiteDY,guideDY")
for touch in [Point.zero, Point(28, -30), Point(-32, 24)] {
    for rotation: Float in [0, 0.73, -.pi / 2] {
        for bearing: Float in [0, 90, 180, 270] {
            engine.reset(newSeed: false)
            var options = LatteFluidEngine.RenderOptions()
            options.stageScale = 0.95
            options.cupRotation = rotation
            let baseline = pixelsOfCup(options)
            let center = (Point(repeating: viewSide / 2) + touch) * imageScale
            var foundFirst = false
            for tick in 1...18 {
                let scale = viewSide * options.stageScale
                let radius = scale * engine.currentLiquidRadius
                let fullRadius = scale * LatteFluidEngine.fullLiquidRadius
                let cup = FingerPourInput.position(touch, fullRadius: fullRadius, liquidRadius: radius,
                                                   rotation: rotation, leadAlong: nil, offset: 0)
                let position = FingerPourInput.liquidPosition(cup, radiusRatio: radius / fullRadius, limit: 0.985)
                engine.stepTouch(diskRel: position, flow: 0.75, height: 0.04, directionMode: .straight,
                                 dt: 1/60, recordUndo: false, controls: .init(angleDegrees: bearing))
                if foundFirst && tick != 18 { continue }
                guard let delta = milkOffset(from: center, baseline: baseline, current: pixelsOfCup(options)) else { continue }
                let guide = FingerPourInput.rotate(engine.nozzleReading!.position, by: rotation) * (scale * engine.currentLiquidRadius)
                print("\(touch.x),\(touch.y),\(bearing),\(rotation),\(tick),\(delta.x),\(delta.y),\(guide.y-touch.y)")
                if !foundFirst {
                    precondition(abs(delta.y) < 0.25 && abs(guide.y - touch.y) < 0.05, "First milk missed the touch vertically")
                    foundFirst = true
                }
            }
            precondition(foundFirst, "No visible milk near the touch")
        }
    }
}
