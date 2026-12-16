import SwiftUI
import MetalKit

struct RecordedPracticeView: View {
    let work: String
    let title: String
    let instruction: String
    var drill: RecordedDrill? = nil
    @Environment(\.scenePhase) private var scenePhase
    @State private var session: RecordedPracticeSession?
    @State private var loadError: String?
    @State private var attempt = 0
    @State private var manual = false
    @State private var height = 0.1
    @State private var flow = 0.5
    @State private var review = false
    @State private var reading = PracticeReading()

    var body: some View {
        GeometryReader { geometry in
            if let session {
                let wide = geometry.size.width > geometry.size.height
                let layout = wide ? AnyLayout(HStackLayout(spacing: 8)) : AnyLayout(VStackLayout(spacing: 8))
                layout {
                    PracticeDrawingSurface(session: session, running: !review && scenePhase == .active,
                                           manual: manual, height: Float(height), flow: Float(flow),
                                           lead: UserDefaults.standard.integer(forKey: "sway.fingerOffset"),
                                           trim: UserDefaults.standard.integer(forKey: "sway.touchVerticalTrim"),
                                           report: { reading = $0 })
                        .aspectRatio(1, contentMode: .fit)
                        .accessibilityLabel("跟练杯面")
                        .accessibilityIdentifier("recordedPracticeCup")
                    ScrollView {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(reading.finished ? "跟练完成" : "第\(reading.stroke + 1)笔 / 共\(session.strokes.count)笔")
                                .font(.headline).accessibilityIdentifier("recordedPracticeProgress")
                            ProgressView(value: reading.progress)
                            Text(reading.hint).font(.subheadline).accessibilityIdentifier("recordedPracticeHint")
                            Text(instruction).font(.caption).foregroundStyle(StudioTheme.muted)
                            if !reading.finished {
                                Toggle("自己控壶", isOn: $manual)
                                    .onChange(of: manual) { _, enabled in
                                        if enabled, let s = session.target { height = Double(s.height); flow = Double(s.flow) }
                                    }
                                if !manual { Text("自己移动落点和松手，壶高与流量按示范变化。").font(.caption).foregroundStyle(StudioTheme.muted) }
                                if manual {
                                    HStack { Text("壶高"); Slider(value: $height); Text("\(Int(height*100))%") }
                                    HStack { Text("流量"); Slider(value: $flow); Text("\(Int(flow*100))%") }
                                }
                                Text("目标壶高 \(reading.height)%　目标流量 \(reading.flow)%")
                                    .font(.caption.monospacedDigit()).foregroundStyle(StudioTheme.muted)
                            }
                            HStack {
                                Button("看示范") { review = true }
                                Spacer()
                                Button("重练本笔") { session.reset(currentStrokeOnly: true) }
                                Spacer()
                                Button("从头练") { session.reset(currentStrokeOnly: false) }
                            }
                            .buttonStyle(.bordered).font(.subheadline)
                        }
                        .padding(.horizontal, 18).padding(.bottom, 8)
                    }
                    .frame(maxWidth: 520)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let loadError {
                ContentUnavailableView {
                    Label("没能打开这杯练习", systemImage:"cup.and.saucer")
                } description: { Text(loadError) } actions: {
                    Button("重新打开") { self.loadError=nil; attempt+=1 }
                        .accessibilityIdentifier("retryRecordedPractice")
                }.frame(maxWidth:.infinity,maxHeight:.infinity)
            } else {
                ProgressView("正在准备\(title)的练习杯…")
                    .frame(maxWidth:.infinity,maxHeight:.infinity)
                    .accessibilityIdentifier("recordedPracticeLoading")
            }
        }
        .navigationTitle(title).navigationBarTitleDisplayMode(.inline)
        .background(StudioTheme.slate.ignoresSafeArea())
        .foregroundStyle(StudioTheme.cream)
        .task(id:attempt) {
            guard session == nil else { return }
            guard let bytes = NSDataAsset(name:"Pour_" + work)?.data else {
                loadError="没有找到这件作品的录制。可返回作品，或重新打开。";return
            }
            let selection=drill?.strokes
            // The session has a single owner: build on the worker, then hand off to the main UI.
            let next=await Task.detached(priority:.userInitiated) { () -> PracticeLoadResult in
                guard let record=try? JSONDecoder().decode(CupRecording.self,from:bytes), (try? record.validate()) != nil else {
                    return .failure("这件作品的录制无法读取。")
                }
                guard let prepared=RecordedPracticeSession(record,selection:selection) else {
                    return .failure("练习杯未能初始化，请重试。")
                }
                return .ready(prepared)
            }.value
            guard !Task.isCancelled else {return}
            switch next {case .ready(let prepared): session=prepared;case .failure(let message):loadError=message}
        }
        .sheet(isPresented: $review) {
            if let session {
                NavigationStack {
                    WorkPourReplay(workID: work, title: title, excerpt: session.reference, startTime: session.strokeStartTime)
                        .toolbar { Button("返回跟练") { review = false } }
                }
                .preferredColorScheme(.dark)
            }
        }
    }
}

// Mutable session is only handed across isolation once; the worker never retains or touches it afterwards.
private enum PracticeLoadResult: @unchecked Sendable { case ready(RecordedPracticeSession), failure(String) }

private struct PracticeReading: Equatable {
    var stroke = 0
    var progress = 0.0
    var height = 0, flow = 0
    var hint = "按住金圈开始"
    var finished = false
}

private struct PracticeDrawingSurface: UIViewRepresentable {
    let session: RecordedPracticeSession
    let running, manual: Bool
    let height, flow: Float
    let lead, trim: Int
    let report: (PracticeReading) -> Void

    func makeUIView(context: Context) -> Cup {
        let cup = Cup(frame: .zero, device: session.engine.device)
        cup.delegate = cup
        cup.session = session
        cup.isAccessibilityElement = true
        cup.accessibilityTraits = .allowsDirectInteraction
        cup.isMultipleTouchEnabled = false
        cup.route.fillColor = nil
        cup.route.strokeColor = UIColor(red: 1, green: 0.83, blue: 0.58, alpha: 0.95).cgColor
        cup.route.lineWidth = 0.8
        cup.route.lineCap = .round
        cup.route.lineJoin = .round
        cup.layer.addSublayer(cup.route)
        cup.overlay = PitcherCursor(on: cup.layer)
        return cup
    }
    func updateUIView(_ cup: Cup, context: Context) {
        cup.manual = manual
        cup.height = height
        cup.flow = flow
        cup.trim = CGFloat(trim)
        cup.lead = Float(lead)
        cup.report = report
        cup.isPaused = !running
        if !running {
            cup.finger = nil
            cup.lastTime = nil
            cup.overlay?.hide()
        }
    }

    final class Cup: MTKView, MTKViewDelegate {
        var session: RecordedPracticeSession?
        var overlay: PitcherCursor?
        let route = CAShapeLayer()
        var manual = false
        var height: Float = 0, flow: Float = 0
        var trim: CGFloat = 0
        var lead: Float = 0
        private var direct = true
        var finger: CGPoint?
        var report: ((PracticeReading) -> Void)?
        var lastTime: CFTimeInterval?
        private var previous: PracticeReading?
        private var lastReport: CFTimeInterval = 0

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) { locate(touches) }
        override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) { locate(touches) }
        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { finger = nil }
        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { finger = nil }
        private func locate(_ touches: Set<UITouch>) {
            guard let touch = touches.first else { return }
            direct = touch.type == .direct
            finger = touch.location(in: self)
        }
        func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}
        func draw(in view: MTKView) {
            guard let session, let drawable = currentDrawable else { return }
            let engine = session.engine
            let now = CACurrentMediaTime()
            let rotation = LatteFluidEngine.servingRotation
            let scale: Float = 0.91
            let side = Float(min(bounds.width, bounds.height)) * scale
            let radius = max(1, side * engine.currentLiquidRadius)
            let step = session.target
            let pouring = step?.tool == .pour
            let axis = FingerPourInput.onScreen(hydraulicAxis: LatteFluidEngine.fixedAxis(degrees: step?.controls?.angleDegrees ?? 0), rotation: rotation)
            let gap = pouring && step?.spread != .still ? min(lead, radius * 0.24) : 0
            let location = finger.map { p in
                let offset = SIMD2(Float(p.x - bounds.midX), Float(p.y - bounds.midY + (direct && pouring ? trim : 0)))
                return FingerPourInput.position(offset, fullRadius: radius, liquidRadius: radius, rotation: rotation,
                                                leadAlong: direct ? axis : nil, offset: gap)
            }
            session.advance(point: location, manual: manual, height: height, flow: flow, dt: now - (lastTime ?? now))
            lastTime = now
            guard let cmd = engine.displayCommandBuffer() else { return }
            var options = LatteFluidEngine.RenderOptions()
            options.cupRotation = rotation; options.stageScale = scale
            engine.encodeDisplay(into: drawable.texture, commandBuffer: cmd, options: options)
            cmd.present(drawable); cmd.commit()

            func screen(_ p: SIMD2<Float>) -> CGPoint {
                let v = FingerPourInput.rotate(p, by: rotation) * (side * engine.currentLiquidRadius)
                return CGPoint(x: bounds.midX + CGFloat(v.x), y: bounds.midY + CGFloat(v.y))
            }
            let target = session.target
            if let p = target?.diskRel {
                overlay?.showGuide(at: screen(p), flow: 0)
                let path = CGMutablePath()
                let goal = screen(p)
                if finger == nil && (gap > 0 || (pouring && trim != 0)) {
                    let touch = CGPoint(x: goal.x - CGFloat(axis.x * gap), y: goal.y - CGFloat(axis.y * gap) - (pouring ? trim : 0))
                    path.addEllipse(in: CGRect(x: touch.x - 4, y: touch.y - 4, width: 8, height: 8))
                }
                path.move(to: goal)
                let end = min(session.index + 22, session.strokes[session.stroke].upperBound)
                for s in session.reference.steps[session.index..<end] {
                    guard let point = s.diskRel else { break }
                    path.addLine(to: screen(point))
                }
                CATransaction.begin(); CATransaction.setDisableActions(true)
                route.path = path
                CATransaction.commit()
            } else {
                overlay?.hide()
                CATransaction.begin(); CATransaction.setDisableActions(true); route.path = nil; CATransaction.commit()
            }
            let r = PracticeReading(stroke: session.stroke, progress: session.strokeProgress,
                                    height: Int(((target?.height ?? 0)*100).rounded()),
                                    flow: Int(((target?.flow ?? 0)*100).rounded()),
                                    hint: session.hint, finished: session.completed)
            if previous != r && (previous?.hint != r.hint || previous?.stroke != r.stroke || now - lastReport >= 0.08) {
                previous = r; lastReport = now
                DispatchQueue.main.async { [weak self] in self?.report?(r) }
            }
        }
    }
}
