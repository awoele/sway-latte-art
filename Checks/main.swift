import Foundation
import CoreGraphics
import simd

// Run: swiftc -O Core/LatteFluidEngine.swift Checks/main.swift -o /tmp/pour-fluid-checks && /tmp/pour-fluid-checks
var failures = 0
func check(_ cond: @autoclosure () -> Bool, _ name: String) {
    if cond() { print("PASS \(name)") }
    else { failures += 1; print("FAIL \(name)") }
}

func rgba(_ img: CGImage) -> [UInt8] {
    let data = img.dataProvider!.data!
    return Array(UnsafeBufferPointer(start: CFDataGetBytePtr(data)!, count: CFDataGetLength(data)))
}

func brightMilkPixels(_ buf: [UInt8], _ side: Int, region: (Double, Double) -> Bool) -> Int {
    var count = 0
    for y in 0..<side {
        let v = Double(y) / Double(side - 1)
        for x in 0..<side {
            let u = Double(x) / Double(side - 1)
            guard region(u, v) else { continue }
            let i = (y * side + x) * 4
            if buf[i] > 210 && buf[i + 1] > 195 && buf[i + 2] > 175 { count += 1 }
        }
    }
    return count
}

func meanLuma(_ buf: [UInt8], _ side: Int, region: (Double, Double) -> Bool) -> Double {
    var sum = 0.0, cnt = 0
    for y in 0..<side {
        let v = Double(y) / Double(side - 1)
        for x in 0..<side {
            let u = Double(x) / Double(side - 1)
            guard region(u, v) else { continue }
            let i = (y * side + x) * 4
            sum += 0.299 * Double(buf[i]) + 0.587 * Double(buf[i + 1]) + 0.114 * Double(buf[i + 2])
            cnt += 1
        }
    }
    return sum / Double(max(1, cnt))
}

guard let engine = LatteFluidEngine() else {
    print("FAIL Metal device unavailable")
    exit(1)
}

let side = 384
var opts = LatteFluidEngine.RenderOptions()
opts.showCup = false
let disk: (Double, Double) -> Bool = { u, v in hypot(u - 0.5, v - 0.5) < 0.36 }

// 1. Empty deep bowl: zero milk, low liquid radius
let empty = rgba(engine.snapshotImage(size: side, options: opts)!)
let emptyMean = meanLuma(empty, side, region: disk)
let emptyR = engine.currentLiquidRadius
check(brightMilkPixels(empty, side, region: disk) == 0 && engine.milkML == 0 && emptyR < 0.30, "空杯深碗浓缩油脂，无预设白奶")

// 2. Continuous height physics: 3% (dense foam) > 45% (soft mid fusion) > 98% (clean plunge)
func pourAtHeight(_ h: Float) -> (milkPx: Int, luma: Double, ml: Double, r: Float) {
    engine.reset(newSeed: false)
    for _ in 0..<40 { engine.step(diskRel: SIMD2(0.14, 0.0), flow: 0.80, height: h, dt: 1/60, waitUntilCompleted: true) }
    let buf = rgba(engine.snapshotImage(size: side, options: opts)!)
    return (brightMilkPixels(buf, side, region: disk), meanLuma(buf, side, region: disk), engine.milkML, engine.currentLiquidRadius)
}
let low = pourAtHeight(0.03)
let mid = pourAtHeight(0.45)
let high = pourAtHeight(0.98)
print(String(format: "MEASURE height 3%%/45%%/98%% milkPx=%d/%d/%d meanLuma=%.1f/%.1f/%.1f (empty %.1f)",
             low.milkPx, mid.milkPx, high.milkPx, low.luma, mid.luma, high.luma, emptyMean))
check(low.milkPx > 1400 && mid.milkPx > 120 && low.milkPx > mid.milkPx * 2 && high.milkPx < 80,
      "壶高为连续渐变物理（低位铺沫 > 中位融合 > 高位下沉），非两档开关")
check(low.r > emptyR + 0.015 && abs(low.ml - high.ml) < 0.05, "进奶时液面随杯身真实上升，体积一致")

// 3. Full-cup dipole wrap + Spread scaling
engine.reset(newSeed: false)
var times: [Double] = []
for i in 0..<130 {
    let t = Float(i) / 129.0
    let rel = SIMD2<Float>(-0.14 + 0.28 * t, 0.22 * sin(t * Float.pi * 2 * 3.5))
    let t0 = DispatchTime.now().uptimeNanoseconds
    engine.step(diskRel: rel, flow: 0.80, height: 0.03, directionMode: .straight, spreadMode: .normal, dt: 1/60, waitUntilCompleted: true)
    times.append(Double(DispatchTime.now().uptimeNanoseconds - t0) / 1e6)
}
let wingBuf = rgba(engine.snapshotImage(size: side, options: opts)!)
// With zero cup rotation the handle is at the bottom and a straight pour
// pushes upward. Sample both lateral wings on that side of the liquid disk.
let leftWing = brightMilkPixels(wingBuf, side) { u, v in v < 0.56 && u < 0.30 && hypot(u - 0.5, v - 0.5) < 0.375 }
let rightWing = brightMilkPixels(wingBuf, side) { u, v in v < 0.56 && u > 0.70 && hypot(u - 0.5, v - 0.5) < 0.375 }
check(leftWing > 450 && rightWing > 450, "直向出奶使左右两翼接近前方杯沿 (\(leftWing)/\(rightWing)px)")

// 4. Etch needle drags surface without adding milk volume
engine.lift()
let beforeEtchML = engine.milkML
let beforeEtchBuf = rgba(engine.snapshotImage(size: side, options: opts)!)
for i in 0..<24 {
    let t = Float(i) / 23.0
    engine.step(diskRel: SIMD2(0.35 - 0.70 * t, 0.0), flow: 0.8, height: 0.5, tool: .etch, dt: 1/60, waitUntilCompleted: true)
}
let afterEtchBuf = rgba(engine.snapshotImage(size: side, options: opts)!)
check(abs(engine.milkML - beforeEtchML) < 1e-6 && afterEtchBuf != beforeEtchBuf, "雕花针只牵拉表面纹理，不增加奶量")

// 5. Instant GPU undo restores both dye & detail bit-for-bit
check(engine.undo() && abs(engine.milkML - beforeEtchML) < 0.01, "即时撤销恢复奶量")
check(rgba(engine.snapshotImage(size: side, options: opts)!) == beforeEtchBuf, "撤销后液面与微泡细节逐像素还原")

// 6. Reset clears cup cleanly
engine.reset(newSeed: false)
check(engine.milkML == 0 && !engine.canUndo && rgba(engine.snapshotImage(size: side, options: opts)!) == empty, "重倒恢复干净深碗与零奶量")

let sorted = times.sorted()
let avg = sorted.reduce(0, +) / Double(sorted.count)
let p95 = sorted[Int(Double(sorted.count - 1) * 0.95)]
print(String(format: "MEASURE %@ 512² surface step: avg %.2f ms, p95 %.2f ms", engine.device.name, avg, p95))
check(p95 < 16.0, "Mac 离线执行的杯面更新 p95 低于 16 ms（不含屏幕显示）")
print(failures == 0 ? "ALL CHECKS PASSED" : "\(failures) CHECK(S) FAILED")
exit(failures == 0 ? 0 : 1)
