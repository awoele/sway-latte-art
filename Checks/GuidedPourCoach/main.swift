import Foundation

// Run from project root, without Xcode, UIKit, Metal, a simulator, or the network:
// swiftc Phone/GuidedPourCoach.swift Checks/GuidedPourCoach/main.swift -o /tmp/sway-guided-coach-check
// /tmp/sway-guided-coach-check
let root = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : FileManager.default.currentDirectoryPath
func load(_ id: String) throws -> GuidedMotionTrack {
    let url = URL(fileURLWithPath: root).appendingPathComponent("Phone/Assets.xcassets/Coach_\(id).dataset/cup.json")
    return try GuidedMotionTrack.decode(Data(contentsOf: url))
}
func check(_ condition: @autoclosure () -> Bool, _ message: String) {
    if !condition() { fatalError(message) }
}
func input(_ s: GuidedMotionTrack.Sample, _ dt: Double, _ amount: Double) -> GuidedPourCoach.Input {
    .init(point: s.down ? s.point : nil, height: s.h, flow: s.inputQ, down: s.down, dt: dt, amount: amount)
}
func replay(_ track: GuidedMotionTrack, slices: Int = 1,
            transform: (inout GuidedPourCoach.Input, GuidedMotionTrack.Sample) -> Void = { _, _ in }) -> GuidedPourCoach {
    var coach = GuidedPourCoach(track: track), amount = 0.0
    for sample in track.samples {
        for _ in 0..<slices {
            let dt = 1 / track.fps / Double(slices)
            amount = sample.volume ?? (amount + sample.q * dt * 11.25)
            var value = input(sample, dt, amount)
            transform(&value, sample)
            coach.consume(value)
        }
    }
    return coach
}

do {
    for id in ["heart", "tulip", "leaf", "wing", "duotulip", "quadtulip", "twinheart"] {
        let track = try load(id)
        for _ in 0..<3 {
            let success = replay(track)
            check(success.completed, "\(id): real successful trace failed at \(success.cursor): \(success.hint)")
            check(success.phaseProgress == 1 && success.phaseNumber == track.phases.count, "\(id): final state")
        }
        let sixtyHz = replay(track, slices: max(1, Int(60 / track.fps)))
        check(sixtyHz.completed, "\(id): native display-rate replay failed")
        check(replay(track, transform: { v, s in
            if s.down {
                v.point = s.point + SIMD2(0.02, -0.02)
                v.height = min(1, s.h + 0.02); v.flow = min(1, s.inputQ + 0.02)
            }
        }).completed, "\(id): reasonable learner tolerance rejected")
        check(!replay(track, transform: { v, _ in v.height = 0 }).completed, "\(id): always-low pitcher passed")
        check(!replay(track, transform: { v, _ in v.height = 1 }).completed, "\(id): always-high pitcher passed")
        check(!replay(track, transform: { v, _ in v.flow = 0 }).completed, "\(id): zero input passed")
        check(!replay(track, transform: { v, _ in v.down = true; v.point = .zero }).completed, "\(id): continuous static touch passed")
        check(!replay(track, transform: { v, s in if !s.down { v.down = true; v.point = s.point; v.flow = 0 } }).completed,
              "\(id): zero flow while still touching passed a release")
        check(!replay(track, transform: { v, s in if s.down { v.point = SIMD2(s.point.x, 0) } }).completed,
              "\(id): missing lateral movement passed")
        check(!replay(track, transform: { v, _ in v.pouringTool = false }).completed, "\(id): etching tool passed")
        check(!replay(track, transform: { v, _ in v.configurationHint = "请恢复本课设置" }).completed,
              "\(id): mismatched physical configuration passed")
        check(!replay(track, transform: { v, s in if s.phase > 0 { v.height = 0.04 } }).completed,
              "\(id): correct fusion followed by no real lift passed")
        check(!replay(track, transform: { v, s in if s.phase > 0 && s.down { v.flow = 0.95 } }).completed,
              "\(id): correct fusion followed by no flow taper passed")
        check(!replay(track, transform: { v, s in if s.phase > 0 && s.down { v.point = track.samples.first { $0.phase == 1 && $0.down }!.point } }).completed,
              "\(id): correct fusion followed by stationary pressing passed")
        if id == "leaf" {
            check(!replay(track, transform: { v, s in if s.phase == 1 && s.down { v.point = SIMD2(s.point.x, 0) } }).completed,
                  "leaf: correct fusion and retreat without oscillation passed")
        }

        var paused = GuidedPourCoach(track: track)
        for _ in 0..<600 { paused.consume(.init(point: nil, height: 0, flow: 0, down: false, dt: 1/60, amount: 0)) }
        check(paused.cursor == 0, "\(id): idle advanced pouring stage")
        var releaseGate = GuidedPourCoach(track: track)
        for sample in track.samples.prefix(while: { $0.down }) {
            releaseGate.consume(input(sample, 1/track.fps, 0))
        }
        let releaseCursor = releaseGate.cursor
        releaseGate.released()
        releaseGate.consume(.init(point: .zero, height: 1, flow: 0, down: true, dt: 1/track.fps, amount: 0))
        check(releaseGate.cursor == releaseCursor, "\(id): brief lift plus retouch falsely certified release")
        var full = GuidedPourCoach(track: track)
        full.consume(input(track.samples[0], 1/track.fps, 90))
        check(full.needsRetry && !full.completed && full.target == nil, "\(id): full cup did not offer retry")
        var waste = GuidedPourCoach(track: track)
        waste.consume(.init(point: .zero, height: 0, flow: 1, down: true, dt: 1/track.fps, amount: 13))
        check(!waste.needsRetry && !waste.completed && waste.target != nil, "\(id): off-route pouring disabled the lesson")

        // Snapshot copy is the same value type StudioModel stores beside engine undo.
        var partial = GuidedPourCoach(track: track)
        for sample in track.samples.prefix(5) { partial.consume(input(sample, 1/track.fps, 0)) }
        let saved = partial
        partial.consume(input(track.samples[5], 1/track.fps, 0))
        partial = saved
        check(partial.cursor == saved.cursor && partial.phaseProgress == saved.phaseProgress, "\(id): undo snapshot misaligned")
        var restoredAmount = 0.0
        for sample in track.samples.dropFirst(5) {
            restoredAmount += sample.q / track.fps * 11.25
            partial.consume(input(sample, 1/track.fps, restoredAmount))
        }
        check(partial.completed, "\(id): restored trace could not complete")
        check(GuidedPourCoach(track: track).cursor == 0, "\(id): retry was not fresh")

        var object = try JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: root).appendingPathComponent("Phone/Assets.xcassets/Coach_\(id).dataset/cup.json"))) as! [String: Any]
        var samples = object["samples"] as! [[String: Any]]
        samples[0].removeValue(forKey: "diskX"); object["samples"] = samples
        let corrupt = try JSONSerialization.data(withJSONObject: object)
        check((try? GuidedMotionTrack.decode(corrupt)) == nil, "\(id): incomplete landing data accepted")
        print("PASS \(id): real trace x3, 60Hz, wrong height/flow/contact/path/tool, idle, full/retry, undo snapshot, corrupt data")
    }
    print("PASS GuidedPourCoach pure Swift regression checks")
} catch { fatalError("Offline motion resource failed: \(error)") }
