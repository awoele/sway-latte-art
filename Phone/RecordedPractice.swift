import Foundation
import Metal
import simd

struct RecordedDrill: Identifiable {
    let id: String
    let work: String
    let title: String
    let group, start, instruction, checkpoint: String
    /// Inclusive stroke numbers as shown in the work replay.
    let strokes: ClosedRange<Int>

    static let all: [Self] = [
        .init(id: "fusion", work: "wreath", title: "高壶绕圈融合", group: "落点与控流",
              start: "壶位先提到高处，在金圈按住。", instruction: "顺着细线绕两圈半，保持手指匀速，绕完再松手。", checkpoint: "底色渐浅，杯心仍是咖啡色。如果浮出白斑，下一次先提壶。", strokes: 1...1),
        .init(id: "leafpair", work: "wreath", title: "回弧勾叶尖", group: "曲线与收尖",
              start: "在花环主枝旁贴面起笔。", instruction: "向外绕出叶尖，折回同一条枝上再松手。换到下一片重新起笔。", checkpoint: "两片叶之间能看到一线咖啡色。叶尖糊在一起时，折返处要继续走。", strokes: 3...4),
        .init(id: "berries", work: "wreath", title: "定点落珠", group: "落点与控流",
              start: "对准第一颗浆果的中心再按住。", instruction: "手指停稳，奶点铺开就松手。移到第二个金圈后才重新落奶。", checkpoint: "两颗圆点之间有干净的底色。若出现白桥，先松手再换位。", strokes: 31...32),
        .init(id: "branch", work: "crystal", title: "主枝分叉", group: "组合与构图",
              start: "从雪晶轴根对准金圈。", instruction: "一笔拉出主轴后松手，再回到轴身分别向两侧分枝，靠近枝梢时提壶。", checkpoint: "三个枝梢分得开。分枝太粗时，把收流的时机往前移。", strokes: 2...4),
        .init(id: "corners", work: "cottage", title: "细线折角", group: "转折与留白",
              start: "在雪屋的檐角落下细流。", instruction: "沿墙柱走向墙脚，到墙脚时保持接触转弯，继续沿底边走。", checkpoint: "转角清晰，粗细接近两侧。角上积出白团时，缩短停留。", strokes: 3...3),
        .init(id: "flame", work: "candle", title: "回弯收尖", group: "曲线与收尖",
              start: "对准火焰外缘的起点，给火芯留空。", instruction: "一笔转过焰尖，绕回焰底后松手。内侧另起一笔，逐渐收流。", checkpoint: "外焰和内芯间有一道深色间隙。回弯时留足宽度。", strokes: 2...3),
        .init(id: "ribbon", work: "wreath", title: "丝带回环", group: "曲线与收尖",
              start: "从花环的丝带结心起笔。", instruction: "向外翻出一个环，回到结心后松手。另起一笔拉出带尾，再做另一侧。", checkpoint: "两边各有一个空心环。环口堵住时，加大外翻的弧度。", strokes: 39...42),
        .init(id: "diamond", work: "bauble", title: "菱格连排", group: "转折与留白",
              start: "在挂球织带上第一格的角落起笔。", instruction: "连续转四次方向闭合一格，松手平移，再画下一格。", checkpoint: "每格中央都有底色。闭合处堆奶时，快到起点就开始减流。", strokes: 7...9),
        .init(id: "veins", work: "ginkgo", title: "扇根放射排线", group: "组合与构图",
              start: "在银杏大叶的扇柄附近落下细流。", instruction: "向外划出一根叶脉，边走边细收。松手回到扇底，下一根稍转方向。", checkpoint: "三根脉线向外张开，中间的空隙越来越宽。", strokes: 4...6),
        .init(id: "petal", work: "iris", title: "外瓣折返叠心", group: "曲线与收尖",
              start: "对准鸢尾第一片外瓣底端，贴面起笔。", instruction: "沿外弧绕到瓣尖，保持接触折回花心。松手后沿内瓣绕回花心。", checkpoint: "内外瓣都有深色瓣心。若只剩白块，把转折点再往外送。", strokes: 4...5),
        .init(id: "bellmouth", work: "lilybell", title: "波口回环点蕊", group: "转折与留白",
              start: "在示范里第一朵铃兰的花顶落奶。", instruction: "从花顶绕到钟口，做出起伏，再沿另一侧返回。断流后在钟口外点蕊。", checkpoint: "花蕊与钟口之间留有咖啡色。两者相连时，先完全松手再点。", strokes: 7...8),
        .init(id: "pinion", work: "peacock", title: "羽轴交替挑枝", group: "组合与构图",
              start: "从孔雀第一根扇羽的羽轴下段起笔。", instruction: "先走长轴，再松手回到轴身，两侧各添一笔向外挑的短羽。", checkpoint: "短羽从主轴分开，两端比根部更细。若发白成团，换侧前先断流。", strokes: 2...4),
        .init(id: "fishfin", work: "koi", title: "双弧挑出鱼鳍", group: "曲线与收尖",
              start: "找到锦鲤靠鱼背的鳍根。", instruction: "先向外弯出鳍尖，松手后从尖部另起一笔，沿鱼身方向收回来。", checkpoint: "两条弧围出细长水滴。若鳍尖钝圆，靠近尖部时提前提壶。", strokes: 5...6),
        .init(id: "scallop", work: "medusa", title: "四连弧裙边", group: "转折与留白",
              start: "从水母伞帽裙边的起点起笔。", instruction: "沿裙边匀速前移，连续画四个浅弧。每次回到裙边基线再接下一弧。", checkpoint: "裙边四个浅弧深度接近。若末端挤成一团，缩短前两个弧的横移。", strokes: 3...3),
        .init(id: "ear", work: "moonhare", title: "长耳折返回线", group: "曲线与收尖",
              start: "对准第一只兔耳的根部，给耳内留出窄缝。", instruction: "沿耳缘拉到耳尖，一笔折返到另一侧耳根。松手后在耳内另起较短的细线。", checkpoint: "长耳尖细，内纹不碰耳缘。耳尖鼓包时，折回前就开始减流。", strokes: 2...3),
        .init(id: "sailfold", work: "sail", title: "弧腹转直边", group: "转折与留白",
              start: "在示范中第一面帆的顶端起笔，先看清帆腹的外缘。", instruction: "沿外弧滑到帆脚，转向后沿帆底走过，再沿桅杆旁的直边收回帆顶。", checkpoint: "帆腹鼓出，靠桅杆的一边比较直。折角处持续走，避免积奶。", strokes: 3...3),
        .init(id: "tower", work: "beacon", title: "窄顶双折线", group: "转折与留白",
              start: "从灯塔一侧的塔脚落下一股细流。", instruction: "沿墙向塔顶收窄，折过塔顶短边，再顺另一面墙回到塔基。", checkpoint: "塔顶窄、塔基宽，两个塔脚对齐。塔身歪斜时，对照两侧的坡度。", strokes: 2...2),
        .init(id: "ridge", work: "alpine", title: "连续折出双峰", group: "转折与留白",
              start: "从较矮山峰的山脚向山顶起笔。", instruction: "一笔越过较矮的峰、谷口和较高的峰，最后顺另一侧山坡收流。", checkpoint: "能分出一低一高两座峰。山顶变圆时，转向要明确，手指继续移动。", strokes: 2...2),
        .init(id: "orbit", work: "saturn", title: "前后环遮挡", group: "组合与构图",
              start: "在星环的起笔端起笔，先找出另一端。", instruction: "沿前侧浅弧贯到另一端，再分两笔补上圆面两侧露出的后环。", checkpoint: "前半环连贯，后半环中段留空。两侧短弧不能连成穿过球心的线。", strokes: 3...5),
        .init(id: "meridian", work: "balloon", title: "对称鼓面收束", group: "组合与构图",
              start: "在热气球顶端附近落笔。", instruction: "沿一侧鼓面向外弯，再收向球底。松手回顶，在另一侧镜像画第二笔。", checkpoint: "最宽处对齐，底部逐渐收拢。若球面扁平，让中段多向外走一点。", strokes: 3...4),
        .init(id: "doublewing", work: "dragonfly", title: "双翼共根", group: "曲线与收尖",
              start: "找到蜻蜓同侧的两处翼根。", instruction: "先绕出狭长前翼，回根后松手。紧挨着另起一笔，画短一些的后翼。", checkpoint: "两翼各有空心，根部接近，外沿之间有底色。", strokes: 2...3),
        .init(id: "shellcoil", work: "nautilus", title: "由心放大螺旋", group: "曲线与收尖",
              start: "在螺壳中心贴面落壶。", instruction: "连续绕近两圈，移动时一点点扩大半径，到壳口收细再松手。", checkpoint: "内圈紧、外圈宽；相邻的弧之间始终有咖啡色。", strokes: 2...2),
        .init(id: "grainpair", work: "wheat", title: "麦粒对生", group: "组合与构图",
              start: "在第一根麦轴的分枝处起笔。", instruction: "先绕出轴一侧的麦粒，沿弧返回。松手后换到轴的另一侧，绕出第二粒。", checkpoint: "两粒朝穗尖倾斜，根部汇合，外缘分得开。", strokes: 3...4),
        .init(id: "paperfold", work: "papercrane", title: "纸翼长折", group: "转折与留白",
              start: "从纸鹤的外翼尖落细流。", instruction: "让一笔依次经过翼根、远端翼尖与尾角，回到起点后才松手。", checkpoint: "两个翼尖都有清楚的折角，翼面中间留白。", strokes: 2...2),
        .init(id: "canopy", work: "parasol", title: "伞沿接弧", group: "转折与留白",
              start: "先找到伞顶外弧的起点。", instruction: "大弧一笔围出伞面，松手换回伞沿另一端，再连画四个浅弧。", checkpoint: "四个浅弧收在同一条基线上，两端接住大弧。", strokes: 2...3),
        .init(id: "comettail", work: "starfall", title: "三道流星尾", group: "曲线与收尖",
              start: "从离星体较远的尾端起笔。", instruction: "向星体滑出第一条长弧，松手退位。后两道逐笔减流，每道都在靠近星体时收细。", checkpoint: "三道尾迹同向汇聚，中间留有两条咖啡色缝隙。", strokes: 3...5),
        .init(id: "doublepush", work: "duotulip", title: "双瓣换位穿心", group: "落点与控流",
              start: "融合后从中轴附近落第一瓣。", instruction: "先轻推底瓣，完全松手再退到第一瓣后方落第二瓣，接着沿中轴穿心。", checkpoint: "底瓣和顶心之间有一道弧缝，穿线只经过两瓣的中心。", strokes: 2...3),
        .init(id: "thirdpush", work: "quadtulip", title: "第三瓣短推", group: "落点与控流",
              start: "对准第三瓣的落点，放低壶位。", instruction: "小幅铺开后朝已有花瓣推一小步，先断流，再腾出下一瓣的位置。", checkpoint: "第三瓣应短而宽，接在前两瓣上。若像一条线，先稳住落点再推。", strokes: 4...4),
        .init(id: "smallheart", work: "twinheart", title: "小流量铺伴心", group: "落点与控流",
              start: "从伴心的金圈落点开始。", instruction: "用较小流量从中心绕出两肩，圈由小到大。回到心窝后沿中线向心尖穿出，边走边抬壶收流。", checkpoint: "白心虽小，仍有两肩和一个清楚的心尖；末端没有白点。", strokes: 3...3),
        .init(id: "wingbase", work: "wing", title: "退壶开翼", group: "组合与构图",
              start: "从翼纹根部的金圈开始。", instruction: "在翼轴两侧交替摆动，每次换向往翼口退一点，回到翼口后断流。", checkpoint: "相邻羽纹依次展开，中间留出后续推心的位置。", strokes: 2...2)
    ]
}

extension CupRecording {
    func selectedStrokes(_ selection: ClosedRange<Int>?) -> CupRecording? {
        let ranges = RecordedPracticeSession.ranges(steps)
        guard !ranges.isEmpty else { return nil }
        guard let selection else { return self }
        guard selection.lowerBound >= 1, selection.upperBound <= ranges.count else { return nil }
        let span = ranges[selection.lowerBound - 1].lowerBound..<ranges[selection.upperBound - 1].upperBound
        return CupRecording(seed: seed, rotation: rotation, steps: Array(steps[span]))
    }
}

struct CoursePractice {
    let lessonID: String
    let phases: [String]
    let starts: [Int]
    let selectedPhase: Int
}

/// Practice-only assets never replace the atlas's original full-work sources.
enum PracticeReferenceAssets {
    static func supports(_ workID: String) -> Bool {
        ["heart", "duotulip", "tulip", "quadtulip"].contains(workID)
    }

    static func name(_ kind: String, workID: String) -> String {
        (supports(workID) ? "Practice" : "") + kind + "_" + workID
    }

    static func drillImage(_ drillID: String) -> String {
        (["doublepush", "thirdpush"].contains(drillID) ? "PracticeDrill_" : "Drill_") + drillID
    }
}

struct RecordedPracticeRequest: Identifiable {
    let id: String
    let workID: String
    let title: String
    let instruction: String
    let drill: RecordedDrill?
    var course: CoursePractice? = nil

    var recordingAsset: String {
        course != nil || drill != nil ? PracticeReferenceAssets.name("Pour", workID: workID) : "Pour_" + workID
    }

    static func work(_ work: AtlasWork) -> Self {
        .init(id: "work-\(work.id)", workID: work.id, title: work.title,
              instruction: work.study, drill: nil)
    }

    static func drill(_ drill: RecordedDrill) -> Self {
        .init(id: "drill-\(drill.id)", workID: drill.work, title: drill.title,
              instruction: drill.instruction, drill: drill)
    }
}

struct RecordedGuideDisplay: Equatable {
    let workID: String
    let title: String
    let instruction: String
    let stroke: Int
    let strokeCount: Int
    let progress: Double
    let hint: String
    let targetPoint: SIMD2<Float>?
    let fullStrokePath: [SIMD2<Float>]
    let manualRemainingPath: [SIMD2<Float>] // Display only; do not truncate multi-lap manual strokes.
    let nearPath: [SIMD2<Float>]
    let targetHeight: Double
    let targetFlow: Double
    let tool: LatteFluidEngine.CraftTool
    let readyToLift: Bool
    let completed: Bool
}

/// Tracks the hand along the current recorded stroke and publishes its on-cup cues.
struct RecordedPracticeGuide {
    struct UndoSnapshot {
        let stroke: Int
        let index: Int
        let readyToLift: Bool
        let completed: Bool
        let hint: String
        let fromMarker: Bool
    }

    enum UpdateEvent {
        case unchanged
        case advancedStroke
        case completed
    }

    struct StepResult {
        let event: UpdateEvent
        let appliedSteps: [RecordedStep]
        let pouring: Bool
    }

    let workID: String
    let title: String
    let instruction: String
    let course: CoursePractice?
    let initialIndex: Int
    let initialStroke: Int
    let isWholeWork: Bool
    let reference: CupRecording
    let strokes: [Range<Int>]
    private let strokeFillLimits: [Double]
    var strokeFillLimitML: Double? {
        guard !completed, !strokeFillLimits.isEmpty else { return nil }
        return strokeFillLimits[stroke]
    }

    let pouringEnds: [Int]
    let onsetIndices: [Int]
    let isFusionStroke: [Bool]
    let isShadowStroke: [Bool]
    let strokeMinHeights: [Float]
    let strokePeakFlows: [Float]
    let strokeLengths: [Float]
    private let stationaryStrokes: [Bool]
    private let enclosesInterior: [Bool]
    let strokeRefSpeeds: [Float] // disk-radius units per second
    let strokeSwirlDir: [Int] // +1 = clockwise on screen, -1 = counter-clockwise, 0 = open path
    let strokeIsLoop: [Bool]
    let strokeIsMultiLap: [Bool]

    private(set) var stroke = 0
    private(set) var index = 0
    private(set) var readyToLift = false
    private(set) var completed = false
    private(set) var hint = "按住金圈，跟着移动的金圈轻推"
    private var credit = 0.0
    private var fromMarker = true
    private var strokeEngaged = false
    private var registration: SIMD2<Float>?
    private var lastEmittedFinger: SIMD2<Float>?
    private var smoothLateralOffset: SIMD2<Float> = .zero

    init?(request: RecordedPracticeRequest, recording: CupRecording) {
        guard (try? recording.validate()) != nil else { return nil }
        let sourceRanges = RecordedPracticeSession.ranges(recording.steps)
        guard !sourceRanges.isEmpty else { return nil }
        let selection = request.drill?.strokes ?? 1...sourceRanges.count
        guard selection.lowerBound >= 1, selection.upperBound <= sourceRanges.count else { return nil }
        let ranges = Array(sourceRanges[(selection.lowerBound - 1)..<selection.upperBound])
        let last = ranges[ranges.count - 1].upperBound
        let steps = recording.steps
        var start = ranges[0].lowerBound
        if let course = request.course {
            guard course.phases.count == course.starts.count, course.starts.indices.contains(course.selectedPhase),
                  course.starts.allSatisfy({ steps.indices.contains($0) }) else { return nil }
            let marker = course.starts[course.selectedPhase]
            guard let firstPour = (marker..<last).first(where: { steps[$0].diskRel != nil && steps[$0].dt > 0 }) else { return nil }
            start = firstPour
        }
        guard let initialStroke = ranges.firstIndex(where: { $0.contains(start) }) else { return nil }
        self.initialStroke = initialStroke
        self.initialIndex = start
        self.course = request.course
        self.workID = request.workID
        self.title = request.title
        self.instruction = request.instruction
        self.isWholeWork = request.drill == nil
        self.reference = last == steps.count ? recording : CupRecording(seed: recording.seed, rotation: recording.rotation, steps: Array(steps[..<last]))
        self.strokes = ranges
        if sourceRanges.count > 1 {
            // Weight each stroke by the recorded flow integrated over its pour time.
            // Etching and pen-up intervals take no share. The last pour owns the remainder.
            var cumulative = 0.0
            let weights = sourceRanges.map { range in
                for step in steps[range] where step.diskRel != nil && step.tool == .pour {
                    cumulative += Double(step.flow) * Double(step.dt) * Double(step.controls?.pace ?? 1)
                }
                return cumulative
            }
            strokeFillLimits = cumulative > 0 ? weights[(selection.lowerBound-1)..<selection.upperBound].map { ($0 / cumulative) * LatteFluidEngine.cupCapacityML } : []
        } else {
            strokeFillLimits = []
        }
        self.pouringEnds = ranges.map { range in
            var end = range.lowerBound
            for i in range where steps[i].diskRel != nil && steps[i].dt > 0 {
                end = i + 1
            }
            return max(range.lowerBound + 1, end)
        }
        var onsets: [Int] = []
        var fusions: [Bool] = []
        var shadows: [Bool] = []
        var minHeights: [Float] = []
        var peakFlows: [Float] = []
        var lengths: [Float] = []
        var stationary: [Bool] = []
        var interiors: [Bool] = []
        var refSpeeds: [Float] = []
        var swirlDirs: [Int] = []
        var loopFlags: [Bool] = []
        var multiLapFlags: [Bool] = []
        for (k, range) in ranges.enumerated() {
            let lo = range.lowerBound
            let end = self.pouringEnds[k]
            let slice = steps[lo..<end]
            let minH = slice.map(\.height).min() ?? 1.0
            let peakQ = slice.map(\.flow).max() ?? 0.0
            let fusion = slice.first?.tool == .pour && minH >= 0.65
            fusions.append(fusion)
            minHeights.append(minH)
            peakFlows.append(peakQ)
            if fusion || slice.first?.tool != .pour {
                onsets.append(lo)
            } else {
                // Skip the synthetic 4-frame q=0.06 pre-roll while keeping 100% unmodified original body/tail values.
                let threshold = min(0.18, peakQ * 0.65)
                let firstActive = (lo..<end).first { steps[$0].flow >= threshold } ?? lo
                onsets.append(firstActive)
            }
            // Detect closed/multi-lap swirl loops and exact clockwise (+1) vs counter-clockwise (-1) direction.
            let pts = slice.compactMap(\.diskRel)
            var pathDist: Float = 0
            if pts.count >= 2 {
                for idx in 1..<pts.count {
                    pathDist += simd_distance(pts[idx - 1], pts[idx])
                }
            }
            stationary.append(pts.first.map { first in pts.allSatisfy { simd_distance(first, $0) < 0.06 } } ?? false)
            interiors.append(Self.enclosesInterior(pts))
            let activeStart = onsets.last ?? lo
            let activeDur = max(0.05, steps[activeStart..<end].reduce(Float(0)) { $0 + $1.dt })
            lengths.append(pathDist)
            refSpeeds.append(pathDist / activeDur)
            let stationaryFlag = pathDist < 0.06
            let shadow = !fusion && !stationaryFlag && slice.first?.tool == .pour && (minH >= 0.28 || peakQ <= 0.22)
            shadows.append(shadow)
            if pts.count >= 6 {
                let sum = pts.reduce(SIMD2<Float>.zero, +)
                let center = sum / Float(pts.count)
                var totalAngle: Float = 0
                for idx in 1..<pts.count {
                    let v0 = pts[idx - 1] - center, v1 = pts[idx] - center
                    guard simd_length(v0) > 0.02, simd_length(v1) > 0.02 else { continue }
                    var da = atan2(v1.y, v1.x) - atan2(v0.y, v0.x)
                    while da > .pi { da -= 2 * .pi }
                    while da < -.pi { da += 2 * .pi }
                    totalAngle += da
                }
                let isLoop = abs(totalAngle) >= 4.4 // >= ~250 degrees turning
                loopFlags.append(isLoop)
                multiLapFlags.append(abs(totalAngle) >= 7.2) // > ~1.15 full laps (multi-lap swirls only)
                swirlDirs.append(isLoop ? (totalAngle >= 0 ? 1 : -1) : 0)
            } else {
                loopFlags.append(false)
                multiLapFlags.append(false)
                swirlDirs.append(0)
            }
        }
        self.onsetIndices = onsets
        self.isFusionStroke = fusions
        self.isShadowStroke = shadows
        self.strokeMinHeights = minHeights
        self.strokePeakFlows = peakFlows
        self.strokeLengths = lengths
        self.stationaryStrokes = stationary
        self.enclosesInterior = interiors
        self.strokeRefSpeeds = refSpeeds
        self.strokeSwirlDir = swirlDirs
        self.strokeIsLoop = loopFlags
        self.strokeIsMultiLap = multiLapFlags
        self.stroke = initialStroke
        self.index = start
        self.hint = entryHint()
    }

    var strokeStartStep: RecordedStep? {
        let i = strokes[stroke].lowerBound
        return i < reference.steps.count ? reference.steps[i] : nil
    }

    var currentStep: RecordedStep? {
        let end = pouringEnds[stroke]
        let i = min(index, max(strokes[stroke].lowerBound, end - 1))
        return i < reference.steps.count ? reference.steps[i] : nil
    }

    /// Faithfully returns the original recorded step so authentic latte-art height/flow shading is preserved.
    /// Returns the authentic original recorded step (only skipping the initial stationary q=0.06 pre-roll for idle slider preview).
    var effectiveControlStep: RecordedStep? {
        let end = pouringEnds[stroke]
        let onset = onsetIndices[stroke]
        let i = min(max(index, onset), max(strokes[stroke].lowerBound, end - 1))
        guard i < reference.steps.count else { return nil }
        return reference.steps[i]
    }

    var isCurrentStrokeFusion: Bool { isFusionStroke[stroke] }
    // Zero retains the fresh-foam shading of a stationary drop. Only an outline
    // with an interior needs the reference speed to keep that opening visible.
    var detailStrokeSpeed: Float? {
        let speed = strokeRefSpeeds[stroke]
        return speed == 0 || enclosesInterior[stroke] ? speed : nil
    }

    // Cap hand-speed thinning at the reference travel speed around this part
    // of an open stroke. Height and flow still taper at their recorded positions.
    var lineSpeedCeiling: Float? {
        guard !completed, !isCurrentStrokeFusion, detailStrokeSpeed == nil,
              currentStep?.tool == .pour, currentStep?.spread == .still else { return nil }
        let lo = max(strokes[stroke].lowerBound, index - 3)
        let hi = min(pouringEnds[stroke] - 1, index + 3)
        guard lo < hi else { return nil }
        var length: Float = 0
        var duration: Float = 0
        for i in (lo + 1)...hi {
            let step = reference.steps[i]
            guard let a = reference.steps[i - 1].diskRel, let b = step.diskRel else { continue }
            length += simd_distance(a, b)
            duration += step.dt * (step.controls?.pace ?? 1)
        }
        return duration > 0 ? length / duration : nil
    }

    // Only correct small lateral errors on the nearby section. The projection
    // cannot pull a finger forward past a segment or onto another lap.
    func guidedLanding(_ finger: SIMD2<Float>) -> SIMD2<Float> {
        guard !completed, !isCurrentStrokeFusion, !currentStrokeIsStationary else { return finger }
        let lo = max(strokes[stroke].lowerBound, index - 3)
        let hi = min(pouringEnds[stroke] - 1, index + 6)
        guard lo < hi else { return finger }
        var closest = finger
        var distance: Float = 0.075
        for i in lo..<hi {
            guard let a = reference.steps[i].diskRel, let b = reference.steps[i + 1].diskRel else { continue }
            let segment = b - a
            let squared = simd_length_squared(segment)
            guard squared > 1e-9 else { continue }
            let along = simd_dot(finger - a, segment) / squared
            guard (0...1).contains(along) else { continue }
            let projected = a + segment * along
            let d = simd_distance(finger, projected)
            if d < distance { distance = d; closest = projected }
        }
        let fade = min(1, max(0, (0.075 - distance) / 0.04))
        return finger + (closest - finger) * (fade * fade * (3 - 2 * fade))
    }

    static func enclosesInterior(_ points: [SIMD2<Float>]) -> Bool {
        guard points.count >= 3, let start = points.first, let end = points.last else { return false }
        var reachSquared: Float = 0
        var twiceArea: Float = 0
        var previous = SIMD2<Float>.zero
        for point in points.dropFirst() {
            let offset = point - start
            reachSquared = max(reachSquared, simd_length_squared(offset))
            twiceArea += previous.x * offset.y - previous.y * offset.x
            previous = offset
        }
        // Relative to the stroke's own size, independent of scale, rotation and
        // sampling density. A line traced out and back encloses no surface.
        return reachSquared > 0
            && simd_distance_squared(start, end) <= 0.12 * 0.12 * reachSquared
            && abs(twiceArea) > 0.04 * reachSquared
    }
    var currentStrokeIsStationary: Bool { isStationary(stroke: stroke) }

    // The prefused part of a mid-stroke course is not learner progress.
    private var practiceLowerBound: Int {
        fromMarker && stroke == initialStroke ? initialIndex : strokes[stroke].lowerBound
    }

    var strokeStartTime: Double {
        reference.steps[..<practiceLowerBound].reduce(0) { $0 + Double($1.dt) }
    }

    var strokeProgress: Double {
        if completed { return 1 }
        if readyToLift { return 1 }
        let lo = practiceLowerBound
        let hi = pouringEnds[stroke]
        return min(1, max(0, Double(index - lo) / Double(max(1, hi - lo))))
    }

    func snapshot() -> UndoSnapshot {
        UndoSnapshot(stroke: stroke, index: index, readyToLift: readyToLift, completed: completed, hint: hint, fromMarker: fromMarker)
    }

    mutating func restore(_ saved: UndoSnapshot) {
        stroke = min(max(0, saved.stroke), strokes.count - 1)
        index = min(max(strokes[stroke].lowerBound, saved.index), pouringEnds[stroke])
        readyToLift = saved.readyToLift
        completed = saved.completed
        hint = saved.hint
        fromMarker = saved.fromMarker
        credit = 0
        strokeEngaged = false
        registration = nil
        lastEmittedFinger = nil
        smoothLateralOffset = .zero
    }

    mutating func reset() {
        fromMarker = true
        stroke = initialStroke
        index = initialIndex
        readyToLift = false
        completed = false
        credit = 0
        strokeEngaged = false
        registration = nil
        lastEmittedFinger = nil
        smoothLateralOffset = .zero
        hint = entryHint()
    }

    @discardableResult
    mutating func selectStroke(_ target: Int) -> Bool {
        let clamped = min(max(0, target), strokes.count - 1)
        let changed = clamped != stroke || completed || index != strokes[clamped].lowerBound
        fromMarker = false
        stroke = clamped
        index = strokes[clamped].lowerBound
        readyToLift = false
        completed = false
        credit = 0
        strokeEngaged = false
        registration = nil
        lastEmittedFinger = nil
        smoothLateralOffset = .zero
        hint = startHint(for: clamped)
        return changed
    }

    func isDotTarget(_ point: SIMD2<Float>) -> Bool {
        guard !completed, strokeRefSpeeds[stroke] == 0, let target = currentStep?.diskRel else { return false }
        return simd_distance(target, point) <= 0.13
    }

    mutating func finishTraceOnLift(touchedDot: Bool) {
        guard !completed, !readyToLift else { return }
        let end = pouringEnds[stroke]
        if strokeRefSpeeds[stroke] == 0 {
            guard touchedDot else { return }
        } else {
            // A lift can drift away from the tip. Only the ordered path already
            // traced counts; proximity to the start/end of a loop earns no credit.
            guard index > practiceLowerBound else { return }
            let fraction: Float = strokeIsLoop[stroke] ? 0.15 : 0.22
            let allowance = strokeLengths[stroke] * fraction
            var remaining: Float = 0
            for i in (index + 1)..<end {
                guard let a = reference.steps[i-1].diskRel, let b = reference.steps[i].diskRel else { return }
                remaining += simd_distance(a, b)
                if remaining > allowance { return }
            }
        }
        index = end
        readyToLift = true
    }

    mutating func handleLift(requireEndpoint: Bool = false, cancelled: Bool = false) -> UpdateEvent {
        guard !completed else { return .unchanged }
        credit = 0
        strokeEngaged = false
        registration = nil
        lastEmittedFinger = nil
        smoothLateralOffset = .zero
        if cancelled { return .unchanged }
        let isClosedOutline = strokeIsLoop[stroke] && !isFusionStroke[stroke]
        let liftThreshold = isClosedOutline ? 0.96 : 0.78
        if readyToLift || (!requireEndpoint && strokeRefSpeeds[stroke] != 0 && strokeProgress >= liftThreshold) {
            return advanceToNextStroke()
        }
        if index > strokes[stroke].lowerBound {
            hint = isClosedOutline ? "按住金圈，补完最后闭合一笔" : "按住金圈，从这里继续"
        } else {
            hint = startHint(for: stroke)
        }
        return .unchanged
    }

    /// Authentic RecordedPracticeSession-fidelity stepping with non-splitting continuous arc tracking:
    /// Executes every original recorded frame sequentially in exact order with its true step spacing & lift-off tail
    /// so branch tips, star corners, and PourLatte thinSpeed physics match the gallery sample image, while never
    /// freezing or splitting across fast flicks (3x), slow drags (0.35x), pauses, or natural fingertip wobble.
    mutating func stepGuided(point: SIMD2<Float>?, down: Bool,
                             manualHeight: Float?, manualFlow: Float?,
                             dt: Double, cupRotation: Float) -> StepResult {
        guard !completed else { return StepResult(event: .unchanged, appliedSteps: [], pouring: false) }
        guard down, let p = point, p.x.isFinite, p.y.isFinite else {
            let ev = handleLift()
            return StepResult(event: ev, appliedSteps: [], pouring: false)
        }
        if readyToLift {
            hint = stroke + 1 < strokes.count ? "这一笔到头了，松手进入第\(stroke + 2)笔" : "最后一笔到头了，松手完成"
            return StepResult(event: .unchanged, appliedSteps: [], pouring: false)
        }

        let lo = strokes[stroke].lowerBound
        let end = pouringEnds[stroke]
        guard index < end, let currentTarget = reference.steps[index].diskRel else {
            readyToLift = true
            hint = stroke + 1 < strokes.count ? "这一笔到头了，松手进入第\(stroke + 2)笔" : "最后一笔到头了，松手完成"
            return StepResult(event: .unchanged, appliedSteps: [], pouring: false)
        }

        let fusion = isFusionStroke[stroke]
        let stationary = isStationary(stroke: stroke)
        let distToTarget = simd_distance(p, currentTarget)

        // Require initial touch-down inside a comfortable corridor so stray taps across the cup don't misfire.
        // Once engaged, NEVER hard-freeze mid-stroke while the finger remains inside the cup.
        if !strokeEngaged {
            let startCorridor: Float = fusion ? 0.96 : (stationary ? 0.28 : 0.34)
            let nearStart = fusion ? (simd_length(p) <= 0.96) : (distToTarget <= startCorridor)
            if !nearStart {
                let screenDelta = FingerPourInput.rotate(currentTarget - p, by: cupRotation)
                if abs(screenDelta.x) >= abs(screenDelta.y) {
                    hint = screenDelta.x > 0 ? "往右靠近金圈开始" : "往左靠近金圈开始"
                } else {
                    hint = screenDelta.y > 0 ? "往下靠近金圈开始" : "往上靠近金圈开始"
                }
                return StepResult(event: .unchanged, appliedSteps: [], pouring: false)
            }
            strokeEngaged = true
            lastEmittedFinger = p
            smoothLateralOffset = .zero
        }

        var applied: [RecordedStep] = []
        func emitOriginalStep(at stepIndex: Int, lateralOffset: SIMD2<Float>) {
            let expected = reference.steps[stepIndex]
            guard expected.dt > 0, let refPos = expected.diskRel else { return }
            var actual = expected
            let pos = refPos + lateralOffset
            let limit: Float = expected.tool == .etch ? 0.95 : 0.985
            let cLen = simd_length(pos)
            actual.diskRel = cLen > limit ? pos * (limit / cLen) : pos
            if expected.tool == .pour {
                if let mh = manualHeight { actual.height = mh }
                if let mf = manualFlow { actual.flow = mf }
            }
            applied.append(actual)
        }

        func softClampedOffset(_ raw: SIMD2<Float>, maxMag: Float) -> SIMD2<Float> {
            let len = simd_length(raw)
            guard len > 1e-6 else { return .zero }
            // Smooth saturating envelope (max ~0.055, matching original RecordedPracticeSession's 0.07 tolerance)
            // so tracing the guide yields 0.000 error while natural hand curves remain genuinely responsive.
            let scaled = maxMag * tanh(len / maxMag)
            return raw * (scaled / len)
        }

        if fusion || stationary {
            // Time-paced smooth execution for stationary snow/berry dots; for fusion swirls,
            // also scale with the user's real swirling speed so fast 2x-3x swirls never lag or split.
            let rate = fusion ? (distToTarget <= 0.30 ? 1.25 : 1.0) : 1.20
            var advanceTime = min(0.05, max(0, dt)) * rate
            if fusion, let prevF = lastEmittedFinger {
                let fingerMove = simd_distance(p, prevF)
                let refSpd = max(0.20, strokeRefSpeeds[stroke])
                advanceTime = max(advanceTime, Double(fingerMove / refSpd) * 1.15)
            }
            credit += advanceTime
            var emittedCount = 0
            let maxBatch = fusion ? 6 : 4
            while index < end && emittedCount < maxBatch {
                let expected = reference.steps[index]
                guard expected.dt > 0 else { index += 1; continue }
                guard credit + 1e-7 >= Double(expected.dt) else { break }
                credit = max(0, credit - Double(expected.dt))
                let rawOff = expected.diskRel.map { p - $0 } ?? .zero
                let off = softClampedOffset(rawOff, maxMag: fusion ? 0.07 : 0.035)
                smoothLateralOffset += (off - smoothLateralOffset) * 0.35
                emitOriginalStep(at: index, lateralOffset: smoothLateralOffset)
                index += 1
                emittedCount += 1
            }
            lastEmittedFinger = p
        } else {
            // 1. Emit the exact original stationary pre-roll frames (nozzle.hold warm-up) cleanly at p0.
            let onset = onsetIndices[stroke]
            if index < onset {
                let p0 = reference.steps[lo].diskRel ?? p
                let startedMoving = simd_distance(p, p0) > 0.015
                if startedMoving {
                    while index < onset {
                        emitOriginalStep(at: index, lateralOffset: .zero)
                        index += 1
                    }
                    credit = 0
                } else {
                    credit += min(0.05, max(0, dt))
                    while index < onset {
                        let expected = reference.steps[index]
                        guard expected.dt > 0 else { index += 1; continue }
                        guard credit + 1e-7 >= Double(expected.dt) else { break }
                        credit = max(0, credit - Double(expected.dt))
                        emitOriginalStep(at: index, lateralOffset: .zero)
                        index += 1
                    }
                }
            }

            // 2. Corner-preserving monotonic polyline projection onto the remaining stroke.
            // Stops the rolling search window at sharp corners (e.g. 5-pointed star tips / leaf U-turns)
            // so corners and sharp tapering tips are NEVER cut or chopped short.
            if index < end {
                let totalFrames = max(1, end - lo)
                let maxTurn: Float = 1.85 // stops cleanly at sharp 140° star/leaf tips without tripping on gentle inner notches
                let maxArc: Float = strokeIsLoop[stroke] ? 0.26 : 0.45
                var searchEnd = min(end, index + 2)
                var cumTurn: Float = 0
                var cumArc: Float = 0
                var prevDir: SIMD2<Float>? = nil
                var jWalk = index
                while jWalk + 1 < end {
                    guard let a = reference.steps[jWalk].diskRel, let b = reference.steps[jWalk + 1].diskRel else { break }
                    let seg = b - a
                    let segLen = simd_length(seg)
                    cumArc += segLen
                    if segLen > 1e-4 {
                        let dir = seg / segLen
                        if let pd = prevDir {
                            let dotV = max(-1, min(1, simd_dot(pd, dir)))
                            cumTurn += acos(dotV)
                        }
                        prevDir = dir
                    }
                    searchEnd = jWalk + 2
                    if (jWalk - index) >= 2 && (cumTurn >= maxTurn || cumArc >= maxArc) {
                        break
                    }
                    jWalk += 1
                }

                var bestDist = Float.greatestFiniteMagnitude
                var bestFloat = Float(index)
                var bestProj = reference.steps[index].diskRel ?? p
                var bestTangent = SIMD2<Float>(1, 0)
                if index + 1 < searchEnd {
                    for j in index..<(searchEnd - 1) {
                        guard let a = reference.steps[j].diskRel, let b = reference.steps[j + 1].diskRel else { break }
                        let ab = b - a
                        let ab2 = simd_length_squared(ab)
                        let u: Float = ab2 < 1e-7 ? 0 : min(1, max(0, simd_dot(p - a, ab) / ab2))
                        let proj = a + ab * u
                        let d = simd_distance(p, proj)
                        if d < bestDist - 1e-5 {
                            bestDist = d
                            bestFloat = Float(j) + u
                            bestProj = proj
                            if ab2 > 1e-8 { bestTangent = ab / sqrt(ab2) }
                        }
                    }
                } else if let a = reference.steps[index].diskRel {
                    bestDist = simd_distance(p, a)
                    bestFloat = Float(index)
                    bestProj = a
                }

                var desiredIdx = max(index, min(end - 1, Int(floor(bestFloat + 0.08))))

                // If a fast/sloppy finger cuts inside an acute corner (e.g. a 5-point star tip),
                // check just past the corner window so the stroke turns cleanly around the tip without stalling.
                if desiredIdx == index && searchEnd < end {
                    let beyondEnd = min(end, searchEnd + 8)
                    var beyondBest = Float.greatestFiniteMagnitude
                    for j in searchEnd..<beyondEnd {
                        if let bp = reference.steps[j].diskRel {
                            beyondBest = min(beyondBest, simd_distance(p, bp))
                        }
                    }
                    if beyondBest < bestDist - 0.005 {
                        desiredIdx = min(end - 1, searchEnd - 1)
                    }
                }

                // Finish cleanly ONLY when the finger actually reaches or sweeps past the true stroke tip,
                // never chopping off the final tapering frames early.
                let atFinalWindow = (searchEnd == end)
                let closedLoop = strokeIsLoop[stroke]
                let pastMost = Double(max(index, desiredIdx) - lo) / Double(totalFrames) >= (closedLoop ? 0.86 : 0.90)
                let tipRadius: Float = closedLoop
                    ? max(0.055, min(0.095, strokeLengths[stroke] * 0.12))
                    : max(0.032, min(0.065, strokeLengths[stroke] * 0.12))
                let reachedTipPt: Bool = {
                    guard let endPt = reference.steps[end - 1].diskRel else { return false }
                    if simd_distance(p, endPt) <= tipRadius { return true }
                    if end - 2 >= lo, let prevPt = reference.steps[end - 2].diskRel {
                        let dir = endPt - prevPt
                        let dLen = simd_length(dir)
                        if dLen > 1e-5, simd_dot(p - endPt, dir / dLen) >= (closedLoop ? -0.022 : -0.008) { return true }
                    }
                    return false
                }()
                let passedFinalSeg = bestFloat >= Float(end - 1) - (closedLoop ? 0.35 : 0.15)
                let finishStroke = atFinalWindow && (passedFinalSeg || (pastMost && reachedTipPt))
                let targetEndIdx = finishStroke ? end : desiredIdx

                // Extract ONLY perpendicular (lateral) hand deviation so drawing speed NEVER distorts PourLatte thinSpeed.
                let rawDelta = p - bestProj
                let lateralDelta = rawDelta - bestTangent * simd_dot(rawDelta, bestTangent)
                let targetLat = softClampedOffset(lateralDelta, maxMag: 0.055)

                if targetEndIdx > index {
                    // Emit exact sequential original frames (up to 6/tick for fast 3x flicks) preserving true step spacing.
                    let remaining = targetEndIdx - index
                    let batch = min(6, remaining)
                    for _ in 0..<batch {
                        let tipFade: Float = (end - index) <= 4 ? Float(max(0, end - 1 - index)) / 4.0 : 1.0
                        smoothLateralOffset += (targetLat * tipFade - smoothLateralOffset) * 0.25
                        emitOriginalStep(at: index, lateralOffset: smoothLateralOffset)
                        index += 1
                    }
                    lastEmittedFinger = p
                    credit = 0
                } else if index + 1 < end,
                          let cp = reference.steps[index].diskRel,
                          let np = reference.steps[index + 1].diskRel,
                          simd_distance(cp, np) < 0.008,
                          simd_distance(p, cp) <= 0.24 {
                    // Stationary dwell segment inside a moving stroke (e.g., building a heart/tulip center).
                    credit += min(0.05, max(0, dt))
                    while index + 1 < end {
                        let curr = reference.steps[index]
                        guard let a = curr.diskRel, let b = reference.steps[index + 1].diskRel,
                              simd_distance(a, b) < 0.008 else { break }
                        guard credit + 1e-7 >= Double(curr.dt) else { break }
                        credit = max(0, credit - Double(curr.dt))
                        smoothLateralOffset += (targetLat - smoothLateralOffset) * 0.25
                        emitOriginalStep(at: index, lateralOffset: smoothLateralOffset)
                        index += 1
                    }
                    lastEmittedFinger = p
                }
            }
        }

        if index >= end {
            // Emit ALL authentic lift-off tail frames of this stroke so the nozzle microstate matches original playback 1:1.
            for j in end..<strokes[stroke].upperBound {
                let s = reference.steps[j]
                if s.diskRel == nil {
                    applied.append(s)
                }
            }
            readyToLift = true
            credit = 0
            smoothLateralOffset = .zero
            hint = stroke + 1 < strokes.count ? "这一笔到头了，松手进入第\(stroke + 2)笔" : "最后一笔到头了，松手完成"
        } else if fusion {
            let dirWord = strokeSwirlDir[stroke] < 0 ? "逆时针" : "顺时针"
            hint = "高壶融合打底（不显白）· 跟着金圈\(dirWord)绕圈"
        } else if isShadowStroke[stroke] {
            hint = "浅影细丝（自然偏淡）· 沿着金线轻扫收尖"
        } else {
            let userH = Double(manualHeight ?? reference.steps[index].height)
            hint = liveHint(at: index, userHeight: userH)
        }
        return StepResult(event: .unchanged, appliedSteps: applied, pouring: strokeEngaged && !readyToLift)
    }

    mutating func advance(point: SIMD2<Float>?, down: Bool, height: Double, dt: Double) -> UpdateEvent {
        advance(point: point, down: down, height: height, dt: dt, cupRotation: reference.rotation)
    }

    mutating func advance(point: SIMD2<Float>?, down: Bool, height: Double, dt: Double, cupRotation: Float) -> UpdateEvent {
        guard !completed else { return .unchanged }
        guard down, let raw = point, raw.x.isFinite, raw.y.isFinite else {
            return handleLift()
        }
        if readyToLift {
            hint = stroke + 1 < strokes.count ? "到位了，松手进入第\(stroke + 2)笔" : "最后一笔到位，松手完成"
            return .unchanged
        }

        let end = pouringEnds[stroke]
        guard index < end, let currentTarget = reference.steps[index].diskRel else {
            readyToLift = true
            hint = stroke + 1 < strokes.count ? "到位了，松手进入第\(stroke + 2)笔" : "最后一笔到位，松手完成"
            return .unchanged
        }

        // Register a close touchdown once. A stable fingertip offset should not
        // prevent a short reversal or make a second lap appear closer than the first.
        if registration == nil {
            let offset = raw - currentTarget
            registration = simd_length(offset) <= 0.04 ? offset : .zero
        }
        let p = raw - (registration ?? .zero)
        let lo = strokes[stroke].lowerBound
        let tolerance: Float = strokeRefSpeeds[stroke] == 0 ? 0.085 : 0.13
        let stationary = isStationary(stroke: stroke)
        let strokeLen = strokeLengths[stroke]
        let nearEndRadius = min(0.085, max(0.030, strokeLen * 0.22))
        let currentDist = simd_distance(p, currentTarget)
        if currentDist <= 0.04 { strokeEngaged = true }
        // Pure spatial forward projection along moving strokes: tracks the user's real finger position
        // instead of racing ahead on a wall-clock timer, so slow careful pouring never starves before the endpoint.
        if !stationary {
            // At a crossing only the nearby, upcoming part of the stroke is eligible.
            // Jumping half a stroke ahead can select the taper on a later lap.
            let span = max(3, Int(ceil(min(0.05, max(0, dt)) * 240)) + 1)
            let lookAheadLimit = min(end, index + span)
            var bestJump: (idx: Int, dist: Float)?
            if index + 1 < lookAheadLimit {
                for j in (index + 1)..<lookAheadLimit {
                    guard let jp = reference.steps[j].diskRel else { break }
                    let d = simd_distance(p, jp)
                    if d <= tolerance && d + 0.00001 < currentDist {
                        if bestJump == nil || d < bestJump!.dist {
                            bestJump = (j, d)
                        }
                    }
                }
            }
            // A filmed height change can include many frames of sub-fingertip
            // reversal. Resume at the first nearby frame on the actual exit
            // direction, only if the entire intervening motion fits under the tip.
            if bestJump == nil, strokeEngaged, currentDist >= 0.018, currentDist <= tolerance {
                let direction = (p - currentTarget) / currentDist
                var previous = currentTarget
                var travel: Float = 0
                for j in (index + 1)..<end {
                    guard let next = reference.steps[j].diskRel else { break }
                    travel += simd_distance(previous, next)
                    if travel > 0.085 { break }
                    let offset = next - currentTarget
                    let forward = simd_dot(offset, direction)
                    guard simd_length(offset - direction * forward) < 0.024, forward >= -0.024 else { break }
                    let distance = simd_distance(p, next)
                    if forward > 0.006 && distance < currentDist {
                        bestJump = (j, distance)
                        break
                    }
                    previous = next
                }
            }
            if let jump = bestJump {
                // Hold back from the very final terminal frame until the finger truly reaches nearEndRadius of the tip.
                let clampedIdx = (jump.idx >= end - 1 && jump.dist > nearEndRadius) ? max(index, end - 2) : jump.idx
                index = clampedIdx
                credit = 0
            }
        }

        guard index < end, let activeTarget = reference.steps[index].diskRel else {
            readyToLift = true
            hint = stroke + 1 < strokes.count ? "到位了，松手进入第\(stroke + 2)笔" : "最后一笔到位，松手完成"
            return .unchanged
        }

        let activeDist = simd_distance(p, activeTarget)
        if stationary {
            if activeDist <= tolerance {
                credit += min(0.05, max(0, dt)) * (strokeRefSpeeds[stroke] == 0 ? 1 : 1.30)
                while index < end {
                    let step = reference.steps[index]
                    guard let tp = step.diskRel, simd_distance(p, tp) <= tolerance else { break }
                    guard credit + 1e-7 >= Double(step.dt) else { break }
                    credit = max(0, credit - Double(step.dt))
                    index += 1
                }
            } else {
                credit = 0
            }
        } else if activeDist <= tolerance {
            // Clock time can advance a recorded dwell, but travel consumes distance.
            // A nearby point on the next winding is not proof that the finger went there.
            credit = min(0.05, credit + min(0.05, max(0, dt)))
            while index + 1 < end {
                let curr = reference.steps[index]
                guard let cp = curr.diskRel, let np = reference.steps[index + 1].diskRel else { break }
                let dwell = simd_distance_squared(cp, np) <= 1e-8 && simd_distance(p, cp) <= tolerance
                let approaching = simd_distance_squared(p, np) + 1e-8 < simd_distance_squared(p, cp)
                guard dwell || approaching, credit + 1e-7 >= Double(curr.dt) else { break }
                credit = max(0, credit - Double(curr.dt))
                index += 1
            }
            // Complete when the finger physically arrives at the stroke's endpoint.
            if let endPt = reference.steps[end - 1].diskRel {
                let nearLastSample = index >= max(lo, end - 4)
                let distToEnd = simd_distance(p, endPt)
                if (index >= end - 1 && distToEnd <= nearEndRadius * 1.35) || (nearLastSample && distToEnd <= nearEndRadius) {
                    index = end
                }
            }
        } else {
            credit = 0
        }

        if activeDist <= tolerance || index >= end {
            if index >= end {
                readyToLift = true
                hint = stroke + 1 < strokes.count ? "到位了，松手进入第\(stroke + 2)笔" : "最后一笔到位，松手完成"
            } else {
                hint = liveHint(at: index, userHeight: height)
            }
        } else {
            let screenDelta = FingerPourInput.rotate(activeTarget - p, by: cupRotation)
            if abs(screenDelta.x) >= abs(screenDelta.y) {
                hint = screenDelta.x > 0 ? "往右微调贴近落点" : "往左微调贴近落点"
            } else {
                hint = screenDelta.y > 0 ? "往下微调贴近落点" : "往上微调贴近落点"
            }
        }
        return .unchanged
    }

    var display: RecordedGuideDisplay {
        let step = currentStep
        let control = effectiveControlStep ?? step
        let lo = strokes[stroke].lowerBound
        let hi = pouringEnds[stroke]
        // For closed/multi-lap loops, render a graceful ~220° open comet arc so rotation direction is unmistakable.
        let pathStart = min(index, hi)
        let remainingPath = completed || readyToLift ? [] : self.remainingPath(at: pathStart, in: stroke)
        let phase = course.flatMap { c in c.starts.lastIndex(where: { $0 <= index }).map { c.phases[$0] } }
        let endPt = hi > lo ? reference.steps[hi - 1].diskRel : nil
        return RecordedGuideDisplay(
            workID: workID,
            title: title,
            instruction: instruction,
            stroke: stroke,
            strokeCount: strokes.count,
            progress: strokeProgress,
            hint: phase.map { $0 + " · " + hint } ?? hint,
            targetPoint: completed ? nil : (readyToLift ? endPt : step?.diskRel),
            fullStrokePath: remainingPath,
            manualRemainingPath: completed || readyToLift ? []
                : samplePath(from: pathStart, to: hi, maxPoints: 112),
            nearPath: [],
            targetHeight: Double(control?.height ?? 0),
            targetFlow: Double(control?.flow ?? 0),
            tool: control?.tool ?? .pour,
            readyToLift: readyToLift,
            completed: completed
        )
    }

    private mutating func advanceToNextStroke() -> UpdateEvent {
        if stroke + 1 < strokes.count {
            stroke += 1
            index = strokes[stroke].lowerBound
            readyToLift = false
            credit = 0
            strokeEngaged = false
            registration = nil
            lastEmittedFinger = nil
            smoothLateralOffset = .zero
            hint = startHint(for: stroke)
            return .advancedStroke
        } else {
            completed = true
            readyToLift = false
            credit = 0
            strokeEngaged = false
            registration = nil
            lastEmittedFinger = nil
            smoothLateralOffset = .zero
            hint = "整杯跟练完成！可继续微调、回放或收藏"
            return .completed
        }
    }

    private func isStationary(stroke k: Int) -> Bool {
        stationaryStrokes[k]
    }

    private func entryHint() -> String {
        if index == strokes[stroke].lowerBound { return startHint(for: stroke) }
        return liveHint(at: index, userHeight: Double(reference.steps[index].height))
    }

    private func startHint(for k: Int) -> String {
        let step = reference.steps[strokes[k].lowerBound]
        if step.tool == .etch {
            return "雕花针 · 按住金圈沿线轻拉"
        }
        if strokeRefSpeeds[k] == 0 {
            return "轻点金圈铺一颗奶点，松手换位"
        }
        if isStationary(stroke: k) {
            return "按住金圈停稳，奶点铺开后松手"
        }
        if step.height >= 0.72 {
            let dirWord = strokeSwirlDir[k] < 0 ? "逆时针" : "顺时针"
            return "高壶融合打底（不显白）· 跟着金圈\(dirWord)绕圈"
        }
        if isShadowStroke[k] {
            return "浅影细丝（自然偏淡）· 按住金圈轻扫收尖"
        }
        return "按住金圈，跟着移动的金圈轻推"
    }

    private func liveHint(at idx: Int, userHeight: Double) -> String {
        let step = reference.steps[idx]
        if step.tool == .etch { return "跟着金圈轻拉雕花针" }
        if strokeRefSpeeds[stroke] == 0 { return "奶点已落下，可以松手换位" }
        let targetH = Double(step.height)
        if abs(userHeight - targetH) > 0.20 {
            let pct = Int((targetH * 100).rounded())
            return userHeight < targetH ? "边走边抬壶，左侧壶高靠近 \(pct)%" : "降壶贴面，左侧壶高靠近 \(pct)%"
        }
        if idx > strokes[stroke].lowerBound {
            let prev = reference.steps[idx - 1]
            if step.height > prev.height + 0.002 {
                return step.flow < prev.flow - 0.004 ? "跟着金圈逐渐抬壶，同时收细奶流" : "跟着金圈继续移动，逐渐抬壶"
            }
            if step.flow < prev.flow - 0.004 {
                return "跟着金圈移动，慢慢收细奶流"
            }
        }
        return isStationary(stroke: stroke) ? "稳住落点，等奶点铺开" : "保持接触，跟着金圈轻推"
    }

    func remainingPath(at index: Int, in stroke: Int) -> [SIMD2<Float>] {
        let end = forwardDisplayEnd(from: index, to: pouringEnds[stroke], stroke: stroke)
        return samplePath(from: index, to: end, maxPoints: 56)
    }

    private func samplePath(from lo: Int, to hi: Int, maxPoints: Int) -> [SIMD2<Float>] {
        guard lo < hi else { return [] }
        let count = hi - lo
        let strideStep = max(1, count / max(1, maxPoints - 1))
        var result: [SIMD2<Float>] = []
        var i = lo
        while i < hi {
            if let p = reference.steps[i].diskRel { result.append(p) }
            i += strideStep
        }
        if let last = reference.steps[hi - 1].diskRel, result.last != last {
            result.append(last)
        }
        return result
    }

    /// Limits displayed path of closed/multi-lap loops to an unmistakable ~220° open directional comet arc.
    private func forwardDisplayEnd(from startIdx: Int, to hi: Int, stroke: Int) -> Int {
        // Only truncate multi-lap swirls (e.g. 2.5-lap fusion) to an open ~220° arc;
        // single-lap closed outlines (5-pointed star, holly leaves, diamonds, bells) show their full shape so the closing edge is never hidden.
        guard isFusionStroke[stroke] || strokeIsMultiLap[stroke], startIdx + 4 < hi else { return hi }
        let lo = strokes[stroke].lowerBound
        let allPts = reference.steps[lo..<hi].compactMap(\.diskRel)
        guard !allPts.isEmpty else { return hi }
        let center = allPts.reduce(SIMD2<Float>.zero, +) / Float(allPts.count)
        var cumAngle: Float = 0
        var prev = reference.steps[startIdx].diskRel
        for i in (startIdx + 1)..<hi {
            guard let p = reference.steps[i].diskRel else { break }
            if let a = prev {
                let v0 = a - center, v1 = p - center
                if simd_length(v0) > 0.02, simd_length(v1) > 0.02 {
                    var da = atan2(v1.y, v1.x) - atan2(v0.y, v0.x)
                    while da > .pi { da -= 2 * .pi }
                    while da < -.pi { da += 2 * .pi }
                    cumAngle += abs(da)
                }
            }
            prev = p
            if cumAngle >= 3.85 { // ~220 degrees open arc
                return i + 1
            }
        }
        return hi
    }
}

/// A separate practice cup. Only accepted learner touches enter the engine. The reference
/// supplies timing, tool and direction; in assisted mode it also supplies height and flow.
final class RecordedPracticeSession {
    let reference: CupRecording
    let engine: LatteFluidEngine
    let strokes: [Range<Int>]
    private(set) var index = 0
    private(set) var stroke = 0
    private(set) var completed = false
    private(set) var hint = "按住金圈开始"
    private var credit: Double = 0
    private var accepted: [RecordedStep] = []

    static func ranges(_ steps: [RecordedStep]) -> [Range<Int>] {
        var starts = [Int]()
        var wasDown = false
        for (i, s) in steps.enumerated() {
            let down = s.diskRel != nil && s.dt > 0
            if down && !wasDown { starts.append(i) }
            wasDown = down
        }
        guard !starts.isEmpty else { return [] }
        starts[0] = 0
        return zip(starts, starts.dropFirst() + [steps.count]).map { $0..<$1 }
    }

    init?(_ recording: CupRecording, selection: ClosedRange<Int>? = nil) {
        guard (try? recording.validate()) != nil, let engine = LatteFluidEngine(seed: recording.seed) else { return nil }
        guard let selected = recording.selectedStrokes(selection) else { return nil }
        reference = selected
        strokes = Self.ranges(selected.steps)
        self.engine = engine
    }

    var strokeStartTime: Double {
        reference.steps[..<strokes[stroke].lowerBound].reduce(0) { $0 + Double($1.dt) }
    }

    var target: RecordedStep? { index < reference.steps.count ? reference.steps[index] : nil }
    var strokeProgress: Double {
        let range = strokes[stroke]
        return Double(index - range.lowerBound) / Double(range.count)
    }

    func reset(currentStrokeOnly: Bool) {
        let start = currentStrokeOnly ? strokes[stroke].lowerBound : 0
        accepted.removeLast(accepted.count - start)
        engine.reset(newSeed: false)
        for step in accepted { step.apply(to: engine, duration: step.dt) }
        if !currentStrokeOnly { stroke = 0 }
        index = start
        completed = false
        credit = 0
        hint = "按住金圈开始"
    }

    func advance(point: SIMD2<Float>?, manual: Bool, height: Float, flow: Float, dt: Double) {
        guard !completed else { return }
        credit += min(0.05, max(0, dt))
        while let expected = target {
            var actual = expected
            let limit = expected.tool == .etch ? 0.95 as Float : 0.985
            if let targetPoint = expected.diskRel, expected.dt > 0 {
                guard let point else { stop("按住金圈，从这里继续"); return }
                guard simd_distance(point, targetPoint) <= 0.07 else { stop("回到金圈，沿细线移动"); return }
                if manual && expected.tool == .pour {
                    guard abs(height - expected.height) <= 0.10 else { stop("先把壶高调到目标附近"); return }
                    guard abs(flow - expected.flow) <= 0.10 else { stop("先把流量调到目标附近"); return }
                    actual.height = height
                    actual.flow = flow
                }
                actual.diskRel = point * min(1, limit / max(0.001, simd_length(point)))
                let prior = accepted.last
                if expected.tool == .etch { hint = "沿细线移动雕花针" }
                else if expected.height > (prior?.height ?? expected.height) + 0.001 {
                    hint = expected.flow < (prior?.flow ?? 0) ? "沿线抬壶，同时收细奶流" : "继续移动，逐渐抬壶"
                } else if expected.flow < (prior?.flow ?? expected.flow) - 0.004 { hint = "沿线继续收细奶流" }
                else { hint = "保持接触，沿细线移动" }
            } else {
                guard point == nil else { stop("这一笔到头了，松手换位"); return }
                hint = "已松手，准备下一笔"
            }
            guard credit + 0.0000001 >= Double(expected.dt) else { return }
            credit = max(0, credit - Double(expected.dt))
            actual.apply(to: engine, duration: actual.dt)
            accepted.append(actual)
            index += 1
            if index == strokes[stroke].upperBound && stroke + 1 < strokes.count {
                stroke += 1
            }
        }
        if point == nil {
            completed = true
            hint = "整段动作已走完"
        } else { stop("松手完成最后一笔") }
    }

    private func stop(_ message: String) { credit = 0; hint = message }
}
