import Foundation

/// Pure Swift: the UIKit data-asset loader deliberately lives in StudioModel.
/// diskX/diskY are the actual pre-render liquid-relative landing, not the finger.
struct GuidedMotionTrack: Decodable {
    struct Sample: Decodable {
        let x, y, h, q: Double
        let volume: Double?
        let spread: Int?
        let phase: Int
        let down: Bool
        let diskX, diskY, inputQ, fingerX, fingerY: Double
        var point: SIMD2<Float> { SIMD2(Float(diskX), Float(diskY)) }
    }
    let fps: Double
    let count, rows, columns: Int
    let phases: [String]
    let samples: [Sample]

    static func decode(_ data: Data) throws -> Self {
        let track = try JSONDecoder().decode(Self.self, from: data)
        guard track.fps.isFinite, (1...240).contains(track.fps),
              track.count > 1, track.count <= 100_000,
              (1...1024).contains(track.rows), (1...1024).contains(track.columns),
              track.count <= track.rows * track.columns,
              track.samples.count == track.count, !track.phases.isEmpty,
              track.samples.contains(where: { $0.down && $0.inputQ > 0.02 }),
              track.samples.allSatisfy({ s in
                  [s.x, s.y, s.h, s.q, s.inputQ].allSatisfy { $0.isFinite && (0...1).contains($0) }
                      && s.fingerX.isFinite && s.fingerY.isFinite && s.fingerX*s.fingerX+s.fingerY*s.fingerY <= 1.001
                      && s.diskX.isFinite && s.diskY.isFinite
                      && s.diskX * s.diskX + s.diskY * s.diskY <= 1.001
                      && track.phases.indices.contains(s.phase)
                      && (s.down || s.inputQ <= 0.001)
              }), zip(track.samples, track.samples.dropFirst()).allSatisfy({ $0.phase <= $1.phase })
        else { throw CocoaError(.fileReadCorruptFile) }
        return track
    }

    static func assetID(for lessonID: String) -> String? {
        switch lessonID {
        case "classic-heart": return "heart"
        case "two-tulip": return "duotulip"
        case "four-tulip": return "quadtulip"
        case "winged-tulip": return "wing"
        case "paired-heart": return "twinheart"
        case "three-tulip": return "tulip"
        case "winged-rosetta": return "leaf"
        default: return nil
        }
    }
}

/// An action-gated cursor, not a playback clock. Wrong/absent input never advances it.
/// Each reference frame is visited in order, including release frames between stacks.
/// A learner may pause to adjust controls or move; no position is sent to the engine.
struct GuidedPourCoach {
    struct Input {
        var point: SIMD2<Float>?
        var height: Double
        /// User input BEFORE the engine's short stream tail. Zero is not a release.
        var flow: Double
        var down: Bool
        var pouringTool: Bool = true
        var configurationHint: String? = nil
        var dt: Double
        var amount: Double
    }

    let track: GuidedMotionTrack
    private(set) var cursor = 0
    private(set) var frameCredit = 0.0
    private(set) var needsRetry = false
    private(set) var hint = ""

    init(track: GuidedMotionTrack, startPhase: Int = 0) {
        self.track = track
        let clampedPhase = min(max(0, startPhase), max(0, track.phases.count - 1))
        self.cursor = track.samples.firstIndex { $0.phase >= clampedPhase } ?? 0
        if clampedPhase > 0 {
            hint = PracticeNote.liveCue(track.phases[clampedPhase])
        } else {
            hint = "按住指印开始；让壶嘴跟着金圈移动"
        }
    }

    var completed: Bool { cursor >= track.count }
    var target: GuidedMotionTrack.Sample? { completed || needsRetry ? nil : track.samples[cursor] }
    var phaseNumber: Int { track.samples[min(cursor, track.count - 1)].phase + 1 }
    var phaseCount: Int { track.phases.count }
    var phaseTitle: String { track.phases[phaseNumber - 1] }
    var phaseProgress: Double {
        if completed { return 1 }
        let phase = track.samples[cursor].phase
        let start = track.samples.firstIndex { $0.phase == phase } ?? cursor
        let end = track.samples.lastIndex { $0.phase == phase }! + 1
        return min(1, (Double(cursor - start) + frameCredit) / Double(end - start))
    }
    var fingerTarget: SIMD2<Float>? {
        guard let t = target,t.down else { return nil }; return SIMD2(Float(t.fingerX), Float(t.fingerY))
    }
    var nearRoute: [SIMD2<Float>] {
        guard let t=target, t.down else { return [] }; var points=[t.point]
        for n in 1...min(18, max(1, track.count - cursor - 1)) {
            let i=cursor+n; guard i<track.count,track.samples[i].down,track.samples[i].phase==t.phase else { break }
            if n%3==0 {points.append(track.samples[i].point)}
        };return points
    }
    var initialPour: GuidedMotionTrack.Sample {
        track.samples.first { $0.down && $0.inputQ > 0.02 }!
    }
    var startSample: GuidedMotionTrack.Sample {
        let idx = min(cursor, max(0, track.count - 1))
        return track.samples[idx...].first { $0.down && $0.inputQ > 0.02 } ?? initialPour
    }

    /// A release never advances by itself. The next actual idle frame must still
    /// have zero input AND no contact; a quick retouch cannot spend release credit.
    mutating func released() {
        if target?.down == false { frameCredit = 0 }
    }

    mutating func consume(_ input: Input) {
        guard !completed, !needsRetry else { return }
        guard input.dt.isFinite, input.dt > 0, input.amount.isFinite,
              input.height.isFinite, input.flow.isFinite else { return }
        let sample = track.samples[cursor]
        // Reaching the rim during the recorded taper is expected. Continue grading the release.
        if input.amount >= 89.95 && (sample.volume ?? 0) < 80 {
            needsRetry = true
            hint = "杯已满，先松开；点重试换新杯，不必追赶"
            return
        }
        let mismatch = instruction(for: input, sample: sample)
        guard mismatch == nil else {
            hint = mismatch!
            frameCredit = 0
            return
        }
        // Capped credit prevents a delayed display frame from skipping an action.
        // At 60 Hz the reference waits for compliant input; no fixed deadline.
        frameCredit += min(input.dt * track.fps, 1)
        if frameCredit >= 1 - 1e-7 {
            cursor += 1
            frameCredit = 0
        }
        if completed {
            hint = "动作已走完；可回放检查杯面，形状仍需练习"
        } else {
            let next = track.samples[cursor]
            hint = instruction(for: input, sample: next) ?? (next.down ? PracticeNote.liveCue(track.phases[next.phase]) : "保持松开，等下一次指印出现再落奶")
        }
    }

    private func instruction(for input: Input, sample: GuidedMotionTrack.Sample) -> String? {
        if let configurationHint = input.configurationHint { return configurationHint }
        guard input.pouringTool else { return "切回倒奶工具，再继续" }
        if !sample.down {
            if input.down { return "先松开杯面手指断流；流量调成零不算松手" }
            if input.flow > 0.001 { return "先断流，再继续" }
            // Released milk may still have a tail: this checks input, not simulated q.
            return nil
        }
        let heightPercent = Int((sample.h * 100).rounded())
        // Some successful recipes use a modest lift, not a 75% high cut. Require
        // that real change rather than allowing the low-pour setting to pass it.
        let heightTolerance = (0.12...0.7).contains(sample.h) ? 0.065 : 0.11
        if abs(input.height - sample.h) > heightTolerance {
            return input.height < sample.h
                ? "左侧壶高拉到 \(heightPercent)%"
                : (sample.h < 0.25 ? "降壶贴面，左侧壶高调到 \(heightPercent)%" : "左侧壶高降到 \(heightPercent)%")
        }
        guard input.down else { return "按住指印开始；让壶嘴跟着金圈移动" }
        let flowPercent = Int((sample.inputQ * 100).rounded())
        if abs(input.flow - sample.inputQ) > 0.10 {
            return "把流量调到 \(flowPercent)%再继续"
        }
        guard input.down, let point = input.point,
              point.x.isFinite, point.y.isFinite else { return "按住指印出奶，让壶嘴对准金圈" }
        // On a sudden move the recorded landing is still catching up to the finger.
        // During a learner's pause it can already have reached that same finger.
        let finger = SIMD2(Float(sample.fingerX), Float(sample.fingerY))
        let travel = finger - sample.point
        if travel.x * travel.x + travel.y * travel.y > 0.075 * 0.075,
           abs(finger.x - point.x) <= 0.055, abs(finger.y - point.y) <= 0.055 { return nil }
        let dx = sample.point.x - point.x, dy = sample.point.y - point.y
        // Liquid-radius units. Tight enough to require the leaf's alternating sides
        // and stack repositioning, broad enough not to force pixel-perfect tracing.
        if abs(dy) > 0.075 {
            if abs(sample.point.y) < 0.045 { return "回到中线，再继续" }
            return dy > 0 ? "再往下一点" : "再往上一点"
        }
        if abs(dx) > 0.075 { return dx > 0 ? "再往右一点" : "再往左一点" }
        return nil
    }
}

// Directions refer to the live practice view with the handle down and spout facing left.
struct PracticeNote {
    let move: String
    let look: String
    let fix: String

    static func liveCue(_ phase: String) -> String {
        switch phase {
        case "高位融合": return "壶嘴跟金圈绕小圈，保持高位，等杯底颜色均匀。"
        case "贴面铺心": return "靠右贴面铺宽白团，再缓缓向左推。"
        case "抬壶穿心": return "沿中线向左穿，边走边抬壶、收流，到尖外松手。"
        case "低壶推底瓣": return "贴面等白瓣铺宽，向左轻推半步。"
        case "断流再推": return "从右边的新落点向左推，留出两瓣间的咖啡线。"
        case "退回点顶心": return "在右端轻摆一下，顶心比底瓣小就开始收。"
        case "横摆退壶": return "上下交替摆，每次换向时往右退一点。"
        case "收小摆幅": return "缩小上下摆幅，把壶嘴收回水平中线。"
        case "沿中线穿过": return "向左穿过叶片中线，同时减流，让叶脉越来越细。"
        case "双瓣合顶": return "从底瓣右侧重新落壶，顶瓣一铺开就沿中线回穿。"
        case "第三层短推": return "松手向右退一点，重新贴面，向左推进的距离比第二瓣短。"
        case "摆出翼纹": return "低壶先朝上下摆动，边摆边向右退，开出翼形底座。"
        case "分次推心": return "松手换到翼口，重新贴面向左送入一瓣，再退一步补花心。"
        case "穿心收尾": return "从顶心向左直穿，手指向前走的同时逐渐提壶收流。"
        case "主心铺肩": return "从中轴上方落壶，沿两肩绕小圈，逐圈铺宽主心。"
        case "主心收尖": return "回到主心的心窝后向左穿出，边走边抬壶收流，越过尖端再松手。"
        case "小心换位": return "手指移到右下方，以较小流量沿两肩绕圈。每一圈都比主心窄，给两个轮廓之间留一条咖啡色。"
        case "伴心收尖": return "从伴心右侧沿自身中线向左穿出，收尖后松手。"
        default: return "跟随金圈移动，观察落点。"
        }
    }

    static func forPhase(_ phase: String) -> Self {
        switch phase {
        case "高位融合":
            return .init(move: "先把壶抬高，按指印，在杯心附近绕小圈。看金圈带着壶嘴走一圈，松手换落点。",
                         look: "杯面逐渐变浅，表面仍是咖啡色，给后面铺白留出对比。",
                         fix: "一开始就出现大片白色时，先把左侧壶高拉到本段目标，再继续绕圈。")
        case "贴面铺心":
            return .init(move: "从杯心上方落奶。壶高降到约 4%，流量开到约 96%。慢慢向下推，轻轻来回小摆，让两边一起铺开。",
                         look: "白团左右两肩饱满相连，中间留出一个浅心窝。",
                         fix: "若心窝裂成两道，收窄摆幅。准备穿心时先抬壶减流，别用粗流往上拖。")
        case "抬壶穿心":
            return .init(move: "从心窝沿竖直中线向下走，一边抬壶一边收小流量。越过白瓣尖端再松手。",
                         look: "穿过花心的线越来越细，末端顺着移动方向收成尖。",
                         fix: "尾端有白疙瘩，多半是在低位停住了。下一次先开始移动，再逐渐抬高收流。")
        case "低壶推底瓣":
            return .init(move: "落在杯心稍上，壶高约 5%、流量约 65%。等白点长成圆片，沿中线往下轻推一小段。",
                         look: "底瓣变宽并朝后包起来，上方还有位置放下一瓣。",
                         fix: "底瓣散成细线时，缩短推的距离，把最初的落点稳住。")
        case "断流再推":
            return .init(move: "先把杯面上的手指完全松开，向上退到新指印。重新贴面出奶，再往下轻推，让新白瓣顶进底瓣。",
                         look: "两层白瓣之间能看到一线咖啡色，中间没有连接两次落点的白桥。",
                         fix: "两瓣粘住时，下一次在换位前松手，等示范里的奶线消失再落第二点。")
        case "退回点顶心":
            return .init(move: "再断流，换到最外一瓣的上方。贴面跟着目标流量往下推，手指只做小摆动；两肩圆起来就准备穿心。",
                         look: "顶心比底瓣小，位置落在前两瓣的中轴上。",
                         fix: "顶心盖住第二层时，提早结束铺奶，趁中间还有咖啡色间隙就开始穿心。")
        case "横摆退壶":
            return .init(move: "贴面从杯心下方开始。朝屏幕左右交替摆动，同时缓缓往上退；每次换向只退一小步。",
                         look: "中线两边交替长出叶片，叶片之间留着窄窄的褐色缝。",
                         fix: "只有一条锯齿线时，先减慢向上退的速度，让每一次摆动有时间铺开。")
        case "收小摆幅":
            return .init(move: "接近顶端时，把左右摆动从宽弧逐渐缩成小点，回到中线，先稳住壶嘴。",
                         look: "叶尾的纹路逐级变短，两侧在同一条中轴上汇合。",
                         fix: "尾端分叉时，先收小摆幅并回中，再开始向下穿。")
        case "沿中线穿过":
            return .init(move: "从叶尾沿中线由上往下回穿。起步就抬壶，跟着流量标记边走边收，到叶根外流量归零再松手。",
                         look: "一条细脉连起两侧叶片，原来的褐色缝仍然清楚。",
                         fix: "粗白线盖住叶纹时，过中线前就开始收流，保持向下走。")
        case "双瓣合顶":
            return .init(move: "从底瓣上方重新落壶，顶瓣一铺开就沿中线回穿。", look: "底瓣托着一枚较小的白心，两者之间有细褐线。", fix: "顶瓣太大时，提早抬壶。")
        case "第三层短推":
            return .init(move: "松手向上退一点，重新贴面，向下推进的距离比第二瓣短。", look: "第三瓣在中轴上，上方尚有落第四瓣的位置。", fix: "如果第三瓣盖住第二瓣，缩短这次停留。")
        case "摆出翼纹":
            return .init(move: "低壶先朝左右摆动，边摆边向上退，开出翼形底座。", look: "翼纹向两侧张开，中间留下花心的位置。", fix: "纹路挤在一起时，把退步分摊到每次换向。")
        case "分次推心":
            return .init(move: "松手换到翼口，重新贴面向下送入一瓣，再退一步补花心。", look: "白心被翼纹包住，翼尖还看得见。", fix: "若有白桥，移向下一落点前先断流。")
        case "穿心收尾":
            return .init(move: "从顶心向下直穿，手指向前走的同时逐渐提壶收流。", look: "白线穿过花心后在翼尖外变细。", fix: "尖端积奶时，别在末端停住才提壶。")
        case "主心铺肩":
            return .init(move: "从中轴左侧落壶，沿两肩绕小圈，逐圈铺宽主心。", look: "主心上方保留一块完整的咖啡色。", fix: "若占到第二颗心的位置，保持落点在金圈中央。")
        case "主心收尖":
            return .init(move: "回到主心的心窝后向下穿出，边走边抬壶收流，越过尖端再松手。", look: "主心有独立的尖端。", fix: "先结束这笔，再移向下一颗心。")
        case "小心换位":
            return .init(move: "手指移到右上方，以较小流量沿两肩绕圈。每一圈都比主心窄，给两个轮廓之间留一条咖啡色。", look: "伴心比主心小，中间有咖啡色间隙。", fix: "第二颗太大时，提早从铺肩过渡到细流。")
        case "伴心收尖":
            return .init(move: "从伴心上方沿自身中线向下穿出，收尖后松手。", look: "两个心尖都向下，位置一左一右。", fix: "若出现连接线，检查两次落笔之间有没有断流。")
        default:
            return .init(move: "跟随金圈完成本段动作。", look: "观察新落下的奶和已有花纹的边界。", fix: "暂停后，逐帧查看落点与壶高。")
        }
    }
}
