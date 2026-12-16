// Standalone deterministic acceptance for Wrist/RelativeLift.swift.
// Build from the PourLab directory (no Xcode or simulator required):
//   swiftc Wrist/RelativeLift.swift Checks/AutoHeight/main.swift -o /tmp/autoheight-check
//   /tmp/autoheight-check
// This file deliberately knows only the public RelativeLift API.
// No recordings, simulator trajectories, response calibration, or production internals.
//
// UNITS: controller height is normalized [0,1]; synthetic displacement = m; time = s; userAcceleration and gravity = g;
// rotation = rad/s. Standard gravity converts SI acceleration: 9.80665 m/s^2.
// SIGN CONTRACT: upward userAcceleration projects POSITIVELY onto normalized gravity.
// Thus for gravity=(0,0,-1), upward acceleration has NEGATIVE device z.
//
// WAVEFORM: x(t)=D*(10u^3-15u^4+6u^5), u=t/T, 0<=u<=1.
// v(t)=D/T*(30u^2-60u^3+30u^4).
// a(t)=D/T^2*(60u-180u^2+120u^3).
// x,v,a join rest continuously; v starts/ends at zero; a is positive then negative
// for an upward move, with signs reversed for a downward move. D is ground truth
// of the SYNTHETIC INPUT, not a promised measured output accuracy.
// Assertions demand direction, ordering, invariance and latching, NOT any fixed
// percentage of D. Epsilon is solely a one-millionth normalized-height guard.
// When testing amplitude ordering, begin far enough from either normalized boundary.

import Foundation
#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#endif

typealias V3 = SIMD3<Double>
let standardGravity = 9.80665
let epsilon = 0.000001
let zero = V3(repeating: 0)

func dot(_ a: V3, _ b: V3) -> Double { a.x*b.x + a.y*b.y + a.z*b.z }
func unit(_ a: V3) -> V3 {
    let length = sqrt(dot(a, a))
    precondition(length > 0)
    return a / length
}
func cross(_ a: V3, _ b: V3) -> V3 {
    V3(a.y*b.z-a.z*b.y, a.z*b.x-a.x*b.z, a.x*b.y-a.y*b.x)
}
func transverse(_ g: V3) -> V3 {
    let axis = abs(unit(g).x) < 0.8 ? V3(1,0,0) : V3(0,1,0)
    return unit(cross(unit(g), axis))
}
func waveAcceleration(_ t: Double, duration: Double, displacement: Double) -> Double {
    if t <= 0 || t >= duration { return 0 }
    let u = t / duration
    return displacement / (duration*duration) * (60*u - 180*u*u + 120*u*u*u)
}

var assertions = 0
var failures: [String] = []
func check(_ condition: Bool, _ message: String) {
    assertions += 1
    if !condition { failures.append(message); print("FAIL: \(message)") }
}
func close(_ a: Double, _ b: Double) -> Bool {
    a.isFinite && b.isFinite && abs(a-b) <= epsilon
}

struct Rig {
    var tracker = RelativeLift()
    var time = 0.0
    let hz: Double
    let gravity: V3
    var badHeight = false
    init(hz: Double = 60, gravity: V3 = V3(0,0,-1), height: Double = 0.06) {
        self.hz = hz
        self.gravity = gravity
        tracker.reset(height: height)
    }
    mutating func feed(acceleration: V3 = zero, gravityOverride: V3? = nil,
                       rotation: V3 = zero, enabled: Bool = true) {
        tracker.sample(acceleration: acceleration, gravity: gravityOverride ?? gravity,
                       rotation: rotation, time: time, enabled: enabled)
        if !tracker.height.isFinite { badHeight = true }
        time += 1/hz
    }
    mutating func rest(_ seconds: Double, enabled: Bool = true) {
        for _ in 0..<Int((seconds*hz).rounded()) { feed(enabled: enabled) }
    }
    mutating func move(_ displacement: Double, duration: Double,
                       enabled: Bool = true, sway: Bool = false) {
        let n = Int(ceil(duration*hz))
        // Uniform sampling through the first rest sample at/after T; the analytic
        // endpoint remains exactly T even when T is not aligned with a frame.
        for i in 0...n {
            let t = Double(i)/hz
            let aSI = waveAcceleration(t, duration: duration, displacement: displacement)
            var a = unit(gravity) * (aSI/standardGravity)
            if sway { a += transverse(gravity) * (0.025*sin(2*Double.pi*7*t)) }
            feed(acceleration: a, enabled: enabled)
        }
    }
}

struct Outcome { let initial: Double; let stopped: Double; let held: Double }
func exercise(_ label: String, displacement: Double, duration: Double, hz: Double,
              gravity: V3 = V3(0,0,-1), sway: Bool = false) -> Outcome {
    var r = Rig(hz: hz, gravity: gravity, height: displacement > 0 ? 0.06 : 0.90)
    r.rest(0.8)
    let initial = r.tracker.height
    r.move(displacement, duration: duration, sway: sway)
    // Permit a short fixed settling window, then require a stationary latch.
    r.rest(0.6)
    let stopped = r.tracker.height
    r.rest(2.0)
    let held = r.tracker.height
    check(!r.badHeight, "\(label): all heights finite")
    check(displacement > 0 ? stopped > initial+epsilon : stopped < initial-epsilon,
          "\(label): displacement direction must be recognized")
    check(close(stopped, held), "\(label): hold after stationary settling, no drift")
    print(String(format: "%@ input=%+.3fm T=%.2fs %.0fHz initial=%.6f stopped=%.6f held=%.6f",
                 label, displacement, duration, hz, initial, stopped, held))
    return Outcome(initial: initial, stopped: stopped, held: held)
}

print("RelativeLift independent acceptance | normalized output, inputs: metres, seconds, g, rad/s")
print("Quintic rest-to-rest trajectory; upward = positive projection onto unit gravity.")
print("Input displacements are synthetic truth, not empirical accuracy targets.")
let fresh = RelativeLift()
check(close(fresh.height, 0.06), "initial normalized height is 0.06")

// Two amplitudes, two durations, both sampling rates, both signs.
for hz in [30.0, 60.0] {
    for duration in [0.48, 0.65] {
        let smallUp = exercise("up 5cm", displacement: 0.05, duration: duration, hz: hz)
        let largeUp = exercise("up 10cm", displacement: 0.10, duration: duration, hz: hz)
        let smallDown = exercise("down 5cm", displacement: -0.05, duration: duration, hz: hz)
        let largeDown = exercise("down 10cm", displacement: -0.10, duration: duration, hz: hz)
        check(largeUp.stopped-smallUp.stopped > epsilon,
              "\(hz)Hz T=\(duration): 10cm rise distinguishable from 5cm rise")
        check(smallDown.stopped-largeDown.stopped > epsilon,
              "\(hz)Hz T=\(duration): 10cm lowering distinguishable from 5cm lowering")
    }
}

// Coordinate invariance: exact physical projection, including opposite orientation,
// side-on and arbitrary gravity, and mirrored left/right wrist poses.
let poses: [(String, V3)] = [
    ("upright", V3(0,0,-1)), ("inverted", V3(0,0,1)),
    ("side-on", V3(1,0,0)), ("arbitrary", unit(V3(2,-3,-4))),
    ("left wrist", unit(V3(0.4,0.3,-0.8))),
    ("right wrist", unit(V3(-0.4,0.3,-0.8)))
]
var poseReference: Double? = nil
for (name, g) in poses {
    check(abs(dot(unit(g)*(0.2), unit(g))-0.2) < 1e-12,
          "\(name): generator upward projection is +0.2g")
    let result = exercise(name, displacement: 0.05, duration: 0.60, hz: 60, gravity: g)
    if let reference = poseReference {
        check(close(result.stopped, reference), "\(name): identical physical input is pose invariant")
    } else { poseReference = result.stopped }
}

// Pure lateral acceleration: no vertical projection, even in arbitrary poses.
for (name, g) in poses {
    var r = Rig(gravity: g)
    r.rest(0.8)
    let baseline = r.tracker.height
    for i in 0..<180 {
        let t = Double(i)/60
        r.feed(acceleration: transverse(g)*(0.15*sin(2*Double.pi*1.5*t)))
    }
    r.rest(1.0)
    check(!r.badHeight && close(r.tracker.height, baseline), "\(name): pure lateral sway rejected")
}

// Tilt without translation. Gravity and rotation are analytic and consistent:
// g(t)=(sin(theta),0,-cos(theta)); theta=0.65*sin(2*pi*0.5*t).
// With body rate about +y, dg/dt=-omega cross g, hence omega.y=theta'.
for hand in [-1.0, 1.0] {
    var r = Rig()
    r.rest(0.8)
    let baseline = r.tracker.height
    for i in 0...240 {
        let t = Double(i)/60
        let theta = hand*0.65*sin(Double.pi*t)
        let rate = hand*0.65*Double.pi*cos(Double.pi*t)
        r.feed(gravityOverride: V3(sin(theta),0,-cos(theta)), rotation: V3(0,rate,0))
    }
    r.rest(1.0)
    check(!r.badHeight && close(r.tracker.height, baseline), "hand \(hand): pure cup tilt rejected")
}

// Orthogonal 7Hz sway noise superposed on the same independently generated rise.
for hz in [30.0, 60.0] {
    let clean = exercise("clean", displacement: 0.05, duration: 0.60, hz: hz)
    let noisy = exercise("with lateral noise", displacement: 0.05, duration: 0.60, hz: hz, sway: true)
    check(close(clean.stopped, noisy.stopped), "\(hz)Hz: purely transverse noise must not change projection response")
    // A small one-frame vertical spike is not a rest-to-rest physical lift.
    // Do not invent a zero-response threshold; require less effect than a real lift and no drift.
    var spike = Rig(hz: hz)
    spike.rest(0.8)
    let baseline = spike.tracker.height
    spike.feed(acceleration: unit(spike.gravity)*0.02)
    spike.rest(0.6)
    let settled = spike.tracker.height
    spike.rest(2.0)
    check(!spike.badHeight && close(settled, spike.tracker.height), "\(hz)Hz: small spike settles and holds")
    check(abs(settled-baseline)+epsilon < abs(clean.stopped-clean.initial),
          "\(hz)Hz: 0.02g single-frame spike smaller than genuine 5cm lift")
}

// Disabled full trajectory cannot accumulate hidden displacement upon re-enable.
var disabled = Rig()
disabled.rest(0.8)
let disabledBaseline = disabled.tracker.height
disabled.move(0.10, duration: 0.60, enabled: false)
check(close(disabled.tracker.height, disabledBaseline), "disabled motion does not update height")
disabled.rest(0.8, enabled: false)
disabled.rest(1.2)
check(!disabled.badHeight && close(disabled.tracker.height, disabledBaseline),
      "re-enable at rest does not replay disabled motion")
disabled.move(0.05, duration: 0.60)
disabled.rest(0.6)
check(disabled.tracker.height > disabledBaseline+epsilon, "enabled tracking resumes after disabled interval")

// Break motion with disabled state: no stale velocity may leak across restart.
var interrupted = Rig()
interrupted.rest(0.8)
for i in 0..<12 {
    interrupted.feed(acceleration: unit(interrupted.gravity) *
                     (waveAcceleration(Double(i)/60, duration: 0.60, displacement: 0.05)/standardGravity))
}
interrupted.rest(0.8, enabled: false)
let interruptionHeight = interrupted.tracker.height
interrupted.rest(1.5)
check(!interrupted.badHeight && close(interrupted.tracker.height, interruptionHeight),
      "disabled boundary clears incomplete-motion state")

// A two-second timestamp gap after an incomplete move is a discontinuity, not
// two seconds of unobserved acceleration. Compare at the first resumed sample.
var gap = Rig()
gap.rest(0.8)
for i in 0..<12 {
    gap.feed(acceleration: unit(gap.gravity) *
             (waveAcceleration(Double(i)/60, duration: 0.60, displacement: 0.05)/standardGravity))
}
let beforeGap = gap.tracker.height
gap.time += 2.0
gap.feed()
let afterGap = gap.tracker.height
gap.rest(1.5)
check(!gap.badHeight && close(beforeGap, afterGap), "timestamp gap does not integrate missing interval")
check(close(afterGap, gap.tracker.height), "gap clears stale state; resumed rest holds")

// Temporal boundaries: duplicate/backward timestamps must not cause NaN or drift.
var timing = Rig()
timing.rest(0.8)
let timingBaseline = timing.tracker.height
let stamp = timing.time
for t in [stamp, stamp, stamp-0.1, stamp+0.1] {
    timing.tracker.sample(acceleration: zero, gravity: timing.gravity, rotation: zero, time: t, enabled: true)
    check(timing.tracker.height.isFinite, "timestamp \(t): finite at duplicate/backward boundary")
}
timing.time = stamp+0.2
timing.rest(1.0)
check(close(timing.tracker.height, timingBaseline), "invalid time boundaries at rest do not change height")

// Reset of middle values and the zero-height boundary. No absent clamp bounds
// are asserted at zero; inspect actual reset result, then demand finite latch.
for h in [0.0, 0.04, 0.06, 0.09] {
    var r = Rig()
    r.rest(0.8)
    r.move(0.05, duration: 0.60)
    r.tracker.reset(height: h)
    let resetHeight = r.tracker.height
    if h > 0 { check(close(resetHeight, h), "reset restores requested middle value \(h)") }
    check(resetHeight.isFinite, "reset boundary \(h) produces finite height")
    r.rest(1.5)
    check(!r.badHeight && close(r.tracker.height, resetHeight), "reset \(h) clears pending motion and holds")
}

// Coast trajectory, optional observability probe, not an exact height target:
// smooth acceleration ramp r=0.15s, constant velocity c=0.35s, smooth deceleration.
// vRamp=V*(u-sin(2*pi*u)/(2*pi)), aRamp=V/r*(1-cos(2*pi*u)).
// Total D=V*(r+c)=0.10m, T=2r+c=0.65s. Acceleration is exactly zero
// throughout the coast. Acceleration alone cannot identify an already ongoing
// constant velocity without earlier state; no per-coast-frame response is asserted.
var coast = Rig()
coast.rest(0.8)
let coastStart = coast.tracker.height
let ramp = 0.15, cruise = 0.35, duration = 0.65
let velocity = 0.10/(ramp+cruise)
for i in 0...39 {
    let t = Double(i)/60
    let a: Double
    if t < ramp {
        a = velocity/ramp*(1-cos(2*Double.pi*t/ramp))
    } else if t <= ramp+cruise {
        a = 0
    } else if t < duration {
        a = -velocity/ramp*(1-cos(2*Double.pi*(t-ramp-cruise)/ramp))
    } else { a = 0 }
    coast.feed(acceleration: unit(coast.gravity)*(a/standardGravity))
}
coast.rest(0.6)
let coastStop = coast.tracker.height
coast.rest(2.0)
check(!coast.badHeight && close(coastStop, coast.tracker.height), "coasting probe: settled height holds")
print(String(format: "OBSERVATION coast D=0.10m T=0.65s normalized response=%+.6f (no exact displacement assertion)",
             coastStop-coastStart))

for h in [0.12, 0.90] {
    var r=Rig(height:h); r.rest(0.8); let delta=h<0.5 ? -0.10 : 0.10
    r.move(delta,duration:0.6); r.rest(0.55); let limit=h<0.5 ? 0.0 : 1.0
    check(close(r.tracker.height,limit), "clamps at floor or ceiling"); r.move(-delta*0.5,duration:0.6); r.rest(0.55)
    check(r.tracker.height>0 && r.tracker.height<1, "can move away from saturated height")
}
for hz in [30.0,60.0] {
    for distance in [-0.05,-0.10] {
        var floor=Rig(hz:hz,height:0.12);floor.rest(0.8);floor.move(distance,duration:0.60);floor.rest(0.6)
        check(close(floor.tracker.height,0), "\(hz)Hz \(distance)m from 12% reaches the floor")
    }
    var r=Rig(hz:hz,height:0.5);r.rest(0.7);r.feed(acceleration:unit(r.gravity)*0.80);r.rest(0.65)
    check(close(r.tracker.height,0.5), "one strong isolated tap is not a lift")
    for i in 0..<240 { let v=sin(Double(i)*0.5); r.feed(acceleration:transverse(r.gravity)*0.18*v+unit(r.gravity)*0.019*v) }
    r.rest(0.6);check(close(r.tracker.height,0.5),"slightly off-axis feather oscillation stays latched")
}
print("Assertions: \(assertions); failures: \(failures.count)")
if failures.isEmpty { print("PASS: deterministic RelativeLift acceptance"); exit(0) }
print("Synthetic acceptance failure is not a measured-accuracy claim. Review failed scene contracts.")
exit(1)
