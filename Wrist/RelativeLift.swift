import Foundation
import simd

/// Knob-free relative control, not a tracker of absolute position. Input is Core Motion's
/// gravity-free *apparent* acceleration in g, measured along device axes; gravity points down.
/// Local height remains latched between bounded motion episodes. No long-running double integration.
struct RelativeLift {
    private(set) var height = 0.06
    private var last: Double?, previous = 0.0, bias = 0.0
    private var sign = 0.0, duration = 0.0, quiet = 0.0, velocity = 0.0, travel = 0.0, start = 0.06
    private var confirmed = false, braking = false, needsQuiet = true, rest = 0.0
    mutating func reset(height: Double) {
        self = Self(); self.height = height.isFinite ? min(1,max(0,height)) : 0.06
    }
    private mutating func end(_ settle: Bool) {
        sign = 0; duration = 0; quiet = 0; velocity = 0; travel = 0; previous = 0; confirmed = false; braking = false; rest = 0; needsQuiet = settle
    }
    mutating func sample(acceleration a: SIMD3<Double>, gravity g: SIMD3<Double>, rotation w: SIMD3<Double>, time: Double, enabled: Bool) {
        guard time.isFinite else { end(true); last = nil; return }
        if let last, time <= last { return }
        let before = last; last = time
        let gl = simd_length(g), al = simd_length(a), spin = simd_length(w)
        guard enabled, (0.8...1.2).contains(gl), al.isFinite, spin.isFinite, al < 2.2, spin < 6.5,
              let before, time - before <= 0.12 else { end(true); return }
        let dt = time-before, down = g/gl, raw = simd_dot(a,down), z = raw-bias
        let horizontal = simd_length(a - raw*down)
        if sign == 0 {
            if abs(z) < 0.028 && horizontal < 0.11 && spin < 1.4 {
                rest += dt; bias += (raw-bias)*min(1,dt/1.8); bias = max(-0.025,min(0.025,bias))
                if rest >= 0.10 { needsQuiet = false }
            } else { rest = 0 }
            guard !needsQuiet, spin < 3.4, abs(z) > max(0.033,0.016 + horizontal*0.55) else { return }
            sign = z > 0 ? 1 : -1; start = height; previous = 0
        }
        duration += dt
        if duration > 1.15 || (horizontal > 0.40 && horizontal > abs(z)*2.8) || spin > 4.4 { end(true); return }
        let longitudinal = sign*z
        if !confirmed && (longitudinal < -0.028 || (duration > 0.16 && velocity < 0.034)) { end(true); return }
        // Quiet alone is not sufficient to stop: acceleration is also near zero during a constant-speed lift.
        if longitudinal < -0.024 && confirmed { braking = true }
        quiet = abs(z) < 0.018 ? quiet+dt : 0
        let acc = (abs(z) < 0.008 ? 0 : longitudinal)*9.80665
        let oldV = velocity
        velocity = min(0.95,max(0,velocity + 0.5*(previous+acc)*dt)); previous = acc
        travel += (oldV+velocity)*0.5*dt
        if !confirmed, longitudinal > 0.018, duration >= 0.055, velocity >= 0.034, travel >= 0.0016 { confirmed = true }
        if confirmed { height = min(1,max(0,start+sign*travel/0.145)) }
        if (confirmed && braking && (velocity <= 0.018 || quiet > 0.09)) || quiet >= 0.32 || (!confirmed && quiet > 0.055) { end(true) }
    }
}
