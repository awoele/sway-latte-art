import Foundation

enum PitcherHeightControl {
    case idle
    case holding
    case sliding(target: Double)

    func advance(from height: Double, base: Double, dt: Double) -> Double {
        switch self {
        case .holding:
            // Match the nozzle's manual travel time (250 ms over its full range).
            return min(1, height + 4 * dt)
        case .sliding(let target):
            return height + (target - height) * (1 - exp(-dt / 0.024))
        case .idle:
            let distance = base - height
            guard abs(distance) > 0.001 else { return base }
            let travel = min(abs(distance), 2.55 * dt)
            return height + (distance > 0 ? travel : -travel)
        }
    }
}
