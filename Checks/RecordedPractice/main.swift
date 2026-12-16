import Foundation
import simd
import Metal
import ImageIO

let assets = URL(fileURLWithPath: "Phone/Assets.xcassets")
// Pass an output directory to compare these native finishes with the learning cards.
let outputDirectory = CommandLine.arguments.dropFirst().first.map { URL(fileURLWithPath: $0, isDirectory: true) }
if let outputDirectory {
    try FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)
}
func load(_ work: String, practice: Bool = false) throws -> CupRecording {
    let name = practice ? PracticeReferenceAssets.name("Pour", workID: work) : "Pour_" + work
    let data = try Data(contentsOf: assets.appendingPathComponent(name + ".dataset/cup.json"))
    return try JSONDecoder().decode(CupRecording.self, from: data)
}
func rehearse(_ practice: RecordedPracticeSession, manual: Bool) {
    var ticks = 0
    while !practice.completed {
        let t = practice.target
        practice.advance(point: t?.diskRel, manual: manual, height: t?.height ?? 0, flow: t?.flow ?? 0, dt: 1/60)
        ticks += 1
        precondition(ticks < practice.reference.steps.count * 4)
    }
    let replay = CupPlayback(practice.reference, device: practice.engine.device)!
    replay.advance(by: 86400)
    precondition(replay.finished)
    let expected = replay.engine.snapshotImage(size: 300)!.dataProvider!.data! as Data
    let actual = practice.engine.snapshotImage(size: 300)!.dataProvider!.data! as Data
    precondition(actual == expected, "Following the entire track should reproduce the reference")
}
// Returning near the start is only a closed outline if the trace surrounds an area.
let outline: [SIMD2<Float>] = [[0,0], [1,0], [1,1], [0,1], [0,0.04]]
for scale: Float in [0.02, 0.2, 1] {
    let transformed = outline.map { SIMD2(-$0.y, $0.x) * scale + SIMD2(0.2, -0.3) }
    precondition(RecordedPracticeGuide.enclosesInterior(transformed))
    precondition(RecordedPracticeGuide.enclosesInterior(Array(transformed.reversed())))
    precondition(!RecordedPracticeGuide.enclosesInterior(Array(transformed.prefix(4))))
    precondition(!RecordedPracticeGuide.enclosesInterior([transformed[0], transformed[1], transformed[0]]))
}
let dirs = try FileManager.default.contentsOfDirectory(at: assets, includingPropertiesForKeys: nil)
let lessons = dirs.filter { $0.lastPathComponent.hasPrefix("PracticePour_") }
precondition(Set(lessons.map { String($0.deletingPathExtension().lastPathComponent.dropFirst(13)) }) == ["heart", "duotulip", "tulip", "quadtulip"])
for dir in dirs where dir.lastPathComponent.hasPrefix("Pour_") || lessons.contains(dir) {
    let revised = lessons.contains(dir)
    let id = String(dir.deletingPathExtension().lastPathComponent.dropFirst(revised ? 13 : 5))
    let recording = try load(id, practice: revised)
    let request = RecordedPracticeRequest(id: id, workID: id, title: id, instruction: "", drill: nil)
    precondition(request.recordingAsset == "Pour_" + id)
    var guide = RecordedPracticeGuide(request: request, recording: recording)!
    let practice = RecordedPracticeSession(recording)!
    if guide.strokes.count > 1 {
        var previous = 0.0
        for (n, range) in guide.strokes.enumerated() {
            guide.selectStroke(n)
            let pours = recording.steps[range].contains { $0.diskRel != nil && $0.tool == .pour && $0.flow > 0 && $0.dt > 0 }
            let limit = guide.strokeFillLimitML ?? 0
            precondition(pours ? limit > previous : limit == previous, "\(id) stroke \(n+1) allowance")
            if id == "fir" {
                if (2...26).contains(n + 1) { precondition(guide.detailStrokeSpeed == nil, "Open tree branches must follow hand speed") }
                if n + 1 == 27 { precondition((guide.detailStrokeSpeed ?? 0) > 0, "Keep the star open") }
            }
            if id == "wreath" {
                if [39, 41].contains(n + 1) { precondition((guide.detailStrokeSpeed ?? 0) > 0, "Keep ribbon loops open") }
                if n + 1 == 43 { precondition(guide.detailStrokeSpeed == 0, "Keep the ribbon knot visible") }
            }
            previous = limit
        }
        precondition(previous == LatteFluidEngine.cupCapacityML || previous == 0)
    }
    if id == "fir" {
        guide.selectStroke(27)
        let snow = guide.currentStep!
        precondition(abs(snow.flow - 0.20) < 1e-6 && abs(snow.height - 0.37) < 1e-6)
        guide.finishTraceOnLift(touchedDot: guide.isDotTarget(snow.diskRel!))
        precondition(guide.readyToLift && guide.index == guide.pouringEnds[27])
        guide.reset()
        let start = guide.index
        let p = guide.currentStep!.diskRel!
        for _ in 0..<180 { _ = guide.advance(point: p, down: true, height: 0.94, dt: 1/60) }
        precondition(guide.index == start, "The fusion guide must wait for the hand to move")
        guide.selectStroke(1)
        precondition(guide.lineSpeedCeiling != nil)
    }
    if id == "twinheart" {
        guide.selectStroke(1)
        let start = guide.strokes[1].lowerBound
        let end = guide.pouringEnds[1]
        let first = recording.steps[start]
        for _ in 0..<90 {
            _ = guide.advance(point: first.diskRel, down: true, height: Double(first.height), dt: 1/60)
        }
        precondition(guide.index == start, "Holding the starting point must not advance to a later loop")
        for i in start..<end {
            let step = recording.steps[i]
            for _ in 0..<2 {
                _ = guide.advance(point: step.diskRel, down: true, height: Double(step.height), dt: 1/60)
            }
            if i < end - 5 {
                precondition(abs(guide.index - i) <= 5, "Half-speed tracing skipped a winding at sample \(i)")
            }
        }
        precondition(guide.readyToLift)
    }
    // A tap cannot shortcut a moving stroke. When the learner has traced
    // into the tail, a lift can finish even with the finger off the exact tip.
    for (n, range) in guide.strokes.enumerated() {
        guide.selectStroke(n)
        let first = recording.steps[range.lowerBound]
        _ = guide.advance(point: first.diskRel, down: true, height: Double(first.height), dt: 1/60)
        guide.finishTraceOnLift(touchedDot: false)
        precondition(!guide.readyToLift)
        if guide.strokeRefSpeeds[n] == 0 {
            precondition(guide.isDotTarget(first.diskRel!))
            precondition(!guide.isDotTarget(first.diskRel! + SIMD2(0.4, 0)))
            guide.finishTraceOnLift(touchedDot: true)
        } else {
            var length: Float = 0
            for i in (range.lowerBound+1)..<guide.pouringEnds[n] {
                let frame = recording.steps[i]
                length += simd_distance(recording.steps[i-1].diskRel!, frame.diskRel!)
                _ = guide.advance(point: frame.diskRel, down: true, height: Double(frame.height), dt: Double(frame.dt))
                if length >= guide.strokeLengths[n] * 0.9 { break }
            }
            guide.finishTraceOnLift(touchedDot: false)
        }
        precondition(guide.readyToLift, "\(id): tail did not finish stroke \(n+1)")
        _ = guide.handleLift(requireEndpoint: true)
    }
    // Trace every work slowly with a varying touch offset and quickly with a steady
    // offset. Both must reach the end of each stroke before a lift can advance.
    for fast in [false, true] {
        guide.reset()
        for (n, range) in guide.strokes.enumerated() {
            precondition(guide.stroke == n)
            let end = guide.pouringEnds[n]
            for i in range.lowerBound..<end {
                if fast && !guide.currentStrokeIsStationary && (i-range.lowerBound)%2 == 1 && i+1 < end { continue }
                let step = recording.steps[i]
                for sample in 0..<(fast ? 1 : 2) {
                    let offset = SIMD2(sin(Float(n+sample))*0.012, cos(Float(n))*0.014)
                    _ = guide.advance(point: step.diskRel! + offset, down: true,
                                      height: Double(step.height), dt: Double(step.dt))
                }
            }
            precondition(guide.readyToLift, "\(id): trace stopped at stroke \(n+1)")
            _ = guide.handleLift(requireEndpoint: true)
        }
        precondition(guide.completed)
    }
    for p in [SIMD2<Float>?.none, SIMD2(1, 1)] {
        practice.advance(point: p, manual: false, height: 0, flow: 0, dt: 0.05)
        precondition(practice.index == 0 && practice.engine.milkML == 0)
    }
    precondition(abs(practice.reference.rotation) < 0.00001, "Whole-work reference must start with handle down")
    rehearse(practice, manual: true)
    precondition(abs(practice.engine.capacityML - practice.engine.milkML) < 0.001, "The recorded finish must fill the cup")
    if let outputDirectory {
        var options = LatteFluidEngine.RenderOptions()
        options.cupRotation = LatteFluidEngine.servingRotation
        options.stageScale = 0.84
        let image = practice.engine.snapshotImage(size: 600, options: options)!
        let file = outputDirectory.appendingPathComponent((revised ? "Practice_" : "") + id + ".png")
        let output = CGImageDestinationCreateWithURL(file as CFURL, "public.png" as CFString, 1, nil)!
        CGImageDestinationAddImage(output, image, nil)
        precondition(CGImageDestinationFinalize(output))
    }
    print((revised ? "Practice_" : "") + id, practice.strokes.count, "strokes")
}
// A technique starts on the exact source frame, with the same upcoming line and
// per-stroke milk allowance. Teaching phase boundaries never create a new stroke.
func checkLessonEntry(_ request: RecordedPracticeRequest, recording: CupRecording, expectedStart: Int) {
    let wholeRequest = RecordedPracticeRequest(id: "whole", workID: request.workID, title: "", instruction: "", drill: nil)
    var whole = RecordedPracticeGuide(request: wholeRequest, recording: recording)!
    var clip = RecordedPracticeGuide(request: request, recording: recording)!
    let actualStart = (expectedStart..<recording.steps.count).first { recording.steps[$0].diskRel != nil && recording.steps[$0].dt > 0 }!
    precondition(clip.initialIndex == actualStart && clip.strokeProgress == 0)
    _ = clip.handleLift()
    precondition(!clip.completed && clip.stroke == clip.initialStroke && clip.index == actualStart,
                 "A prefilled phase must not pass on an empty lift")
    let sourceStroke = whole.strokes.firstIndex { $0.contains(actualStart) }!
    whole.selectStroke(sourceStroke)
    precondition(clip.display.fullStrokePath == whole.remainingPath(at: actualStart, in: sourceStroke))
    precondition(clip.strokeFillLimitML == whole.strokeFillLimitML)
    precondition(clip.strokes[clip.stroke] == whole.strokes[sourceStroke])
    let end = clip.pouringEnds[clip.stroke]
    for i in actualStart..<end {
        let frame = recording.steps[i]
        _ = clip.advance(point: frame.diskRel, down: true, height: Double(frame.height), dt: Double(frame.dt))
        precondition(clip.stroke == clip.initialStroke && !clip.completed)
    }
    precondition(clip.readyToLift)
    clip.reset()
    precondition(clip.index == actualStart && clip.stroke == clip.initialStroke)
}
struct CourseMarkers: Decodable { let phases: [String]; let sourcePhaseStarts: [Int] }
for id in ["heart", "leaf", "tulip", "wing", "quadtulip", "duotulip", "twinheart"] {
    let recording = try load(id, practice: true)
    let markers = try JSONDecoder().decode(CourseMarkers.self, from: Data(contentsOf: assets.appendingPathComponent(PracticeReferenceAssets.name("Motion", workID: id) + ".dataset/cup.json")))
    for phase in markers.phases.indices {
        let course = CoursePractice(lessonID: id, phases: markers.phases, starts: markers.sourcePhaseStarts, selectedPhase: phase)
        let request = RecordedPracticeRequest(id: id, workID: id, title: id, instruction: "", drill: nil, course: course)
        precondition(request.recordingAsset == PracticeReferenceAssets.name("Pour", workID: id))
        checkLessonEntry(request, recording: recording, expectedStart: markers.sourcePhaseStarts[phase])
        if id == "heart" && markers.phases[phase] == "抬壶穿心" {
            var guide = RecordedPracticeGuide(request: request, recording: recording)!
            let from = guide.display.targetPoint!
            let to = recording.steps[guide.pouringEnds[guide.stroke]-1].diskRel!
            for i in 0...80 {
                let finger = from + (to-from) * Float(i)/80
                _ = guide.advance(point: finger, down: true, height: 0.8, dt: 1/60)
            }
            precondition(guide.readyToLift, "穿心时的小幅反向移动不应卡住整笔")
        }
    }
}
for drill in RecordedDrill.all {
    let recording = try load(drill.work, practice: true)
    precondition(RecordedPracticeRequest.drill(drill).recordingAsset == PracticeReferenceAssets.name("Pour", workID: drill.work))
    let first = RecordedPracticeSession.ranges(recording.steps)[drill.strokes.lowerBound-1].lowerBound
    checkLessonEntry(.drill(drill), recording: recording, expectedStart: first)
    let p = RecordedPracticeSession(recording, selection: drill.strokes)!
    let t = p.target!
    p.advance(point: t.diskRel, manual: true, height: t.height, flow: t.flow > 0.5 ? 0 : 1, dt: 1/60)
    precondition(p.index == 0)
    rehearse(p, manual: false)
    p.reset(currentStrokeOnly: true)
    precondition(!p.completed && p.index == p.strokes.last!.lowerBound)
    rehearse(p, manual: false)
    p.reset(currentStrokeOnly: false)
    precondition(p.index == 0 && p.engine.milkML == 0)
    print(drill.id, "passed")
}

// A slow learner can keep drawing after spending this stroke's share. Persist the
// same limits in playback; lowering the active limit when revisiting a stroke
// must not remove milk that is already in the cup.
let slowCup = LatteFluidEngine(seed: 17)!
var slowSteps = [RecordedStep]()
func pourAcross(_ x0: Float, _ x1: Float, limit: Double) {
    for frame in 0..<40 {
        let point = SIMD2<Float>(x0 + (x1-x0)*Float(frame)/39, 0)
        let step = RecordedStep(diskRel: point, flow: 0.65, height: 0.04, dirMode: .straight,
                                spread: .still, tool: .pour, dt: 1/60, touchTarget: true,
                                controls: .init(strokeFillLimitML: limit))
        step.apply(to: slowCup, duration: step.dt)
        slowSteps.append(step)
    }
}
pourAcross(-0.7, -0.4, limit: 1)
precondition(slowCup.milkML == 1)
func pixels(_ engine: LatteFluidEngine) -> Data { engine.snapshotImage(size: 360)!.dataProvider!.data! as Data }
let start = pixels(slowCup)
pourAcross(-0.4, 0.7, limit: 1)
precondition(slowCup.milkML == 1 && pixels(slowCup) != start && slowCup.nozzleReading!.flow > 0.6)
pourAcross(0.7, 0.3, limit: 3)
precondition(slowCup.milkML == 3)
pourAcross(0.3, 0, limit: 1)
precondition(slowCup.milkML == 3)
let slowRecord = CupRecording(seed: 17, rotation: 0, steps: slowSteps)
let decoded = try JSONDecoder().decode(CupRecording.self, from: JSONEncoder().encode(slowRecord))
try decoded.validate()
let replay = CupPlayback(decoded, device: slowCup.device)!
replay.advance(by: 100)
precondition(decoded.version == 4 && replay.finished && replay.engine.milkML == slowCup.milkML && pixels(replay.engine) == pixels(slowCup))
print("PASS continuous stream at stroke ceiling and exact metered replay")
