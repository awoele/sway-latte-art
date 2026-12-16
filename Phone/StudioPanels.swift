import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

struct ControlsSheet: View {
    @ObservedObject var model: StudioModel
    @ObservedObject var link: PourLink
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var systemColorScheme
    @State private var selectedVideoItem: PhotosPickerItem?
    @State private var pickingVideoFile = false
    @State private var videoImportError: String?

    private var effectiveScheme: ColorScheme { model.appTheme.colorScheme ?? systemColorScheme }

    var body: some View {
        NavigationStack {
            Form {
                Section("外观与杯具") {
                    Picker("饮品基底", selection: $model.drinkStyle) {
                        ForEach(LatteFluidEngine.DrinkStyle.allCases) { d in
                            Text(d.title).tag(d)
                        }
                    }
                    .accessibilityIdentifier("drinkStylePicker")

                    Picker("咖啡烘焙度", selection: $model.roastLevel) {
                        ForEach(LatteFluidEngine.RoastLevel.allCases) { r in
                            Text(r.title).tag(r)
                        }
                    }
                    .pickerStyle(.segmented)
                    .disabled(model.drinkStyle != .coffee)
                    .accessibilityIdentifier("roastLevelPicker")

                    Picker("杯具风格", selection: $model.cupStyle) {
                        ForEach(LatteFluidEngine.CupStyle.allCases) { c in
                            Text(c.title).tag(c)
                        }
                    }
                    .accessibilityIdentifier("cupStylePicker")

                    Picker("界面主题", selection: $model.appTheme) {
                        ForEach(AppTheme.allCases) { t in
                            Text(t.title).tag(t)
                        }
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("appThemePicker")
                }

                Section("持壶与倒奶") {
                    HStack {
                        Text("持壶方向快捷位")
                        Spacer()
                        HStack(spacing: 6) {
                            ForEach(JugSidePreset.allCases) { side in
                                let active = JugSidePreset.matching(degrees: model.directionDegrees) == side
                                Button(side.title) {
                                    model.setJugSide(side)
                                }
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(Capsule().fill(active ? StudioTheme.amber : StudioTheme.pillFill(effectiveScheme)))
                                .foregroundStyle(active ? StudioTheme.slate : .primary)
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("jugSide-\(side.rawValue)")
                            }
                        }
                    }

                    Picker("落点标记样式", selection: $model.pourMarkerStyle) {
                        ForEach(PourMarkerStyle.allCases) { style in
                            Text(style.title).tag(style)
                        }
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("pourMarkerPicker")

                    Toggle("净屏与录屏时常显落点/壶嘴", isOn: $model.alwaysShowJug)

                    Picker("倒奶速度", selection: $model.livePace) {
                        Text("原速").tag(1.0)
                        Text("¾ 速").tag(0.75)
                        Text("半速").tag(0.5)
                    }
                    .pickerStyle(.segmented)

                    Toggle("随倒奶升高液面", isOn: $model.fillCupAsYouPour)
                        .accessibilityIdentifier("fillCupToggle")

                    Toggle("手机倾杯物理摇晃", isOn: $model.cupMotionEnabled)
                        .disabled(model.reduceMotion)
                        .accessibilityIdentifier("cupMotionToggle")

                    if model.cupMotionEnabled && !model.reduceMotion {
                        Button {
                            model.levelCupMotion()
                        } label: {
                            Label("以当前角度调平（Level）", systemImage: "level")
                        }
                        .accessibilityIdentifier("levelCupButton")
                    }

                    Text("关闭「随倒奶升高液面」后会保持固定液位无限出奶，适合反复练手。开启「手机倾杯摇晃」后倾斜手机可让杯身和液面产生自然晃动，点「调平」即可重设水平基准。")
                        .font(.footnote)
                        .foregroundStyle(StudioTheme.secondaryText(effectiveScheme))
                }

                Section("输入与手感") {
                    Picker("控制方式", selection: Binding(get: { model.inputTool }, set: { model.selectInputTool($0) })) {
                        ForEach(InputTool.allCases) { t in
                            Label(t.rawValue, systemImage: t.icon).tag(t)
                        }
                    }
                    .pickerStyle(.segmented)

                    if model.inputTool == .wrist {
                        Text(link.reachable ? "点「完成」回到杯面，在表上点「只试落点」或「开始拉花」。" : "手表暂不可达。打开手表端「Sway」，保持 iPhone 和手表上的应用在前台。")
                            .font(.footnote)
                            .foregroundStyle(StudioTheme.secondaryText(effectiveScheme))
                    } else {
                        Toggle("触感反馈", isOn: $model.tactile)
                        Picker("触屏落点", selection: $model.fingerOffset) {
                            Text("指下落奶").tag(0)
                            Text("稍靠前").tag(45)
                            Text("更靠前").tag(72)
                        }
                        Stepper(value: $model.touchVerticalTrim, in: -8...8) {
                            HStack {
                                Text("落点上下微调")
                                Spacer()
                                Text(model.touchVerticalTrim == 0 ? "居中" :
                                     "\(model.touchVerticalTrim < 0 ? "上移" : "下移") \(abs(model.touchVerticalTrim)) pt")
                                    .foregroundStyle(.secondary).monospacedDigit()
                            }
                        }
                        Toggle("松开壶高条自动回落贴面", isOn: $model.heightSpringsBack)
                            .accessibilityIdentifier("heightSpringsBackToggle")
                        Toggle("第二指按杯面抬壶", isOn: $model.twoFingerLift)
                        Toggle("抬壶时自动收细奶流", isOn: $model.flowFollowsHeight)
                        Toggle("杯侧显示壶高与流量条", isOn: $model.showSideGauges)
                            .accessibilityIdentifier("showSideGaugesToggle")
                        Toggle("减少动态效果", isOn: $model.reduceMotion)
                            .accessibilityIdentifier("reduceMotionToggle")
                        Toggle("省电模拟模式（较老设备推荐）", isOn: $model.lighterSim)
                            .accessibilityIdentifier("lighterSimToggle")
                        Toggle("Apple Pencil 压感控高与倾角", isOn: $model.pencilPressureEnabled)
                        Text("默认在手指按下的位置落奶。选「稍靠前」或「更靠前」可露出指前的奶纹。若感觉落奶偏下，可用减号将落点上移。")
                            .font(.footnote)
                            .foregroundStyle(StudioTheme.secondaryText(effectiveScheme))
                    }
                }

                Section("参考视频叠层") {
                    PhotosPicker(selection: $selectedVideoItem, matching: .videos) {
                        Label(model.referenceVideoURL == nil ? "从相册选取参考拉花视频" : "更换相册参考视频", systemImage: "video.badge.plus")
                    }
                    Button {
                        pickingVideoFile = true
                    } label: {
                        Label("从「文件」选取参考视频", systemImage: "folder")
                    }

                    if model.referenceVideoURL != nil {
                        Toggle("视频播放", isOn: $model.refVideoPlaying)
                        Toggle("圆形裁剪贴合杯口", isOn: $model.refVideoClipToCup)
                        VStack(alignment: .leading, spacing: 4) {
                            HStack { Text("叠层透明度"); Spacer(); Text("\(Int(model.refVideoOpacity * 100))%").monospacedDigit().foregroundStyle(.secondary) }
                            Slider(value: $model.refVideoOpacity, in: 0.08...0.85)
                        }
                        Picker("播放倍速", selection: $model.refVideoSpeed) {
                            Text("¼×").tag(0.25)
                            Text("½×").tag(0.5)
                            Text("¾×").tag(0.75)
                            Text("1×").tag(1.0)
                        }
                        .pickerStyle(.segmented)
                        VStack(alignment: .leading, spacing: 4) {
                            HStack { Text("起始秒数"); Spacer(); Text(String(format: "%.1fs", model.refVideoStartTime)).monospacedDigit().foregroundStyle(.secondary) }
                            Slider(value: $model.refVideoStartTime, in: 0...30, step: 0.5)
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            HStack { Text("缩放"); Spacer(); Text(String(format: "%.2f×", model.refVideoScale)).monospacedDigit().foregroundStyle(.secondary) }
                            Slider(value: $model.refVideoScale, in: 0.5...2.2)
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            HStack { Text("水平偏移"); Spacer(); Text("\(Int(model.refVideoOffsetX)) pt").monospacedDigit().foregroundStyle(.secondary) }
                            Slider(value: $model.refVideoOffsetX, in: -140...140)
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            HStack { Text("垂直偏移"); Spacer(); Text("\(Int(model.refVideoOffsetY)) pt").monospacedDigit().foregroundStyle(.secondary) }
                            Slider(value: $model.refVideoOffsetY, in: -140...140)
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            HStack { Text("旋转角度"); Spacer(); Text("\(Int(model.refVideoRotation))°").monospacedDigit().foregroundStyle(.secondary) }
                            Slider(value: $model.refVideoRotation, in: -180...180, step: 5)
                        }
                        HStack {
                            Button("重置对齐") {
                                model.refVideoScale = 1.0
                                model.refVideoOffsetX = 0
                                model.refVideoOffsetY = 0
                                model.refVideoRotation = 0
                            }
                            Spacer()
                            Button("移除参考视频", role: .destructive) {
                                model.clearReferenceVideo()
                            }
                        }
                    } else {
                        Text("把真实咖啡师的拉花视频半透明叠在杯面上，调慢速度、对准杯口后直接照着练。")
                            .font(.footnote)
                            .foregroundStyle(StudioTheme.secondaryText(effectiveScheme))
                    }
                }

                Section("动作回放与轨迹") {
                    Picker("播放速度", selection: $model.replaySpeed) {
                        Text("原速").tag(1.0)
                        Text("半速").tag(0.5)
                        Text("四分之一速").tag(0.25)
                    }
                    Toggle("回放时显示手法轨迹", isOn: $model.showReplayPath)
                        .accessibilityIdentifier("showReplayPathToggle")
                    if model.showReplayPath {
                        Toggle("显示整杯完整轨迹", isOn: $model.showWholeReplayPath)
                    }
                    Text("轨迹线颜色代表壶高（暖金贴面 → 琥珀融合 → 青蓝拉高），线宽代表出奶流量，可在回放悬浮条中逐帧拖动复盘。")
                        .font(.footnote)
                        .foregroundStyle(StudioTheme.secondaryText(effectiveScheme))
                }

                if model.inputTool == .wrist {
                    Section("腕控准备与操作") {
                        tip("01", "选持杯手，手表戴同侧", "在手表上选择持杯手：左手或右手，并把手表戴在持杯手同侧的手腕。")
                        tip("02", "扶正、试倾，再选择是否出奶", "在正常持杯高度扶正半秒，作为低位。像倒奶一样试倾并停半秒。「只试落点」可以看着手机试摆；点「开始拉花」后，先扶正再倾杯。")
                        tip("03", "看手机杯面就能倒", "抬杯升高，下放降低，停手保持。摆腕移动落点，倾杯调流量，扶正停奶。手机显示落点、壶高和出奶状态。")
                        tip("04", "短暂离开，回来只需扶正", "45 秒内用原来的手和握姿对准杯心，稳住半秒。恢复时不会出奶，要再点一次「开始拉花」。换了握法可在表上重新校准。")
                    }
                } else {
                    Section("如何拉花与工具说明") {
                        tip("01", "上下滑动 = 无级锁定任意高度", "在左下「壶高」胶囊上直接上下滑动，松手就会稳稳停在你设定的高度（0–28% 贴面铺沫、30–70% 融合打底、72–100% 高位收尾）；双击可快速回到贴面低壶。开启「松手自动回落」则更接近网页端回弹手感。")
                        tip("02", "原地按住 = 渐进临时抬高", "左手拇指原地按住「壶高」不放，虚拟奶缸会平滑渐进抬到高位，松手自动平缓落回原高度；收尾拉心时非常顺手，且与右手杯面操作互不冲突。")
                        tip("03", "全套雕花、勺子、酱料与撒粉", "点击杯上方的工具菜单，可切换纯拉丝雕花针、蘸白沫/蘸油脂细针、立体奶泡勺、巧克力酱/焦糖酱和可可粉/肉桂粉。酱料和撒粉会随后续倒奶和雕花针真实拉丝散开。")
                        tip("04", "外接键盘快捷键", "Space 播放/暂停回放 · L 重倒新杯 · V 切换左/底/右持壶 · 1–9/0 与 [ ] 调节流量 · , . 回放逐帧步进 · Esc 退出净屏或回放。")
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(StudioTheme.surface(effectiveScheme))
            .navigationTitle("设置与说明")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
        }
        .onChange(of: selectedVideoItem) { _, item in
            guard let item else { return }
            Task {
                do {
                    if let loaded = try await item.loadTransferable(type: ReferenceVideoTransferable.self) {
                        await MainActor.run {
                            model.clearReferenceVideo()
                            model.referenceVideoURL = loaded.url
                            model.refVideoPlaying = true
                        }
                    }
                } catch {
                    await MainActor.run { videoImportError = "无法载入该视频，请换一段本地视频重试。" }
                }
            }
        }
        .fileImporter(isPresented: $pickingVideoFile, allowedContentTypes: [.movie]) { result in
            do {
                let url = try result.get()
                let access = url.startAccessingSecurityScopedResource()
                defer { if access { url.stopAccessingSecurityScopedResource() } }
                let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
                    .appendingPathComponent("SwayReferenceVideo", isDirectory: true)
                try FileManager.default.createDirectory(at: caches, withIntermediateDirectories: true)
                let ext = url.pathExtension.isEmpty ? "mp4" : url.pathExtension
                let dest = caches.appendingPathComponent("ref-\(UUID().uuidString).\(ext)")
                try FileManager.default.copyItem(at: url, to: dest)
                model.clearReferenceVideo()
                model.referenceVideoURL = dest
                model.refVideoPlaying = true
            } catch {
                if (error as NSError).code != NSUserCancelledError {
                    videoImportError = "无法打开视频文件：\(error.localizedDescription)"
                }
            }
        }
        .alert("参考视频", isPresented: Binding(get: { videoImportError != nil }, set: { if !$0 { videoImportError = nil } })) {
            Button("好") { videoImportError = nil }
        } message: { Text(videoImportError ?? "") }
        .preferredColorScheme(model.appTheme.colorScheme)
        .tint(StudioTheme.accent(effectiveScheme))
    }

    private func tip(_ idx: String, _ title: String, _ body: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(idx)
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .foregroundStyle(StudioTheme.accent(effectiveScheme))
                .padding(.top, 3)
            VStack(alignment: .leading, spacing: 5) {
                Text(title).font(.subheadline.weight(.semibold))
                Text(body)
                    .font(.footnote)
                    .foregroundStyle(StudioTheme.secondaryText(effectiveScheme))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 4)
    }
}

struct WristPreparationHint: View {
    @ObservedObject var link: PourLink
    let liveHeight: Double
    let isActive: Bool
    let isPouring: Bool
    let dry: Bool

    private var heightPercent: Int { Int((min(1, max(0, liveHeight)) * 100).rounded()) }

    var body: some View {
        VStack(spacing: 4) {
            HStack(spacing: 10) {
                Text(link.reachable ? (dry ? "试摆中 · 不出奶" : (isActive ? (isPouring ? "出奶中" : "已停奶 · 倾杯出奶") : "腕控待开始")) : "手表暂不可达")
                    .font(.system(size: 11, weight: .medium))
                Text("壶高 \(heightPercent)% · 只读")
                    .font(.system(size: 13, weight: .semibold, design: .monospaced))
                    .foregroundStyle(StudioTheme.cream)
                    .accessibilityLabel("腕控壶高，只读")
                    .accessibilityValue("\(heightPercent)%")
                    .accessibilityIdentifier("wristHeightReadout")
            }
            if !isActive || !link.reachable {
                Text(link.reachable ? "手表校准后可先试摆，再点「开始拉花」。" : "打开手表「Sway」，两端保持前台。\n手表校准后可先试摆，再点「开始拉花」。")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
            }
            Text("抬杯升 · 下放降 · 停手保持")
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(StudioTheme.glassBorder, lineWidth: 0.6))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("wristPreparation")
        .allowsHitTesting(false)
    }
}

struct ShelfView: View {
    @ObservedObject var model: StudioModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var systemColorScheme

    @State private var presentedCards: [URL: URL] = [:]
    @State private var selectingArchive = false
    @State private var selectingBackupRestore = false
    @State private var exportingBackup = false
    @State private var backupDocument: ShelfBackupDocument?
    @State private var importing = false
    @State private var archiveError: String?

    private var effectiveScheme: ColorScheme { model.appTheme.colorScheme ?? systemColorScheme }

    var body: some View {
        NavigationStack {
            ScrollView {
                if model.cups.isEmpty {
                    ContentUnavailableView(
                        "还没有收藏",
                        systemImage: "cup.and.saucer",
                        description: Text("倒出满意的花纹，点下方「收藏」就会把正立成品留在这里。")
                    )
                    .padding(.top, 80)
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 146))], spacing: 14) {
                        ForEach(model.cups) { cup in
                            let photo = presentedCards[cup.url] ?? cup.url
                            NavigationLink {
                                VStack(spacing: 16) {
                                    if let img = UIImage(contentsOfFile: photo.path) {
                                        Image(uiImage: img)
                                            .resizable()
                                            .scaledToFit()
                                            .clipShape(RoundedRectangle(cornerRadius: 16))
                                            .padding(.horizontal, 16)
                                    }
                                    if cup.hasRecording {
                                        Button {
                                            if model.replayStoredCup(cup) { dismiss() }
                                            else { archiveError = model.notice }
                                        } label: {
                                            Label("回看倒奶过程", systemImage: "play.circle")
                                        }
                                        PourVideoExport(archive: cup.recordingURL)
                                        PourMovieExport(archive: cup.recordingURL)
                                        ShareLink(item: cup.recordingURL) {
                                            Label("导出动作记录", systemImage: "square.and.arrow.up")
                                        }
                                    }
                                    ShareLink(item: photo) {
                                        Label("分享这杯", systemImage: "square.and.arrow.up")
                                            .font(.subheadline.weight(.semibold))
                                            .padding(.horizontal, 24)
                                            .padding(.vertical, 12)
                                            .background(StudioTheme.activeBg(effectiveScheme), in: Capsule())
                                            .foregroundStyle(StudioTheme.activeFg(effectiveScheme))
                                    }
                                    .padding(.bottom, 16)
                                }
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .background(StudioTheme.surface(effectiveScheme))
                                .navigationTitle("我的拉花")
                                .navigationBarTitleDisplayMode(.inline)
                            } label: {
                                if let img = UIImage(contentsOfFile: photo.path) {
                                    Image(uiImage: img)
                                        .resizable()
                                        .scaledToFit()
                                        .clipShape(RoundedRectangle(cornerRadius: 14))
                                        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(StudioTheme.glassBorder, lineWidth: 0.7))
                                }
                            }
                            .accessibilityLabel("查看拉花作品")
                            .task(id: cup.url) {
                                guard presentedCards[cup.url] == nil else { return }
                                let original = cup.url
                                let cache = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
                                    .appendingPathComponent("SwayServingCards", isDirectory: true)
                                let url = await Task.detached(priority: .utility) {
                                    StoredCupCard.presentationURL(for: original, cache: cache)
                                }.value
                                presentedCards[original] = url
                            }
                        }
                    }
                    .padding(16)
                }
            }
            .background(StudioTheme.surface(effectiveScheme))
            .navigationTitle("作品架")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu(importing ? "处理中…" : "备份与导入") {
                        Button {
                            selectingArchive = true
                        } label: {
                            Label("导入单个作品 (.swaypour)", systemImage: "square.and.arrow.down")
                        }
                        Button {
                            do {
                                let data = try model.exportShelfBackupData()
                                backupDocument = ShelfBackupDocument(data: data)
                                exportingBackup = true
                            } catch {
                                archiveError = "作品架里暂无可备份的动作记录。"
                            }
                        } label: {
                            Label("整库备份全部作品 (.swaybackup)", systemImage: "externaldrive.badge.plus")
                        }
                        .disabled(model.cups.isEmpty)
                        Button {
                            selectingBackupRestore = true
                        } label: {
                            Label("从整库备份恢复", systemImage: "arrow.clockwise.icloud")
                        }
                    }
                    .disabled(importing)
                    .accessibilityIdentifier("shelfBackupMenu")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                        .fontWeight(.semibold)
                }

            }
        }
        .fileImporter(isPresented: $selectingArchive, allowedContentTypes: [.data]) { result in
            do {
                let url = try result.get()
                importing = true
                Task {
                    defer { importing = false }
                    do { try await model.importRecording(from: url) }
                    catch { archiveError = "无法导入这个文件。请选择 Sway 导出的 .swaypour 作品。" }
                }
            } catch {
                if (error as NSError).code != NSUserCancelledError { archiveError = error.localizedDescription }
            }
        }
        .fileImporter(isPresented: $selectingBackupRestore, allowedContentTypes: [.json, .data]) { result in
            do {
                let url = try result.get()
                importing = true
                Task {
                    defer { importing = false }
                    do {
                        let count = try await model.restoreShelfBackup(from: url)
                        archiveError = "已成功恢复 \(count) 杯拉花作品。"
                    } catch {
                        archiveError = "无法恢复备份文件，请选择 Sway 导出的 .swaybackup 备份。"
                    }
                }
            } catch {
                if (error as NSError).code != NSUserCancelledError { archiveError = error.localizedDescription }
            }
        }
        .fileExporter(isPresented: $exportingBackup, document: backupDocument, contentType: .json,
                      defaultFilename: "Sway-Backup-\(Int(Date().timeIntervalSince1970)).swaybackup") { result in
            backupDocument = nil
            if case .failure(let error) = result, (error as NSError).code != NSUserCancelledError {
                archiveError = "备份导出失败：\(error.localizedDescription)"
            }
        }
        .alert("作品记录", isPresented: Binding(get: { archiveError != nil }, set: { if !$0 { archiveError = nil } })) {
            Button("好") { archiveError = nil }
        } message: { Text(archiveError ?? "") }
        .preferredColorScheme(model.appTheme.colorScheme)
        .tint(StudioTheme.accent(effectiveScheme))
    }
}
