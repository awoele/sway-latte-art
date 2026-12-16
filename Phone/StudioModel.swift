import SwiftUI
import UIKit
import Combine
import simd

enum InputTool: String, CaseIterable, Identifiable {
    case touch = "触屏", wrist = "腕控"
    var id: Self { self }
    var icon: String { self == .touch ? "hand.draw" : "applewatch" }
}

enum AppTheme: Int, CaseIterable, Codable, Identifiable {
    case dark = 0
    case light = 1
    case auto = 2

    var id: Int { rawValue }
    var title: String {
        switch self {
        case .dark: return "深色"
        case .light: return "浅色"
        case .auto: return "跟随系统"
        }
    }
    var colorScheme: ColorScheme? {
        switch self {
        case .dark: return .dark
        case .light: return .light
        case .auto: return nil
        }
    }
}

enum JugSidePreset: Int, CaseIterable, Identifiable {
    case left = 0    // 左手持壶，出奶朝右 (90°)
    case bottom = 1  // 底部持壶，出奶朝上 (0°)
    case right = 2   // 右手持壶，出奶朝左 (270°)

    var id: Int { rawValue }
    var title: String {
        switch self {
        case .left: return "左侧"
        case .bottom: return "底部"
        case .right: return "右侧"
        }
    }
    var degrees: Double {
        switch self {
        case .left: return 90
        case .bottom: return 0
        case .right: return 270
        }
    }
    static func matching(degrees: Double) -> JugSidePreset? {
        let norm = ((degrees.truncatingRemainder(dividingBy: 360)) + 360).truncatingRemainder(dividingBy: 360)
        if abs(norm - 90) < 12 { return .left }
        if norm < 12 || norm > 348 { return .bottom }
        if abs(norm - 270) < 12 { return .right }
        return nil
    }
}

struct StoredCup: Identifiable {
    let url: URL
    var id: String { url.lastPathComponent }
    var recordingURL: URL { url.deletingPathExtension().appendingPathExtension("swaypour") }
    var hasRecording: Bool { FileManager.default.fileExists(atPath: recordingURL.path) }
}

final class StudioModel: ObservableObject {
    let engine: LatteFluidEngine? = LatteFluidEngine()
    var displayEngine: LatteFluidEngine? { playback?.engine ?? engine }
    private var rotationBeforeServing: Float?
    private var playbackRotation: Float = 0
    var displayRotation: Float { playback == nil ? cupRotation : playbackRotation }
    let link = PourLink()
    let capacity = LatteFluidEngine.cupCapacityML

    @Published private(set) var inputTool: InputTool = .touch
    @Published var craftTool: LatteFluidEngine.CraftTool = .pour
    @Published var directionMode: LatteFluidEngine.PourDirectionMode = .free
    // New sessions push milk right-to-left with the handle down. This is a live
    // control default only: saved recordings keep their own angle and rotation.
    @Published var directionDegrees = 270.0
    @Published var livePace = UserDefaults.standard.object(forKey: "sway.livePace") as? Double ?? 1 {
        didSet { UserDefaults.standard.set(livePace, forKey: "sway.livePace") }
    }
    var cupNozzleDegrees: Float {
        directionMode == .free ? FingerPourInput.localGripDegrees(screenDegrees: Float(directionDegrees), rotation: cupRotation) : Float(directionDegrees)
    }
    private var releasedStrokeControls: LatteFluidEngine.PourControls?
    private var pourControls: LatteFluidEngine.PourControls {
        let release = inputTool == .touch && activeCupPoint == nil
        let limit = recordedGuideAutoControls ? (release ? releasedStrokeControls?.strokeFillLimitML : activeRecordedGuide?.strokeFillLimitML) : nil
        let detailSpeed = release ? releasedStrokeControls?.detailStrokeSpeed : activeRecordedGuide?.detailStrokeSpeed
        let ceiling = release ? releasedStrokeControls?.lineSpeedCeiling : activeRecordedGuide?.lineSpeedCeiling
        return .init(angleDegrees: Float(directionDegrees), pace: Float(min(1, max(0.5, livePace))),
                     fingerBearing: directionMode == .free && inputTool == .touch && craftTool == .pour ? cupNozzleDegrees : nil,
                     strokeFillLimitML: limit,
                     detailStrokeSpeed: limit != nil && spreadMode == .still && recordedGuideAutoControls ? detailSpeed : nil,
                     lineSpeedCeiling: recordedGuideAutoControls && !heightControlActive && spreadMode == .still ? ceiling : nil,
                     lockLiquidLevel: (!fillCupAsYouPour && activeRecordedGuide == nil && activeLesson == nil) ? true : nil)
    }
    @Published var spreadMode: LatteFluidEngine.SpreadMode = .normal
    @Published private(set) var baseHeight: Double = 0.04
    @Published private(set) var liveHeight: Double = 0.04
    @Published private(set) var heightControlActive: Bool = false
    @Published private(set) var heightSlidingMode: Bool = false
    @Published var flowRate: Double = 0.82
    @Published var cupRotation: Float = 0.0
    @Published var tactile = UserDefaults.standard.object(forKey: "sway.tactile") as? Bool ?? true {
        didSet { UserDefaults.standard.set(tactile, forKey: "sway.tactile") }
    }
    @Published var fingerOffset = UserDefaults.standard.object(forKey: "sway.fingerOffset") as? Int ?? 0 {
        didSet { UserDefaults.standard.set(fingerOffset, forKey: "sway.fingerOffset") }
    }
    @Published var touchVerticalTrim = min(8, max(-8, UserDefaults.standard.integer(forKey: "sway.touchVerticalTrim"))) {
        didSet { UserDefaults.standard.set(touchVerticalTrim, forKey: "sway.touchVerticalTrim") }
    }
    @Published var twoFingerLift = UserDefaults.standard.bool(forKey: "sway.twoFingerLift") {
        didSet { UserDefaults.standard.set(twoFingerLift, forKey: "sway.twoFingerLift") }
    }
    @Published var flowFollowsHeight = UserDefaults.standard.bool(forKey: "sway.flowFollowsHeight") {
        didSet { UserDefaults.standard.set(flowFollowsHeight, forKey: "sway.flowFollowsHeight") }
    }
    @Published var replaySpeed = UserDefaults.standard.object(forKey: "sway.replaySpeed") as? Double ?? 1 {
        didSet { UserDefaults.standard.set(replaySpeed, forKey: "sway.replaySpeed") }
    }

    // MARK: - Look & Theme Customization (PourLatte Parity)
    @Published var drinkStyle: LatteFluidEngine.DrinkStyle = LatteFluidEngine.DrinkStyle(rawValue: UserDefaults.standard.integer(forKey: "sway.drinkStyle")) ?? .coffee {
        didSet { UserDefaults.standard.set(drinkStyle.rawValue, forKey: "sway.drinkStyle") }
    }
    @Published var roastLevel: LatteFluidEngine.RoastLevel = LatteFluidEngine.RoastLevel(rawValue: UserDefaults.standard.object(forKey: "sway.roastLevel") as? Int ?? LatteFluidEngine.RoastLevel.medium.rawValue) ?? .medium {
        didSet { UserDefaults.standard.set(roastLevel.rawValue, forKey: "sway.roastLevel") }
    }
    @Published var cupStyle: LatteFluidEngine.CupStyle = LatteFluidEngine.CupStyle(rawValue: UserDefaults.standard.integer(forKey: "sway.cupStyle")) ?? .porcelain {
        didSet { UserDefaults.standard.set(cupStyle.rawValue, forKey: "sway.cupStyle") }
    }
    @Published var appTheme: AppTheme = AppTheme(rawValue: UserDefaults.standard.integer(forKey: "sway.appTheme")) ?? .dark {
        didSet { UserDefaults.standard.set(appTheme.rawValue, forKey: "sway.appTheme") }
    }
    var cupLook: LatteFluidEngine.CupLook {
        .init(drink: drinkStyle, roast: roastLevel, cup: cupStyle)
    }
    var effectiveLook: LatteFluidEngine.CupLook {
        playback?.recording.look ?? cupLook
    }

    // MARK: - Extended Pouring, Screen & Motion Controls (PourLatte Parity)
    @Published var fillCupAsYouPour = UserDefaults.standard.object(forKey: "sway.fillCupAsYouPour") as? Bool ?? true {
        didSet {
            UserDefaults.standard.set(fillCupAsYouPour, forKey: "sway.fillCupAsYouPour")
            syncFixedFillState()
        }
    }
    @Published var heightSpringsBack = UserDefaults.standard.bool(forKey: "sway.heightSpringsBack") {
        didSet { UserDefaults.standard.set(heightSpringsBack, forKey: "sway.heightSpringsBack") }
    }
    @Published var pourMarkerStyle: PourMarkerStyle = PourMarkerStyle(rawValue: UserDefaults.standard.integer(forKey: "sway.pourMarkerStyle")) ?? .pointer {
        didSet { UserDefaults.standard.set(pourMarkerStyle.rawValue, forKey: "sway.pourMarkerStyle") }
    }
    @Published var alwaysShowJug = UserDefaults.standard.bool(forKey: "sway.alwaysShowJug") {
        didSet { UserDefaults.standard.set(alwaysShowJug, forKey: "sway.alwaysShowJug") }
    }
    @Published var showSideGauges = UserDefaults.standard.object(forKey: "sway.showSideGauges") as? Bool ?? true {
        didSet { UserDefaults.standard.set(showSideGauges, forKey: "sway.showSideGauges") }
    }
    @Published var reduceMotion = UserDefaults.standard.bool(forKey: "sway.reduceMotion") {
        didSet {
            UserDefaults.standard.set(reduceMotion, forKey: "sway.reduceMotion")
            updateMotionTrackerState()
        }
    }
    @Published var lighterSim = UserDefaults.standard.bool(forKey: "sway.lighterSim") {
        didSet {
            UserDefaults.standard.set(lighterSim, forKey: "sway.lighterSim")
            engine?.lighterSim = lighterSim
        }
    }
    @Published var cupMotionEnabled = UserDefaults.standard.bool(forKey: "sway.cupMotionEnabled") {
        didSet {
            UserDefaults.standard.set(cupMotionEnabled, forKey: "sway.cupMotionEnabled")
            updateMotionTrackerState()
        }
    }
    @Published var pencilPressureEnabled = UserDefaults.standard.object(forKey: "sway.pencilPressureEnabled") as? Bool ?? true {
        didSet { UserDefaults.standard.set(pencilPressureEnabled, forKey: "sway.pencilPressureEnabled") }
    }
    @Published var showReplayPath = UserDefaults.standard.bool(forKey: "sway.showReplayPath") {
        didSet { UserDefaults.standard.set(showReplayPath, forKey: "sway.showReplayPath") }
    }
    @Published var showWholeReplayPath = UserDefaults.standard.bool(forKey: "sway.showWholeReplayPath") {
        didSet { UserDefaults.standard.set(showWholeReplayPath, forKey: "sway.showWholeReplayPath") }
    }

    // MARK: - Reference Video Overlay State
    @Published var referenceVideoURL: URL?
    @Published var refVideoOpacity: Double = 0.42
    @Published var refVideoSpeed: Double = 0.5
    @Published var refVideoStartTime: Double = 0.0
    @Published var refVideoScale: Double = 1.0
    @Published var refVideoOffsetX: Double = 0.0
    @Published var refVideoOffsetY: Double = 0.0
    @Published var refVideoRotation: Double = 0.0
    @Published var refVideoClipToCup: Bool = true
    @Published var refVideoPlaying: Bool = true

    // MARK: - Interactive Replay State
    @Published private(set) var replayPaused: Bool = false
    @Published private(set) var replayProgress: Double = 0.0
    @Published private(set) var replayTime: Double = 0.0
    @Published private(set) var replayDuration: Double = 0.0
    var replayPathSamples: [ReplayPathSample] { playback?.pathSamples ?? [] }

    private let motionTracker = CupMotionTracker()
    var isCupMotionAvailable: Bool { motionTracker.isAvailable }
    var cupTilt: SIMD2<Float> { motionTracker.tilt }
    var sloshOffset: SIMD2<Float> { motionTracker.slosh }

    var secondFingerDown = false

    @Published private(set) var isPouring: Bool = false
    @Published private(set) var isReplaying: Bool = false
    @Published private(set) var amount: Double = 0.0
    @Published private(set) var canUndo: Bool = false
    @Published private(set) var canReplay: Bool = false
    @Published private(set) var cups: [StoredCup] = []
    @Published private(set) var notice: String = ""
    @Published private(set) var delayed: Bool = false
    @Published private(set) var wristDryPreview = false
    @Published private(set) var wristCursor: SIMD2<Float>?

    @Published private(set) var coachHint: String = ""
    @Published private(set) var coachTarget: SIMD2<Float>?
    @Published private(set) var coachTargetHeight: Double?
    @Published private(set) var coachTargetFlow: Double?
    @Published private(set) var coachPhaseTitle: String = ""
    @Published private(set) var coachPhaseCount: Int = 0
    @Published private(set) var coachPhaseNumber: Int = 1
    var coachFingerTarget: SIMD2<Float>? { coach?.fingerTarget }
    var coachNearRoute: [SIMD2<Float>] { coach?.nearRoute ?? [] }
    func nozzleLead(liquidRadius: Float) -> Float {
        // Practice turns the finger mark into a reachable physical location on small cups.
        (activeLesson == nil && activeRecordedGuide == nil) ? Float(fingerOffset) : min(Float(fingerOffset), max(0, liquidRadius * 0.24))
    }
    private var coach: GuidedPourCoach?
    private var strokeNeedsCheckpoint = false
    private struct LessonUndoState {
        let coach: GuidedPourCoach?
        let step: Int
        let progress: Double
        let completed: Bool
        let milk: Double
        let minX, maxX, minY, maxY, cutSpan: Float
        let cutStart: SIMD2<Float>?
    }
    private var lessonUndoStack: [LessonUndoState] = []

    @Published private(set) var activeLesson: LatteLesson?
    @Published private(set) var stepIndex: Int = 0
    @Published private(set) var stepProgress: Double = 0.0
    @Published private(set) var lessonCompleted: Bool = false
    @Published private(set) var completedLessonIDs: Set<String> = Set(UserDefaults.standard.stringArray(forKey: "CompletedLatteLessons") ?? [])

    @Published private(set) var recordedGuide: RecordedGuideDisplay?
    @Published private(set) var recordedGuideAutoControls: Bool = true
    @Published var recordedGuideStylusLift: Bool = false
    @Published private(set) var manualMilkFlowing = false
    private var restoreWristAfterPractice = false
    var isFusionPractice: Bool { activeRecordedGuide?.isCurrentStrokeFusion == true }
    var manualCupFull: Bool {
        activeRecordedGuide != nil && !recordedGuideAutoControls && craftTool == .pour && amount >= capacity
    }
    var manualFlowClosed: Bool {
        activeRecordedGuide != nil && !recordedGuideAutoControls && craftTool == .pour && flowRate == 0
    }
    // Display/input geometry only; no saved setting or reference correction.
    var manualPracticeFingerLift: CGFloat {
        active && !covered && !isReplaying && inputTool == .touch && craftTool == .pour
            && activeRecordedGuide != nil && !recordedGuideAutoControls
            && !manualCupFull && recordedGuide?.completed != true ? 38 : 0
    }
    @Published private(set) var liveGuideLanding: SIMD2<Float>?
    // First contributed frame, not the mode selected when the sheet opens. No changes
    // to the saved recording format; an undo can discard either contribution.
    private var firstManualFrame: Int?
    private var firstGuidedFrame: Int?
    private var changedStrokeOrder = false
    private var practiceStartIndex = 0
    @Published private(set) var practiceReviewAvailable = false

    struct PracticeReview: Identifiable {
        let id = UUID()
        let title: String
        let reference, actual: CupRecording
        let startIndex: Int
        let manual, mixed, whole, skipped: Bool
    }

    func practiceReview() -> PracticeReview? {
        guard let guide = activeRecordedGuide, practiceReviewAvailable, !hasPourFinger,
              !isReplaying, let actual = currentRecording() else { return nil }
        let manual = firstManualFrame != nil, guided = firstGuidedFrame != nil
        var title = guide.title
        if let course = guide.course, course.selectedPhase > 0, !changedStrokeOrder {
            title += " · " + course.phases[course.selectedPhase]
        }
        return PracticeReview(title: title, reference: guide.reference, actual: actual,
                              startIndex: practiceStartIndex, manual: manual && !guided,
                              mixed: manual && guided, whole: guide.isWholeWork,
                              skipped: changedStrokeOrder || !guide.completed)
    }

    private func notePracticeInput(manual: Bool) {
        if manual {
            if firstManualFrame == nil { firstManualFrame = recordedSteps.count }
        } else if firstGuidedFrame == nil { firstGuidedFrame = recordedSteps.count }
        if !practiceReviewAvailable { practiceReviewAvailable = true }
    }

    // A fader can take over during a pour without introducing a second checkpoint.
    // Switching back is deliberate and only possible after releasing the surface.
    func setPracticeGuidance(_ automatic: Bool) {
        guard let guide = activeRecordedGuide, !guide.completed, !isReplaying else { return }
        // Tapping 实操 on the phone explicitly requests touch, even if it is already highlighted.
        if !automatic && inputTool == .wrist {
            restoreWristAfterPractice = true
            interrupt(preserveTrace: !practiceReviewAvailable && !isPouring)
            inputTool = .touch
        }
        guard automatic != recordedGuideAutoControls, !automatic || (!hasPourFinger && !heightControlActive) else { return }
        recordedGuideAutoControls = automatic
        releasedStrokeControls = nil
        if automatic {
            if practiceReviewAvailable { interrupt() }
            applyCurrentRecordedStrokeControls()
        } else {
            flowFollowsHeight = false
        }
        publishRecordedGuide(force: true)
    }

    private var activeRecordedGuide: RecordedPracticeGuide?
    private var recordedGuideUndoStack: [RecordedPracticeGuide.UndoSnapshot?] = []
    private var lastRecordedGuidePublish: CFTimeInterval = 0
    private var preRecordedControls: (LatteFluidEngine.PourDirectionMode, Double, Double, Double, LatteFluidEngine.SpreadMode, LatteFluidEngine.CraftTool, Bool, Float, Double, Bool)?

    var recordedGuideReplayInfo: (workID: String, title: String, recording: CupRecording, startTime: Double)? {
        guard let guide = activeRecordedGuide else { return nil }
        return (guide.workID, guide.title + " · 示范", guide.reference, guide.strokeStartTime)
    }

    var currentStep: LessonStep? {
        guard let lesson = activeLesson, !lessonCompleted, stepIndex < lesson.steps.count else { return nil }
        return lesson.steps[stepIndex]
    }

    var canShowTouchNozzle: Bool { active && !covered && inputTool == .touch && craftTool == .pour && !isReplaying && canDepositMilk }
    var hasPourFinger: Bool { activeCupPoint != nil }

    private var canDepositMilk: Bool {
        if activeRecordedGuide != nil && !recordedGuideAutoControls { return amount < capacity }
        return !full || !fillCupAsYouPour || activeRecordedGuide?.strokeFillLimitML != nil
    }

    var full: Bool { amount >= capacity - 0.05 }
    var canSaveCurrentCup: Bool { amount > 0 || !recordedSteps.isEmpty }

    var heightZoneLabel: String {
        if liveHeight < 0.28 { return "贴面" }
        if liveHeight < 0.72 { return "融合" }
        return "拉高"
    }

    private var heightState: PitcherHeightControl = .idle
    private var heightValue: Double = 0.04
    private var lastZoneIndex: Int = 0
    @Published private var active = false
    @Published private var covered = false
    private var touchedGuideDot = false
    private var activeCupPoint: SIMD2<Float>?
    private var pendingSamples: [SIMD2<Float>] = []
    private var recordedSteps: [RecordedStep] = []
    private var strokeRecordCountStack: [Int] = []
    private var playback: CupPlayback?
    private var finalFrameTime: Double = 0
    private var strokeOpenForRecord = false

    private var stepMilkAccum: Double = 0
    private var stepMinX: Float = 1, stepMaxX: Float = -1
    private var stepMinY: Float = 1, stepMaxY: Float = -1
    private var cutStart: SIMD2<Float>?
    private var stepHighCutSpan: Float = 0

    private var lastSample: PourFrame?
    private var mustNeutral = true
    private var token: AnyCancellable?
    private let softHaptic = UIImpactFeedbackGenerator(style: .soft)
    private let zoneHaptic = UISelectionFeedbackGenerator()
    private let successHaptic = UINotificationFeedbackGenerator()

    #if DEBUG && targetEnvironment(simulator)
    private let wireProbe: PairProbe? = ProcessInfo.processInfo.arguments.contains("--pair-wire-check") ? PairProbe() : nil
    #endif

    init() {
        link.onCanvasRequest = { [weak self] retaining in
            guard let self, self.active, !self.covered, !self.isReplaying, self.activeCupPoint == nil, !self.full else { return false }
            if retaining { return self.inputTool == .wrist }
            self.selectInputTool(.wrist)
            return true
        }
        reload()
        token = link.$reachable.removeDuplicates().sink { [weak self] ok in
            if !ok, self?.inputTool == .wrist { self?.interrupt() }
        }
        engine?.lighterSim = lighterSim
        syncFixedFillState()
    }

    private func syncFixedFillState() {
        engine?.lockLiquidLevel = !fillCupAsYouPour && activeRecordedGuide == nil && activeLesson == nil
    }

    func setActive(_ value: Bool) {
        active = value
        if value { link.start() }
        updateMotionTrackerState()
        interrupt(preserveTrace: true)
    }

    func cover(_ value: Bool) {
        guard covered != value else { return }
        covered = value
        updateMotionTrackerState()
        if value { interrupt(preserveTrace: true) }
    }

    private func updateMotionTrackerState() {
        let shouldRun = active && !covered && cupMotionEnabled && !reduceMotion && !UIAccessibility.isReduceMotionEnabled
        motionTracker.setEnabled(shouldRun)
    }

    func levelCupMotion() {
        motionTracker.calibrateLevel()
        notice = "已将当前握持角度设为水平"
        if tactile { zoneHaptic.selectionChanged() }
    }

    func setJugSide(_ side: JugSidePreset) {
        directionDegrees = side.degrees
        if tactile { zoneHaptic.selectionChanged() }
    }

    func cycleJugSide() {
        let next: JugSidePreset
        switch JugSidePreset.matching(degrees: directionDegrees) {
        case .right: next = .bottom
        case .bottom: next = .left
        case .left, nil: next = .right
        }
        setJugSide(next)
    }

    func clearReferenceVideo() {
        if let old = referenceVideoURL {
            try? FileManager.default.removeItem(at: old)
        }
        referenceVideoURL = nil
    }

    func applyPencilDynamics(normalizedForce: CGFloat?, altitude: CGFloat?, azimuth: CGVector?) {
        guard pencilPressureEnabled, inputTool == .touch, activeRecordedGuide == nil, activeLesson == nil else { return }
        if let f = normalizedForce {
            // Light pencil touch = high pour (penetrate crema); firm press = low surface microfoam.
            let clamped = min(1.0, max(0.0, Double(f)))
            let targetH = max(0.02, min(1.0, 1.0 - clamped))
            heightValue = targetH
            baseHeight = targetH
            publishHeightIfNeeded(force: false)
        }
        if let alt = altitude {
            // Lower tilt angle slightly opens flow for expressive wide pours.
            let tiltNorm = min(1.0, max(0.0, 1.0 - Double(alt) / (.pi * 0.5)))
            let targetFlow = min(1.0, max(0.35, 0.55 + tiltNorm * 0.45))
            setFlowRate(targetFlow)
        }
        if let az = azimuth, hypot(az.dx, az.dy) > 0.15 {
            let deg = (atan2(-az.dx, az.dy) * 180.0 / .pi).truncatingRemainder(dividingBy: 360.0)
            directionDegrees = deg < 0 ? deg + 360.0 : deg
        }
    }

    func selectInputTool(_ next: InputTool) {
        guard next != inputTool else { return }
        interrupt()
        inputTool = next
    }

    func toggleCraftTool() {
        if coach != nil && !lessonCompleted {
            coachHint = "本课使用倒奶工具；结束练习后可自由刻花"
            return
        }
        stopReplay()
        recordLift()
        engine?.lift()
        craftTool = (craftTool == .pour) ? .etch : .pour
        if tactile { zoneHaptic.selectionChanged() }
    }

    func selectCraftTool(_ tool: LatteFluidEngine.CraftTool) {
        if coach != nil && !lessonCompleted && tool != .pour {
            coachHint = "本课使用倒奶工具；结束练习后可自由使用其他工具"
            return
        }
        guard tool != craftTool else { return }
        stopReplay()
        recordLift()
        engine?.lift()
        craftTool = tool
        if tactile { zoneHaptic.selectionChanged() }
    }

    func toggleDirection() {
        // Switching reference frames must not instantly turn the nozzle underneath the user.
        let a = directionDegrees + (directionMode == .straight ? 1.0 : -1.0) * Double(cupRotation) * 180 / .pi
        directionDegrees = a - floor(a / 360) * 360
        directionMode = (directionMode == .straight) ? .free : .straight
        if tactile { zoneHaptic.selectionChanged() }
    }

    func cycleSpread() {
        let all = LatteFluidEngine.SpreadMode.allCases
        spreadMode = all[(spreadMode.rawValue + 1) % all.count]
        if tactile { zoneHaptic.selectionChanged() }
    }

    func setFlowRate(_ value: Double) {
        let clamped = min(1.0, max(0, value))
        if clamped == 0 || clamped == 1 || abs(flowRate - clamped) > 0.005 { flowRate = clamped }
    }

    func userSetFlowRate(_ value: Double) {
        setPracticeGuidance(false)
        setFlowRate(value)
    }

    func rotateCup(by deltaRadians: Float) {
        cupRotation += deltaRadians
        while cupRotation > .pi { cupRotation -= .pi * 2 }
        while cupRotation < -.pi { cupRotation += .pi * 2 }
    }

    func resetCupRotation() {
        // Handle back to six o'clock, not a reset of the user's chosen pour angle.
        cupRotation = 0
        if tactile { zoneHaptic.selectionChanged() }
    }

    // MARK: - Single Unified Bottom-Left Pitcher Height Controller
    func heightFaderBegan() {
        stopReplay()
        setPracticeGuidance(false)
        heightState = .holding
        heightControlActive = true
        heightSlidingMode = false
        zoneHaptic.prepare()
        if tactile { softHaptic.impactOccurred(intensity: 0.30) }
    }

    func heightFaderSlid(to normalized: Double) {
        let clamped = min(1.0, max(0.0, normalized))
        heightState = .sliding(target: clamped)
        baseHeight = clamped
        if !heightControlActive { heightControlActive = true }
        if !heightSlidingMode { heightSlidingMode = true }
    }

    func heightFaderEnded() {
        if heightSpringsBack {
            baseHeight = 0.04
        } else if case .sliding(let target) = heightState {
            baseHeight = target
        }
        heightState = .idle
        heightControlActive = false
        heightSlidingMode = false
    }

    func heightFaderDoubleTapped() {
        setPracticeGuidance(false)
        heightState = .idle
        heightControlActive = false
        heightSlidingMode = false
        baseHeight = 0.04
        if tactile { zoneHaptic.selectionChanged() }
    }

    // MARK: - Interactive Tutorials
    private var preLessonAim: (LatteFluidEngine.PourDirectionMode, Double)?
    private var preLessonControls: (Double, Double, LatteFluidEngine.SpreadMode, LatteFluidEngine.CraftTool, Bool, Bool, Double, InputTool)?
    private var lessonStartPhase: Int = 0

    private func configureCoach() {
        coach = nil
        guard let lesson = activeLesson, let id = GuidedMotionTrack.assetID(for: lesson.id) else {
            publishCoach(); return
        }
        // No UIKit dependency in the decoder or action evaluator.
        guard let data = NSDataAsset(name: PracticeReferenceAssets.name("Coach", workID: id))?.data,
              let track = try? GuidedMotionTrack.decode(data) else {
            coachHint = "离线动作数据不可用，请退出练习或稍后重试"
            coachTarget = nil; coachTargetHeight = nil; coachTargetFlow = nil
            coachPhaseTitle = "动作数据不可用"; coachPhaseCount = 0; coachPhaseNumber = 1
            return
        }
        heightState = .idle; heightControlActive = false; heightSlidingMode = false
        flowFollowsHeight = false; twoFingerLift = false; livePace = 1
        directionMode = .straight; directionDegrees = 270; cupRotation = 0
        spreadMode = track.samples.first?.spread.flatMap(LatteFluidEngine.SpreadMode.init(rawValue:)) ?? .normal
        craftTool = .pour
        selectInputTool(.touch)
        let targetPhase = min(max(0, lessonStartPhase), max(0, track.phases.count - 1))
        let startIdx = track.samples.firstIndex { $0.phase >= targetPhase } ?? 0
        if startIdx > 0, let engine {
            // Physically pre-pour prior phases so practicing a later stage (e.g. 横摆退壶) starts on a real fused cup.
            let sampleDT = Float(1.0 / track.fps)
            let ctrls = LatteFluidEngine.PourControls(angleDegrees: 270, pace: 1, fingerBearing: nil)
            for s in track.samples[0..<startIdx] {
                if let raw = s.spread, let mode = LatteFluidEngine.SpreadMode(rawValue: raw) { spreadMode = mode }
                let point: SIMD2<Float>? = s.down ? SIMD2(Float(s.fingerX), Float(s.fingerY)) : nil
                let flow = s.down ? Float(s.inputQ) : 0
                let step = RecordedStep(diskRel: point, flow: flow, height: Float(s.h),
                    dirMode: directionMode, spread: spreadMode, tool: .pour, dt: sampleDT,
                    touchTarget: true, flowFollowsHeight: false, controls: ctrls)
                step.apply(to: engine, duration: sampleDT)
                recordedSteps.append(step)
            }
            let release = RecordedStep(diskRel: nil, flow: 0, height: 1, dirMode: directionMode,
                spread: spreadMode, tool: .pour, dt: 0, touchTarget: true)
            release.apply(to: engine, duration: 0)
            recordedSteps.append(release)
            amount = engine.milkML
        }
        let fresh = GuidedPourCoach(track: track, startPhase: targetPhase)
        if let raw = fresh.target?.spread, let mode = LatteFluidEngine.SpreadMode(rawValue: raw) { spreadMode = mode }
        coach = fresh
        // Match the selected stage's starting height and flow so the learner can begin immediately.
        baseHeight = fresh.startSample.h
        heightValue = baseHeight; liveHeight = baseHeight
        flowRate = fresh.startSample.inputQ
        publishCoach()
    }

    private func publishCoach() {
        guard let coach else {
            coachHint = ""; coachTarget = nil; coachTargetHeight = nil; coachTargetFlow = nil
            coachPhaseTitle = ""; coachPhaseCount = 0; coachPhaseNumber = 1
            return
        }
        coachHint = coach.hint
        coachTarget = coach.target?.point
        coachTargetHeight = coach.target?.h
        coachTargetFlow = coach.target.map { $0.down ? $0.inputQ : 0 }
        coachPhaseTitle = coach.phaseTitle
        coachPhaseCount = coach.phaseCount; coachPhaseNumber = coach.phaseNumber
        stepIndex = min(max(0, coach.phaseNumber - 1), max(0, (activeLesson?.steps.count ?? 1) - 1))
        stepProgress = coach.phaseProgress
        lessonCompleted = coach.completed
    }

    private func openRecordedStroke() {
        openRecordedStroke(guideSnapshot: activeRecordedGuide?.snapshot())
    }

    private func openRecordedStroke(guideSnapshot: RecordedPracticeGuide.UndoSnapshot?) {
        strokeRecordCountStack.append(recordedSteps.count)
        lessonUndoStack.append(.init(coach: coach, step: stepIndex, progress: stepProgress,
                                     completed: lessonCompleted, milk: stepMilkAccum,
                                     minX: stepMinX, maxX: stepMaxX, minY: stepMinY, maxY: stepMaxY,
                                     cutSpan: stepHighCutSpan, cutStart: cutStart))
        recordedGuideUndoStack.append(guideSnapshot)
        // Engine retains ten physical checkpoints; the three histories have the same bound.
        if strokeRecordCountStack.count > 10 {
            strokeRecordCountStack.removeFirst()
            lessonUndoStack.removeFirst()
            recordedGuideUndoStack.removeFirst()
        }
        strokeNeedsCheckpoint = false
    }

    @discardableResult
    func startRecordedPractice(_ request: RecordedPracticeRequest) -> Bool {
        guard let bytes = NSDataAsset(name: request.recordingAsset)?.data,
              let record = try? JSONDecoder().decode(CupRecording.self, from: bytes),
              let guide = RecordedPracticeGuide(request: request, recording: record) else {
            notice = "未能读取「\(request.title)」的录制数据"
            return false
        }
        if activeLesson != nil { exitLesson() }
        if activeRecordedGuide == nil {
            preRecordedControls = (directionMode, directionDegrees, baseHeight, flowRate,
                                   spreadMode, craftTool, flowFollowsHeight, cupRotation,
                                   livePace, twoFingerLift)
        }
        recordedGuideAutoControls = true
        activeRecordedGuide = guide
        syncFixedFillState()
        newCup()
        cupRotation = guide.reference.rotation
        return true
    }

    private var preparedPracticeBase = false
    var hasPourToKeep: Bool { amount > 1 && (!preparedPracticeBase || canUndo) }

    var isRecordedGuideActive: Bool { activeRecordedGuide != nil }

    func exitRecordedPractice() {
        guard activeRecordedGuide != nil else { return }
        interrupt()
        restorePracticeRotation()
        activeRecordedGuide = nil
        syncFixedFillState()
        releasedStrokeControls = nil
        recordedGuide = nil
        liveGuideLanding = nil
        recordedGuideAutoControls = true
        practiceReviewAvailable = false
        recordedGuideUndoStack.removeAll()
        if let old = preRecordedControls {
            directionMode = old.0
            directionDegrees = old.1
            baseHeight = old.2; heightValue = old.2; liveHeight = old.2
            flowRate = old.3
            spreadMode = old.4
            craftTool = old.5
            flowFollowsHeight = old.6
            if amount < 0.01 { cupRotation = old.7 }
            livePace = old.8
            twoFingerLift = old.9
            preRecordedControls = nil
        }
        if restoreWristAfterPractice {
            restoreWristAfterPractice = false
            selectInputTool(.wrist)
        }
    }

    private func finishRecordedPractice() {
        if !changedStrokeOrder, let lessonID = activeRecordedGuide?.course?.lessonID {
            completedLessonIDs.insert(lessonID)
            UserDefaults.standard.set(Array(completedLessonIDs), forKey: "CompletedLatteLessons")
        }
        if activeRecordedGuide?.isWholeWork == true {
            rotationBeforeServing = cupRotation
            cupRotation = LatteFluidEngine.servingRotation
        }
        publishRecordedGuide(force: true)
        notice = "可对照示范，回放或收藏这杯"
        if tactile { successHaptic.notificationOccurred(.success) }
    }

    private func restorePracticeRotation() {
        if let rotationBeforeServing {
            cupRotation = rotationBeforeServing
            self.rotationBeforeServing = nil
        }
    }

    func stepRecordedGuide(delta: Int) {
        guard var guide = activeRecordedGuide else { return }
        let hasPartialStroke = guide.index > guide.strokes[guide.stroke].lowerBound && !guide.completed
        guard guide.selectStroke(guide.stroke + delta) else { return }
        changedStrokeOrder = true
        restorePracticeRotation()
        if hasPartialStroke || hasPourFinger { interrupt() }
        activeRecordedGuide = guide
        applyCurrentRecordedStrokeControls()
        publishRecordedGuide(force: true)
        if tactile { zoneHaptic.selectionChanged() }
    }

    private func applyCurrentRecordedStrokeControls() {
        guard let step = activeRecordedGuide?.effectiveControlStep ?? activeRecordedGuide?.strokeStartStep else { return }
        craftTool = step.tool
        spreadMode = step.spread
        directionMode = step.dirMode
        if let deg = step.controls?.angleDegrees, deg.isFinite {
            directionDegrees = Double(deg)
        }
        let targetPace = Double(step.controls?.pace ?? 1.0)
        if targetPace.isFinite && abs(livePace - targetPace) > 0.001 {
            livePace = targetPace
        }
        if twoFingerLift { twoFingerLift = false }
        // Retain the user's height and flow across phase changes, undo and new cup.
        guard recordedGuideAutoControls else { flowFollowsHeight = false; return }
        flowFollowsHeight = step.flowFollowsHeight
        if !heightControlActive {
            baseHeight = Double(step.height)
            heightValue = baseHeight
            liveHeight = baseHeight
        }
        flowRate = Double(step.flow)
    }

    private func syncAutoRecordedControls() {
        guard recordedGuideAutoControls,
              let step = activeRecordedGuide?.effectiveControlStep else { return }
        if craftTool != step.tool { craftTool = step.tool }
        if spreadMode != step.spread { spreadMode = step.spread }
        if directionMode != step.dirMode { directionMode = step.dirMode }
        if let deg = step.controls?.angleDegrees, deg.isFinite, abs(directionDegrees - Double(deg)) > 0.25 {
            directionDegrees = Double(deg)
        }
        let targetPace = Double(step.controls?.pace ?? 1.0)
        if targetPace.isFinite && abs(livePace - targetPace) > 0.001 {
            livePace = targetPace
        }
        if flowFollowsHeight != step.flowFollowsHeight {
            flowFollowsHeight = step.flowFollowsHeight
        }
        if !heightControlActive {
            let h = Double(step.height)
            if abs(baseHeight - h) > 0.004 {
                baseHeight = h
                heightValue = h
                publishHeightIfNeeded(force: true)
            }
        }
        let q = Double(step.flow)
        if abs(flowRate - q) > 0.004 { flowRate = q }
    }

    private func publishRecordedGuide(force: Bool) {
        guard let guide = activeRecordedGuide else {
            if recordedGuide != nil { recordedGuide = nil }
            return
        }
        let next = guide.display
        let now = CACurrentMediaTime()
        let majorChange = recordedGuide == nil
            || recordedGuide?.stroke != next.stroke
            || recordedGuide?.hint != next.hint
            || recordedGuide?.readyToLift != next.readyToLift
            || recordedGuide?.completed != next.completed
            || recordedGuide?.tool != next.tool
        if force || majorChange || (recordedGuide != next && now - lastRecordedGuidePublish >= 0.04) {
            recordedGuide = next
            lastRecordedGuidePublish = now
        }
    }

    private func evaluateRecordedGuide(sample: SIMD2<Float>?, down: Bool, dt: Double) {
        guard var guide = activeRecordedGuide else { return }
        let event = guide.advance(point: sample, down: down, height: heightValue, dt: dt, cupRotation: cupRotation)
        activeRecordedGuide = guide
        switch event {
        case .advancedStroke:
            applyCurrentRecordedStrokeControls()
            publishRecordedGuide(force: true)
            if tactile { zoneHaptic.selectionChanged() }
        case .completed:
            finishRecordedPractice()
        case .unchanged:
            if down { syncAutoRecordedControls() }
            publishRecordedGuide(force: false)
        }
    }
    func startLesson(_ lesson: LatteLesson, startPhase: Int = 0) {
        if activeRecordedGuide != nil { exitRecordedPractice() }
        if activeLesson == nil {
            preLessonAim = (directionMode, directionDegrees)
            preLessonControls = (baseHeight, flowRate, spreadMode, craftTool, flowFollowsHeight, twoFingerLift, livePace, inputTool)
        }
        lessonStartPhase = max(0, startPhase)
        activeLesson = lesson
        syncFixedFillState()
        directionMode = lesson.id == "etch-swan" ? .free : .straight
        directionDegrees = 270
        spreadMode = .normal
        baseHeight = 0.04
        newCup()
    }

    func restartLesson() {
        guard let lesson = activeLesson else { return }
        startLesson(lesson, startPhase: lessonStartPhase)
    }

    func exitLesson() {
        interrupt()
        if let old = preLessonAim { directionMode = old.0; directionDegrees = old.1; preLessonAim = nil }
        craftTool = .pour
        activeLesson = nil
        syncFixedFillState()
        coach = nil
        if let old = preLessonControls {
            baseHeight = old.0; heightValue = old.0; liveHeight = old.0; flowRate = old.1
            spreadMode = old.2; craftTool = old.3; flowFollowsHeight = old.4
            twoFingerLift = old.5; livePace = old.6; selectInputTool(old.7)
            preLessonControls = nil
        }
        publishCoach()
        stepIndex = 0
        stepProgress = 0
        lessonCompleted = false
        resetStepMetrics()
    }

    func nextLessonStep() {
        guard let lesson = activeLesson else { return }
        if let coach, GuidedMotionTrack.assetID(for: lesson.id) != nil {
            let next = min(coach.phaseCount - 1, max(0, coach.phaseNumber))
            if next != coach.phaseNumber - 1 {
                startLesson(lesson, startPhase: next)
                if tactile { zoneHaptic.selectionChanged() }
            }
            return
        }
        if stepIndex + 1 < lesson.steps.count {
            stepIndex += 1
            lessonCompleted = false
            resetStepMetrics()
        } else {
            lessonCompleted = true
            stepProgress = 1.0
        }
        if tactile { zoneHaptic.selectionChanged() }
    }

    func previousLessonStep() {
        guard let lesson = activeLesson else { return }
        if let coach, GuidedMotionTrack.assetID(for: lesson.id) != nil {
            let prev = max(0, coach.phaseNumber - 2)
            if prev != coach.phaseNumber - 1 {
                startLesson(lesson, startPhase: prev)
                if tactile { zoneHaptic.selectionChanged() }
            }
            return
        }
        lessonCompleted = false
        stepIndex = max(0, stepIndex - 1)
        resetStepMetrics()
        if tactile { zoneHaptic.selectionChanged() }
    }

    private func resetStepMetrics() {
        stepProgress = 0
        stepMilkAccum = 0
        stepMinX = 1; stepMaxX = -1
        stepMinY = 1; stepMaxY = -1
        stepHighCutSpan = 0
        cutStart = nil
    }

    private func evaluateTutorialStep(sample: SIMD2<Float>?, addedML: Double, down: Bool, inputFlow: Double, dt: Double) {
        if let lesson = activeLesson, GuidedMotionTrack.assetID(for: lesson.id) != nil {
            guard var guide = coach else { return } // Missing asset never falls back to volume-only certification.
            let wasCompleted = guide.completed
            let phase = guide.phaseNumber
            let expectedSpread = guide.target?.spread.flatMap(LatteFluidEngine.SpreadMode.init(rawValue:)) ?? spreadMode
            var configurationHint: String?
            let degrees = directionDegrees - floor(directionDegrees / 360) * 360
            if directionMode != .straight || !degrees.isFinite || abs(degrees - 270) > 1 {
                configurationHint = "本课用固定左推，请把壶嘴方向调回270°"
            } else if abs(cupRotation) > 0.01 {
                configurationHint = "先把杯柄回正，再继续本课"
            } else if spreadMode != expectedSpread {
                configurationHint = "本课扩散调回「\(expectedSpread.title)」，再继续"
            } else if flowFollowsHeight || twoFingerLift || abs(livePace - 1) > 0.01 {
                configurationHint = "点重试恢复本课控制设置；壶高和流量要分别调节"
            }
            guide.consume(.init(point: sample, height: heightValue, flow: inputFlow, down: down,
                                pouringTool: craftTool == .pour, configurationHint: configurationHint,
                                dt: dt, amount: engine?.milkML ?? amount))
            if let raw = guide.target?.spread, let next = LatteFluidEngine.SpreadMode(rawValue: raw), next != expectedSpread {
                spreadMode = next
            }
            coach = guide
            publishCoach()
            if guide.completed && !wasCompleted {
                completedLessonIDs.insert(lesson.id)
                UserDefaults.standard.set(Array(completedLessonIDs), forKey: "CompletedLatteLessons")
                notice = "动作已走完，可回放检查杯面；不代表图形质量已达标"
                if tactile { successHaptic.notificationOccurred(.success) }
            } else if phase != guide.phaseNumber, tactile { zoneHaptic.selectionChanged() }
            return
        }
        guard let step = currentStep else { return }
        let h = heightValue

        switch step.goal {
        case .pourInHeightBand(let minH, let maxH, let mlNeeded):
            if addedML > 0 && h >= minH && h <= maxH {
                stepMilkAccum += addedML
                stepProgress = min(1.0, stepMilkAccum / max(0.5, mlNeeded))
            }
        case .reachHeightHold(let minH):
            if heightControlActive && h > baseHeight + 0.05 {
                stepProgress = max(stepProgress, min(1.0, (h - 0.04) / max(0.1, minH - 0.04)))
            }
            if h >= minH { stepProgress = 1.0 }
        case .pullThroughCut(let minH, let minSpan):
            guard let p = sample, addedML > 0, h >= minH, craftTool == .pour else {
                cutStart=nil;stepHighCutSpan=0;stepProgress=0;break
            }
            if cutStart == nil { cutStart=p }
            if let origin=cutStart, abs(p.y-origin.y)<0.24 {
                stepHighCutSpan=max(0,origin.x-p.x)
                stepProgress=min(1,Double(stepHighCutSpan/max(0.1,minSpan)))
            } else {cutStart=p;stepProgress=0}
        case .wiggleBase(let maxH, let mlNeeded, let minYRange):
            if let p = sample, addedML > 0, h <= maxH {
                stepMilkAccum += addedML
                stepMinY = min(stepMinY, p.y)
                stepMaxY = max(stepMaxY, p.y)
                let yRange = max(0, stepMaxY - stepMinY)
                let pVol = min(1.0, stepMilkAccum / max(1.0, mlNeeded))
                let pWig = min(1.0, Double(yRange / max(0.05, minYRange)))
                stepProgress = 0.55 * pVol + 0.45 * pWig
            }
        case .etchStroke(let minSpan):
            if craftTool == .etch, let p = sample {
                stepMinX = min(stepMinX, p.x); stepMaxX = max(stepMaxX, p.x)
                stepMinY = min(stepMinY, p.y); stepMaxY = max(stepMaxY, p.y)
                let span = hypot(stepMaxX - stepMinX, stepMaxY - stepMinY)
                stepProgress = min(1.0, Double(span / max(0.05, minSpan)))
            }
        }

        if stepProgress >= 0.999, let lesson = activeLesson {
            if stepIndex + 1 < lesson.steps.count {
                stepIndex += 1
                resetStepMetrics()
                if tactile { successHaptic.notificationOccurred(.success) }
            } else {
                lessonCompleted = true
                stepProgress = 1.0
                completedLessonIDs.insert(lesson.id)
                UserDefaults.standard.set(Array(completedLessonIDs), forKey: "CompletedLatteLessons")
                notice = "步骤已走完，可以回放查看杯面"
                if tactile { successHaptic.notificationOccurred(.success) }
            }
        }
    }

    func interrupt(preserveTrace: Bool = false) {
        secondFingerDown = false
        stopReplay()
        activeCupPoint = nil
        if liveGuideLanding != nil { liveGuideLanding = nil }
        if manualMilkFlowing { manualMilkFlowing = false }
        pendingSamples.removeAll()
        strokeOpenForRecord = false
        strokeNeedsCheckpoint = false
        heightState = .idle
        heightControlActive = false
        heightSlidingMode = false
        heightValue = baseHeight
        liveHeight = baseHeight
        wristCursor = nil
        wristDryPreview = false
        lastSample = nil
        mustNeutral = true
        delayed = false
        if isPouring { isPouring = false }
        if !preserveTrace || activeRecordedGuide == nil || (!recordedGuideAutoControls && practiceReviewAvailable) {
            recordLift()
            engine?.lift()
        }
        link.fence()
    }

    func touchBegan(cupPoint: SIMD2<Float>) {
        guard active, !covered, inputTool == .touch else { return }
        stopReplay()
        if activeRecordedGuide?.completed == true || manualCupFull { return }
        if tactile { softHaptic.prepare(); softHaptic.impactOccurred(intensity: craftTool != .pour ? 0.25 : 0.42) }
        activeCupPoint = cupPoint
        touchedGuideDot = false
        pendingSamples.removeAll()
        if craftTool != .pour { pendingSamples.append(cupPoint) }
        // Checkpoint only when the engine actually receives the first frame.
        strokeNeedsCheckpoint = true
        strokeOpenForRecord = true
        if activeRecordedGuide != nil, let engine {
            let ratio = engine.currentLiquidRadius / LatteFluidEngine.fullLiquidRadius
            let point = FingerPourInput.liquidPosition(cupPoint, radiusRatio: ratio, limit: craftTool == .pour ? 0.985 : 0.95)
            liveGuideLanding = point
            touchedGuideDot = activeRecordedGuide?.isDotTarget(point) == true
        }
        if !notice.isEmpty && !lessonCompleted { notice = "" }
    }

    func touchMoved(samples: [SIMD2<Float>]) {
        guard active, !covered, inputTool == .touch, activeCupPoint != nil else { return }
        guard let last = samples.last else { return }
        activeCupPoint = last
        guard craftTool != .pour else { return }
        pendingSamples.append(contentsOf: samples)
        if pendingSamples.count > 16 { pendingSamples.removeFirst(pendingSamples.count - 16) }
    }

    func touchEnded(cancelled: Bool = false) {
        releasedStrokeControls = pourControls
        coach?.released()
        liveGuideLanding = nil
        if manualMilkFlowing { manualMilkFlowing = false }
        if activeRecordedGuide != nil && activeCupPoint == nil { return }
        if activeRecordedGuide != nil && !recordedGuideAutoControls && strokeNeedsCheckpoint && craftTool == .pour {
            // No sample reached the engine (e.g. a closed flow fader). Leave the prepared cup alone.
            activeCupPoint = nil
            strokeNeedsCheckpoint = false
            strokeOpenForRecord = false
            touchedGuideDot = false
            secondFingerDown = false
            return
        }
        let traced = activeRecordedGuide != nil && recordedGuideAutoControls
        if var guide = activeRecordedGuide {
            if traced, !cancelled, !guide.completed, let engine, let cupPoint = activeCupPoint {
                let ratio = engine.currentLiquidRadius / LatteFluidEngine.fullLiquidRadius
                let release = FingerPourInput.liquidPosition(cupPoint, radiusRatio: ratio, limit: 0.985)
                if !strokeNeedsCheckpoint {
                    // UIKit's last touch may fall between two display frames.
                    traceReference(&guide, finger: release, dt: 0, engine: engine)
                }
                let snapshot = guide.snapshot()
                let firstPending = guide.index
                let dot = touchedGuideDot || guide.isDotTarget(release)
                if dot || !strokeNeedsCheckpoint { guide.finishTraceOnLift(touchedDot: dot) }
                if guide.readyToLift {
                    if strokeNeedsCheckpoint {
                        engine.checkpoint()
                        openRecordedStroke(guideSnapshot: snapshot)
                    }
                    let end = guide.strokes[guide.stroke].upperBound
                    if firstPending < guide.pouringEnds[guide.stroke] { notePracticeInput(manual: false) }
                    applyReferenceSteps(guide.reference.steps[firstPending..<end], to: engine)
                }
            }
            let event = guide.handleLift(requireEndpoint: traced, cancelled: cancelled)
            activeRecordedGuide = guide
            switch event {
            case .advancedStroke:
                applyCurrentRecordedStrokeControls()
                publishRecordedGuide(force: true)
                if tactile { zoneHaptic.selectionChanged() }
            case .completed:
                finishRecordedPractice()
            case .unchanged:
                publishRecordedGuide(force: true)
            }
        }
        liveGuideLanding = nil
        touchedGuideDot = false
        strokeNeedsCheckpoint = false
        secondFingerDown = false
        activeCupPoint = nil
        pendingSamples.removeAll()
        if traced {
            strokeOpenForRecord = false
            return
        }
        if strokeOpenForRecord {
            recordedSteps.append(RecordedStep(diskRel: nil, flow: 0, height: Float(heightValue), dirMode: directionMode, spread: spreadMode, tool: craftTool, dt: 0, touchTarget: craftTool == .pour))
            strokeOpenForRecord = false
        }
        if craftTool == .pour { engine?.releaseTouch() } else { engine?.lift() }
    }

    private func currentRecording() -> CupRecording? {
        guard let engine, !recordedSteps.isEmpty else { return nil }
        return CupRecording(seed: engine.seed, rotation: cupRotation, steps: recordedSteps, look: cupLook)
    }

    func toggleReplay() {
        if isReplaying { stopReplay(); return }
        guard activeCupPoint == nil, !strokeOpenForRecord, let recording = currentRecording() else { return }
        _ = startReplay(recording)
    }

    func replayStoredCup(_ cup: StoredCup) -> Bool {
        do { return try startReplay(SavedPour.read(from: cup.recordingURL).recording, rotation: LatteFluidEngine.servingRotation) }
        catch { notice = "无法读取这杯的动作记录"; return false }
    }

    private func startReplay(_ recording: CupRecording, rotation: Float? = nil) -> Bool {
        guard let device = engine?.device, let player = CupPlayback(recording, device: device) else {
            notice = "无法打开回放"; return false
        }
        playbackRotation = rotation ?? recording.rotation
        playback = player
        finalFrameTime = 0
        replayPaused = false
        replayProgress = 0
        replayTime = 0
        replayDuration = player.totalDuration
        isReplaying = true
        notice = "正在回放这杯的拉花过程"
        return true
    }

    func toggleReplayPause() {
        guard let playback else { return }
        if playback.finished {
            playback.seek(to: 0)
            finalFrameTime = 0
            replayPaused = false
            syncReplayMetrics(playback)
            return
        }
        replayPaused.toggle()
        notice = replayPaused ? "回放已暂停" : "正在回放这杯的拉花过程"
    }

    func seekReplay(toProgress fraction: Double) {
        guard let playback else { return }
        let clamped = min(1.0, max(0.0, fraction))
        playback.seek(to: clamped * playback.totalDuration)
        finalFrameTime = 0
        syncReplayMetrics(playback)
    }

    func stepReplay(deltaSeconds: Double) {
        guard let playback else { return }
        replayPaused = true
        playback.seek(to: playback.playedTime + deltaSeconds)
        finalFrameTime = 0
        syncReplayMetrics(playback)
    }

    private func syncReplayMetrics(_ player: CupPlayback) {
        liveHeight = Double(player.height)
        isPouring = player.pouring
        amount = player.engine.milkML
        replayTime = player.playedTime
        replayDuration = player.totalDuration
        replayProgress = player.progress
    }

    func stopReplay() {
        guard isReplaying else { return }
        playback = nil
        isReplaying = false
        replayPaused = false
        replayProgress = 0
        replayTime = 0
        replayDuration = 0
        liveHeight = heightValue
        amount = engine?.milkML ?? 0
        notice = ""
        syncFromEngine(pouringNow: false)
    }

    // A learner controls the position in the stroke. The recording controls the time
    // between deposits, including pressure rise and taper, just as in its sample cup.
    private func traceReference(_ guide: inout RecordedPracticeGuide, finger: SIMD2<Float>,
                                dt: Double, engine: LatteFluidEngine) {
        let start = guide.index
        let snapshot = guide.snapshot()
        _ = guide.advance(point: finger, down: true, height: heightValue, dt: dt, cupRotation: cupRotation)
        if guide.index > start {
            if strokeNeedsCheckpoint {
                engine.checkpoint()
                openRecordedStroke(guideSnapshot: snapshot)
            }
            notePracticeInput(manual: false)
            applyReferenceSteps(guide.reference.steps[start..<guide.index], to: engine)
        }
        if let nozzle = engine.nozzleReading, nozzle.inContact, !strokeNeedsCheckpoint {
            liveGuideLanding = nozzle.position
        } else {
            liveGuideLanding = finger
        }
    }

    private func applyReferenceSteps(_ steps: ArraySlice<RecordedStep>, to engine: LatteFluidEngine) {
        for step in steps {
            step.apply(to: engine, duration: step.dt)
            recordedSteps.append(step)
        }
    }

    func stepFrame(dt rawDT: Float) {
        guard active, !covered, let engine else { return }
        let dt = min(0.033, max(0.004, rawDT))
        let dtD = Double(dt)
        motionTracker.step(dt: dt)

        if let playback {
            if inputTool == .wrist {
                _ = link.drain()
                mustNeutral = true
                lastSample = nil
            }
            if playback.finished {
                if showReplayPath || replayPaused {
                    replayPaused = true
                    syncReplayMetrics(playback)
                } else {
                    finalFrameTime += dtD
                    if finalFrameTime >= 1.2 { stopReplay() }
                }
            } else if !replayPaused {
                playback.advance(by: dtD * replaySpeed)
                syncReplayMetrics(playback)
            }
            return
        }

        let twoFingerHigh = inputTool == .touch && craftTool == .pour && twoFingerLift && secondFingerDown
        heightValue = (twoFingerHigh ? PitcherHeightControl.holding : heightState).advance(from: heightValue, base: baseHeight, dt: dtD)
        publishHeightIfNeeded(force: false)

        if inputTool == .touch, recordedGuideAutoControls, var guide = activeRecordedGuide {
            if let current = activeCupPoint, !guide.completed {
                let points = pendingSamples.isEmpty ? [current] : pendingSamples
                pendingSamples.removeAll()
                for point in points {
                    let ratio = engine.currentLiquidRadius / LatteFluidEngine.fullLiquidRadius
                    let finger = FingerPourInput.liquidPosition(point, radiusRatio: ratio, limit: 0.985)
                    traceReference(&guide, finger: finger, dt: dtD / Double(points.count), engine: engine)
                }
                activeRecordedGuide = guide
                syncAutoRecordedControls()
                publishRecordedGuide(force: false)
            }
            syncFromEngine(pouringNow: activeCupPoint != nil && !guide.completed)
            return
        }
        if inputTool == .touch {
            // A prepared phase can begin mid-pour. Do not run its release tail
            // or count idle time before the learner has made the first contact.
            if activeRecordedGuide != nil && !practiceReviewAvailable && activeCupPoint == nil {
                syncFromEngine(pouringNow: false)
                return
            }
            let h = Float(heightValue)
            let f = Float(flowRate)
            if let current = activeCupPoint {
                // A held finger can start pouring when the other hand opens the flow fader.
                if strokeNeedsCheckpoint && manualFlowClosed {
                    syncFromEngine(pouringNow: false)
                    return
                }
                let points = pendingSamples.isEmpty ? [current] : pendingSamples
                let ratio = engine.currentLiquidRadius / LatteFluidEngine.fullLiquidRadius
                // In hands-on practice these are the actual unsnapped finger targets.
                let samples = points.map {
                    FingerPourInput.liquidPosition($0, radiusRatio: ratio, limit: craftTool == .pour ? 0.985 : 0.95)
                }
                pendingSamples.removeAll()
                let subDT = dt / Float(samples.count)
                let mlBefore = engine.milkML
                let practicing = activeRecordedGuide != nil
                if strokeNeedsCheckpoint {
                    // A phase may start mid-stroke on a prefilled base with nozzle contact.
                    if practicing { engine.checkpoint() }
                    openRecordedStroke()
                }
                if practicing { notePracticeInput(manual: true) }
                for s in samples {
                    if craftTool == .pour { engine.stepTouch(diskRel:s,flow:f,height:h,directionMode:directionMode,spreadMode:spreadMode,dt:subDT,recordUndo:!practicing,flowFollowsHeight:flowFollowsHeight,controls:pourControls) }
                    else { engine.step(diskRel:s,flow:f,height:h,directionMode:directionMode,spreadMode:spreadMode,tool:craftTool,dt:subDT,recordUndo:!practicing,controls:pourControls) }
                    recordedSteps.append(RecordedStep(diskRel: s, flow: f, height: h, dirMode: directionMode, spread: spreadMode, tool: craftTool, dt: subDT, touchTarget: craftTool == .pour, flowFollowsHeight: flowFollowsHeight, controls: pourControls))
                }
                // The nozzle follows targets at 60 Hz; assess its actual liquid landing,
                // not the offset finger or the unsmoothed target passed into stepTouch.
                let landing = craftTool == .pour ? engine.nozzleReading?.position : samples.last
                evaluateTutorialStep(sample: landing, addedML: max(0, engine.milkML - mlBefore), down: true, inputFlow: Double(f), dt: dtD)
                if activeRecordedGuide != nil {
                    let pt = landing ?? samples.last
                    liveGuideLanding = pt
                    let flowing = craftTool == .pour && engine.milkML > mlBefore
                    if manualMilkFlowing != flowing { manualMilkFlowing = flowing }
                    if craftTool != .pour || (f > 0 && mlBefore < capacity) {
                        evaluateRecordedGuide(sample: pt, down: true, dt: dtD)
                    }
                }
                syncFromEngine(pouringNow: craftTool != .pour || canDepositMilk)
            } else {
                let quiet = engine.surfaceIsAtRest
                if craftTool == .pour { engine.stepTouch(diskRel:nil,flow:0,height:h,directionMode:directionMode,spreadMode:spreadMode,dt:dt,controls:pourControls) }
                else { engine.step(diskRel:nil,flow:0,height:h,directionMode:directionMode,spreadMode:spreadMode,tool:craftTool,dt:dt,controls:pourControls) }
                recordIdle(height: h, dt: dt, touch: craftTool == .pour, quiet: quiet)
                if activeLesson != nil { evaluateTutorialStep(sample: nil, addedML: 0, down: false, inputFlow: 0, dt: dtD) }
                // Touch-ended already handled the lift. Repeating it here can advance
                // a cancelled stroke or a prefilled phase before the first contact.
                if liveGuideLanding != nil { liveGuideLanding = nil }
                syncFromEngine(pouringNow: false)
            }
            return
        }

        // WatchConnectivity: relative lift controls height, independent of flow and aim.
        let now = ProcessInfo.processInfo.systemUptime
        let batch = link.drain()
        guard link.reachable else {
            if wristCursor != nil { interrupt() }
            let quiet = engine.surfaceIsAtRest
            engine.step(diskRel: nil, flow: 0, height: 0, directionMode: directionMode, spreadMode: spreadMode, dt: dt, controls: pourControls)
            recordIdle(height: 0, dt: dt, touch: false, quiet: quiet)
            syncFromEngine(pouringNow: false)
            return
        }
        if batch.isEmpty {
            // No new packet is not a lift. The next packet carries its own time delta.
            if now - link.receivedAt > 0.38 {
                closeWristStroke()
                mustNeutral = true
                engine.lift()
                if wristCursor != nil { wristCursor = nil }; if wristDryPreview { wristDryPreview = false }
            }
            if now - link.receivedAt > 0.38 { syncFromEngine(pouringNow: false) }
            return
        }
        let slow = link.lag > 0.45
        if delayed != slow { delayed = slow }
        var pouringWatch = false
        for f in batch {
            let prev = lastSample
            let delta = f.sent - (prev?.sent ?? f.sent)
            let gap = prev?.run != f.run || prev.map { $0.seq + 1 != f.seq } == true || delta < 0 || delta > 0.24
            if gap { closeWristStroke(); engine.lift(); mustNeutral = true }
            lastSample = f
            if !f.armed || f.flow < 0.045 { mustNeutral = false }
            let dry = f.preview == true
            let rate = (f.armed && !mustNeutral && !dry) ? Float(f.flow) : 0
            let sampleDT = gap ? Float(1.0 / 60.0) : Float(min(0.05, max(0.004, delta)))
            let rawPoint = SIMD2<Float>(Float((f.x - 0.5) / 0.475), Float((f.y - 0.5) / 0.475))
            let diskRel = simd_length(rawPoint) > 0.96 ? simd_normalize(rawPoint)*0.96 : rawPoint
            heightValue = f.height
            baseHeight = f.height
            publishHeightIfNeeded(force: false)
            wristCursor = (f.armed || dry) ? diskRel : nil
            if wristDryPreview != dry { wristDryPreview = dry }
            if rate > 0.025 && canDepositMilk {
                if !strokeOpenForRecord {
                    openRecordedStroke(); strokeOpenForRecord = true
                }
                let mlBefore = engine.milkML
                engine.step(diskRel: diskRel, flow: rate, height: Float(f.height), directionMode: directionMode, spreadMode: spreadMode, tool: .pour, dt: sampleDT, controls: pourControls)
                recordedSteps.append(RecordedStep(diskRel: diskRel, flow: rate, height: Float(f.height), dirMode: directionMode, spread: spreadMode, tool: .pour, dt: sampleDT, controls: pourControls))
                evaluateTutorialStep(sample: diskRel, addedML: max(0, engine.milkML - mlBefore), down: f.armed && !dry, inputFlow: Double(rate), dt: Double(sampleDT))
                if activeRecordedGuide != nil { evaluateRecordedGuide(sample: diskRel, down: f.armed && !dry, dt: Double(sampleDT)) }
                pouringWatch = true
            } else {
                closeWristStroke()
                let quiet = engine.surfaceIsAtRest
                engine.step(diskRel: nil, flow: 0, height: Float(f.height), directionMode: directionMode, spreadMode: spreadMode, dt: sampleDT, controls: pourControls)
                recordIdle(height: Float(f.height), dt: sampleDT, touch: false, quiet: quiet)
                evaluateTutorialStep(sample: wristCursor, addedML: 0, down: f.armed && !dry, inputFlow: Double(rate), dt: Double(sampleDT))
                if activeRecordedGuide != nil { evaluateRecordedGuide(sample: wristCursor, down: false, dt: Double(sampleDT)) }
            }
            #if DEBUG && targetEnvironment(simulator)
            wireProbe?.sample(f, deposited: engine.milkML, flow: Double(rate), cursor:wristCursor, shownHeight:liveHeight)
            #endif
        }
        syncFromEngine(pouringNow: pouringWatch)
    }

    private func recordIdle(height: Float, dt: Float, touch: Bool, quiet: Bool) {
        guard !recordedSteps.isEmpty else { return }
        if quiet, let last = recordedSteps.last, last.quietIdle == true, last.diskRel == nil, last.dt > 0,
           last.touchTarget == touch, last.spread == spreadMode, last.dirMode == directionMode, last.controls == pourControls,
           abs(last.height - height) < 0.00001 {
            recordedSteps[recordedSteps.count - 1].dt = min(12, last.dt + dt)
        } else {
            recordedSteps.append(RecordedStep(diskRel: nil, flow: 0, height: height, dirMode: directionMode,
                                               spread: spreadMode, tool: craftTool, dt: dt, touchTarget: touch, quietIdle: quiet, controls: pourControls))
        }
    }

    private func recordLift() {
        guard let last = recordedSteps.last else { return }
        if last.diskRel == nil && last.dt == 0 && !last.touchTarget { return }
        recordedSteps.append(RecordedStep(diskRel: nil, flow: 0, height: Float(heightValue), dirMode: directionMode,
                                           spread: spreadMode, tool: craftTool, dt: 0))
    }

    private func closeWristStroke() {
        guard strokeOpenForRecord else { return }; strokeOpenForRecord = false
        recordLift()
    }

    private func publishHeightIfNeeded(force: Bool) {
        let zone = heightValue < 0.28 ? 0 : (heightValue < 0.72 ? 1 : 2)
        if zone != lastZoneIndex {
            if heightControlActive && tactile { zoneHaptic.selectionChanged() }
            lastZoneIndex = zone
        }
        if force || abs(liveHeight - heightValue) > 0.008 || (heightValue == baseHeight && liveHeight != baseHeight) {
            liveHeight = heightValue
        }
    }

    private func syncFromEngine(pouringNow: Bool) {
        guard let engine else { return }
        if isPouring != pouringNow { isPouring = pouringNow }
        if abs(amount - engine.milkML) > 0.15 || (engine.milkML == capacity && amount != capacity) || (engine.milkML == 0 && amount != 0) {
            amount = engine.milkML
        }
        if canUndo != engine.canUndo { canUndo = engine.canUndo }
        let replayAvail = !recordedSteps.isEmpty && !isReplaying
        if canReplay != replayAvail { canReplay = replayAvail }
    }

    func undo() {
        stopReplay()
        guard let engine, engine.canUndo else { return }
        interrupt() // Clear the current pointer before restoring the physical cup.
        guard engine.undo() else { return }
        restorePracticeRotation()
        if activeRecordedGuide == nil { engine.lift() }
        if let saved = lessonUndoStack.popLast(), activeLesson != nil {
            coach = saved.coach; stepIndex = saved.step; stepProgress = saved.progress
            lessonCompleted = saved.completed; stepMilkAccum = saved.milk
            stepMinX = saved.minX; stepMaxX = saved.maxX; stepMinY = saved.minY; stepMaxY = saved.maxY
            stepHighCutSpan = saved.cutSpan; cutStart = saved.cutStart
            if coach != nil { publishCoach() }
        }
        if let savedOpt = recordedGuideUndoStack.popLast(), let saved = savedOpt, activeRecordedGuide != nil {
            activeRecordedGuide?.restore(saved)
            applyCurrentRecordedStrokeControls()
            publishRecordedGuide(force: true)
        }
        if let prevCount = strokeRecordCountStack.popLast(), prevCount <= recordedSteps.count {
            recordedSteps.removeSubrange(prevCount..<recordedSteps.count)
            if activeRecordedGuide != nil {
                if let i = firstManualFrame, i >= prevCount { firstManualFrame = nil }
                if let i = firstGuidedFrame, i >= prevCount { firstGuidedFrame = nil }
                practiceReviewAvailable = firstManualFrame != nil || firstGuidedFrame != nil
            }
        }
        if tactile { zoneHaptic.selectionChanged() }
        notice = ""
        syncFromEngine(pouringNow: false)
    }

    func newCup() {
        rotationBeforeServing = nil
        preparedPracticeBase = false
        firstManualFrame = nil
        firstGuidedFrame = nil
        changedStrokeOrder = false
        practiceReviewAvailable = false
        practiceStartIndex = activeRecordedGuide?.initialIndex ?? 0
        interrupt()
        releasedStrokeControls = nil
        recordedSteps.removeAll()
        strokeRecordCountStack.removeAll()
        lessonUndoStack.removeAll()
        recordedGuideUndoStack.removeAll()
        // Keep directionDegrees and directionMode after the user adjusts them.
        cupRotation = 0
        craftTool = .pour
        if let guide = activeRecordedGuide { engine?.reset(seed: guide.reference.seed) }
        else { engine?.reset(newSeed: true) }
        notice = ""
        amount = 0
        canUndo = false
        canReplay = false
        if activeLesson != nil {
            stepIndex = 0
            lessonCompleted = false
            resetStepMetrics()
            configureCoach()
        }
        if var guide = activeRecordedGuide {
            guide.reset()
            if guide.initialIndex > 0, let engine {
                preparedPracticeBase = true
                applyReferenceSteps(guide.reference.steps[..<guide.initialIndex], to: engine)
                syncFromEngine(pouringNow: false)
            }
            activeRecordedGuide = guide
            cupRotation = guide.reference.rotation
            applyCurrentRecordedStrokeControls()
            publishRecordedGuide(force: true)
        }
        if tactile { UIImpactFeedbackGenerator(style: .medium).impactOccurred(intensity: 0.48) }
    }

    private var shelf: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("PourStudio", isDirectory: true)
    }

    func reload() {
        let files = (try? FileManager.default.contentsOfDirectory(at: shelf, includingPropertiesForKeys: nil)) ?? []
        cups = files
            .filter { $0.pathExtension.lowercased() == "png" }
            .sorted { $0.lastPathComponent > $1.lastPathComponent }
            .map(StoredCup.init)
    }

    @discardableResult
    func save() -> URL? {
        guard !isReplaying, let engine, canSaveCurrentCup, let recording = currentRecording() else { return nil }
        var opts = LatteFluidEngine.RenderOptions()
        opts.stageScale = 0.84
        opts.cupRotation = LatteFluidEngine.servingRotation
        opts.look = cupLook
        guard let rawShot = engine.snapshotImage(size: 1080, options: opts) else { return nil }
        let card = composeCard(cup: rawShot, number: cups.count + 1)
        do {
            guard let data = card.pngData() else { throw CocoaError(.fileWriteUnknown) }
            let url = try SavedPour(recording: recording, cardPNG: data).store(in: shelf)
            reload()
            notice = "已收藏到作品架"
            if tactile { successHaptic.notificationOccurred(.success) }
            return url
        } catch {
            notice = "未能保存，请检查可用空间"
            return nil
        }
    }

    @MainActor
    func importRecording(from url: URL) async throws {
        guard url.pathExtension.lowercased() == "swaypour" else { throw CocoaError(.fileReadUnknown) }
        let directory = shelf
        try await Task.detached(priority: .userInitiated) {
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            let saved = try SavedPour.read(from: url)
            _ = try saved.store(in: directory)
        }.value
        reload()
    }

    func exportShelfBackupData() throws -> Data {
        try ShelfBackupBundle.exportData(from: shelf)
    }

    @MainActor
    func restoreShelfBackup(from url: URL) async throws -> Int {
        let directory = shelf
        let restored = try await Task.detached(priority: .userInitiated) {
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            let data = try Data(contentsOf: url, options: .mappedIfSafe)
            return try ShelfBackupBundle.restore(from: data, into: directory)
        }.value
        reload()
        return restored
    }

    private func composeCard(cup: CGImage, number: Int) -> UIImage {
        let w: CGFloat = 1200, h: CGFloat = 1420
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: CGSize(width: w, height: h), format: format).image { ctx in
            let c = ctx.cgContext
            UIColor(red: 24/255, green: 30/255, blue: 41/255, alpha: 1).setFill()
            c.fill(CGRect(x: 0, y: 0, width: w, height: h))
            c.interpolationQuality = .high
            UIImage(cgImage: cup).draw(in: CGRect(x: 60, y: 80, width: 1080, height: 1080))
            let cream = UIColor(red: 0.96, green: 0.91, blue: 0.84, alpha: 1)
            let muted = UIColor(red: 0.65, green: 0.69, blue: 0.77, alpha: 1)
            ("Sway" as NSString).draw(at: CGPoint(x: 92, y: 1230), withAttributes: [
                .font: UIFont.systemFont(ofSize: 54, weight: .semibold),
                .foregroundColor: cream, .kern: 3
            ])
            ("LATTE ART  ·  自由拉花" as NSString).draw(at: CGPoint(x: 94, y: 1310), withAttributes: [
                .font: UIFont.monospacedSystemFont(ofSize: 21, weight: .medium),
                .foregroundColor: muted
            ])
            let serial = String(format: "CUP  /  %03d", number) as NSString
            let sAttr: [NSAttributedString.Key: Any] = [
                .font: UIFont.monospacedSystemFont(ofSize: 24, weight: .medium),
                .foregroundColor: cream
            ]
            serial.draw(at: CGPoint(x: w - 92 - serial.size(withAttributes: sAttr).width, y: 1278), withAttributes: sAttr)
        }
    }
}
