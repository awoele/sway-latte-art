import Foundation
import simd

enum FingerPourInput {
    typealias V = SIMD2<Float>

    // Local cup space and UIKit are both y-down. Only the fluid's direction is y-up.
    static func rotate(_ p: V, by a: Float) -> V {
        let c = cos(a), s = sin(a)
        return V(c*p.x - s*p.y, s*p.x + c*p.y)
    }
    static func onScreen(hydraulicAxis: V, rotation: Float) -> V {
        rotate(V(hydraulicAxis.x, -hydraulicAxis.y), by: rotation)
    }
    // Direct fingers have a location but no measured azimuth. The user sets the
    // projected grip on screen; cup rotation only changes its local coordinates.
    static func localGripDegrees(screenDegrees: Float, rotation: Float) -> Float {
        screenDegrees - rotation * 180 / .pi
    }
    static func position(_ point: V, fullRadius: Float, liquidRadius: Float,
                         rotation: Float, leadAlong axis: V?, offset: Float) -> V {
        let r = max(1, liquidRadius) * 0.985
        let m = simd_length(point)
        var p = m > r ? point*(r/m) : point
        if let axis, offset > 0 {
            // Distance to the *current* rim along the jet: never slide sideways along the rim.
            let along = simd_dot(p, axis)
            let room = max(0, -along + sqrt(max(0, along*along + r*r - simd_length_squared(p))))
            p += axis * min(offset, room)
        }
        return rotate(p, by: -rotation) / max(1, fullRadius)
    }
    static func liquidPosition(_ point: V, radiusRatio: Float, limit: Float) -> V {
        let p = point / max(0.0001, radiusRatio)
        let length = simd_length(p)
        return length > limit ? p * (limit / length) : p
    }
}

// A lift closes only samples whose 60 Hz deadlines have elapsed.
struct FingerSampleClock {
    private var last: TimeInterval?
    private var remainder = 0.0
    static let tick = 1.0 / 60
    mutating func advance(to time: TimeInterval) -> Int {
        deadlines(through: time).count
    }
    mutating func deadlines(through time: TimeInterval) -> [TimeInterval] {
        defer { last = max(last ?? time, time) }
        guard let last, time > last else { return [] }
        remainder += min(time - last, 2 * Self.tick)
        let count = Int((remainder + 1e-9) / Self.tick)
        remainder = max(0, remainder - Double(count) * Self.tick)
        return (0..<count).map { time - remainder - Double(count - 1 - $0) * Self.tick }
    }
}
