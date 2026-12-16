import SwiftUI
import UIKit

/// A destination in the caller's NavigationStack. Browsing never changes the cup or engine.
/// Pass the atlas's dismiss action as onReturnToCreation to leave the entire atlas presentation.
struct ReferenceFlights: View {
    @Environment(\.dismiss) private var dismiss
    private let onReturnToCreation: (() -> Void)?
    private let columns = [
        GridItem(.flexible(minimum: 0), spacing: 12, alignment: .top),
        GridItem(.flexible(minimum: 0), spacing: 12, alignment: .top)
    ]

    init(onReturnToCreation: (() -> Void)? = nil) {
        self.onReturnToCreation = onReturnToCreation
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("八款花型 · 模拟复现")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(StudioTheme.cream)
                Text("八杯均为引擎录入动作生成的模拟。出处按已核介质标注，目前只到同族手法，未认定同款实拍。输入说明记录本作动作，真实教学出处另见练习页。")
                    .font(.subheadline)
                    .foregroundStyle(StudioTheme.muted)
                    .fixedSize(horizontal: false, vertical: true)
                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(FlightReference.all) { reference in
                        NavigationLink {
                            FlightDetail(reference: reference, onReturnToCreation: returnToCreation)
                        } label: {
                            FlightCard(reference: reference)
                        }
                        .buttonStyle(.plain)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(reference.number)，\(reference.title)，模拟复现")
                        .accessibilityHint("查看完成杯面和十六帧动作观察")
                        .accessibilityIdentifier("ref-\(reference.asset)")
                    }
                }
            }
            .padding(16)
            .frame(maxWidth: 720)
            .frame(maxWidth: .infinity)
        }
        .background(StudioTheme.slate.ignoresSafeArea())
        .navigationTitle("花型模拟复现")
        .navigationBarTitleDisplayMode(.inline)
        .tint(StudioTheme.cream)
        .preferredColorScheme(.dark)
        .background(FlightPresentationReader(onResolve: { presentation.controller = $0 }))
    }

    // The reader is only used by ReferenceFlights() without a caller-supplied callback.
    // It dismisses the containing presentation, not a single detail destination.
    @State private var presentation = FlightPresentationContext()

    private func returnToCreation() {
        if let onReturnToCreation {
            onReturnToCreation()
            return
        }
        var owner = presentation.controller
        while let current = owner {
            if current.presentingViewController != nil {
                current.dismiss(animated: true)
                return
            }
            owner = current.parent
        }
        // A non-presented navigation host owns its own route; dismiss this gallery.
        dismiss()
    }
}

private final class FlightPresentationContext {
    weak var controller: UIViewController?
}

private struct FlightReference: Identifiable {
    let number: String
    let asset: String
    let title: String
    let english: String
    let silhouette: String
    let actions: [String]
    var id: String { asset }

    static let all: [FlightReference] = [
        .init(number: "01", asset: "RefWheat", title: "麦穗", english: "Wheat",
              silhouette: "宽底窄芯 · 两侧穗纹收向中线",
              actions: ["录入第一段低位摆纹，沿中轴移动并收窄摆幅。",
                        "断流后换落点，录入第二段更窄的摆纹；末端保持低位短推。",
                        "随后沿中线移动，同时提高高度并减小流量，完成切穿后断流。"]),
        .init(number: "02", asset: "RefSwan", title: "天鹅", english: "Swan",
              silhouette: "侧翼摆纹 · 弯颈与小头",
              actions: ["先录入一侧的短段低位摆纹，断流后换到另一侧录入较长摆纹。",
                        "沿第二段摆纹侧向切穿并断流，再以弯曲路径和逐渐减小的流量画颈。",
                        "继续沿头部弧线注入；最后切换雕针，以零奶流拖出尖喙并抬针。"]),
        .init(number: "03", asset: "RefLeaf", title: "树叶", english: "Rosetta Leaf",
              silhouette: "连续宽摆 · 回退形成叶片",
              actions: ["录入一段连续低位摆纹，落点沿中轴移动，摆幅逐渐收窄。",
                        "摆纹结束后不先断流，在末端改为低位短推。",
                        "再沿中线反向切穿，同时提高高度并减小流量，收尾后断流。"]),
        .init(number: "04", asset: "RefRippleTulip", title: "压纹郁金香", english: "Ripple Tulip",
              silhouette: "先羽后叠 · 羽底托起花层",
              actions: ["先录入一段低位摆纹，沿中轴移动并收窄摆幅，形成羽纹底。",
                        "随后分三次低位推入白团；每次开始前断流换落点，后两次录入时长更短。",
                        "第三次推入后沿中线切穿，同时提高高度并减小流量，收尾后断流。"]),
        .init(number: "05", asset: "RefPhoenix", title: "凤凰天鹅", english: "Phoenix Swan",
              silhouette: "独立羽底 · 鸟身与卷颈",
              actions: ["录入底部低位摆纹，断流后推入一个白团，再切穿，形成独立花底。",
                        "换落点录入偏侧摆纹并侧向切穿；随后断流，以三段弯曲注入路径连接鸟身、卷颈和头部。",
                        "最后切换雕针，以零奶流从头部向喙端拖线；此步骤不是自由倾倒。"]),
        .init(number: "06", asset: "RefHearts", title: "双心", english: "Double Hearts",
              silhouette: "两层心形 · 前后相托",
              actions: ["先录入一段低位摆纹，沿中轴移动并收窄摆幅，作为羽纹底。",
                        "断流后低位推入第一团白奶，再断流换落点，推入时长较短、流量较小的第二团。",
                        "第二团结束后沿中线切穿，同时提高高度并减小流量，形成前后叠心。"]),
        .init(number: "07", asset: "RefWhiteHeart", title: "大白心", english: "White Heart",
              silhouette: "低壶铺开的白心 · 一笔穿心收尖",
              actions: ["先融合杯底，再把壶嘴贴近液面，以稳定奶流铺开白团。",
                        "保持出奶，壶嘴往回带一小段，同时抬壶并减小流量。",
                        "沿中线向前穿过白团，继续移动壶嘴，把流量逐渐收到零，再松手。"]),
        .init(number: "08", asset: "RefTulip", title: "郁金香", english: "Tulip",
              silhouette: "宽底渐小 · 分层推叠",
              actions: ["先录入一段短程低位摆纹，沿中轴移动并收窄摆幅，作为花底。",
                        "随后依次录入五次低位推入，每次开始前断流换落点；后续流量递减，时长总体缩短。",
                        "第五次推入后沿中线切穿，同时提高高度并减小流量，收尾后断流。"])
    ]
}

private struct FlightCard: View {
    let reference: FlightReference

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            FlightCup(image: UIImage(named: reference.asset), label: "")
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .accessibilityHidden(true)
            Text("\(reference.number)  \(reference.title)")
                .font(.headline)
                .foregroundStyle(StudioTheme.cream)
                .fixedSize(horizontal: false, vertical: true)
            Text(BaristaEvidence.item(reference.asset).badge)
                .font(.caption)
                .foregroundStyle(StudioTheme.amber)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(StudioTheme.glass, in: RoundedRectangle(cornerRadius: 22))
        .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(StudioTheme.glassBorder, lineWidth: 0.6))
    }
}

private struct FlightCup: View {
    let image: UIImage?
    let label: String

    var body: some View {
        Color.black.opacity(0.18)
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                } else {
                    VStack(spacing: 8) {
                        Image(systemName: "cup.and.saucer")
                        Text("模拟杯面暂不可用").font(.caption)
                    }
                    .foregroundStyle(StudioTheme.muted)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label)
    }
}

/// Per-detail ownership: no global sheet cache and no decoding other works' steps.
/// Only requested tiles are cropped; the last frame always uses the final JPG asset.
@MainActor
private final class FlightFrameCache: ObservableObject {
    @Published private(set) var finalImage: UIImage?
    @Published private(set) var hasSteps = false
    private var sheet: CGImage?
    private var tiles: [Int: UIImage] = [:]
    private let asset: String

    init(asset: String) {
        self.asset = asset
        finalImage = UIImage(named: asset)
    }

    func loadStepsIfNeeded() {
        guard sheet == nil else { return }
        guard let image = UIImage(named: asset + "Steps")?.cgImage,
              image.width == 1600, image.height == 1600 else {
            hasSteps = false
            return
        }
        sheet = image
        hasSteps = true
    }

    func image(at frame: Int) -> UIImage? {
        guard frame < 15 else { return finalImage }
        if let cached = tiles[frame] { return cached }
        guard (0...14).contains(frame), let sheet else { return nil }
        let rect = CGRect(x: CGFloat((frame % 4) * 400), y: CGFloat((frame / 4) * 400), width: 400, height: 400)
        guard let cropped = sheet.cropping(to: rect) else { return nil }
        let image = UIImage(cgImage: cropped, scale: 1, orientation: .up)
        tiles[frame] = image
        return image
    }

    func release() {
        sheet = nil
        tiles.removeAll()
        hasSteps = false
        finalImage = nil
    }

    func restoreFinal() {
        if finalImage == nil { finalImage = UIImage(named: asset) }
    }
}

private struct FlightDetail: View {
    let reference: FlightReference
    let onReturnToCreation: () -> Void
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var cache: FlightFrameCache
    @State private var frame = 15
    @State private var isPlaying = false
    @State private var showsEnglish = false
    @State private var isVisible = false

    init(reference: FlightReference, onReturnToCreation: @escaping () -> Void) {
        self.reference = reference
        self.onReturnToCreation = onReturnToCreation
        _cache = StateObject(wrappedValue: FlightFrameCache(asset: reference.asset))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                FlightCup(image: cache.image(at: frame), label: "\(reference.title)，\(frame == 15 ? "完成杯面" : "第\(frame + 1)帧模拟杯面")")
                    .clipShape(RoundedRectangle(cornerRadius: 24))
                    .overlay(RoundedRectangle(cornerRadius: 24).strokeBorder(StudioTheme.glassBorder, lineWidth: 0.6))
                VStack(alignment: .leading, spacing: 6) {
                    Text("\(reference.number)  \(reference.title)")
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(StudioTheme.cream)
                    if showsEnglish {
                        Text(reference.english).font(.subheadline).foregroundStyle(StudioTheme.muted)
                    }
                    Text("模拟复现 · \(reference.silhouette)")
                        .font(.subheadline)
                        .foregroundStyle(StudioTheme.amber)
                }
                .fixedSize(horizontal: false, vertical: true)
                playback
                BaristaReferenceCard(asset: reference.asset)
                Toggle("显示英文名称", isOn: $showsEnglish)
                    .font(.subheadline)
                    .tint(StudioTheme.amber)
                    .accessibilityHint("中文名称始终显示")
                observations
                Button {
                    isPlaying = false
                    onReturnToCreation()
                } label: {
                    Label("回到自由创作", systemImage: "arrow.uturn.backward")
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .foregroundStyle(StudioTheme.slate)
                        .background(StudioTheme.cream, in: RoundedRectangle(cornerRadius: 16))
                }
                .buttonStyle(.plain)
                .accessibilityHint("保留当前杯，不清空、不套花，也不启动课程")
                Text("保留当前杯。这里展示的是实际引擎的原创模拟步骤记录，不是照片，也不会把花型自动套入你的杯中。")
                    .font(.footnote)
                    .foregroundStyle(StudioTheme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(16)
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
        .background(StudioTheme.slate.ignoresSafeArea())
        .navigationTitle(reference.title)
        .navigationBarTitleDisplayMode(.inline)
        .tint(StudioTheme.cream)
        .preferredColorScheme(.dark)
        .accessibilityIdentifier("refDetail-\(reference.asset)")
        .onAppear {
            isVisible = true
            cache.restoreFinal()
            cache.loadStepsIfNeeded()
        }
        .onDisappear {
            isVisible = false
            isPlaying = false
            frame = 15
            cache.release()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { isPlaying = false }
        }
        .task(id: isPlaying) {
            guard isPlaying else { return }
            while !Task.isCancelled && isPlaying && isVisible && scenePhase == .active {
                do { try await Task.sleep(nanoseconds: 650_000_000) }
                catch { return }
                guard !Task.isCancelled, isPlaying, isVisible, scenePhase == .active else { return }
                if frame < 15 { frame += 1 }
                if frame == 15 { isPlaying = false }
            }
        }
    }

    private var playback: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("动作回放").font(.headline)
                Spacer()
                Text("第 \(frame + 1) / 16 帧")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(StudioTheme.muted)
                    .accessibilityLabel("第\(frame + 1)帧，共十六帧，\(frame == 15 ? "完成形态" : "模拟过程")")
                    .accessibilityIdentifier("refFrame")
            }
            Slider(value: Binding(get: { Double(frame) }, set: {
                isPlaying = false
                frame = min(15, max(0, Int($0.rounded())))
            }), in: 0...15, step: 1, onEditingChanged: { _ in isPlaying = false })
                .tint(StudioTheme.amber)
                .disabled(!cache.hasSteps)
                .accessibilityLabel("逐帧观察")
                .accessibilityValue("第\(frame + 1)帧，共十六帧")
                .accessibilityIdentifier("refScrubber")
            HStack(spacing: 12) {
                Button {
                    if isPlaying {
                        isPlaying = false
                    } else {
                        if frame == 15 { frame = 0 }
                        isPlaying = true
                    }
                } label: {
                    Label(isPlaying ? "暂停" : "播放", systemImage: isPlaying ? "pause.fill" : "play.fill")
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .accessibilityIdentifier("refPlayback")
                .accessibilityHint(isPlaying ? "停在当前帧" : "播放实际引擎的十六帧记录")
                Button {
                    frame = 0
                    isPlaying = true
                } label: {
                    Label("重播", systemImage: "arrow.counterclockwise")
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .accessibilityIdentifier("refReplay")
            }
            .buttonStyle(.bordered)
            .disabled(!cache.hasSteps || scenePhase != .active)
            if !cache.hasSteps {
                Text("动作记录暂不可用，仍可观察完成杯面。")
                    .font(.footnote)
                    .foregroundStyle(StudioTheme.muted)
            }
        }
        .foregroundStyle(StudioTheme.cream)
        .padding(14)
        .background(StudioTheme.glass, in: RoundedRectangle(cornerRadius: 18))
    }

    private var observations: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("这杯模拟的输入动作").font(.headline)
            Text("录入先以高位环绕注入融合，再执行下列路径。说明对应引擎输入，并非咖啡师实拍操作配方。")
                .font(.footnote)
                .foregroundStyle(StudioTheme.muted)
                .fixedSize(horizontal: false, vertical: true)
            ForEach(Array(reference.actions.enumerated()), id: \.offset) { index, action in
                HStack(alignment: .top, spacing: 10) {
                    Text("\(index + 1)")
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(StudioTheme.amber)
                        .frame(width: 24, height: 24)
                        .background(StudioTheme.glass, in: Circle())
                        .accessibilityHidden(true)
                    Text(action)
                        .font(.body)
                        .lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .foregroundStyle(StudioTheme.cream)
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(StudioTheme.glass, in: RoundedRectangle(cornerRadius: 22))
    }
}

/// Resolves this view's own presentation without inspecting unrelated windows/scenes.
private struct FlightPresentationReader: UIViewRepresentable {
    let onResolve: (UIViewController?) -> Void

    func makeUIView(context: Context) -> FlightPresentationAnchor {
        let view = FlightPresentationAnchor()
        view.onResolve = onResolve
        view.isUserInteractionEnabled = false
        view.isAccessibilityElement = false
        return view
    }

    func updateUIView(_ uiView: FlightPresentationAnchor, context: Context) {
        uiView.onResolve = onResolve
    }
}

private final class FlightPresentationAnchor: UIView {
    var onResolve: ((UIViewController?) -> Void)?

    override func didMoveToWindow() {
        super.didMoveToWindow()
        var responder: UIResponder? = self
        while let current = responder {
            if let controller = current as? UIViewController {
                DispatchQueue.main.async { [weak self, weak controller] in
                    self?.onResolve?(controller)
                }
                return
            }
            responder = current.next
        }
    }
}
