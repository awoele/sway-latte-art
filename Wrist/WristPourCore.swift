import Foundation
import simd

enum PourHand: String, CaseIterable {
    case left, right
    var name: String { self == .left ? "左手" : "右手" }
    var wrist: String { self == .left ? "左腕" : "右腕" }
    var polarity: Double { self == .left ? 1 : -1 }
}

/// All vectors except the attitude itself are in device coordinates. No absolute position is inferred.
struct CupReading {
    var attitude: simd_quatd
    var gravity: SIMD3<Double>
    var still: Bool
    var time: Double
    var valid: Bool {
        time.isFinite && (0..<4).allSatisfy { attitude.vector[$0].isFinite } &&
        (0.75...1.25).contains(simd_length(attitude.vector)) && (0.8...1.2).contains(simd_length(gravity))
    }
}

struct WristPourCore {
    enum Phase: Equatable { case idle, neutral, tip, recenter, ready, running }
    private(set) var phase: Phase = .idle
    private(set) var flow = 0.0, x = 0.0, y = 0.0
    private(set) var released = false
    private(set) var lastTime = -Double.infinity
    private(set) var hand: PourHand
    private let crown: Double
    private var neutral: CupReading?, anchor: CupReading?
    private var axis = SIMD3<Double>(0,1,0), lateral = SIMD3<Double>(1,0,0), depth = SIMD3<Double>(0,0,-1)
    private var polarity = 1.0, fullAngle = 50.0, releaseSince: Double?
    private var conjugated = false
    static let resumeWindow = 45.0
    private var returnDeadline: Double?
    /// Only keep short-lived calibration in memory. A new Core Motion session can have an arbitrary yaw.
    mutating func resumeIfPossible(gap: Double, samePlacement: Bool, now: Double) -> Bool {
        guard samePlacement, gap.isFinite, (0...Self.resumeWindow).contains(gap), now.isFinite,
              neutral != nil, phase == .ready || phase == .running else { calibrate(); return false }
        pause(); phase = .recenter; anchor = nil; lastTime = -.infinity; x = 0; y = 0
        returnDeadline = now + 5; return true
    }
    init(hand: PourHand, crownOnLeft: Bool) { self.hand = hand; self.crown = crownOnLeft ? -1 : 1 }
    mutating func calibrate() {
        self = Self(hand: hand, crownOnLeft: crown < 0); phase = .neutral
    }
    mutating func begin() { guard phase == .ready else { return }; phase = .running; released = false; releaseSince = nil; flow = 0 }
    mutating func pause() {
        if phase == .running { phase = .ready }
        released = false; releaseSince = nil; flow = 0
    }
    private func change(_ from: simd_quatd, _ to: simd_quatd, inverse: Bool) -> simd_quatd {
        let r = inverse ? from * to.inverse : from.inverse * to
        let q = r.normalized
        return q.real < 0 ? simd_quatd(vector: -q.vector) : q
    }
    private mutating func held(_ s: CupReading) -> Bool {
        guard s.still else { anchor = nil; return false }
        guard let a = anchor, abs(simd_dot(a.attitude.normalized.vector, s.attitude.normalized.vector)) >= cos(2.5 * .pi/360) else { anchor = s; return false }
        return s.time - a.time >= 0.45
    }
    mutating func ingest(_ s: CupReading) {
        guard s.valid, s.time > lastTime else { return }
        if s.time - lastTime > 0.24 { anchor = nil; if phase == .running { pause() } }
        lastTime = s.time
        switch phase {
        case .idle: return
        case .recenter:
            guard let n = neutral, let end = returnDeadline, s.time <= end else { calibrate(); return }
            // World heading may reset when sampling restarts. Compare device-frame gravity, then
            // replace the neutral quaternion, never reuse the stale world-frame heading.
            guard simd_dot(simd_normalize(n.gravity), simd_normalize(s.gravity)) > cos(12 * .pi/180) else { anchor = nil; return }
            guard held(s) else { return }; neutral = s; anchor = nil; phase = .ready; returnDeadline = nil
        case .neutral:
            guard held(s) else { return }; neutral = s; anchor = nil; phase = .tip
        case .tip:
            guard let n = neutral else { return }
            // A genuine pour changes the direction of gravity in the watch frame; a horizontal swing does not.
            let g0 = simd_normalize(n.gravity), g1 = simd_normalize(s.gravity)
            guard simd_dot(g0, g1) < cos(13 * .pi/180) else { anchor = nil; return }
            let a = change(n.attitude, s.attitude, inverse: false), b = change(n.attitude, s.attitude, inverse: true)
            // Compare predictions to the measured gravity. This also makes the reference independent of world heading.
            let useB = simd_distance_squared(b.inverse.act(g0), g1) + 0.000001 < simd_distance_squared(a.inverse.act(g0), g1)
            let r = useB ? b : a
            let degrees = 2 * atan2(simd_length(r.imag), r.real) * 180 / .pi
            guard (18...77).contains(degrees) else { anchor = nil; return }
            guard held(s) else { return }
            conjugated = useB; polarity = hand.polarity
            let forearm = SIMD3<Double>(0, crown, 0)
            axis = simd_normalize(r.imag) * polarity
            if simd_dot(axis, forearm) < -0.02 { axis = -axis; polarity = -polarity }
            let align = simd_quatd(from: forearm, to: axis)
            let side = simd_cross(axis, -g0)
            if simd_length(side) > 0.3 {
                lateral = simd_normalize(side); depth = simd_normalize(simd_cross(axis, lateral))
            } else {
                lateral = align.act(SIMD3<Double>(crown,0,0)); depth = align.act(SIMD3<Double>(0,0,-1))
            }
            fullAngle = min(62, max(31, degrees * 1.15)); anchor = nil; phase = .ready
        case .running, .ready:
            guard let n = neutral else { return }
            let r = change(n.attitude, s.attitude, inverse: conjugated)
            let pointed = r.act(axis), p = simd_dot(r.imag, axis)
            guard hypot(r.real, p) > 0.15, simd_dot(pointed, axis) > 0.16 else { pause(); return }
            let range = sin(43 * Double.pi/180)
            x = min(1, max(-1, simd_dot(pointed, lateral) / range)); y = min(1, max(-1, simd_dot(pointed, depth) / range))
            let angle = 2 * atan2(p, r.real) * polarity * 180 / .pi
            guard phase == .running else { flow = 0; return }
            if !released {
                flow = 0
                guard abs(angle) <= 7, simd_dot(pointed, axis) > cos(22 * .pi/180) else { releaseSince = nil; return }
                if releaseSince == nil { releaseSince = s.time }
                released = s.time - (releaseSince ?? s.time) >= 0.14; return
            }
            let f = min(1, max(0, (angle - 8) / (fullAngle - 8)))
            flow = f*f*(3-2*f)
        }
    }
}
