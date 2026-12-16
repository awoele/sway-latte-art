import SwiftUI
import UIKit

/// Embed in the atlas's existing NavigationStack. Browsing never touches the live cup.
struct MotionPracticeList: View {
    let completedIDs: Set<String>
    let onPractice: (RecordedPracticeRequest) -> Void
    let onStartDrill: (RecordedDrill) -> Void
    private enum Section { case all, courses, drills }
    @State private var selection: Section = .all

    init(completedIDs: Set<String>, onPractice: @escaping (RecordedPracticeRequest) -> Void,
         onStartDrill: @escaping (RecordedDrill) -> Void) {
        self.completedIDs = completedIDs
        self.onPractice = onPractice
        self.onStartDrill = onStartDrill
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Picker("练习类别", selection: $selection) {
                Text("全部练习").tag(Section.all)
                Text("经典课程 · \(MotionPracticeItem.all.count)").tag(Section.courses)
                Text("单项动作 · \(RecordedDrill.all.count)").tag(Section.drills)
            }
            .pickerStyle(.segmented)
            if selection != .drills {
                Text("经典课程").font(.headline).foregroundStyle(StudioTheme.cream)
                classicCourses
            }
            if selection != .courses { singleDrills }
        }
    }

    private var classicCourses: some View {
        ForEach(MotionPracticeItem.all) { item in
            NavigationLink {
                WorkPracticeLesson(id: item.id, onPractice: onPractice)
            } label: {
                HStack(spacing: 16) {
                    Image(PracticeReferenceAssets.name("Work", workID: item.id)).resizable().scaledToFit()
                        .frame(width: 108, height: 108)
                        .clipShape(RoundedRectangle(cornerRadius: 15))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 7) {
                        Text(item.title).font(.headline).foregroundStyle(StudioTheme.cream)
                        Text(item.caption).font(.caption).foregroundStyle(StudioTheme.muted)
                        if PracticeReferenceAssets.supports(item.id) {
                            Text("练习版").font(.caption2.weight(.medium)).foregroundStyle(StudioTheme.amber)
                        }
                        Label(completedIDs.contains(item.lessonID) ? "已练过 · 再看动作" : "看动作", systemImage: completedIDs.contains(item.lessonID) ? "checkmark.circle" : "play.circle")
                            .font(.caption.weight(.medium)).foregroundStyle(StudioTheme.amber)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .font(.caption).foregroundStyle(StudioTheme.muted)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(StudioTheme.glass, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(StudioTheme.glassBorder, lineWidth: 0.6))
            }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("motion-\(item.id)")
                    .accessibilityLabel("\(item.title)，\(item.caption)")
                    .accessibilityHint("查看杯面连续帧和落点轨迹")
                }
            }

    private var singleDrills: some View {
        ForEach(["落点与控流", "曲线与收尖", "转折与留白", "组合与构图"], id: \.self) { group in
            Text(group).font(.headline).foregroundStyle(StudioTheme.cream)
            ForEach(RecordedDrill.all.filter { $0.group == group }) { drill in
                VStack(alignment: .leading, spacing: 8) {
                    NavigationLink {
                        DrillLesson(drill: drill, onStart: onStartDrill)
                    } label: {
                        HStack(spacing: 14) {
                            Image(PracticeReferenceAssets.drillImage(drill.id)).resizable().scaledToFit()
                                .frame(width: 74, height: 74)
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 5) {
                                Text(drill.title).font(.headline)
                                Text(drill.instruction).font(.caption).foregroundStyle(StudioTheme.muted)
                            }
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right").font(.caption)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("drillLesson-" + drill.id)
                    Button { onStartDrill(drill) } label: {
                        Label("直接练这 \(drill.strokes.count) 笔", systemImage: "hand.draw")
                            .font(.subheadline.weight(.medium))
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .foregroundStyle(StudioTheme.amber)
                            .background(StudioTheme.glass, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("drill-" + drill.id)
                }
                .padding(12)
                .background(StudioTheme.glass, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(StudioTheme.glassBorder, lineWidth: 0.6))
            }
        }
    }
}

struct DrillLesson: View {
    let drill: RecordedDrill
    let onStart: (RecordedDrill) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Image(PracticeReferenceAssets.drillImage(drill.id)).resizable().scaledToFit()
                    .frame(maxWidth: 300).frame(maxWidth: .infinity)
                    .accessibilityLabel(drill.title + "的局部杯面")
                if let work = AtlasWorkCatalog.works.first(where: { $0.id == drill.work }) {
                    let range = drill.strokes
                    let location = range.count == 1 ? "第\(range.lowerBound)笔" : "第\(range.lowerBound)至\(range.upperBound)笔"
                    Text("《\(work.title)》 · \(location)")
                        .font(.footnote).foregroundStyle(StudioTheme.muted)
                }
                if PracticeReferenceAssets.supports(drill.work) {
                    Text("练习版 · 自动保留前笔底图，仅练所选笔序；图鉴整杯原作不变。")
                        .font(.caption).foregroundStyle(StudioTheme.amber)
                }
                note("从哪里落", drill.start)
                note("怎么走、何时收", drill.instruction)
                note("练完看哪里", drill.checkpoint)
                NavigationLink {
                    WorkPourReplay(workID: drill.work, title: drill.title, strokeSelection: drill.strokes, practiceVersion: true)
                } label: {
                    Label("看这 \(drill.strokes.count) 笔的慢放", systemImage: "play.circle")
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(StudioTheme.glass, in: Capsule())
                }
                .accessibilityIdentifier("drillReplay")
            }
            .padding(18).frame(maxWidth: 620)
        }
        .safeAreaInset(edge: .bottom) {
            Button { onStart(drill) } label: {
                Label("上手练这组动作", systemImage: "hand.draw")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .foregroundStyle(StudioTheme.slate).background(StudioTheme.cream, in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("startDrillLesson").padding(.horizontal, 18).padding(.vertical, 6)
            .background(StudioTheme.slate)
        }
        .navigationTitle(drill.title)
        .navigationBarTitleDisplayMode(.inline)
        .foregroundStyle(StudioTheme.cream)
        .background(StudioTheme.slate)
        .tint(StudioTheme.cream)
        .preferredColorScheme(.dark)
    }

    private func note(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title).font(.caption.weight(.semibold)).foregroundStyle(StudioTheme.amber)
            Text(text).font(.body)
        }
    }
}

struct WorkPracticeLesson: View {
    let id: String
    var initialPhase: Int? = nil
    var reviewOnly = false
    let onPractice: (RecordedPracticeRequest) -> Void
    @State private var resource: MotionPracticeResource?
    var body: some View {
        Group {
            if let item = MotionPracticeItem.all.first(where: { $0.id == id }) {
                MotionPracticeDetail(item: item, resource: resource, initialPhase: initialPhase, reviewOnly: reviewOnly, onPractice: onPractice)
                    .id(resource != nil)
            } else { MotionResourceError(compact: false) }
        }
        .onAppear { if resource == nil { resource = MotionPracticeResource(id: id) } }
    }
}

private struct MotionPracticeItem: Identifiable {
    let id: String
    let lessonID: String
    let title: String
    let caption: String

    static let all = [
        MotionPracticeItem(id: "heart", lessonID: "classic-heart", title: "贴面铺心", caption: "低壶铺开 · 抬壶穿心"),
        MotionPracticeItem(id: "tulip", lessonID: "three-tulip", title: "断流推叠", caption: "停奶退位 · 逐层轻推"),
        MotionPracticeItem(id: "leaf", lessonID: "winged-rosetta", title: "横摆退壶", caption: "小幅横摆 · 边摆边退"),
        MotionPracticeItem(id: "duotulip", lessonID: "two-tulip", title: "双瓣郁金香", caption: "一次换位 · 第二瓣接穿心"),
        MotionPracticeItem(id: "wing", lessonID: "winged-tulip", title: "单翼郁金香", caption: "退壶摆翼 · 翼内推心"),
        MotionPracticeItem(id: "quadtulip", lessonID: "four-tulip", title: "四叠郁金香", caption: "逐层短推 · 四瓣共轴"),
        MotionPracticeItem(id: "twinheart", lessonID: "paired-heart", title: "并蒂双心", caption: "错位起心 · 大小双尖")
    ]
}

private struct MotionSample: Decodable {
    let x: Double
    let y: Double
    let h: Double
    let q: Double
    let inputQ: Double
    let down: Bool
    let volume: Double
    let phase: Int
}

private struct MotionTrack: Decodable {
    let fps: Double
    let count: Int
    let columns: Int
    let rows: Int
    let samples: [MotionSample]
    let phases: [String]
    let sourcePhaseStarts: [Int]
}

private final class MotionPracticeResource {
    let track: MotionTrack
    let image: CGImage
    let phaseStarts: [Int?]
    let guide: RecordedPracticeGuide
    let sourceFrames: [Int]

    init?(id: String) {
        guard let data = NSDataAsset(name: PracticeReferenceAssets.name("Motion", workID: id))?.data,
              let track = try? JSONDecoder().decode(MotionTrack.self, from: data),
              track.fps.isFinite, track.fps > 0, track.fps <= 240,
              track.count > 1, track.columns > 0, track.rows > 0,
              track.columns <= 1024, track.rows <= 1024,
              track.count <= track.columns * track.rows,
              track.samples.count == track.count, !track.phases.isEmpty,
              track.samples.allSatisfy({ sample in
                  [sample.x, sample.y, sample.h, sample.q].allSatisfy { $0.isFinite && (0...1).contains($0) }
                      && track.phases.indices.contains(sample.phase)
              }),
              let atlas = UIImage(named: PracticeReferenceAssets.name("Film", workID: id)), atlas.imageOrientation == .up,
              let image = atlas.cgImage,
              image.width % track.columns == 0, image.height % track.rows == 0,
              image.width / track.columns == image.height / track.rows else { return nil }
        guard let bytes = NSDataAsset(name: PracticeReferenceAssets.name("Pour", workID: id))?.data,
              let recording = try? JSONDecoder().decode(CupRecording.self, from: bytes),
              let work = AtlasWorkCatalog.works.first(where: { $0.id == id }),
              let guide = RecordedPracticeGuide(request: .work(work), recording: recording),
              track.sourcePhaseStarts.count == track.phases.count else { return nil }
        self.guide = guide
        // Each film tile was captured after the corresponding positive-duration
        // source event. Releases with zero duration have no film tile.
        var elapsed: Double = 0
        var event = 0
        self.sourceFrames = track.samples.indices.map { frame in
            let time = Double(frame) / track.fps
            while event + 1 < recording.steps.count && elapsed + Double(recording.steps[event].dt) <= time + 0.000001 {
                elapsed += Double(recording.steps[event].dt)
                event += 1
            }
            return event
        }
        self.track = track
        self.image = image
        phaseStarts = track.phases.indices.map { phase in track.samples.firstIndex { $0.phase == phase } }

    }


}

private struct MotionPracticeDetail: View {
    let item: MotionPracticeItem
    let resource: MotionPracticeResource?
    var initialPhase: Int? = nil
    var reviewOnly = false
    let onPractice: (RecordedPracticeRequest) -> Void
    @StateObject private var player = MotionPlaybackClock()
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var focusedPhase: Int?
    @State private var resumeAfterScrub = false
    @State private var detailVisible = false

    private var lesson: LatteLesson? { LatteCurriculum.all.first { $0.id == item.lessonID } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if let resource {
                    playback(resource)
                } else {
                    MotionResourceError(compact: false)
                        .frame(maxWidth: .infinity).padding(.vertical, 60)
                }
            }
            .padding(18)
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
        .background(StudioTheme.slate.ignoresSafeArea())
        .navigationTitle(item.title)
        .navigationBarTitleDisplayMode(.inline)
        .tint(StudioTheme.cream)
        .preferredColorScheme(.dark)
        .onAppear {
            detailVisible = true
            if let resource { player.configure(resource.track)
                if let phase=initialPhase, resource.phaseStarts.indices.contains(phase), let start=resource.phaseStarts[phase] {
                    let end=resource.track.samples.lastIndex { $0.phase==phase } ?? start
                    focusedPhase = phase; player.setLoop(start...end); player.seek(Double(start)); player.setSpeed(0.5)
                    if !reduceMotion { player.play() }
                }
            }
            player.setVisible(scenePhase == .active)
            if reduceMotion { player.pause() }
        }
        .onDisappear { detailVisible = false; player.setVisible(false) }
        .onChange(of: scenePhase) { _, phase in player.setVisible(detailVisible && phase == .active) }
        .onChange(of: reduceMotion) { _, reduced in if reduced { player.pause() } }
    }

    private func playback(_ resource: MotionPracticeResource) -> some View {
        let frame = min(resource.track.count - 1, max(0, Int(player.position)))
        let sample = resource.track.samples[frame]
        let phaseName = resource.track.phases[sample.phase]
        return VStack(alignment: .leading, spacing: 16) {
            if PracticeReferenceAssets.supports(item.id) {
                Text("练习版 · 为跟练验证的动作与杯面，图鉴中的整杯原作仍保留。")
                    .font(.caption).foregroundStyle(StudioTheme.amber)
                    .accessibilityIdentifier("practiceVersionNotice")
            }
            MotionCupCanvas(resource: resource, frame: frame)
                .rotationEffect(.radians(Double(resource.guide.reference.rotation - LatteFluidEngine.servingRotation)))
                .aspectRatio(1, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 24))
                .overlay(RoundedRectangle(cornerRadius: 24).strokeBorder(StudioTheme.glassBorder, lineWidth: 0.6))
                .accessibilityElement(children: .ignore)
                .accessibilityIdentifier("motionCanvas")
                .accessibilityLabel("Sway 杯面动作示范，杯柄朝下")
                .accessibilityValue("\(phaseName)，第\(frame + 1)帧，\(sample.down ? "出奶" : "断流")")

            HStack(spacing: 10) {
                Text(phaseName).font(.headline)
                Spacer(minLength: 0)
                Label(sample.down ? (sample.h >= 0.6 ? "抬壶 · 出奶" : "出奶") : "断流",
                      systemImage: sample.down ? "drop.fill" : "drop.slash")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(sample.down ? StudioTheme.cream : StudioTheme.amber)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("motionAction")
            .accessibilityValue("阶段\(sample.phase)，\(phaseName)，\(sample.down ? "出奶" : "断流")")

            HStack(spacing: 16) {
                MotionMeter(title: "壶高", value: sample.h, symbol: "arrow.up.and.down", low: "贴面", high: "抬高")
                MotionMeter(title: "目标流量", value: sample.down ? sample.inputQ : 0, symbol: "drop", low: "停", high: "大")
            }

            HStack(spacing: 12) {
                Button { player.toggle() } label: {
                    Label(player.isPlaying ? "暂停" : "播放", systemImage: player.isPlaying ? "pause.fill" : "play.fill")
                        .font(.subheadline.weight(.semibold)).frame(minWidth: 78, minHeight: 44)
                        .background(StudioTheme.glass, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("motionToggle")
                .accessibilityValue(player.isPlaying ? "播放中" : "已暂停")
                Spacer(minLength: 0)
                Button { player.setSpeed(player.speed == 1 ? 0.5 : 1) } label: {
                    Text(player.speed == 1 ? "1×" : "½×")
                        .font(.subheadline.monospacedDigit().weight(.semibold))
                        .frame(minWidth: 60, minHeight: 44)
                        .background(StudioTheme.glass, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("motionSpeed")
                .accessibilityLabel("播放速度")
                .accessibilityValue(player.speed == 1 ? "原速" : "半速")
                .accessibilityHint("切换原速与半速")
            }

            VStack(spacing: 3) {
                Slider(value: Binding(get: { Double(frame) }, set: { player.seek($0) }),
                       in: player.scrubRange, step: 1) { editing in
                    if editing {
                        resumeAfterScrub = player.isPlaying
                        player.pause()
                    } else if resumeAfterScrub {
                        player.play()
                        resumeAfterScrub = false
                    }
                }
                .tint(StudioTheme.amber)
                .accessibilityIdentifier("motionScrubber")
                .accessibilityLabel("动作进度")
                .accessibilityValue("第\(frame + 1)帧，共\(resource.track.count)帧，\(phaseName)")
                HStack {
                    Text(String(format: "%.1f 秒", Double(frame) / resource.track.fps))
                    Spacer()
                    Text(String(format: "%.1f 秒", player.scrubRange.upperBound / resource.track.fps))
                }
                .font(.caption2.monospacedDigit()).foregroundStyle(StudioTheme.muted)
                .accessibilityHidden(true)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(resource.track.phases.indices, id: \.self) { phase in
                        Button {
                            if let start = resource.phaseStarts[phase] {
                                focusedPhase = phase
                                player.setLoop(start...(resource.track.samples.lastIndex { $0.phase==phase } ?? start))
                                player.pause()
                                player.seek(Double(start))
                            }
                        } label: {
                            Text(resource.track.phases[phase])
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 13).frame(minHeight: 44)
                                .foregroundStyle(sample.phase == phase ? StudioTheme.slate : StudioTheme.cream)
                                .background(sample.phase == phase ? StudioTheme.cream : StudioTheme.glass, in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .disabled(resource.phaseStarts[phase] == nil)
                        .accessibilityIdentifier("motionPhase-\(phase)")
                        .accessibilityValue(sample.phase == phase ? "当前阶段" : "跳到本段")
                        .accessibilityAddTraits(sample.phase == phase ? .isSelected : [])
                    }
                }
            }

            if focusedPhase != nil {
                Button("查看完整动作") {
                    focusedPhase = nil
                    player.setLoop(nil)
                    player.seek(0)
                    if !reduceMotion { player.play() }
                }.font(.subheadline).accessibilityIdentifier("motionFullTake")
            }
            let note = PracticeNote.forPhase(phaseName)
            VStack(alignment: .leading, spacing: 12) {
                Text("这一段怎么做").font(.headline)
                Text(note.move)
                Label("观察杯面", systemImage: "eye").font(.subheadline.bold())
                Text(note.look)
                Label("常见问题", systemImage: "arrow.counterclockwise").font(.subheadline.bold())
                Text(note.fix)
            }
            .font(.subheadline).fixedSize(horizontal: false, vertical: true)
            .padding(16).frame(maxWidth: .infinity, alignment: .leading)
            .background(StudioTheme.glass, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .accessibilityIdentifier("phaseTeaching")
            if reduceMotion {
                Text("减少动态已开启，可手动播放或逐段查看。")
                    .font(.caption).foregroundStyle(StudioTheme.muted)
            }
            if !reviewOnly, let lesson {
                let startPhase = focusedPhase ?? 0
                let ctaTitle: String = {
                    if let fp = focusedPhase, resource.track.phases.indices.contains(fp) {
                        return "直接练「\(resource.track.phases[fp])」"
                    }
                    return "跟着练"
                }()
                VStack(spacing: 8) {
                    Button {
                        player.pause()
                        let course = CoursePractice(lessonID: lesson.id, phases: resource.track.phases,
                                                    starts: resource.track.sourcePhaseStarts, selectedPhase: startPhase)
                        onPractice(.init(id: "course-" + item.id, workID: item.id, title: item.title,
                                         instruction: item.caption, drill: nil, course: course))
                    } label: {
                        Text(ctaTitle).font(.subheadline.weight(.semibold))
                            .foregroundStyle(StudioTheme.slate)
                            .frame(maxWidth: .infinity).padding(.vertical, 15)
                            .background(StudioTheme.cream, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("motionStart")
                    .accessibilityHint("换一杯新咖啡，开始对应课程")
                    Text(startPhase > 0 ? "会自动铺好前段底色，直接从本段开始练。" : "练习用新杯开始，当前杯可以先收藏。")
                        .font(.caption).foregroundStyle(StudioTheme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.top, 4)
            }
        }
    }
}

private struct MotionMeter: View {
    let title: String
    let value: Double
    let symbol: String
    let low: String
    let high: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Label(title, systemImage: symbol).font(.caption.weight(.medium))
                Spacer(minLength: 0)
                Text("\(Int((value * 100).rounded()))%")
                    .font(.caption.monospacedDigit()).foregroundStyle(StudioTheme.amber)
            }
            GeometryReader { geometry in
                Capsule().fill(StudioTheme.glass)
                    .overlay(alignment: .leading) {
                        Capsule().fill(StudioTheme.amber).frame(width: geometry.size.width * value)
                    }
            }.frame(height: 7)
            HStack { Text(low); Spacer(); Text(high) }
                .font(.caption2).foregroundStyle(StudioTheme.muted)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue("\(Int((value * 100).rounded()))%")
        .accessibilityIdentifier(title == "壶高" ? "motionHeight" : "motionFlow")
    }
}

private struct MotionResourceError: View {
    let compact: Bool

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle").font(compact ? .title3 : .title)
            Text("回放暂不可用").font(compact ? .caption : .headline)
            if !compact {
                Text("杯面连续帧或动作数据缺失，无法播放这段手法。")
                    .font(.subheadline).foregroundStyle(StudioTheme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .multilineTextAlignment(.center).foregroundStyle(StudioTheme.muted)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("motionResourceError")
    }
}

/// Owns only a visible detail's clock. No timer, task, or display link survives going offscreen.
private final class MotionPlaybackClock: NSObject, ObservableObject {
    @Published private(set) var position: Double = 0
    @Published private(set) var isPlaying = false
    @Published private(set) var speed: Double = 1
    private var track: MotionTrack?
    private var visible = false
    private var link: CADisplayLink?
    private var lastTimestamp: CFTimeInterval?

    private final class LinkTarget: NSObject {
        weak var owner: MotionPlaybackClock?
        @objc func tick(_ link: CADisplayLink) { owner?.advance(link) }
    }
    private let target = LinkTarget()

    func configure(_ track: MotionTrack) {
        guard self.track == nil else { return }
        self.track = track
        target.owner = self
        updateLink()
    }

    func setVisible(_ visible: Bool) {
        self.visible = visible
        updateLink()
    }
    func play() { isPlaying = true; updateLink() }
    func pause() { isPlaying = false; updateLink() }
    func toggle() { isPlaying ? pause() : play() }
    func setSpeed(_ speed: Double) { self.speed = speed; lastTimestamp = nil }
    private var loop: ClosedRange<Int>?
    var scrubRange: ClosedRange<Double> {
        Double(loop?.lowerBound ?? 0)...Double(loop?.upperBound ?? max(1, (track?.count ?? 2) - 1))
    }
    func setLoop(_ range: ClosedRange<Int>?) { loop = range }
    func seek(_ position: Double) {
        guard let track else { return }
        self.position = min(Double(track.count - 1), max(0, position))
        lastTimestamp = nil
    }

    private func updateLink() {
        guard visible, isPlaying, let track else {
            link?.invalidate(); link = nil; lastTimestamp = nil
            return
        }
        guard link == nil else { return }
        let link = CADisplayLink(target: target, selector: #selector(LinkTarget.tick(_:)))
        link.preferredFramesPerSecond = min(60, max(15, Int(track.fps.rounded(.up))))
        link.add(to: .main, forMode: .common)
        self.link = link
        lastTimestamp = nil
    }

    private func advance(_ link: CADisplayLink) {
        guard let track, visible, isPlaying else { return }
        defer { lastTimestamp = link.timestamp }
        guard let lastTimestamp else { return }
        let elapsed = max(0, link.timestamp - lastTimestamp)
        let lower=Double(loop?.lowerBound ?? 0), upper=Double(loop?.upperBound ?? (track.count - 1))
        position = lower + (max(0,position-lower) + elapsed * track.fps * speed).truncatingRemainder(dividingBy: upper-lower+1)
    }

    deinit { link?.invalidate() }
}

private struct MotionCupCanvas: UIViewRepresentable {
    let resource: MotionPracticeResource
    let frame: Int

    func makeUIView(context: Context) -> MotionCupSurface {
        let view = MotionCupSurface()
        view.isUserInteractionEnabled = false
        view.isAccessibilityElement = false
        view.apply(resource: resource, frame: frame)
        return view
    }
    func updateUIView(_ uiView: MotionCupSurface, context: Context) {
        uiView.apply(resource: resource, frame: frame)
    }
}

/// contentsRect selects a normalized atlas cell, regardless of UIImage/bundle scale.
/// The atlas CGImage is assigned once, not cropped or decoded anew for each frame.
private final class MotionCupSurface: UIView {
    private let film = CALayer()
    private let route = CAShapeLayer()
    private let landing = CAShapeLayer()
    private var resource: MotionPracticeResource?
    private var activeIndex = -1

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = UIColor(red: 24/255, green: 30/255, blue: 41/255, alpha: 1)
        clipsToBounds = true
        film.contentsGravity = .resize
        film.minificationFilter = .linear
        film.magnificationFilter = .linear
        layer.addSublayer(film)
        for shape in [route, landing] {
            shape.fillColor = nil
            shape.lineCap = .round
            shape.lineJoin = .round
            layer.addSublayer(shape)
        }
        route.strokeColor = UIColor(red: 1, green: 0.77, blue: 0.46, alpha: 0.8).cgColor
        route.lineWidth = 0.8
        landing.strokeColor = UIColor(white: 1, alpha: 0.95).cgColor
        landing.lineWidth = 0.95
    }
    required init?(coder: NSCoder) { nil }

    func apply(resource: MotionPracticeResource, frame: Int) {
        let changed = self.resource !== resource
        guard changed || self.activeIndex != frame else { return }
        self.resource = resource
        self.activeIndex = min(resource.track.count - 1, max(0, frame))
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        if changed { film.contents = resource.image }
        drawFrame()
        CATransaction.commit()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        drawFrame()
        CATransaction.commit()
    }

    private func drawFrame() {
        guard let resource, activeIndex >= 0, bounds.width > 0, bounds.height > 0 else { return }
        let track = resource.track
        let side = min(bounds.width, bounds.height)
        let square = CGRect(x: (bounds.width - side) / 2, y: (bounds.height - side) / 2, width: side, height: side)
        film.frame = square
        film.contentsRect = CGRect(x: Double(activeIndex % track.columns) / Double(track.columns),
                                   y: Double(activeIndex / track.columns) / Double(track.rows),
                                   width: 1 / Double(track.columns), height: 1 / Double(track.rows))
        let sample = track.samples[activeIndex]
        let source = resource.sourceFrames[activeIndex]
        let guide = resource.guide
        let line = CGMutablePath()
        if let stroke = guide.strokes.firstIndex(where: { $0.contains(source) }), source < guide.pouringEnds[stroke] {
            let radius = side * CGFloat(0.91 * LatteFluidEngine.liquidRadius(milkML: sample.volume))
            for (i, p) in guide.remainingPath(at: source, in: stroke).enumerated() {
                let q = FingerPourInput.rotate(p, by: LatteFluidEngine.servingRotation)
                let position = CGPoint(x: square.midX + CGFloat(q.x) * radius, y: square.midY + CGFloat(q.y) * radius)
                if i == 0 { line.move(to: position) } else { line.addLine(to: position) }
            }
        }
        route.path = line
        route.opacity = 0.9
        let point = CGPoint(x: square.minX + sample.x * side, y: square.minY + sample.y * side)
        let radius: CGFloat = 3.5
        landing.path = UIBezierPath(ovalIn: CGRect(x: point.x - radius, y: point.y - radius, width: radius * 2, height: radius * 2)).cgPath
        landing.fillColor = sample.down ? UIColor(white: 1, alpha: 0.7).cgColor : UIColor.clear.cgColor
    }
}

/// Opened only on request, whilst the live model is covered; never replaces the user's cup.
struct PracticePhaseReview: View {
    let lessonID:String
    let phase:Int
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            Group {
                if let item=MotionPracticeItem.all.first(where:{$0.lessonID==lessonID}) {
                    WorkPracticeLesson(id: item.id, initialPhase: phase, reviewOnly: true, onPractice: { _ in })
                } else { MotionResourceError(compact: false) }
            }.toolbar { ToolbarItem(placement: .confirmationAction) {
                Button("继续练") { dismiss() }
                    .fontWeight(.semibold)
                    .accessibilityIdentifier("returnToLivePractice")
            } }
        }.preferredColorScheme(.dark)
            .tint(StudioTheme.cream)
    }
}
