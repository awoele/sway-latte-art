// macOS offscreen regression for the native PourLatte port; no phone, snapshot art or etch inputs.
import Foundation
import CoreGraphics
import simd

let engine = LatteFluidEngine()!
var opt = LatteFluidEngine.RenderOptions(); opt.stageScale = 0.88; opt.cupRotation = -.pi/2
func pixels() -> [UInt8] {
    let im = engine.snapshotImage(size: 360, options: opt)!
    let buf = im.dataProvider!.data!
    return Array(UnsafeBufferPointer(start: CFDataGetBytePtr(buf), count: CFDataGetLength(buf)))
}
func white(_ data: [UInt8]) -> Int {
    var n = 0
    for y in 94..<266 { for x in 94..<266 where (x-180)*(x-180)+(y-180)*(y-180)<86*86 {
        let i = (360*y+x)*4
        if data[i]>225 && data[i+1]>221 && data[i+2]>205 { n+=1 }
    }}; return n
}
func pour(_ height: Float, _ hz: Int, _ seconds: Double=1, undo: Bool=false) {
    for _ in 0..<Int((Double(hz)*seconds).rounded()) {
        engine.step(diskRel: SIMD2(0,0),flow:0.9,height:height,dt:1/Float(hz),recordUndo:undo)
    }
    engine.lift()
}
engine.reset(newSeed:false);let initial=pixels()
pour(1,120,0.65);let high=white(pixels());let highVolume=engine.milkML
engine.reset(newSeed:false);pour(0,120,0.65,undo:true);let low=white(pixels());let lowImage=pixels()
precondition(high == 0 && low > 300 && abs(engine.milkML-highVolume)<0.00001)
precondition(engine.undo() && engine.milkML == 0 && pixels()==initial)
pour(0,60,0.65);precondition(pixels()==lowImage,"60/120 Hz stationary replay diverged")
engine.reset(newSeed:false);pour(0,120,0.65);precondition(pixels()==lowImage,"reset/replay diverged")
let stationary = lowImage
engine.reset(newSeed:false)
for i in 0..<78 {
    let t=Float(i)/77
    engine.step(diskRel: SIMD2((t-0.5)*0.6,0.17*sin(t*6)),flow:0.9,height:0,directionMode:.free,dt:1/120,recordUndo:false)
}
engine.lift();precondition(pixels() != stationary,"free gesture did not change the result")
print("PASS high-only bright area=\(high); low-only=\(low); equal milk=\(String(format:"%.3f",highVolume)) mL; undo, deterministic reset/replay, 60/120 Hz, free input")
