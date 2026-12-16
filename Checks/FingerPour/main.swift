import Foundation
import simd

private func near(_ a: SIMD2<Float>, _ b: SIMD2<Float>) -> Bool { simd_distance(a, b) < 0.00001 }

typealias V = SIMD2<Float>
for rotation:Float in [0,.pi/2,.pi,-.pi/2,0.42] {
    for degrees:Float in [0,90,180,270,33] {
        let d = degrees / 180 * .pi
        let axis = FingerPourInput.onScreen(hydraulicAxis: V(sin(d),cos(d)), rotation:rotation)
        precondition(near(axis,V(sin(d+rotation),-cos(d+rotation))))
        func tip(_ p:V,_ lead:V?,_ gap:Float) -> V {
            let cup = FingerPourInput.position(p,fullRadius:150,liquidRadius:110,rotation:rotation,leadAlong:lead,offset:gap)
            let rel=FingerPourInput.liquidPosition(cup,radiusRatio:110/150.0,limit:0.985)
            return FingerPourInput.rotate(rel,by:rotation)*110
        }
        for gap:Float in [0,45,72] {precondition(simd_distance(tip(.zero,axis,gap),axis*gap)<0.00005)}
        let side=V(-axis.y,axis.x), finger=axis*100+side*18
        let delta=tip(finger,axis,72)-finger
        precondition(abs(simd_dot(delta,side))<0.00005 && simd_dot(delta,axis)>=0)
        precondition(abs(simd_length(tip(finger,axis,72))-108.35)<0.00005)
        precondition(simd_distance(tip(V(-41,30),nil,72),V(-41,30))<0.00005)
    }
}

// The last move arrives between refreshes. Only a deadline before the lift may use it.
func inputs(release: Double) -> [Int?] {
    var clock = FingerSampleClock()
    var current: Int? = 1
    var samples = [Int?]()
    func until(_ time: Double) {
        for _ in 0..<clock.advance(to: time) { samples.append(current) }
    }
    until(1)
    until(1.019)
    current = 2
    until(release)
    current = nil
    until(1.0501)
    return samples
}
precondition(inputs(release: 1.032) == [1, nil, nil])
precondition(inputs(release: 1.034) == [1, 2, nil])
print("PASS four cardinal + oblique headings × five rotations, rim, stylus/follow/still, current fill and release on either side of a sample deadline")
