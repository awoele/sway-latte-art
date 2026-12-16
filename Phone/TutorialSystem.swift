import SwiftUI
import simd

enum GuideCue: Equatable {
    case circleSwirl(radius: CGFloat)
    case holdDot(center: CGPoint, radius: CGFloat)
    case pushArrow(from: CGPoint, to: CGPoint)
    case wiggleWave(startX: CGFloat, endX: CGFloat, amplitude: CGFloat, cycles: CGFloat)
    case highlightHeightControl
}

enum StepGoal {
    case pourInHeightBand(minH: Double, maxH: Double, mlNeeded: Double)
    case reachHeightHold(minH: Double)
    case pullThroughCut(minH: Double, minSpan: Float)
    case wiggleBase(maxH: Double, mlNeeded: Double, minYRange: Float)
    case etchStroke(minSpan: Float)
}

struct LessonStep: Identifiable {
    let id: Int
    let title: String
    let instruction: String
    let cue: GuideCue
    let goal: StepGoal

    init(id: Int, title: String, instruction: String, cue: GuideCue, goal: StepGoal) {
        self.id = id
        self.title = title
        self.instruction = "模拟操作：" + instruction
        self.cue = cue
        self.goal = goal
    }
}

struct LatteLesson: Identifiable {
    let id: String
    let number: String
    let title: String
    let englishName: String
    let assetName: String
    let subtitle: String
    let stars: Int
    let duration: String
    let recommendedDirection: String
    let recommendedSpread: String
    let keyTip: String
    let troubleshoot: String
    let steps: [LessonStep]
}

enum LatteCurriculum {
    static let all: [LatteLesson] = [
        LatteLesson(
            id: "classic-heart",
            number: "01",
            title: "饱满单心 · 模拟",
            englishName: "Classic Heart",
            assetName: "AtlasHeart",
            subtitle: "模拟观察：融合底色均匀，白团逐渐展开为左右对称的圆肩，连续收细奶流并抬壶向左穿心收尖。",
            stars: 1,
            duration: "20 秒",
            recommendedDirection: "固定",
            recommendedSpread: "标准",
            keyTip: "低壶时先观察小白点扩成边缘清楚的圆团，左右圆肩逐渐展开。收尾从当前注入点接着做：保持奶流连续，逐渐收细并抬壶，沿中轴向左穿过白团，越过左端后再断流。不要松手后跳到白团外重新起笔。",
            troubleshoot: "融合期出现大片白斑：落点过低或流量偏大。白团只剩小点、边缘模糊：检查壶嘴是否贴近液面及奶泡状态。圆团偏向一侧：检查落点与穿心路线是否居中。收尾留下粗白带、圆饼没有尖端：奶流未收细或抬壶不足。断开的白线或额外白点：收尾中断流、跳点后重起。尾巴太长：同样的白团，穿得越远越容易拉长。先试在白团边缘断流；若流量高，再试把流量调小一点。",
            steps: [
                LessonStep(
                    id: 0,
                    title: "先在高处融合",
                    instruction: "先将壶高滑到 80% 左右，再沿细线倒一圈。底色应变浅，不要铺出大片白色。",
                    cue: .circleSwirl(radius: 0.34),
                    goal: .pourInHeightBand(minH: 0.72, maxH: 1.00, mlNeeded: 6.0)
                ),
                LessonStep(
                    id: 1,
                    title: "贴面铺出圆团",
                    instruction: "把壶嘴降到贴面，在小圈内稳住，略向杯心推。等白点铺成圆团，不要在杯面描出心的外形。",
                    cue: .holdDot(center: CGPoint(x: 0.14, y: 0.0), radius: 0.25),
                    goal: .pourInHeightBand(minH: 0.0, maxH: 0.25, mlNeeded: 13.0)
                ),
                LessonStep(
                    id: 2,
                    title: "抬壶，沿中线穿过",
                    instruction: "保持杯面上的手指不松开，另一只手按住壶高。边升边沿箭头穿过白团，刚过边缘就断流。",
                    cue: .pushArrow(from: CGPoint(x: 0.14, y: 0.0), to: CGPoint(x: -0.46, y: 0.0)),
                    goal: .pullThroughCut(minH: 0.68, minSpan: 0.45)
                )
            ]
        ),
        LatteLesson(
            id: "two-tulip",
            number: "02",
            title: "双层郁金香 · 模拟",
            englishName: "Two-Stack Tulip",
            assetName: "AtlasTulip2",
            subtitle: "推叠两层新月花瓣，用一道清晰细白花茎收束成双心。",
            stars: 1,
            duration: "25 秒",
            recommendedDirection: "固定",
            recommendedSpread: "标准",
            keyTip: "第一层铺开后抬手退回咖啡区再推第二层，两层之间的咖啡油脂会自动形成漂亮的棕色分界线。",
            troubleshoot: "若两层粘连成一团，说明第二层落点太靠前，记得先抬手往右退一小步落回棕色油脂上再推。",
            steps: [
                LessonStep(
                    id: 0,
                    title: "推第一层弯月底座",
                    instruction: "保持低壶（≤ 22%），从杯心略右沿箭头轻轻向左推开第一层。",
                    cue: .pushArrow(from: CGPoint(x: 0.12, y: 0.0), to: CGPoint(x: -0.14, y: 0.0)),
                    goal: .pourInHeightBand(minH: 0.0, maxH: 0.25, mlNeeded: 12.0)
                ),
                LessonStep(
                    id: 1,
                    title: "退步叠入第二颗顶心",
                    instruction: "抬手往右退回咖啡区，再次低壶向左轻推，看前一层自然包卷成弯月。",
                    cue: .pushArrow(from: CGPoint(x: 0.42, y: 0.0), to: CGPoint(x: 0.24, y: 0.0)),
                    goal: .pourInHeightBand(minH: 0.0, maxH: 0.25, mlNeeded: 10.0)
                ),
                LessonStep(
                    id: 2,
                    title: "高位穿心收茎",
                    instruction: "左手按住「壶高」升到 75%+，右手从顶心右侧笔直向左穿过两层。",
                    cue: .pushArrow(from: CGPoint(x: 0.44, y: 0.0), to: CGPoint(x: -0.48, y: 0.0)),
                    goal: .pullThroughCut(minH: 0.68, minSpan: 0.50)
                )
            ]
        ),
        LatteLesson(
            id: "three-tulip",
            number: "03",
            title: "三层郁金香 · 模拟",
            englishName: "Three-Stack Tulip",
            assetName: "AtlasTulip3",
            subtitle: "连续三次退步轻推，层层相扣的经典咖啡馆拿铁造型。",
            stars: 2,
            duration: "30 秒",
            recommendedDirection: "固定",
            recommendedSpread: "标准",
            keyTip: "三层按「大 → 中 → 小」控制每次停留时间，最后一次收尾要稳而直，细白竖杠能把三层串得利落对称。",
            troubleshoot: "若最后一层空间不够，第一层起手可更靠左一点，并适当控制每层进奶量。",
            steps: [
                LessonStep(
                    id: 0,
                    title: "推第一层大底座",
                    instruction: "低壶从偏左起点沿箭头轻轻向左推，铺出宽阔第一层。",
                    cue: .pushArrow(from: CGPoint(x: 0.06, y: 0.0), to: CGPoint(x: -0.18, y: 0.0)),
                    goal: .pourInHeightBand(minH: 0.0, maxH: 0.25, mlNeeded: 11.0)
                ),
                LessonStep(
                    id: 1,
                    title: "退步推第二层新月",
                    instruction: "抬手往右挪到咖啡区，低壶向左轻推压出第二道弯月。",
                    cue: .pushArrow(from: CGPoint(x: 0.30, y: 0.0), to: CGPoint(x: 0.12, y: 0.0)),
                    goal: .pourInHeightBand(minH: 0.0, maxH: 0.25, mlNeeded: 9.5)
                ),
                LessonStep(
                    id: 2,
                    title: "点入第三颗顶心",
                    instruction: "再往右退一点，低壶稳稳点入第三颗饱满小花心。",
                    cue: .holdDot(center: CGPoint(x: 0.48, y: 0.0), radius: 0.19),
                    goal: .pourInHeightBand(minH: 0.0, maxH: 0.25, mlNeeded: 8.0)
                ),
                LessonStep(
                    id: 3,
                    title: "高位一笔拉出花茎",
                    instruction: "左手抬高「壶高」至 75%+，从顶心右侧笔直向左穿过全部花层。",
                    cue: .pushArrow(from: CGPoint(x: 0.50, y: 0.0), to: CGPoint(x: -0.52, y: 0.0)),
                    goal: .pullThroughCut(minH: 0.68, minSpan: 0.58)
                )
            ]
        ),
        LatteLesson(
            id: "winged-rosetta",
            number: "04",
            title: "压纹树叶 · 模拟",
            englishName: "Classic Rosetta",
            assetName: "AtlasRosetta",
            subtitle: "贴面轻摆并向后退，先让每一层之间露出咖啡色，再抬壶穿过中线。",
            stars: 2,
            duration: "30 秒",
            recommendedDirection: "固定",
            recommendedSpread: "标准",
            keyTip: "摆动幅度小而匀、手腕放轻松，边上下摆边匀速向右退；退到最右端略微停顿半秒，叶顶自然变成小心形。",
            troubleshoot: "若叶片太稀或断层，放慢右退速度、加大一点摆动频率；扩散选「宽展」可让羽叶包得更满。",
            steps: [
                LessonStep(
                    id: 0,
                    title: "均匀轻摆边退卷叶",
                    instruction: "保持低壶，沿金色波浪线上下均匀轻摆并缓慢向右退。",
                    cue: .wiggleWave(startX: -0.20, endX: 0.46, amplitude: 0.26, cycles: 5.0),
                    goal: .wiggleBase(maxH: 0.28, mlNeeded: 16.0, minYRange: 0.24)
                ),
                LessonStep(
                    id: 1,
                    title: "右侧微停点出顶心",
                    instruction: "在波浪终点停住低壶轻注半秒，点出树叶顶端的饱满心头。",
                    cue: .holdDot(center: CGPoint(x: 0.50, y: 0.0), radius: 0.18),
                    goal: .pourInHeightBand(minH: 0.0, maxH: 0.25, mlNeeded: 7.0)
                ),
                LessonStep(
                    id: 2,
                    title: "高位拉通修长叶脉",
                    instruction: "左手将「壶高」升至 75%+，右手从顶心一路笔直向左切到底部。",
                    cue: .pushArrow(from: CGPoint(x: 0.54, y: 0.0), to: CGPoint(x: -0.56, y: 0.0)),
                    goal: .pullThroughCut(minH: 0.68, minSpan: 0.62)
                )
            ]
        ),
        LatteLesson(
            id: "winged-tulip",
            number: "05",
            title: "包底压纹郁金香 · 模拟",
            englishName: "Winged Tulip",
            assetName: "AtlasWingedTulip",
            subtitle: "模拟组合：先摆出贴壁包底羽翼，再连叠郁金香花心。",
            stars: 3,
            duration: "35 秒",
            recommendedDirection: "固定",
            recommendedSpread: "标准",
            keyTip: "第一步摆动不用退太远，在杯中偏左摆 3–4 下把羽翼压向两侧杯壁后立刻抬手，给后续三颗花心留出中央舞台。",
            troubleshoot: "若羽翼没包到杯沿，可把顶部「扩散」切到「宽展」并在第一步多停留 0.5 秒。",
            steps: [
                LessonStep(
                    id: 0,
                    title: "轻摆压出贴壁羽翼",
                    instruction: "低壶在杯中偏左沿波浪线轻摆 3–4 下，把奶纹沿杯壁卷向两侧。",
                    cue: .wiggleWave(startX: -0.14, endX: 0.16, amplitude: 0.25, cycles: 3.0),
                    goal: .wiggleBase(maxH: 0.28, mlNeeded: 14.0, minYRange: 0.22)
                ),
                LessonStep(
                    id: 1,
                    title: "叠入郁金香花心",
                    instruction: "抬手向右挪到羽翼开口处，低壶分 2–3 次轻推叠出饱满花心。",
                    cue: .pushArrow(from: CGPoint(x: 0.44, y: 0.0), to: CGPoint(x: 0.18, y: 0.0)),
                    goal: .pourInHeightBand(minH: 0.0, maxH: 0.25, mlNeeded: 14.0)
                ),
                LessonStep(
                    id: 2,
                    title: "高位细白花茎收尾",
                    instruction: "左手将「壶高」升到 75%+，右手从顶心右侧笔直向左一笔穿出！",
                    cue: .pushArrow(from: CGPoint(x: 0.54, y: 0.0), to: CGPoint(x: -0.54, y: 0.0)),
                    goal: .pullThroughCut(minH: 0.68, minSpan: 0.62)
                )
            ]
        ),
        LatteLesson(
            id: "etch-swan",
            number: "06",
            title: "雕花天鹅 · 模拟",
            englishName: "Swan & Etching",
            assetName: "AtlasSwan",
            subtitle: "结合自由流向与雕花针精修，拉出优雅长颈与天鹅羽翼。",
            stars: 3,
            duration: "35 秒",
            recommendedDirection: "自由",
            recommendedSpread: "标准",
            keyTip: "先用低壶铺出丰满的羽翼底座，再顺着侧边拉出细长的 S 形天鹅颈并在顶端轻点头部，最后切到「雕花针」勾出小尖喙。",
            troubleshoot: "拉天鹅颈时可把「壶高」滑到 60%–70% 之间，线条会更细且自然融入油脂。",
            steps: [
                LessonStep(
                    id: 0,
                    title: "低壶铺出天鹅羽翼",
                    instruction: "低壶沿波浪轻摆铺出饱满羽翼底座。",
                    cue: .wiggleWave(startX: -0.18, endX: 0.30, amplitude: 0.22, cycles: 3.5),
                    goal: .wiggleBase(maxH: 0.28, mlNeeded: 14.0, minYRange: 0.18)
                ),
                LessonStep(
                    id: 1,
                    title: "中高壶拉颈并点出天鹅头",
                    instruction: "沿羽翼边缘移向右上方，收细奶流，带出脖颈与头部。",
                    cue: .holdDot(center: CGPoint(x: 0.52, y: -0.22), radius: 0.18),
                    goal: .pourInHeightBand(minH: 0.0, maxH: 0.78, mlNeeded: 6.5)
                ),
                LessonStep(
                    id: 2,
                    title: "用雕花针勾出尖喙",
                    instruction: "点左侧工具切到雕花针，再沿金色细线轻划，勾出尖喙。",
                    cue: .pushArrow(from: CGPoint(x: 0.54, y: -0.22), to: CGPoint(x: 0.32, y: -0.30)),
                    goal: .etchStroke(minSpan: 0.14)
                )
            ]
        ),
        // The recorded coach supplies each phase, its input criteria and its teaching notes.
        LatteLesson(id: "four-tulip", number: "07", title: "四叠郁金香", englishName: "Four-stack Tulip",
                    assetName: "Work_quadtulip", subtitle: "四瓣共轴，逐层缩短推进距离。", stars: 3,
                    duration: "六段", recommendedDirection: "固定", recommendedSpread: "标准",
                    keyTip: "第三层给第四层留出一条窄缝。", troubleshoot: "两瓣粘连时，先松手再换位。", steps: []),
        LatteLesson(id: "paired-heart", number: "08", title: "并蒂双心", englishName: "Paired Hearts",
                    assetName: "Work_twinheart", subtitle: "先做主心，再换位铺出较小的伴心。", stars: 2,
                    duration: "五段", recommendedDirection: "固定", recommendedSpread: "柔和",
                    keyTip: "两颗心分别穿尖。", troubleshoot: "两心相连时，松手后再移动到下一处。", steps: [])
    ]
}

struct CupOverlayGuides: View {
    let cue: GuideCue?
    let showHandleHint: Bool
    let cupRotation: Float
    let liquidRadius: Float

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            Canvas { ctx, size in
                let minDim = min(size.width, size.height) * (size.height >= size.width ? 0.95 : 0.92)
                let center = CGPoint(x: size.width * 0.5, y: size.height * 0.5)
                let liqPx = CGFloat(liquidRadius) * minDim
                let rot = CGFloat(cupRotation)

                func diskToScreen(_ p: CGPoint) -> CGPoint {
                    let rx = p.x * cos(rot) - p.y * sin(rot)
                    let ry = p.x * sin(rot) + p.y * cos(rot)
                    return CGPoint(x: center.x + rx * liqPx, y: center.y + ry * liqPx)
                }

                if showHandleHint {
                    let arcR = CGFloat(LatteFluidEngine.bowlOuterRadius + 0.072) * minDim
                    let baseAng = CGFloat.pi * 0.5 + rot
                    let alpha = 0.24 + 0.08 * sin(t * 2.2)
                    let hintCol = Color.white.opacity(alpha)
                    for sign in [-1.0, 1.0] {
                        let a0 = baseAng + sign * 0.20
                        let a1 = baseAng + sign * 0.44
                        var arc = Path()
                        arc.addArc(center: center, radius: arcR, startAngle: .radians(a0), endAngle: .radians(a1), clockwise: sign < 0)
                        ctx.stroke(arc, with: .color(hintCol), style: StrokeStyle(lineWidth: 0.85, lineCap: .round))
                        let tip = CGPoint(x: center.x + cos(a1) * arcR, y: center.y + sin(a1) * arcR)
                        let tanAng = a1 + (sign > 0 ? CGFloat.pi * 0.5 : -CGFloat.pi * 0.5)
                        var head = Path()
                        head.move(to: CGPoint(x: tip.x - cos(tanAng - 0.55) * 5.5, y: tip.y - sin(tanAng - 0.55) * 5.5))
                        head.addLine(to: tip)
                        head.addLine(to: CGPoint(x: tip.x - cos(tanAng + 0.55) * 5.5, y: tip.y - sin(tanAng + 0.55) * 5.5))
                        ctx.stroke(head, with: .color(hintCol), style: StrokeStyle(lineWidth: 0.85, lineCap: .round, lineJoin: .round))
                    }
                }

                guard let cue else { return }
                let gold = Color(red: 0.99, green: 0.87, blue: 0.66)
                let phase = t.truncatingRemainder(dividingBy: 2.2) / 2.2

                switch cue {
                case .circleSwirl(let radius):
                    let r = radius * liqPx
                    var path = Path()
                    path.addEllipse(in: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2))
                    ctx.stroke(path, with: .color(gold.opacity(0.62)), style: StrokeStyle(lineWidth: 0.8, lineCap: .round))
                    let ang = phase * .pi * 2
                    drawBeacon(ctx: ctx, at: CGPoint(x: center.x + cos(ang) * r, y: center.y + sin(ang) * r), color: gold)

                case .holdDot(let c, let radius):
                    let sc = diskToScreen(c)
                    let baseR = radius * liqPx
                    let pulseR = baseR * (0.68 + 0.34 * phase)
                    var outer = Path()
                    outer.addEllipse(in: CGRect(x: sc.x - baseR, y: sc.y - baseR, width: baseR * 2, height: baseR * 2))
                    ctx.stroke(outer, with: .color(gold.opacity(0.62)), style: StrokeStyle(lineWidth: 0.8))
                    var pulse = Path()
                    pulse.addEllipse(in: CGRect(x: sc.x - pulseR, y: sc.y - pulseR, width: pulseR * 2, height: pulseR * 2))
                    ctx.stroke(pulse, with: .color(gold.opacity(0.72 * (1.0 - phase))), lineWidth: 0.8)
                    drawBeacon(ctx: ctx, at: sc, color: gold)

                case .pushArrow(let from, let to):
                    let p0 = diskToScreen(from), p1 = diskToScreen(to)
                    var line = Path()
                    line.move(to: p0)
                    line.addLine(to: p1)
                    ctx.stroke(line, with: .color(gold.opacity(0.72)), style: StrokeStyle(lineWidth: 0.8, lineCap: .round))
                    let ang = atan2(p1.y - p0.y, p1.x - p0.x)
                    var head = Path()
                    head.move(to: CGPoint(x: p1.x - cos(ang - 0.55) * 6, y: p1.y - sin(ang - 0.55) * 6))
                    head.addLine(to: p1)
                    head.addLine(to: CGPoint(x: p1.x - cos(ang + 0.55) * 6, y: p1.y - sin(ang + 0.55) * 6))
                    ctx.stroke(head, with: .color(gold.opacity(0.92)), style: StrokeStyle(lineWidth: 0.95, lineCap: .round, lineJoin: .round))
                    let eased = phase * phase * (3 - 2 * phase)
                    drawBeacon(ctx: ctx, at: CGPoint(x: p0.x + (p1.x - p0.x) * eased, y: p0.y + (p1.y - p0.y) * eased), color: gold)

                case .wiggleWave(let startX, let endX, let amp, let cycles):
                    var wave = Path()
                    let samples = 64
                    for i in 0...samples {
                        let u = CGFloat(i) / CGFloat(samples)
                        let x = startX + (endX - startX) * u
                        let y = amp * (1.0 - 0.18 * u) * sin(u * .pi * 2 * cycles)
                        let pt = diskToScreen(CGPoint(x: x, y: y))
                        if i == 0 { wave.move(to: pt) } else { wave.addLine(to: pt) }
                    }
                    ctx.stroke(wave, with: .color(gold.opacity(0.70)), style: StrokeStyle(lineWidth: 0.8, lineCap: .round))
                    let u = CGFloat(phase)
                    let bx = startX + (endX - startX) * u
                    let by = amp * (1.0 - 0.18 * u) * sin(u * .pi * 2 * cycles)
                    drawBeacon(ctx: ctx, at: diskToScreen(CGPoint(x: bx, y: by)), color: gold)

                case .highlightHeightControl:
                    break
                }
            }
        }
        .allowsHitTesting(false)
    }

    private func drawBeacon(ctx: GraphicsContext, at pt: CGPoint, color: Color) {
        let halo = CGRect(x: pt.x - 10, y: pt.y - 10, width: 20, height: 20)
        let core = CGRect(x: pt.x - 2.8, y: pt.y - 2.8, width: 5.6, height: 5.6)
        ctx.fill(Path(ellipseIn: halo), with: .color(color.opacity(0.14)))
        ctx.fill(Path(ellipseIn: core), with: .color(color))
        ctx.stroke(Path(ellipseIn: core), with: .color(.white.opacity(0.85)), lineWidth: 1.1)
    }
}

// MARK: - 作品参考与手法练习
struct TutorialAtlasSheet: View {
    let hasPourToKeep: Bool
    let saveCurrentCup: () -> Bool
    let completedIDs: Set<String>
    let onStartRecordedPractice: (RecordedPracticeRequest) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var pendingPractice: RecordedPracticeRequest?
    @State private var saveFailed = false
    @State private var section: AtlasSection = .reference

    private enum AtlasSection: String, CaseIterable {
        case reference = "作品参考"
        case practice = "手法练习"
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                HStack(spacing: 6) {
                    ForEach(AtlasSection.allCases, id: \.self) { item in
                        Button { section = item } label: {
                            Text(item.rawValue)
                                .font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .foregroundStyle(section == item ? StudioTheme.slate : StudioTheme.cream)
                                .background(section == item ? StudioTheme.cream : Color.clear, in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier(item == .reference ? "atlasReferenceTab" : "atlasPracticeTab")
                        .accessibilityAddTraits(section == item ? .isSelected : [])
                    }
                }
                .padding(5)
                .background(StudioTheme.glass, in: Capsule())
                .padding(.horizontal, 18)
                .padding(.top, 12)
                .padding(.bottom, 16)

                ScrollView {
                    if section == .reference {
                        PhotoAtlas(onPractice: startRecorded,
                                   onWholePractice: { startRecorded(.work($0)) },
                                   onStartDrill: { startRecorded(.drill($0)) })
                            .padding(.horizontal, 18)
                            .padding(.bottom, 18)
                    } else {
                        MotionPracticeList(completedIDs: completedIDs,
                                           onPractice: startRecorded,
                                           onStartDrill: { startRecorded(.drill($0)) })
                            .padding(.horizontal, 18)
                            .padding(.bottom, 18)
                    }
                }
            }
            .background(StudioTheme.slate.ignoresSafeArea())
            .navigationTitle("学习")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("完成") { dismiss() } }
        }
        .confirmationDialog("练习需要一杯新咖啡", isPresented: Binding(
            get: { pendingPractice != nil }, set: { if !$0 { pendingPractice = nil } }
        ), titleVisibility: .visible, presenting: pendingPractice) { pending in
            Button("收藏当前杯并开始练习") {
                if saveCurrentCup() { begin(pending) } else { saveFailed = true }
            }
            Button("直接换新杯", role: .destructive) { begin(pending) }
            Button("继续看示范", role: .cancel) {}
        }
        .alert("当前杯未能收藏", isPresented: $saveFailed) {
            Button("好") {}
        } message: { Text("这杯仍在杯面上。请检查可用空间后重试。") }
        .preferredColorScheme(.dark)
        .tint(StudioTheme.cream)
    }

    private func startRecorded(_ request: RecordedPracticeRequest) {
        if hasPourToKeep { pendingPractice = request } else { begin(request) }
    }

    private func begin(_ request: RecordedPracticeRequest) {
        onStartRecordedPractice(request)
        dismiss()
    }
}
