import Foundation
import CoreMotion
import simd

/// Tracks phone tilt via CoreMotion and drives a smooth spring-damped cup & liquid slosh response.
/// Automatically stops sampling when disabled or when Reduce Motion is active.
final class CupMotionTracker {
    private let manager = CMMotionManager()
    private var running = false
    private var referenceGravity = SIMD2<Float>(0, 0)
    private var latestGravity = SIMD2<Float>(0, 0)
    private var hasGravity = false

    private(set) var tilt = SIMD2<Float>.zero
    private(set) var slosh = SIMD2<Float>.zero
    private var sloshVel = SIMD2<Float>.zero

    var isAvailable: Bool { manager.isDeviceMotionAvailable }

    func setEnabled(_ enabled: Bool) {
        if enabled && manager.isDeviceMotionAvailable {
            guard !running else { return }
            running = true
            manager.deviceMotionUpdateInterval = 1.0 / 60.0
            manager.startDeviceMotionUpdates()
        } else {
            if running {
                manager.stopDeviceMotionUpdates()
                running = false
            }
            hasGravity = false
            tilt = .zero
            slosh = .zero
            sloshVel = .zero
        }
    }

    /// Sets the phone's current holding posture as level (0, 0).
    func calibrateLevel() {
        if let motion = manager.deviceMotion {
            let g = SIMD2<Float>(Float(motion.gravity.x), Float(-motion.gravity.y))
            referenceGravity = g
            latestGravity = g
            hasGravity = true
        } else {
            referenceGravity = latestGravity
        }
        sloshVel = .zero
    }

    func step(dt: Float) {
        guard running else {
            tilt = .zero
            slosh = .zero
            sloshVel = .zero
            return
        }
        let clampedDT = min(0.033, max(0.004, dt))
        if let motion = manager.deviceMotion {
            let g = SIMD2<Float>(Float(motion.gravity.x), Float(-motion.gravity.y))
            if !hasGravity {
                referenceGravity = g
                hasGravity = true
            }
            latestGravity = g
        }
        let delta = latestGravity - referenceGravity
        let targetTilt = SIMD2<Float>(
            max(-1, min(1, delta.x * 2.2)),
            max(-1, min(1, delta.y * 2.2))
        )
        let follow = 1 - exp(-clampedDT / 0.085)
        tilt += (targetTilt - tilt) * follow

        // Spring-damper liquid slosh responds dynamically to tilt changes and settles naturally.
        let stiffness: Float = 26.0
        let damping: Float = 6.2
        let accel = (targetTilt - slosh) * stiffness - sloshVel * damping
        sloshVel += accel * clampedDT
        slosh += sloshVel * clampedDT
        let sloshLen = simd_length(slosh)
        if sloshLen > 1.0 {
            slosh /= sloshLen
            sloshVel *= 0.5
        }
    }

    deinit {
        if running { manager.stopDeviceMotionUpdates() }
    }
}
