import SwiftUI
import UIKit
import simd

@main
struct PourStudioApp: App {
    var body: some Scene {
        WindowGroup {
            StudioScreen()
        }
    }
}

private enum SheetKind: String, Identifiable {
    case atlas, controls, shelf
    var id: String { rawValue }
}

private final class StudioUIState: ObservableObject {
    @Published var sheet: SheetKind?
    @Published var cleanShowcase = false
    @Published var showingLook = false
}

enum StudioTheme {
    static let slate = Color(red: 24/255, green: 30/255, blue: 41/255)
    static let glass = Color.white.opacity(0.08)
    static let glassBorder = Color.white.opacity(0.16)
    static let cream = Color(red: 0.965, green: 0.920, blue: 0.865)
    static let muted = Color(red: 0.72, green: 0.76, blue: 0.84)
    static let amber = Color(red: 0.94, green: 0.70, blue: 0.44)

    static let lightCanvas = Color(red: 237/255, green: 232/255, blue: 224/255)
    static let lightInk = Color(red: 36/255, green: 31/255, blue: 27/255)
    static let lightMuted = Color(red: 102/255, green: 95/255, blue: 86/255)
    static let lightAmber = Color(red: 0.72, green: 0.43, blue: 0.14)

    static func surface(_ scheme: ColorScheme) -> Color {
        scheme == .light ? lightCanvas : slate
    }
    static func accent(_ scheme: ColorScheme) -> Color {
        scheme == .light ? lightAmber : amber
    }
    static func pillFill(_ scheme: ColorScheme) -> Color {
        scheme == .light ? Color.black.opacity(0.06) : Color.white.opacity(0.06)
    }
    static func activeBg(_ scheme: ColorScheme) -> Color {
        scheme == .light ? lightInk : cream
    }
    static func activeFg(_ scheme: ColorScheme) -> Color {
        scheme == .light ? cream : slate
    }
    static func secondaryText(_ scheme: ColorScheme) -> Color {
        scheme == .light ? lightMuted : muted
    }
}

struct StudioScreen: View {
    @StateObject private var model = StudioModel()
    @GestureState private var adjustingDirection = false
    @State private var dragStartDegrees: Double?
    @StateObject private var ui = StudioUIState()
    @Environment(\.scenePhase) private var phase
    @Environment(\.colorScheme) private var systemColorScheme

    // The system dismisses its alert by writing this binding during a view update.
    @State private var confirmReset = false
    @State private var reviewingPractice = false
    @State private var reviewingRecordedGuide = false
    @State private var cupReview: StudioModel.PracticeReview?
    private var blocked: Bool { ui.sheet != nil || confirmReset || ui.showingLook || reviewingPractice || reviewingRecordedGuide || cupReview != nil }
    private var effectiveScheme: ColorScheme { model.appTheme.colorScheme ?? systemColorScheme }

    var body: some View {
        GeometryReader { geometry in
        ZStack {
            ZStack {
            // 1. Seamless 60 FPS Metal rising-level 3D porcelain cup
            LatteMetalView(
                model: model,
                cleanShowcase: ui.cleanShowcase,
                // Fit the whole handle in Metal, before the texture is clipped.
                presentationScale: ui.showingLook ? 0.84 * lookPreviewScale(geometry.size)
                    : (model.recordedGuide?.completed == true && !model.isReplaying ? 0.82 : nil),
                onTapCleanShowcase: {
                    if model.reduceMotion { ui.cleanShowcase = false }
                    else { withAnimation(.easeOut(duration: 0.22)) { ui.cleanShowcase = false } }
                }
            )
            .ignoresSafeArea()

            // 1.5 Optional semi-transparent reference barista video overlay
            if let refURL = model.referenceVideoURL, !model.isReplaying, !ui.showingLook {
                ReferenceVideoOverlay(
                    url: refURL,
                    opacity: model.refVideoOpacity,
                    speed: model.refVideoSpeed,
                    startTime: model.refVideoStartTime,
                    scale: model.refVideoScale,
                    offsetX: model.refVideoOffsetX,
                    offsetY: model.refVideoOffsetY,
                    rotationDegrees: model.refVideoRotation,
                    clipToCup: model.refVideoClipToCup,
                    isPlaying: model.refVideoPlaying && !blocked
                )
                .ignoresSafeArea()
            }

            // 1.8 Replay trajectory overlay (color = pitcher height, width = flow)
            if model.isReplaying && model.showReplayPath && !ui.cleanShowcase {
                ReplayPathOverlay(
                    samples: model.replayPathSamples,
                    currentTime: model.replayTime,
                    showWholePath: model.showWholeReplayPath,
                    cupRotation: model.displayRotation,
                    liquidRadius: model.displayEngine?.currentLiquidRadius ?? LatteFluidEngine.emptyLiquidRadius
                )
                .ignoresSafeArea()
            }

            // 2. Animated on-cup tutorial trajectory & empty-cup handle rotation hint
            if !ui.cleanShowcase && !model.isReplaying && !ui.showingLook && !model.manualCupFull {
                if let guide = model.recordedGuide {
                    RecordedGuideOverlay(
                        guide: guide,
                        cupRotation: model.displayRotation,
                        liquidRadius: model.displayEngine?.currentLiquidRadius ?? LatteFluidEngine.emptyLiquidRadius,
                        liveLanding: model.liveGuideLanding,
                        stylusLift: model.manualFlowClosed ? 0 : max(model.manualPracticeFingerLift, model.recordedGuideStylusLift ? 36 : 0),
                        manualPractice: model.manualPracticeFingerLift > 0,
                        hasContact: model.hasPourFinger,
                        milkFlowing: model.manualMilkFlowing
                    )
                    .ignoresSafeArea()
                } else if model.activeLesson != nil {
                    PracticeTargetGuide(target: model.lessonCompleted ? nil : model.coachTarget,
                        route:model.coachNearRoute, finger:model.coachFingerTarget,
                        axis:FingerPourInput.onScreen(hydraulicAxis:LatteFluidEngine.fixedAxis(degrees:model.cupNozzleDegrees), rotation:model.cupRotation),
                        lead:{model.nozzleLead(liquidRadius:$0)}, verticalTrim:CGFloat(model.touchVerticalTrim), showFinger:!model.hasPourFinger,
                        rotation: model.displayRotation,
                        liquidRadius: model.displayEngine?.currentLiquidRadius ?? LatteFluidEngine.emptyLiquidRadius)
                    .ignoresSafeArea()
                } else {
                    CupOverlayGuides(
                        cue: model.currentStep?.cue,
                        showHandleHint: model.amount < 1.0 && model.activeLesson == nil,
                        cupRotation: model.cupRotation,
                        liquidRadius: model.displayEngine?.currentLiquidRadius ?? LatteFluidEngine.emptyLiquidRadius
                    )
                    .ignoresSafeArea()
                }
            }

            // 3. Watch pointer overlay (Watch mode only)
            if !model.isReplaying, model.inputTool == .wrist, let rel = model.wristCursor, !ui.cleanShowcase {
                GeometryReader { geo in
                    let minDim = min(geo.size.width, geo.size.height) * (geo.size.height >= geo.size.width ? 0.95 : 0.92)
                    let liqR = CGFloat(model.displayEngine?.currentLiquidRadius ?? LatteFluidEngine.emptyLiquidRadius)
                    let c = cos(model.cupRotation), s = sin(model.cupRotation)
                    let rx = CGFloat(rel.x * c - rel.y * s) * liqR
                    let ry = CGFloat(rel.x * s + rel.y * c) * liqR
                    Circle()
                        .stroke(model.wristDryPreview ? StudioTheme.amber : .white.opacity(0.9), style:StrokeStyle(lineWidth:0.9))
                        .shadow(color: .black.opacity(0.5), radius: 2)
                        .frame(width: 14, height: 14)
                        .position(x: geo.size.width * 0.5 + rx * minDim, y: geo.size.height * 0.5 + ry * minDim)
                }
                .ignoresSafeArea()
                .allowsHitTesting(false)
            }

            }
            .offset(y: ui.showingLook ? lookPreviewOffset(geometry.size) : 0)
            .allowsHitTesting(!ui.showingLook)

            if ui.showingLook {
                PracticeRegionMarker(identifier: "lookCupPreview", label: "当前作品外观预览，暂停倒奶")
                    .frame(width: geometry.size.width * lookPreviewScale(geometry.size),
                           height: geometry.size.width * lookPreviewScale(geometry.size))
                    .position(x: geometry.size.width / 2,
                              y: geometry.size.height / 2 + lookPreviewOffset(geometry.size))
                    .allowsHitTesting(false)
            }

            // 4. Apple-Native Frosted Glass Studio Chrome
            if !ui.cleanShowcase {
                VStack(spacing: 0) {
                    topBar
                        .padding(.horizontal, 20)
                        .padding(.top, 4)

                    if !ui.showingLook && model.recordedGuide == nil && model.activeLesson == nil {
                        craftStrip
                            .padding(.horizontal, 18)
                            .padding(.top, 10)
                    }

                    if !ui.showingLook {
                    if let guide = model.recordedGuide {
                        recordedGuideBanner(guide)
                            .padding(.horizontal, 18)
                            .padding(.top, 10)
                    } else if model.activeLesson != nil {
                        practiceCoach
                            .padding(.horizontal, 18)
                            .padding(.top, 10)
                    } else if model.inputTool == .touch && model.craftTool == .pour && model.activeLesson == nil && !model.isReplaying && model.amount < 0.01 {
                        Text(model.spreadMode == .still ? "定点出奶 · 奶沫沿手指经过的位置铺开" : (model.directionMode == .straight ? "按住杯面移动 · 转动杯柄可改变推奶方向" : "按住并移动 · 跟手握姿保持壶向，退壶不掉头"))
                            .font(.footnote).foregroundStyle(StudioTheme.secondaryText(effectiveScheme)).padding(.top, 9).allowsHitTesting(false)
                    }
                    }
                    Spacer(minLength: 0)

                    if ui.showingLook {
                        lookPanel
                            .frame(height: lookPanelHeight(geometry.size))
                            .padding(.horizontal, 12)
                            .padding(.bottom, 8)
                    } else {
                    if model.isReplaying {
                        replayControlBar
                            .padding(.horizontal, 18)
                            .padding(.bottom, 8)
                    } else if model.referenceVideoURL != nil && model.recordedGuide == nil && model.activeLesson == nil {
                        referenceVideoMiniBar
                            .padding(.horizontal, 18)
                            .padding(.bottom, 8)
                    }

                    // Bottom Apple Control-Center Dock:
                    // Left = Pure liquid-fill Height fader (NO ball knob) | Center = Frosted 4-action pill | Right = Pure liquid-fill Flow fader
                    let showGauges = model.inputTool == .touch && (model.showSideGauges || model.activeLesson != nil || model.recordedGuide != nil)
                    HStack(alignment: .bottom, spacing: 10) {
                        if showGauges {
                            ControlCenterHeightFader(
                                liveHeight: model.liveHeight,
                                baseHeight: model.baseHeight,
                                zoneLabel: model.heightZoneLabel,
                                isActive: model.heightControlActive,
                                isSliding: model.heightSlidingMode,
                                highlightPulse: model.currentStep?.cue == .highlightHeightControl,
                                onBegan: { model.heightFaderBegan() },
                                onSlide: { model.heightFaderSlid(to: $0) },
                                onEnded: { model.heightFaderEnded() },
                                onDoubleTap: { model.heightFaderDoubleTapped() },
                                targetHeight: model.recordedGuide.flatMap { $0.completed || $0.tool == .etch ? nil : $0.targetHeight } ?? model.coachTargetHeight
                            )
                        }

                        VStack(spacing: 10) {
                            if !model.notice.isEmpty {
                                Text(model.notice)
                                    .font(.system(size: 11.5, weight: .medium))
                                    .foregroundStyle(.primary)
                                    .multilineTextAlignment(.center)
                                    .lineLimit(2)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(.ultraThinMaterial, in: Capsule())
                                    .overlay(Capsule().strokeBorder(.white.opacity(0.18), lineWidth: 0.6))
                                    .accessibilityIdentifier("saveNotice")
                                    .allowsHitTesting(false)
                            }
                            if model.inputTool == .wrist {
                                WristPreparationHint(link: model.link, liveHeight: model.liveHeight, isActive: model.wristCursor != nil, isPouring: model.isPouring, dry: model.wristDryPreview)
                            }
                            bottomActionDock
                        }
                        .frame(maxWidth: .infinity)

                        if showGauges {
                            ControlCenterFlowFader(
                                flow: model.flowRate,
                                onChange: { model.userSetFlowRate($0) },
                                targetFlow: model.recordedGuide.flatMap { $0.completed || $0.tool == .etch ? nil : $0.targetFlow } ?? model.coachTargetFlow,
                                title: flowFaderTitle
                            )
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.bottom, 8)
                    }
                }
                .transition(.opacity)
            }
        }
        .background(StudioTheme.surface(effectiveScheme).ignoresSafeArea())
        }
        .foregroundStyle(.primary)
        .tint(StudioTheme.accent(effectiveScheme))
        .preferredColorScheme(model.appTheme.colorScheme)
        .background { hardwareKeyboardShortcuts }
        .statusBarHidden(ui.cleanShowcase)
        .persistentSystemOverlays(ui.cleanShowcase ? .hidden : .automatic)
        .onAppear { model.setActive(phase == .active) }
        .onChange(of: phase) { _, p in model.setActive(p == .active) }
        .onChange(of: blocked) { _, v in model.cover(v) }
        .sheet(item: $ui.sheet, content: sheetContent)
        .sheet(isPresented: $reviewingPractice) {
            if let lesson=model.activeLesson { PracticePhaseReview(lessonID:lesson.id,phase:max(0,model.coachPhaseNumber-1)) }
        }
        .sheet(item: $cupReview) { result in
            PracticeReviewView(title: result.title, reference: result.reference, actual: result.actual,
                               startIndex: result.startIndex, manual: result.manual, mixed: result.mixed,
                               whole: result.whole, skipped: result.skipped)
                .preferredColorScheme(model.appTheme.colorScheme)
        }
        .sheet(isPresented: $reviewingRecordedGuide) {
            if let info = model.recordedGuideReplayInfo {
                NavigationStack {
                    WorkPourReplay(workID: info.workID, title: info.title,
                                   excerpt: info.recording, startTime: info.startTime)
                        .toolbar { Button("返回跟练") { reviewingRecordedGuide = false } }
                }
                .preferredColorScheme(.dark).tint(StudioTheme.cream)
            }
        }
        .alert("重新倒一杯？", isPresented: $confirmReset) {
            Button("取消", role: .cancel) {}
            Button("重新倒一杯", role: .destructive) {
                // Finish the alert binding update before publishing a prefilled cup.
                DispatchQueue.main.async { model.newCup() }
            }
        } message: {
            Text(model.isRecordedGuideActive ? "回到本次练习的起点，保留当前跟练方式和已收藏的作品。" : "将换一杯新的饮品底，已收藏的作品会保留在作品架。")
        }
    }

    @ViewBuilder
    private func sheetContent(for kind: SheetKind) -> some View {
        switch kind {
        case .atlas:
            TutorialAtlasSheet(
                hasPourToKeep: model.hasPourToKeep,
                saveCurrentCup: { model.save() != nil },
                completedIDs: model.completedLessonIDs,
                onStartRecordedPractice: { (request: RecordedPracticeRequest) in
                    _ = model.startRecordedPractice(request)
                }
            )
        case .controls:
            ControlsSheet(model: model, link: model.link)
        case .shelf:
            ShelfView(model: model)
        }
    }

    // MARK: - Top Bar (Quiet Apple Glass Elegance)
    private var topBar: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: 8) {
                headerBrand
                Spacer(minLength: 0)
                headerActions
            }
            // Preserve the full brand and all six controls rather than squeeze
            // or truncate them on compact phones / larger accessibility text.
            VStack(alignment: .leading, spacing: 6) {
                headerBrand
                HStack(spacing: 0) {
                    Spacer(minLength: 0)
                    headerActions
                }
            }
        }
    }

    private var studioModeTitle: String {
        if model.activeLesson != nil { return "经典跟练" }
        if let guide = model.recordedGuide {
            if guide.completed { return "跟练完成" }
            if model.craftTool == .etch { return "雕花跟练" }
            return model.recordedGuideAutoControls ? "自动控高控流" : "手动控高控流"
        }
        if model.craftTool != .pour { return "\(model.craftTool.title) · 创作精修" }
        if !model.fillCupAsYouPour { return "固定液位 · 无限练" }
        return model.inputTool == .touch ? "自由拉花" : "腕控拉花"
    }

    private var flowFaderTitle: String {
        switch model.craftTool {
        case .pour: return "流量"
        case .cocoaDust, .cinnamonDust: return "浓度"
        default: return "粗细"
        }
    }

    private var headerBrand: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text("Sway")
                .font(.system(size: 24, weight: .semibold, design: .rounded))
                .foregroundStyle(.primary)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: true)
                .accessibilityIdentifier("swayTitle")

            // The hidden capacity label owns the width: 0 -> 90 cannot move
            // the title, mode, or controls, or change ViewThatFits' selection.
            Text("90 / 90 mL")
                .hidden()
                .accessibilityHidden(true)
                .overlay(alignment: .leading) {
                    Text((model.fillCupAsYouPour || model.recordedGuide != nil || model.activeLesson != nil) ? "\(Int(ceil(model.amount))) / 90 mL" : "\(Int(ceil(model.amount))) mL · 无限")
                        .accessibilityIdentifier("volume")
                }
                .font(.system(size: 11, weight: .medium, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: true)

            Text(studioModeTitle)
                .font(.system(size: 11, weight: .regular))
                .foregroundStyle(model.craftTool != .pour ? StudioTheme.accent(effectiveScheme) : .secondary)
                .lineLimit(1)
                .accessibilityIdentifier("headerMode")
        }
        .fixedSize(horizontal: true, vertical: true)
    }

    private var headerActions: some View {
        HStack(spacing: 7) {
            headerCircle("拉花学习", "book.pages", id: "tutorials",
                         active: model.activeLesson != nil || model.recordedGuide != nil) {
                ui.showingLook = false
                ui.sheet = .atlas
            }
            headerCircle("杯具与饮品外观", "paintpalette", id: "lookMenu", active: ui.showingLook) {
                // Cover synchronously so the opening tap cannot start a stroke.
                if !ui.showingLook { model.cover(true) }
                ui.showingLook.toggle()
            }
            .accessibilityValue(ui.showingLook ? "已展开" : "已收起")
            .accessibilityHint("打开底部外观面板，实时预览，保留当前作品")
            headerCircle("作品架", "square.stack.3d.up", id: "shelf") {
                ui.showingLook = false
                ui.sheet = .shelf
            }
            headerCircle("净屏欣赏", "eye.slash", id: "cleanMode") {
                ui.showingLook = false
                if model.reduceMotion { ui.cleanShowcase = true }
                else { withAnimation(.easeInOut(duration: 0.22)) { ui.cleanShowcase = true } }
            }
            headerCircle("腕控设置", "applewatch", id: "wristControls", active: model.inputTool == .wrist) {
                ui.showingLook = false
                ui.sheet = .controls
            }
            .accessibilityValue(model.inputTool == .wrist ? "当前腕控" : "当前触屏")
            .accessibilityHint("打开设置，选择控制方式；不会重新倒一杯")
            headerCircle("设置", "gearshape", id: "controls") {
                ui.showingLook = false
                ui.sheet = .controls
            }
        }
        .fixedSize(horizontal: true, vertical: true)
    }

    private func headerCircle(_ label: String, _ symbol: String, id: String,
                              active: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(active ? StudioTheme.activeFg(effectiveScheme) : .primary)
                .frame(width: 36, height: 36)
                .background {
                    if active { Circle().fill(StudioTheme.activeBg(effectiveScheme)) }
                    else { Circle().fill(.ultraThinMaterial) }
                }
                .overlay(Circle().strokeBorder(glassRim, lineWidth: 0.6))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityIdentifier(id)
    }

    // MARK: - Single-level look panel; only presentation changes, never cup physics
    private func lookPanelHeight(_ size: CGSize) -> CGFloat {
        size.height < 700 ? 270 : 290
    }
    // Use 20 pt of the spare header clearance for the drawer, not the cup.
    private var lookPreviewTop: CGFloat { 96 }
    private func lookPreviewScale(_ size: CGSize) -> CGFloat {
        let available = max(100, size.height - lookPanelHeight(size) - lookPreviewTop - 10)
        return min(0.91, available / max(1, size.width))
    }
    private func lookPreviewOffset(_ size: CGSize) -> CGFloat {
        let panelTop = size.height - lookPanelHeight(size) - 8
        return (lookPreviewTop + panelTop) / 2 - size.height / 2
    }
    private var lookPanel: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Text("外观与杯具").font(.subheadline.weight(.semibold))
                Spacer()
                Button("还原经典") {
                    model.drinkStyle = .coffee
                    model.roastLevel = .medium
                    model.cupStyle = .porcelain
                    model.appTheme = .dark
                }
                .foregroundStyle(.secondary).frame(height: 32)
                .accessibilityIdentifier("lookRestoreClassic")
                .accessibilityHint("恢复意式咖啡、中烘、白瓷和深色主题，不清空作品")
                Button("完成") { ui.showingLook = false }
                    .fontWeight(.semibold).padding(.horizontal, 16).frame(height: 30)
                    .background(StudioTheme.activeBg(effectiveScheme), in: Capsule())
                    .foregroundStyle(StudioTheme.activeFg(effectiveScheme))
                    .accessibilityIdentifier("lookDone")
            }
            .font(.system(size: 12, weight: .medium))
            .frame(height: 32)
            Spacer(minLength: 2)
            swatchTitle("饮品基底", value: model.drinkStyle.title)
                .padding(.bottom, 2)
            HStack(spacing: 0) {
                ForEach(LatteFluidEngine.DrinkStyle.allCases) { drink in
                    swatch(drink.title, short: ["咖啡", "抹茶", "摩卡", "焙茶", "香芋", "红茶"][drink.rawValue],
                           color: drinkColor(drink), selected: model.drinkStyle == drink, id: "lookDrink-\(drink.rawValue)") {
                        model.drinkStyle = drink
                    }
                }
            }
            .frame(height: 48)
            Spacer(minLength: 2)
            // Keep this slot even for other bases; roastLevel remains the coffee preference.
            lookSegments("烘焙") {
                ForEach(LatteFluidEngine.RoastLevel.allCases) { roast in
                    lookOption(roast.title, id: "lookRoast-\(roast.rawValue)",
                               selected: model.drinkStyle == .coffee && model.roastLevel == roast) {
                        guard model.drinkStyle == .coffee else { return }
                        model.roastLevel = roast
                    }
                }
            }
            .frame(height: 32)
            .disabled(model.drinkStyle != .coffee)
            .opacity(model.drinkStyle == .coffee ? 1 : 0.4)
            .padding(.vertical, 7)
            Spacer(minLength: 2)
            swatchTitle("杯具材质", value: model.cupStyle.title)
                .padding(.bottom, 2)
            HStack(spacing: 0) {
                ForEach(LatteFluidEngine.CupStyle.allCases) { cup in
                    swatch(cup.title, short: ["白瓷", "黑陶", "暖陶", "青瓷", "玻璃", "纸杯"][cup.rawValue],
                           color: rimColor(cup), selected: model.cupStyle == cup, id: "lookCup-\(cup.rawValue)", cup: true) {
                        model.cupStyle = cup
                    }
                }
            }
            .frame(height: 48)
            Spacer(minLength: 2)
            lookSegments("主题") {
                ForEach([AppTheme.dark, .light, .auto]) { theme in
                    lookOption(theme.title, id: "lookTheme-\(theme.rawValue)", selected: model.appTheme == theme) {
                        model.appTheme = theme
                    }
                }
            }
            .frame(height: 32)
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .padding(.horizontal, 15).padding(.vertical, 10)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(glassRim, lineWidth: 0.6))
        .background(PracticeRegionMarker(identifier: "lookPanel", label: "外观面板"))
    }

    private func drinkColor(_ drink: LatteFluidEngine.DrinkStyle) -> Color {
        switch drink {
        case .coffee:
            switch model.roastLevel {
            case .light: return Color(red: 0.79, green: 0.54, blue: 0.29)
            case .medium: return Color(red: 0.70, green: 0.40, blue: 0.16)
            case .dark: return Color(red: 0.46, green: 0.24, blue: 0.1)
            }
        case .matcha: return Color(red: 0.48, green: 0.60, blue: 0.22)
        case .mocha: return Color(red: 0.39, green: 0.20, blue: 0.12)
        case .hojicha: return Color(red: 0.62, green: 0.40, blue: 0.20)
        case .taro: return Color(red: 0.60, green: 0.40, blue: 0.70)
        case .chai: return Color(red: 0.76, green: 0.42, blue: 0.19)
        }
    }

    private func rimColor(_ cup: LatteFluidEngine.CupStyle) -> Color {
        switch cup {
        case .porcelain: return .white
        case .matteBlack: return Color(white: 0.16)
        case .warmClay: return Color(red: 0.83, green: 0.59, blue: 0.44)
        case .sageGreen: return Color(red: 0.56, green: 0.71, blue: 0.62)
        case .glass: return Color(red: 0.74, green: 0.85, blue: 0.94).opacity(0.8)
        case .paperCup: return Color(red: 0.91, green: 0.84, blue: 0.74)
        }
    }

    private func swatchTitle(_ title: String, value: String) -> some View {
        HStack {
            Text(title).foregroundStyle(.secondary)
            Spacer()
            Text(value).foregroundStyle(StudioTheme.accent(effectiveScheme))
        }.font(.system(size: 11, weight: .medium)).frame(height: 14)
    }

    private func swatch(_ title: String, short: String, color: Color, selected: Bool, id: String,
                        cup: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 1) {
                Circle().fill(color.gradient)
                    .overlay(Circle().strokeBorder(Color.primary.opacity(0.17), lineWidth: 0.8))
                    .overlay { if cup { Circle().fill(drinkColor(model.drinkStyle).gradient).padding(5) } }
                    .frame(width: 28, height: 28).padding(3)
                    .overlay(Circle().strokeBorder(selected ? StudioTheme.accent(effectiveScheme) : Color.clear, lineWidth: 1.8))
                Text(short).font(.system(size: 10, weight: selected ? .semibold : .regular))
                    .foregroundStyle(selected ? .primary : .secondary).lineLimit(1)
            }
            .frame(maxWidth: .infinity, minHeight: 48).contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityLabel(title).accessibilityIdentifier(id)
        .accessibilityValue(selected ? "已选" : "未选").accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func lookSegments<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        HStack(spacing: 12) {
            Text(title).font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary)
            HStack(spacing: 0, content: content).padding(2)
                .background(StudioTheme.pillFill(effectiveScheme), in: Capsule())
        }
    }

    private func lookOption(_ title: String, id: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.system(size: 12, weight: .medium)).lineLimit(1)
                .frame(maxWidth: .infinity, minHeight: 28)
                .foregroundStyle(selected ? StudioTheme.activeFg(effectiveScheme) : .primary)
                .background(selected ? StudioTheme.activeBg(effectiveScheme) : Color.clear, in: Capsule())
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityIdentifier(id)
        .accessibilityValue(selected ? "已选" : "未选").accessibilityAddTraits(selected ? .isSelected : [])
    }

    // MARK: - Upper Craft Segmented Capsule
    private var craftStrip: some View {
        HStack(spacing: 5) {
            directionPill

            craftPill(
                icon: "circle.dashed",
                title: "扩散 · \(model.spreadMode.title)",
                active: false,
                id: "spreadMode"
            ) { model.cycleSpread() }

            Menu {
                Section("自由拉花") {
                    toolMenuButton(.pour)
                }
                Section("雕花与塑形") {
                    toolMenuButton(.etch)
                    toolMenuButton(.etchFoam)
                    toolMenuButton(.etchCrema)
                    toolMenuButton(.spoon)
                }
                Section("酱料与撒粉") {
                    toolMenuButton(.chocolateSauce)
                    toolMenuButton(.caramelSauce)
                    toolMenuButton(.cocoaDust)
                    toolMenuButton(.cinnamonDust)
                }
            } label: {
                craftLabel(
                    icon: model.craftTool.icon,
                    title: model.craftTool.shortTitle,
                    active: model.craftTool != .pour
                )
            }
            .accessibilityIdentifier("craftTool")

        }
        .padding(3.5)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(glassRim, lineWidth: 0.6))
    }

    private func toolMenuButton(_ tool: LatteFluidEngine.CraftTool) -> some View {
        Button {
            model.selectCraftTool(tool)
        } label: {
            if model.craftTool == tool {
                Label("\(tool.title)（当前）", systemImage: "checkmark")
            } else {
                Label(tool.title, systemImage: tool.icon)
            }
        }
    }

    // MARK: - Interactive Replay Floating Bar (Play/Pause, Frame Step, Scrub, Speed, Path Overlay)
    private var replayControlBar: some View {
        VStack(spacing: 6) {
            HStack(spacing: 8) {
                Button { model.toggleReplayPause() } label: {
                    Image(systemName: model.replayPaused ? "play.fill" : "pause.fill")
                        .font(.system(size: 12, weight: .semibold))
                        .frame(width: 28, height: 28)
                        .background(Circle().fill(StudioTheme.pillFill(effectiveScheme)))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(model.replayPaused ? "继续回放" : "暂停回放")
                .accessibilityIdentifier("replayPauseToggle")

                Button { model.stepReplay(deltaSeconds: -0.1) } label: {
                    Image(systemName: "backward.frame.fill")
                        .font(.system(size: 11, weight: .medium))
                        .frame(width: 26, height: 26)
                        .background(Circle().fill(StudioTheme.pillFill(effectiveScheme)))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("后退一帧")

                Button { model.stepReplay(deltaSeconds: 0.1) } label: {
                    Image(systemName: "forward.frame.fill")
                        .font(.system(size: 11, weight: .medium))
                        .frame(width: 26, height: 26)
                        .background(Circle().fill(StudioTheme.pillFill(effectiveScheme)))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("前进一帧")

                Slider(
                    value: Binding(
                        get: { model.replayProgress },
                        set: { model.seekReplay(toProgress: $0) }
                    ),
                    in: 0...1
                )
                .tint(StudioTheme.amber)

                Button {
                    model.replaySpeed = model.replaySpeed >= 0.9 ? 0.5 : (model.replaySpeed >= 0.4 ? 0.25 : 1.0)
                } label: {
                    Text(model.replaySpeed >= 0.9 ? "1×" : (model.replaySpeed >= 0.4 ? "½×" : "¼×"))
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .padding(.horizontal, 8)
                        .frame(height: 26)
                        .background(Capsule().fill(StudioTheme.pillFill(effectiveScheme)))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("replaySpeedCycle")

                Button { model.showReplayPath.toggle() } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "point.topleft.down.to.point.bottomright.curvepath")
                            .font(.system(size: 10.5, weight: .medium))
                        Text("轨迹")
                            .font(.system(size: 11, weight: .medium))
                    }
                    .foregroundStyle(model.showReplayPath ? StudioTheme.activeFg(effectiveScheme) : .primary)
                    .padding(.horizontal, 8)
                    .frame(height: 26)
                    .background(Capsule().fill(model.showReplayPath ? StudioTheme.activeBg(effectiveScheme) : StudioTheme.pillFill(effectiveScheme)))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("replayPathToggle")
            }
            if model.showReplayPath {
                HStack(spacing: 8) {
                    Text("颜色=壶高（金低→青高）· 线宽=流量")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(StudioTheme.secondaryText(effectiveScheme))
                    Spacer(minLength: 4)
                    Button { model.showWholeReplayPath.toggle() } label: {
                        Text(model.showWholeReplayPath ? "显示整杯" : "随进度显")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(StudioTheme.amber)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(glassRim, lineWidth: 0.6))
    }

    // MARK: - Reference Video Compact Floating Strip
    private var referenceVideoMiniBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "film.stack")
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(StudioTheme.amber)
            Text("参考视频")
                .font(.system(size: 11.5, weight: .medium))
            Button { model.refVideoPlaying.toggle() } label: {
                Image(systemName: model.refVideoPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 11, weight: .semibold))
                    .frame(width: 26, height: 26)
                    .background(Circle().fill(StudioTheme.pillFill(effectiveScheme)))
            }
            .buttonStyle(.plain)
            Slider(value: $model.refVideoOpacity, in: 0.08...0.85)
                .frame(maxWidth: 96)
                .tint(StudioTheme.amber)
            Button { ui.sheet = .controls } label: {
                Text("微调")
                    .font(.system(size: 11, weight: .medium))
                    .padding(.horizontal, 8)
                    .frame(height: 26)
                    .background(Capsule().fill(StudioTheme.pillFill(effectiveScheme)))
            }
            .buttonStyle(.plain)
            Button { model.clearReferenceVideo() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10.5, weight: .semibold))
                    .frame(width: 24, height: 24)
                    .background(Circle().fill(StudioTheme.pillFill(effectiveScheme)))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("移除参考视频")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(glassRim, lineWidth: 0.6))
    }

    // MARK: - Hardware Keyboard Shortcuts (Bluetooth Keyboard / iPad Support)
    private var hardwareKeyboardShortcuts: some View {
        Group {
            Button("") { if model.isReplaying { model.toggleReplayPause() } else if model.canReplay { model.toggleReplay() } }
                .keyboardShortcut(.space, modifiers: [])
            Button("") { model.newCup() }.keyboardShortcut("l", modifiers: [])
            Button("") { model.cycleJugSide() }.keyboardShortcut("v", modifiers: [])
            Button("") { model.userSetFlowRate(model.flowRate - 0.05) }.keyboardShortcut("[", modifiers: [])
            Button("") { model.userSetFlowRate(model.flowRate + 0.05) }.keyboardShortcut("]", modifiers: [])
            Button("") { if model.isReplaying { model.stepReplay(deltaSeconds: -0.1) } }.keyboardShortcut(",", modifiers: [])
            Button("") { if model.isReplaying { model.stepReplay(deltaSeconds: 0.1) } }.keyboardShortcut(".", modifiers: [])
            Button("") {
                if ui.cleanShowcase { ui.cleanShowcase = false }
                else if model.isReplaying { model.stopReplay() }
            }.keyboardShortcut(.escape, modifiers: [])
            ForEach(1...9, id: \.self) { n in
                Button("") { model.userSetFlowRate(Double(n) / 10.0) }
                    .keyboardShortcut(KeyEquivalent(Character("\(n)")), modifiers: [])
            }
            Button("") { model.userSetFlowRate(1.0) }.keyboardShortcut("0", modifiers: [])
        }
        .frame(width: 0, height: 0)
        .opacity(0)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var directionPill: some View {
        let fixed = model.directionMode == .straight
        let degrees = model.directionDegrees
        let still = model.spreadMode == .still
        let label = still ? "定点落奶" : "\(fixed ? "随杯" : "跟手") \(Int(degrees.rounded()) % 360)°"
        return craftLabel(icon: still ? "scope" : "chevron.up", title: label, active: false,
                          rotation: !still ? .degrees(degrees + (fixed ? Double(model.cupRotation) * 180 / .pi : 0)) : .zero)
            .contentShape(Capsule())
            .gesture(DragGesture(minimumDistance: 4, coordinateSpace: .global)
                .updating($adjustingDirection) { _, active, _ in active = true }
                .onChanged { drag in
                    let start = dragStartDegrees ?? model.directionDegrees
                    dragStartDegrees = start
                    let raw = start + Double(drag.translation.width) * 2
                    model.directionDegrees = raw - floor(raw / 360) * 360
                }
                .onEnded { _ in dragStartDegrees = nil }
                .exclusively(before: TapGesture().onEnded { model.toggleDirection() }))
            .onChange(of: adjustingDirection) { _, active in
                if !active { dragStartDegrees = nil }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel("出奶方向")
            .accessibilityValue(still ? "定点落奶，不向前推" : "\(fixed ? "随杯" : "跟手握姿")，\(Int(degrees.rounded()) % 360)度")
            .accessibilityHint(still ? "当前只在指下出奶；角度设置在退出定点后生效" : "左右拖动调整壶向；轻点切换跟手或随杯。跟手时退壶不掉头")
            .accessibilityAction { model.toggleDirection() }
            .accessibilityAdjustableAction { change in
                model.directionDegrees = (degrees + (change == .increment ? 5 : -5) + 360)
                    .truncatingRemainder(dividingBy: 360)
            }
            .accessibilityIdentifier("dirMode")
    }

    private func craftLabel(icon: String, title: String, active: Bool, rotation: Angle = .zero) -> some View {
        HStack(spacing: 4.5) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .medium))
                .rotationEffect(rotation)
            Text(title)
                .font(.system(size: 11.5, weight: .medium))
        }
        .foregroundStyle(active ? StudioTheme.activeFg(effectiveScheme) : .primary.opacity(0.92))
        .padding(.horizontal, 11)
        .frame(height: 29)
        .background(Capsule().fill(active ? StudioTheme.activeBg(effectiveScheme) : StudioTheme.pillFill(effectiveScheme)))
    }

    private func craftPill(icon: String, title: String, active: Bool, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { craftLabel(icon: icon, title: title, active: active) }
            .buttonStyle(.plain)
            .accessibilityIdentifier(id)
    }

    // MARK: - Main-Screen Compact Recorded Practice Guide Banner (sits cleanly above the cup rim)
    private func practiceHint(_ guide: RecordedGuideDisplay) -> String {
        guard !model.recordedGuideAutoControls, guide.tool == .pour else { return guide.hint }
        if model.inputTool == .wrist { return "当前腕控 · 点「实操」切换到触屏" }
        if model.manualFlowClosed { return "流量为 0 · 向上滑动右侧流量条" }
        if guide.readyToLift { return guide.hint }
        let parts = guide.hint.components(separatedBy: " · ")
        if model.hasPourFinger {
            guard model.manualMilkFlowing else { return "已按下 · 保持接触" }
            if model.isFusionPractice && model.liveHeight >= 0.72 && guide.targetHeight >= 0.72,
               let target = guide.targetPoint, let landing = model.liveGuideLanding, simd_distance(target, landing) <= 0.13 {
                return "出奶中 · 高壶不显白，沿金线走"
            }
            return "出奶中 · " + (parts.last ?? guide.hint)
        }
        guard guide.targetPoint != nil else { return guide.hint }
        let phase = parts.dropLast().first.map { $0 + " · " } ?? ""
        return phase + "按住下方空圈，沿金线移动"
    }

    private func recordedGuideBanner(_ guide: RecordedGuideDisplay) -> some View {
        let fullEarly = model.manualCupFull && !guide.completed
        let tint = StudioTheme.accent(effectiveScheme)
        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 5) {
                Text(guide.title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1).minimumScaleFactor(0.72)
                    .accessibilityIdentifier("recordedPracticeTitle")
                Text(guide.completed ? "跟练完成" : "第\(guide.stroke + 1)笔 / 共\(guide.strokeCount)笔")
                    .font(.caption.monospacedDigit().weight(.medium))
                    .foregroundStyle(tint)
                    .lineLimit(1).fixedSize(horizontal: true, vertical: false)
                    .accessibilityIdentifier("recordedPracticeProgress")
                Spacer(minLength: 0)
                guidePillButton(symbol: "chevron.left", label: "上一笔", id: "recordedGuidePrev",
                                enabled: guide.stroke > 0 || guide.completed) { model.stepRecordedGuide(delta: -1) }
                guidePillButton(symbol: "chevron.right", label: "下一笔", id: "recordedGuideNext",
                                enabled: guide.stroke + 1 < guide.strokeCount) { model.stepRecordedGuide(delta: 1) }
                Button { reviewingRecordedGuide = true } label: {
                    Label("示范", systemImage: "play.fill").font(.caption.weight(.semibold))
                        .lineLimit(1).fixedSize().foregroundStyle(tint)
                        .padding(.horizontal, 8).frame(height: 29)
                        .background(StudioTheme.pillFill(effectiveScheme), in: Capsule())
                }
                .buttonStyle(.plain).accessibilityIdentifier("recordedGuideReplay")
                guidePillButton(symbol: "xmark", label: "退出跟练", id: "recordedGuideExit", enabled: true) {
                    model.exitRecordedPractice()
                }
            }
            HStack(spacing: 8) {
                if guide.completed || fullEarly {
                    Text(guide.completed ? "对照示范，查看壶高和流量" : "杯已满 · 可撤销或复盘")
                        .font(.caption).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.75)
                        .accessibilityIdentifier("recordedPracticeHint")
                } else {
                    HStack(spacing: 0) {
                        practiceModeButton(true, title: "领航")
                        practiceModeButton(false, title: "实操")
                    }
                    .padding(2).background(StudioTheme.pillFill(effectiveScheme), in: Capsule())
                    .disabled(model.isReplaying)
                    Text(practiceHint(guide))
                        .font(.caption).lineLimit(2).minimumScaleFactor(0.8)
                        .foregroundStyle(model.manualMilkFlowing || model.manualFlowClosed ? tint : StudioTheme.secondaryText(effectiveScheme))
                        .accessibilityIdentifier("recordedPracticeHint")
                }
                Spacer(minLength: 0)
                if model.practiceReviewAvailable {
                    Button { cupReview = model.practiceReview() } label: {
                        Label("复盘", systemImage: "rectangle.split.2x1")
                            .font(.caption.weight(.semibold)).lineLimit(1).fixedSize()
                            .foregroundStyle(StudioTheme.activeFg(effectiveScheme))
                            .padding(.horizontal, 9).frame(height: 30)
                            .background(StudioTheme.activeBg(effectiveScheme), in: Capsule())
                    }
                    .buttonStyle(.plain).accessibilityIdentifier("practiceReview")
                    .disabled(model.isReplaying || model.isPouring)
                }
            }
            GeometryReader { bar in
                ZStack(alignment: .leading) {
                    Capsule().fill(StudioTheme.pillFill(effectiveScheme))
                    Capsule().fill(tint).frame(width: bar.size.width * CGFloat(min(1, max(0, guide.progress))))
                }
            }
            .frame(height: 2)
        }
        .padding(.horizontal, 11).padding(.vertical, 7)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(glassRim, lineWidth: 0.6))
        .background(PracticeRegionMarker(identifier: "recordedGuideBanner", label: "主界面跟练提示栏"))
    }

    private func practiceModeButton(_ automatic: Bool, title: String) -> some View {
        let selected = model.recordedGuideAutoControls == automatic
        return Button { model.setPracticeGuidance(automatic) } label: {
            Text(title).font(.caption.weight(.semibold)).frame(width: 44, height: 28)
                .foregroundStyle(selected ? StudioTheme.activeFg(effectiveScheme) : .primary)
                .background(selected ? StudioTheme.activeBg(effectiveScheme) : Color.clear, in: Capsule())
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(automatic ? "practiceGuided" : "practiceManual")
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityHint(automatic ? "跟随金圈，示范自动控制壶高和流量" : "自己调左右滑条，按实际落点和时长倒奶")
    }

    private func guidePillButton(symbol: String, label: String, id: String, enabled: Bool,
                                 action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.primary)
                .frame(width: 29, height: 29)
                .background(StudioTheme.pillFill(effectiveScheme), in: Circle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.34)
        .accessibilityLabel(label)
        .accessibilityIdentifier(id)
    }

    private var practiceCoach: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing:6) {
                ScrollView(.horizontal) {
                    Text(model.lessonCompleted ? "动作完成 · \(model.coachPhaseCount)/\(model.coachPhaseCount)" : "\(model.coachPhaseNumber)/\(model.coachPhaseCount) · \(model.coachPhaseTitle)")
                        .font(.subheadline.weight(.semibold)).fixedSize(horizontal:true,vertical:true)
                        .accessibilityIdentifier("practicePhaseHeader")
                }
                if model.coachPhaseCount > 1 {
                    guidePillButton(symbol: "chevron.left", label: "上一段", id: "practicePrevPhase",
                                    enabled: model.coachPhaseNumber > 1) {
                        model.previousLessonStep()
                    }
                    guidePillButton(symbol: "chevron.right", label: "下一段", id: "practiceNextPhase",
                                    enabled: model.coachPhaseNumber < model.coachPhaseCount) {
                        model.nextLessonStep()
                    }
                }
                Button { reviewingPractice=true } label: { Label("看本段",systemImage:"play.circle").font(.caption.weight(.semibold)).padding(.horizontal,8).frame(minHeight:34) }
                    .buttonStyle(.plain).foregroundStyle(StudioTheme.amber).accessibilityIdentifier("reviewPracticePhase")
                guidePillButton(symbol: "arrow.counterclockwise", label: "重试", id: "practiceRetry", enabled: true) {
                    model.restartLesson()
                }
                guidePillButton(symbol: "xmark", label: "退出练习", id: "tutorialExit", enabled: true) {
                    model.exitLesson()
                }
            }
            Text(model.lessonCompleted ? "动作走完了，可以回放检查杯面。" : model.coachHint)
                .font(.caption)
                .foregroundStyle(StudioTheme.cream)
                .lineLimit(2)
                .accessibilityIdentifier("tutorialInstruction")
            ScrollView(.horizontal) {
                Text("目标壶高 \(practicePercent(model.coachTargetHeight)) · 目标流量 \(practicePercent(model.coachTargetFlow))")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(StudioTheme.muted)
                    .fixedSize(horizontal: true, vertical: true)
            }
            .frame(height: min(24, UIFont.preferredFont(forTextStyle: .caption2).lineHeight))
            ProgressView(value: min(1, max(0, model.stepProgress)))
                .accessibilityValue("\(model.coachPhaseNumber)，\(Int(model.stepProgress * 100))%，\(Int(ceil(model.amount)))毫升")
                .accessibilityIdentifier("practiceProgress")
                .accessibilityLabel("当前动作进度")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .scrollIndicators(.hidden)
        .background(StudioTheme.glass, in: RoundedRectangle(cornerRadius: 12))
    }

    private func practicePercent(_ value: Double?) -> String {
        guard let value, value.isFinite else { return "—" }
        return "\(Int((min(1, max(0, value)) * 100).rounded()))%"
    }

    // MARK: - Bottom Frosted 4-Action Dock
    private var bottomActionDock: some View {
        HStack(spacing: 7) {
            dockBtn("撤销", "arrow.uturn.backward", id: "undo", enabled: model.canUndo && !model.isReplaying) {
                model.undo()
            }
            dockBtn("重倒", "arrow.counterclockwise", id: "newCup", enabled: true) {
                if model.amount > 1 { confirmReset = true } else { model.newCup() }
            }
            dockBtn(model.isReplaying ? "停止" : "回放",
                    model.isReplaying ? "stop.fill" : "play.fill",
                    id: "replayCup",
                    enabled: model.canReplay || model.isReplaying) {
                model.toggleReplay()
            }
            Button { _ = model.save() } label: {
                VStack(spacing: 2.5) {
                    Image(systemName: model.notice == "已收藏到作品架" ? "checkmark" : "bookmark.fill")
                        .font(.system(size: 13.5, weight: .semibold))
                    Text(model.notice == "已收藏到作品架" ? "已存" : "收藏")
                        .font(.system(size: 9.5, weight: .medium))
                }
                .foregroundStyle(model.canSaveCurrentCup ? StudioTheme.activeFg(effectiveScheme) : .secondary)
                .frame(width: 46, height: 46)
                .background(Circle().fill(model.canSaveCurrentCup ? StudioTheme.activeBg(effectiveScheme) : StudioTheme.pillFill(effectiveScheme)))
            }
            .buttonStyle(.plain)
            .disabled(!model.canSaveCurrentCup || model.isReplaying)
            .opacity(model.canSaveCurrentCup && !model.isReplaying ? 1.0 : 0.40)
            .accessibilityLabel("收藏这杯")
            .accessibilityIdentifier("saveCup")
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(glassRim, lineWidth: 0.6))
    }

    private func dockBtn(_ label: String, _ symbol: String, id: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 2.5) {
                Image(systemName: symbol)
                    .font(.system(size: 13.5, weight: .medium))
                Text(label)
                    .font(.system(size: 9.5, weight: .medium))
            }
            .foregroundStyle(.primary.opacity(0.92))
            .frame(width: 44, height: 46)
            .background(Circle().fill(StudioTheme.pillFill(effectiveScheme)))
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1.0 : 0.34)
        .accessibilityLabel(label)
        .accessibilityIdentifier(id)
    }

    private func glassIconBtn(_ label: String, _ symbol: String, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 14.5, weight: .medium))
                .foregroundStyle(.primary)
                .frame(width: 36, height: 36)
                .background(.ultraThinMaterial, in: Circle())
                .overlay(Circle().strokeBorder(glassRim, lineWidth: 0.6))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityIdentifier(id)
    }

    private var glassRim: LinearGradient {
        effectiveScheme == .light
            ? LinearGradient(colors: [.black.opacity(0.14), .black.opacity(0.04)], startPoint: .top, endPoint: .bottom)
            : LinearGradient(colors: [.white.opacity(0.26), .white.opacity(0.06)], startPoint: .top, endPoint: .bottom)
    }
}

private struct PitcherShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let w = rect.width, h = rect.height
        p.move(to: CGPoint(x: w * 0.10, y: h * 0.24))
        p.addLine(to: CGPoint(x: w * 0.28, y: h * 0.16))
        p.addLine(to: CGPoint(x: w * 0.72, y: h * 0.16))
        p.addLine(to: CGPoint(x: w * 0.78, y: h * 0.86))
        p.addQuadCurve(to: CGPoint(x: w * 0.22, y: h * 0.86), control: CGPoint(x: w * 0.50, y: h * 0.94))
        p.addLine(to: CGPoint(x: w * 0.24, y: h * 0.34))
        p.closeSubpath()
        p.move(to: CGPoint(x: w * 0.73, y: h * 0.28))
        p.addCurve(to: CGPoint(x: w * 0.76, y: h * 0.70),
                   control1: CGPoint(x: w * 0.98, y: h * 0.26),
                   control2: CGPoint(x: w * 0.98, y: h * 0.72))
        return p
    }
}

// MARK: - Apple Control-Center-Style Pure Liquid-Fill Pitcher Height Fader (ZERO Round Knob, ZERO Overflow!)
private struct ControlCenterHeightFader: View {
    let liveHeight: Double
    let baseHeight: Double
    let zoneLabel: String
    let isActive: Bool
    let isSliding: Bool
    let highlightPulse: Bool
    let onBegan: () -> Void
    let onSlide: (Double) -> Void
    let onEnded: () -> Void
    let onDoubleTap: () -> Void
    var trackHeight: CGFloat = 144
    var compact = false
    var targetHeight: Double? = nil
    @Environment(\.colorScheme) private var colorScheme

    private let width: CGFloat = 54
    private var height: CGFloat { trackHeight }
    private let corner: CGFloat = 18

    var body: some View {
        let clamped = min(1.0, max(0.0, liveHeight))
        let fillHeight = height * CGFloat(clamped)
        let iconDark = clamped > 0.20
        let isLight = colorScheme == .light
        let fillColors: [Color] = isLight
            ? ((isActive || clamped > 0.72)
                ? [StudioTheme.lightAmber.opacity(0.92), StudioTheme.lightAmber.opacity(0.75)]
                : [StudioTheme.lightInk.opacity(0.84), StudioTheme.lightInk.opacity(0.70)])
            : ((isActive || clamped > 0.72)
                ? [StudioTheme.amber.opacity(0.92), StudioTheme.cream.opacity(0.86)]
                : [StudioTheme.cream.opacity(0.90), StudioTheme.cream.opacity(0.76)])
        let iconColor: Color = isLight
            ? (iconDark ? StudioTheme.cream : StudioTheme.lightInk.opacity(0.82))
            : (iconDark ? StudioTheme.slate.opacity(0.85) : .white.opacity(0.82))
        let trackStroke: Color = highlightPulse
            ? StudioTheme.accent(colorScheme)
            : (isActive ? StudioTheme.accent(colorScheme).opacity(0.85) : (isLight ? .black.opacity(0.14) : .white.opacity(0.18)))

        VStack(spacing: 5) {
            if !compact {
                Text(isSliding ? "滑控中" : zoneLabel)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(isActive || clamped > 0.72 ? StudioTheme.accent(colorScheme) : .secondary)
            }

            ZStack {
                ZStack(alignment: .bottom) {
                    RoundedRectangle(cornerRadius: corner, style: .continuous)
                        .fill(.ultraThinMaterial)

                    // Pure smooth flat-topped Control Center fill bar (no round knob!)
                    Rectangle()
                        .fill(
                            LinearGradient(
                                colors: fillColors,
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(height: fillHeight)

                    // Subtle top meniscus highlight hairline when partially filled
                    if clamped > 0.02 && clamped < 0.98 {
                        Rectangle()
                            .fill(.white.opacity(0.55))
                            .frame(height: 1)
                            .offset(y: -fillHeight)
                    }

                    // Quiet subtle zone markers on the glass track
                    Rectangle().fill(isLight ? (clamped > 0.72 ? .white.opacity(0.26) : .black.opacity(0.16)) : (clamped > 0.72 ? StudioTheme.slate.opacity(0.22) : .white.opacity(0.18)))
                        .frame(width: 18, height: 0.7)
                        .offset(y: -height * 0.72)
                    Rectangle().fill(isLight ? (clamped > 0.28 ? .white.opacity(0.26) : .black.opacity(0.16)) : (clamped > 0.28 ? StudioTheme.slate.opacity(0.22) : .white.opacity(0.18)))
                        .frame(width: 18, height: 0.7)
                        .offset(y: -height * 0.28)

                    if let target = targetHeight {
                        let t = min(1.0, max(0.0, target))
                        Capsule()
                            .fill(StudioTheme.amber)
                            .frame(width: width - 10, height: 2.5)
                            .shadow(color: .black.opacity(0.45), radius: 1.5)
                            .offset(y: -height * CGFloat(t))
                    }

                    // Anchored Apple-style bottom icon (adapts contrast cleanly inside the fill!)
                    PitcherShape()
                        .stroke(iconColor,
                                style: StrokeStyle(lineWidth: 1.7, lineCap: .round, lineJoin: .round))
                        .frame(width: 19, height: 18)
                        .rotationEffect(.degrees(-5 - clamped * 12))
                        .padding(.bottom, 13)
                }
                .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
                .allowsHitTesting(false)

                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .strokeBorder(
                        trackStroke,
                        lineWidth: highlightPulse ? 2.0 : (isActive ? 1.4 : 0.6)
                    )
                    .allowsHitTesting(false)

                UnifiedHeightPad(
                    valueLabel: "\(Int(round(clamped * 100)))%",
                    onBegan: onBegan,
                    onSlide: onSlide,
                    onEnded: onEnded,
                    onDoubleTap: onDoubleTap
                )
            }
            .frame(width: width, height: height)

            Text("壶高 \(Int(round(clamped * 100)))%")
                .font(compact ? .caption2.monospacedDigit() : .system(size: 10.5, weight: .medium, design: .monospaced))
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("heightReadout")
        }
    }
}

// MARK: - Apple Control-Center-Style Pure Liquid-Fill Flow Fader (ZERO Round Knob, ZERO Overflow!)
private struct ControlCenterFlowFader: View {
    let flow: Double
    let onChange: (Double) -> Void
    var trackHeight: CGFloat = 144
    var compact = false
    var targetFlow: Double? = nil
    var title: String = "流量"
    @Environment(\.colorScheme) private var colorScheme

    private let width: CGFloat = 52
    private var height: CGFloat { trackHeight }
    private let corner: CGFloat = 18

    var body: some View {
        let norm = max(0, min(1, flow))
        let fillHeight = height * CGFloat(norm)
        let iconDark = norm > 0.20
        let isLight = colorScheme == .light
        let fillColor: Color = isLight ? StudioTheme.lightInk.opacity(0.82) : Color.white.opacity(0.88)
        let iconColor: Color = isLight
            ? (iconDark ? StudioTheme.cream : StudioTheme.lightInk.opacity(0.82))
            : (iconDark ? StudioTheme.slate.opacity(0.85) : .white.opacity(0.82))

        VStack(spacing: 5) {
            if !compact {
                Text(title)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
            }

            ZStack {
                ZStack(alignment: .bottom) {
                    RoundedRectangle(cornerRadius: corner, style: .continuous)
                        .fill(.ultraThinMaterial)

                    Rectangle()
                        .fill(fillColor)
                        .frame(height: fillHeight)

                    if norm > 0.02 && norm < 0.98 {
                        Rectangle()
                            .fill(.white.opacity(0.60))
                            .frame(height: 1)
                            .offset(y: -fillHeight)
                    }

                    if let target = targetFlow {
                        let t = min(1.0, max(0.0, target))
                        Capsule()
                            .fill(StudioTheme.amber)
                            .frame(width: width - 10, height: 2.5)
                            .shadow(color: .black.opacity(0.45), radius: 1.5)
                            .offset(y: -height * CGFloat(t))
                    }

                    Image(systemName: "drop.fill")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(iconColor)
                        .padding(.bottom, 13)
                }
                .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
                .allowsHitTesting(false)

                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .strokeBorder(isLight ? .black.opacity(0.14) : .white.opacity(0.18), lineWidth: 0.6)
                    .allowsHitTesting(false)

                MultiTouchVerticalSlider(
                    minVal: 0,
                    maxVal: 1.0,
                    accessibilityId: compact ? "flowFader" : "flowSlider",
                    accessibilityTitle: title,
                    valueLabel: "\(Int(round(flow * 100)))%",
                    onChange: onChange
                )
            }
            .frame(width: width, height: height)

            Text(compact ? "\(title) \(Int(round(flow * 100)))%" : (title == "粗细" ? "粗细 \(Int(round(flow * 100)))%" : "\(Int(round(flow * 100)))%"))
                .font(compact ? .caption2.monospacedDigit() : .system(size: 10.5, weight: .medium, design: .monospaced))
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("flowReadout")
        }
    }
}

private enum PracticeCupProjection {
    static func targetPoint(_ target: SIMD2<Float>, rotation: Float,
                            liquidRadius: Float, size: CGSize) -> CGPoint {
        // Same stage scale, liquid radius and cup rotation as LatteMetalView.
        // coachTarget is the real milk contact, so never add the finger lead offset.
        let scale: CGFloat = size.height >= size.width ? 0.95 : 0.92
        let radius = CGFloat(liquidRadius) * min(size.width, size.height) * scale
        let c = cos(rotation), s = sin(rotation)
        return CGPoint(x: size.width * 0.5 + CGFloat(target.x * c - target.y * s) * radius,
                       y: size.height * 0.5 + CGFloat(target.x * s + target.y * c) * radius)
    }
}

private struct PracticeTargetGuide: View {
    let target: SIMD2<Float>?
    let route: [SIMD2<Float>]
    let finger: SIMD2<Float>?
    let axis: SIMD2<Float>
    let lead: (Float)->Float
    let verticalTrim: CGFloat
    let showFinger: Bool
    let rotation: Float
    let liquidRadius: Float

    var body: some View {
        GeometryReader { geo in
            if let target, target.x.isFinite, target.y.isFinite {
                let point = PracticeCupProjection.targetPoint(target, rotation: rotation,
                    liquidRadius: liquidRadius, size: geo.size)
                Canvas { context, size in
                    var path=Path(); for (idx,p) in route.enumerated() {
                        let screen=PracticeCupProjection.targetPoint(p,rotation:rotation,liquidRadius:liquidRadius,size:size)
                        if idx==0 {path.move(to:screen)} else {path.addLine(to:screen)}
                    }
                    context.drawLayer { layer in
                        layer.addFilter(.shadow(color: Color(red: 0.10, green: 0.05, blue: 0.02).opacity(0.48), radius: 1.2, x: 0, y: 0.5))
                        layer.stroke(path, with: .color(Color(red: 1.0, green: 0.84, blue: 0.28).opacity(0.92)), style: StrokeStyle(lineWidth: 0.8, lineCap: .round, lineJoin: .round))
                    }
                }.accessibilityHidden(true)
                if showFinger, let finger {
                    let raw=PracticeCupProjection.targetPoint(finger, rotation:rotation, liquidRadius:liquidRadius, size:geo.size)
                    let radius=Float(min(geo.size.width,geo.size.height)) * (geo.size.height >= geo.size.width ? 0.95 : 0.92) * liquidRadius
                    let offset=lead(radius)
                    Image(systemName:"touchid").font(.system(size:22,weight:.medium))
                        .foregroundStyle(Color(red: 1.0, green: 0.86, blue: 0.36)).shadow(color: Color(red: 0.10, green: 0.05, blue: 0.02).opacity(0.65), radius: 2.5)
                        .position(x:raw.x-CGFloat(axis.x*offset),y:raw.y-CGFloat(axis.y*offset)-verticalTrim).accessibilityHidden(true)
                }
                Circle()
                    .fill(Color(red: 0.14, green: 0.07, blue: 0.03).opacity(0.28))
                    .overlay(Circle().stroke(Color(red: 1.0, green: 0.84, blue: 0.28).opacity(0.96), lineWidth: 0.95))
                    .shadow(color: Color(red: 0.10, green: 0.05, blue: 0.02).opacity(0.42), radius: 2.5)
                    .frame(width: 14, height: 14)
                    .position(point)
                    .accessibilityHidden(true)
            }
        }
        .background(PracticeRegionMarker(identifier: "practiceTargetGuide", label: "真实落点目标提示"))
        .allowsHitTesting(false)
    }
}

private struct RecordedGuideOverlay: View {
    let guide: RecordedGuideDisplay
    let cupRotation: Float
    let liquidRadius: Float
    let liveLanding: SIMD2<Float>?
    let stylusLift: CGFloat
    let manualPractice: Bool
    let hasContact: Bool
    let milkFlowing: Bool

    // A single arrow along the stroke remains legible on both short and curved routes.
    private func directionArrow(on points: [CGPoint]) -> Path? {
        let segments = zip(points, points.dropFirst())
        let length = segments.reduce(CGFloat.zero) { $0 + hypot($1.1.x - $1.0.x, $1.1.y - $1.0.y) }
        guard length >= 32 else { return nil }
        var remaining = length * 0.55
        for (a, b) in segments {
            let dx = b.x - a.x, dy = b.y - a.y
            let span = hypot(dx, dy)
            guard span > 0 else { continue }
            if remaining > span { remaining -= span; continue }
            let ux = dx / span, uy = dy / span
            let tip = CGPoint(x: a.x + ux * remaining, y: a.y + uy * remaining)
            let base = CGPoint(x: tip.x - ux * 4, y: tip.y - uy * 4)
            var path = Path()
            path.move(to: CGPoint(x: base.x - uy * 2.2, y: base.y + ux * 2.2))
            path.addLine(to: tip)
            path.addLine(to: CGPoint(x: base.x + uy * 2.2, y: base.y - ux * 2.2))
            return path
        }
        return nil
    }

    var body: some View {
        GeometryReader { geo in
            Canvas { context, size in
                func pt(_ p: SIMD2<Float>) -> CGPoint {
                    PracticeCupProjection.targetPoint(p, rotation: cupRotation,
                                                          liquidRadius: liquidRadius, size: size)
                }
                let guideGold = Color(red: 1.0, green: 0.84, blue: 0.28)
                let brightGold = Color(red: 1.0, green: 0.93, blue: 0.58)
                let richGold = Color(red: 0.99, green: 0.77, blue: 0.20)
                let shadowTint = Color(red: 0.11, green: 0.055, blue: 0.015)
                let smokedLens = Gradient(stops: [
                    .init(color: Color(red: 0.14, green: 0.075, blue: 0.035).opacity(0.40), location: 0.0),
                    .init(color: Color(red: 0.14, green: 0.075, blue: 0.035).opacity(0.28), location: 0.72),
                    .init(color: Color(red: 0.14, green: 0.075, blue: 0.035).opacity(0.0), location: 1.0)
                ])
                let targetScreen = guide.targetPoint.map(pt)
                let liveScreen = liveLanding.map(pt)
                let isAligned: Bool = {
                    guard let tp = targetScreen, let lp = liveScreen else { return false }
                    return hypot(lp.x - tp.x, lp.y - tp.y) <= 13
                }()

                let screenPath = (manualPractice ? guide.manualRemainingPath : guide.fullStrokePath).map(pt)
                if !screenPath.isEmpty || targetScreen != nil {
                    context.drawLayer { layer in
                        layer.addFilter(.shadow(color: shadowTint.opacity(0.42), radius: 1.1, x: 0, y: 0.4))
                        if screenPath.count > 1 {
                            var route = Path()
                            route.addLines(screenPath)
                            if manualPractice {
                                layer.stroke(route, with: .color(shadowTint.opacity(0.55)),
                                             style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round))
                            }
                            layer.stroke(route, with: .color(guideGold.opacity(manualPractice ? 0.62 : 0.76)),
                                         style: StrokeStyle(lineWidth: 0.8, lineCap: .round, lineJoin: .round))
                            if let arrow = directionArrow(on: screenPath) {
                                layer.stroke(arrow, with: .color(brightGold),
                                             style: StrokeStyle(lineWidth: 0.95, lineCap: .round, lineJoin: .round))
                            }
                        }
                        // Emphasize only the current/next ~52 screen points; preserve the remaining route.
                        if manualPractice, let start = targetScreen, !guide.readyToLift {
                            var near = Path()
                            near.move(to: start)
                            var previous = start
                            var budget: CGFloat = 52
                            for next in screenPath {
                                let span = hypot(next.x - previous.x, next.y - previous.y)
                                guard span > 0 else { continue }
                                let fraction = min(1, budget / span)
                                let end = CGPoint(x: previous.x + (next.x - previous.x) * fraction,
                                                  y: previous.y + (next.y - previous.y) * fraction)
                                near.addLine(to: end)
                                budget -= span * fraction
                                if budget <= 0 { break }
                                previous = next
                            }
                            layer.stroke(near, with: .color(shadowTint.opacity(0.9)),
                                         style: StrokeStyle(lineWidth: 3.6, lineCap: .round, lineJoin: .round))
                            layer.stroke(near, with: .color(brightGold),
                                         style: StrokeStyle(lineWidth: 1.4, lineCap: .round, lineJoin: .round))
                        }
                        // Empty finger contact ring and hairline; hide immediately on contact.

                        if stylusLift > 0, (!manualPractice || !hasContact), liveScreen == nil, !guide.readyToLift, let tp = targetScreen {
                            let fp = CGPoint(x: tp.x, y: tp.y + stylusLift)
                            let fr: CGFloat = manualPractice ? 11 : 5.5
                            var hair = Path()
                            hair.move(to: CGPoint(x: fp.x, y: fp.y - fr))
                            hair.addLine(to: CGPoint(x: tp.x, y: tp.y + 9.5))
                            layer.stroke(hair, with: .color(guideGold.opacity(0.36)),
                                         style: StrokeStyle(lineWidth: 0.9, lineCap: .round))
                            let finger = Path(ellipseIn: CGRect(x: fp.x - fr, y: fp.y - fr, width: fr * 2, height: fr * 2))
                            if manualPractice {
                                layer.stroke(finger, with: .color(shadowTint.opacity(0.68)), lineWidth: 2.7)
                            }
                            layer.stroke(finger, with: .color(guideGold.opacity(manualPractice ? 0.98 : 0.68)), lineWidth: manualPractice ? 1.2 : 0.85)
                            if !manualPractice {
                                let fc: CGFloat = 1.6
                                layer.fill(Path(ellipseIn: CGRect(x: fp.x - fc, y: fp.y - fc, width: fc * 2, height: fc * 2)),
                                           with: .color(guideGold.opacity(0.84)))
                            }
                        }
                    }
                }

                // 2. Smoked-espresso glass target pearl (blends naturally into espresso, gently lifts off pure white foam without any black border).
                if let tp = targetScreen {
                    let lensR: CGFloat = guide.readyToLift ? 8.0 : (isAligned ? 10.5 : 9.2)
                    let lensRect = CGRect(x: tp.x - lensR, y: tp.y - lensR, width: lensR * 2, height: lensR * 2)
                    context.fill(Path(ellipseIn: lensRect),
                                 with: .radialGradient(smokedLens, center: tp, startRadius: 0, endRadius: lensR))

                    let r: CGFloat = guide.readyToLift ? 6.4 : (isAligned ? 8.2 : 7.2)
                    let ring = Path(ellipseIn: CGRect(x: tp.x - r, y: tp.y - r, width: r * 2, height: r * 2))
                    context.drawLayer { layer in
                        layer.addFilter(.shadow(color: shadowTint.opacity(0.44), radius: 2.4, x: 0, y: 0.5))
                        let ringColor = isAligned ? brightGold : guideGold
                        layer.stroke(ring, with: .color(ringColor.opacity(guide.readyToLift ? 0.82 : 0.98)), lineWidth: isAligned ? 1.1 : 0.95)
                        if !guide.readyToLift {
                            let cr: CGFloat = 1.45
                            layer.fill(Path(ellipseIn: CGRect(x: tp.x - cr, y: tp.y - cr, width: cr * 2, height: cr * 2)),
                                       with: .color(isAligned ? brightGold : richGold))
                        }
                    }
                }

                // 3. Always-clear live milk landing jewel (accompanied by zero-latency PitcherCursor brackets).
                if let lp = liveScreen {
                    if let tp = targetScreen, hypot(lp.x - tp.x, lp.y - tp.y) > 14 {
                        context.drawLayer { layer in
                            layer.addFilter(.shadow(color: shadowTint.opacity(0.42), radius: 2.0, x: 0, y: 0.4))
                            var guideHair = Path()
                            guideHair.move(to: lp)
                            guideHair.addLine(to: tp)
                            layer.stroke(guideHair, with: .color(guideGold.opacity(0.48)),
                                         style: StrokeStyle(lineWidth: 0.65, lineCap: .round))
                        }
                    }
                    let lr: CGFloat = 6.2
                    context.fill(Path(ellipseIn: CGRect(x: lp.x - lr, y: lp.y - lr, width: lr * 2, height: lr * 2)),
                                 with: .radialGradient(smokedLens, center: lp, startRadius: 0, endRadius: lr))
                    context.drawLayer { layer in
                        layer.addFilter(.shadow(color: shadowTint.opacity(0.48), radius: 2.2, x: 0, y: 0.4))
                        let tipRing = Path(ellipseIn: CGRect(x: lp.x - 4.2, y: lp.y - 4.2, width: 8.4, height: 8.4))
                        if manualPractice && milkFlowing {
                            layer.fill(tipRing, with: .color(brightGold))
                            layer.stroke(tipRing, with: .color(shadowTint.opacity(0.9)), lineWidth: 1.6)
                            return
                        }
                        layer.stroke(tipRing, with: .color(guideGold.opacity(0.98)), lineWidth: 0.95)
                        let core = Path(ellipseIn: CGRect(x: lp.x - 1.5, y: lp.y - 1.5, width: 3.0, height: 3.0))
                        layer.fill(core, with: .color(isAligned ? brightGold : richGold))
                    }
                }
            }
        }
        .allowsHitTesting(false)
    }
}

// A sibling accessibility marker reports a region frame, not a parent that hides
// the sliders/buttons/Metal surface. It draws nothing and intercepts no touches.
private struct PracticeRegionMarker: UIViewRepresentable {
    let identifier: String
    let label: String

    func makeUIView(context: Context) -> RegionView {
        let view = RegionView()
        view.isUserInteractionEnabled = false
        view.backgroundColor = .clear
        updateUIView(view, context: context)
        return view
    }

    func updateUIView(_ view: RegionView, context: Context) {
        view.marker.accessibilityIdentifier = identifier
        view.marker.accessibilityLabel = label
    }

    final class RegionView: UIView {
        lazy var marker = UIAccessibilityElement(accessibilityContainer: self)
        override init(frame: CGRect) {
            super.init(frame: frame)
            isAccessibilityElement = false
            accessibilityElements = [marker]
        }
        required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
        override func layoutSubviews() {
            super.layoutSubviews()
            marker.accessibilityFrameInContainerSpace = bounds
        }
    }
}
