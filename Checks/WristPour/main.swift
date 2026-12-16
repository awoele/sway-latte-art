import Foundation
import simd

func expect(_ ok: @autoclosure () -> Bool, _ message: String) { if !ok() { fatalError(message) } }
let I = simd_quatd(angle: 0, axis: SIMD3(0,1,0)), worldUp = SIMD3<Double>(0,0,1)
func rot(_ deg:Double, _ axis:SIMD3<Double>) -> simd_quatd { .init(angle:deg * .pi/180,axis:simd_normalize(axis)) }
var runs=0
for hand in PourHand.allCases { for flipped in [false,true] { for inverted in [false,true] { for oblique in [false,true] {
    let side = flipped ? -1.0 : 1.0
    let forward = SIMD3<Double>(0,side,0), axis = simd_normalize(forward + SIMD3(oblique ? 0.2*side : 0,0,oblique ? 0.14 : 0))
    let mount = rot(73,worldUp)*rot(9,SIMD3(1,0,0)); let g0=mount.inverse.act(-worldUp)
    let global: (simd_quatd)->simd_quatd = { let v=mount*$0; return inverted ? v.inverse : v }
    var s=WristPourCore(hand:hand,crownOnLeft:flipped), time=1.0
    func feed(_ relative:simd_quatd, _ n:Int=1, still:Bool=true) {
        for _ in 0..<n { time += 1/30; s.ingest(.init(attitude:global(relative),gravity:relative.inverse.act(g0),still:still,time:time)) }
    }
    let inward=rot(32*hand.polarity,axis)
    s.begin(); expect(s.phase == .idle,"blocked before setup")
    s.calibrate(); feed(I,25,still:false); expect(s.phase == .neutral,"moving neutral must fail")
    feed(I,22); expect(s.phase == .tip,"held upright")
    feed(rot(35,g0),23); expect(s.phase == .tip,"yaw-only must never teach tilt")
    feed(inward,22); expect(s.phase == .ready && s.flow == 0,"learn real tilt dry")
    s.begin(); feed(inward,14); expect(s.flow == 0 && !s.released,"no flow starting tilted")
    feed(I,12); expect(s.released && s.flow == 0,"returned to upright")
    feed(rot(18*hand.polarity,axis)); let slow=s.flow
    feed(inward); expect(s.flow > slow && slow > 0 && abs(s.x)+abs(s.y)<0.001,"continuous tilt without moving aim")
    let naturalFlow=s.flow
    let right=simd_normalize(simd_cross(axis,-g0)); let down=simd_normalize(simd_cross(axis,right))
    for (dx,dy) in [(0.35,0.0),(-0.35,0.0),(0.0,-0.3),(0.0,0.3)] {
        let target=simd_normalize(axis+right*dx+down*dy); let swing=simd_quatd(from:axis,to:target)
        feed(swing*inward); expect(abs(s.flow-naturalFlow)<0.001,"swing-twist flow independent")
        expect(dx == 0 ? abs(s.x)<0.001 : s.x*dx>0.08,"horizontal aim orientation")
        expect(dy == 0 ? abs(s.y)<0.001 : s.y*dy>0.06,"vertical aim orientation")
    }
    feed(rot(-22*hand.polarity,axis)); expect(s.flow == 0,"reverse tilt dry")
    feed(inward); feed(I); expect(s.flow == 0,"upright cuts immediately")
    feed(inward); time+=0.4; feed(inward); expect(s.phase == .ready && s.flow == 0 && !s.released,"stale gap disarms")
    s.begin(); feed(I,12); feed(inward); s.pause(); expect(!s.released && s.flow == 0 && s.phase == .ready,"pause disarms")
    s.calibrate(); expect(s.phase == .neutral && s.flow == 0 && !s.released,"recal resets")
    s.ingest(.init(attitude:I,gravity:.init(.nan,0,0),still:true,time:time+0.1)); expect(s.lastTime == -.infinity,"invalid gravity discarded")
    runs += 1
} } } }
print("PASS \(runs) combinations: hands × crown sides × quaternion conventions × straight/oblique grip; neutral/tip stability, swing/tilt independence, left-right/up-down, dry calibration, pause, stale stop, invalid data.")
