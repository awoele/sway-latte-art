import Foundation

for hz in [30, 60, 120] {
    let dt = 1 / Double(hz)
    var h = 0.04
    for _ in 0..<(hz / 5) {
        let next = PitcherHeightControl.holding.advance(from: h, base: 0.04, dt: dt)
        precondition(next > h)
        h = next
    }
    precondition(abs(h - 0.84) < 1e-6)
    for _ in 0..<hz {
        h = PitcherHeightControl.holding.advance(from: h, base: 0.04, dt: dt)
    }
    precondition(h == 1)
    for target in [0.37, 0.83, 0.0] {
        for _ in 0..<hz {
            h = PitcherHeightControl.sliding(target: target).advance(from: h, base: target, dt: dt)
        }
        precondition(abs(h - target) < 1e-6)
        h = PitcherHeightControl.holding.advance(from: h, base: target, dt: dt)
        for _ in 0..<hz {
            h = PitcherHeightControl.idle.advance(from: h, base: target, dt: dt)
        }
        precondition(h == target)
    }
}
print("PASS first-frame lift, full range, arbitrary slide targets and return at 30/60/120 Hz")
