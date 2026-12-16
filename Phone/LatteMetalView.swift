import SwiftUI
import UIKit
import MetalKit
import simd

struct LatteMetalView: UIViewRepresentable {
    @ObservedObject var model: StudioModel
    let cleanShowcase: Bool
    let presentationScale: CGFloat?
    let onTapCleanShowcase: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    func makeCoordinator() -> Coordinator { Coordinator(model: model) }

    func makeUIView(context: Context) -> PourMTKView {
        let view = PourMTKView(frame: .zero, device: model.engine?.device ?? MTLCreateSystemDefaultDevice())
        view.coordinator = context.coordinator
        context.coordinator.canvas = view
        context.coordinator.effectiveLightTheme = (colorScheme == .light)
        view.model = model
        view.cleanShowcase = cleanShowcase
        view.presentationScale = presentationScale
        view.onTapCleanShowcase = onTapCleanShowcase
        view.delegate = context.coordinator
        return view
    }

    func updateUIView(_ view: PourMTKView, context: Context) {
        view.model = model
        view.cleanShowcase = cleanShowcase
        view.presentationScale = presentationScale
        view.onTapCleanShowcase = onTapCleanShowcase
        // Clear switched/covered markers even before the next Metal drawable arrives.
        if let engine = model.displayEngine {
            view.updateCursor(engine: engine, now: CACurrentMediaTime())
        }
        context.coordinator.effectiveLightTheme = (colorScheme == .light)
        let targetFPS = model.lighterSim ? 30 : 60
        if view.preferredFramesPerSecond != targetFPS {
            view.preferredFramesPerSecond = targetFPS
        }
        view.backgroundColor = colorScheme == .light
            ? UIColor(red: 237/255, green: 232/255, blue: 224/255, alpha: 1)
            : UIColor(red: 24/255, green: 30/255, blue: 41/255, alpha: 1)
    }

    final class Coordinator: NSObject, MTKViewDelegate {
        let model: StudioModel
        weak var canvas: PourMTKView?
        var effectiveLightTheme = false
        private var lastTime: CFTimeInterval = 0
        private var fingerClock = FingerSampleClock()


        init(model: StudioModel) {
            self.model = model

        }

        func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

        func advanceFinger(to time: TimeInterval, toward touch: UITouch? = nil) {
            guard model.inputTool == .touch && model.craftTool == .pour else { return }
            for deadline in fingerClock.deadlines(through: time) {
                canvas?.refreshPourTarget(at: deadline, toward: touch)
                model.stepFrame(dt: Float(FingerSampleClock.tick))
            }
        }

        func draw(in view: MTKView) {
            let now = CACurrentMediaTime()
            let dt = lastTime == 0 ? Float(1.0 / 60.0) : Float(min(0.033, max(0.004, now - lastTime)))
            lastTime = now

            if model.inputTool == .touch && model.craftTool == .pour {
                advanceFinger(to: now)
            } else {
                fingerClock = FingerSampleClock()
                model.stepFrame(dt: dt)
            }

            guard let engine = model.displayEngine else { return }
            // Marker lifecycle must not depend on Metal producing a drawable.
            (view as? PourMTKView)?.updateCursor(engine: engine, now: now)
            guard let drawable = view.currentDrawable,
                  let cmd = engine.displayCommandBuffer() else { return }

            var opts = LatteFluidEngine.RenderOptions()
            let normalScale: CGFloat = view.bounds.height >= view.bounds.width ? 0.95 : 0.92
            opts.stageScale = Float((view as? PourMTKView)?.presentationScale ?? normalScale)
            opts.cupRotation = model.displayRotation
            opts.look = model.effectiveLook
            opts.isLightTheme = effectiveLightTheme
            if effectiveLightTheme {
                opts.backgroundColor = SIMD3(237.0 / 255.0, 232.0 / 255.0, 224.0 / 255.0)
            }
            if !model.isReplaying {
                opts.cupTilt = model.cupTilt
                opts.sloshOffset = model.sloshOffset
            }
            engine.encodeDisplay(into: drawable.texture, commandBuffer: cmd, options: opts)
            cmd.present(drawable)
            cmd.commit()
        }
    }

    final class PourMTKView: MTKView {
        weak var coordinator: Coordinator?
        weak var model: StudioModel?
        var cleanShowcase = false
        var presentationScale: CGFloat?
        var onTapCleanShowcase: (() -> Void)?

        private lazy var cursor = PitcherCursor(on: layer)
        func updateCursor(engine: LatteFluidEngine, now: CFTimeInterval) {
            guard let model, (!cleanShowcase || model.alwaysShowJug), model.canShowTouchNozzle else {
                cursor.hide()
                accessibilityValue = nil
                return
            }
            cursor.markerStyle = model.pourMarkerStyle
            cursor.reduceMotion = model.reduceMotion
            let scale = Float(min(bounds.width, bounds.height) * stageScale)
            let rotation = model.cupRotation
            let axis: SIMD2<Float>
            func screenPoint(_ offset: SIMD2<Float>) -> CGPoint {
                CGPoint(x: bounds.midX + CGFloat(offset.x), y: bounds.midY + CGFloat(offset.y))
            }
            if let reading = engine.nozzleReading, model.hasPourFinger, reading.inContact {
                axis = FingerPourInput.onScreen(hydraulicAxis: reading.hydraulicAxis, rotation: rotation)
                let offset = FingerPourInput.rotate(reading.position, by: rotation) * (scale * engine.currentLiquidRadius)
                let point = screenPoint(offset)
                if model.activeLesson == nil {
                    cursor.showGuide(at: point, axis: axis, height: CGFloat(reading.height), flow: CGFloat(reading.flow))
                } else {
                    cursor.releaseGuide(now: now)
                }
                cursor.pour(at: point, axis: axis, height: CGFloat(reading.height),
                            flow: CGFloat(reading.flow), now: now)
            } else if !model.hasPourFinger, engine.milkML < 0.001,
                      model.activeLesson == nil, model.recordedGuide == nil {
                axis = FingerPourInput.onScreen(hydraulicAxis: LatteFluidEngine.fixedAxis(degrees: model.cupNozzleDegrees),
                                                rotation: rotation)
                cursor.showGuide(at: screenPoint(.zero), axis: axis, height: CGFloat(model.liveHeight), flow: 0, waiting: true)
                cursor.withdraw(now: now)
            } else {
                cursor.releaseGuide(now: now)
                cursor.withdraw(now: now)
                accessibilityValue = nil
                return
            }
            let degrees = (Int((atan2(axis.x, -axis.y) * 180 / .pi).rounded()) + 360) % 360
            let value = model.spreadMode == .still ? "定点落奶" : "壶嘴朝向屏幕\(degrees)度"
            if accessibilityValue != value { accessibilityValue = value }
        }
        private var pourTouch: UITouch?
        private var rotateTouch: UITouch?
        private var liftTouch: UITouch?
        private var lastRotateAngle: Float = 0

        override init(frame frameRect: CGRect, device: MTLDevice?) {
            super.init(frame: frameRect, device: device)
            commonSetup()
        }

        required init(coder: NSCoder) {
            super.init(coder: coder)
            commonSetup()
        }

        private func commonSetup() {
            colorPixelFormat = .bgra8Unorm
            framebufferOnly = false
            preferredFramesPerSecond = 60
            isPaused = false
            enableSetNeedsDisplay = false
            isMultipleTouchEnabled = true
            isExclusiveTouch = false
            backgroundColor = UIColor(red: 24/255, green: 30/255, blue: 41/255, alpha: 1)
            isAccessibilityElement = true
            accessibilityLabel = "咖啡液面"
            accessibilityHint = "按住杯中出奶，拖动杯柄可旋转杯身，左手操控左下壶高条自由控高"
            accessibilityIdentifier = "cupSurface"
        }

        private var stageScale: CGFloat { presentationScale ?? (bounds.height >= bounds.width ? 0.95 : 0.92) }

        private func viewPos(for location: CGPoint) -> SIMD2<Float> {
            let w = max(1, bounds.width), h = max(1, bounds.height)
            let minDim = min(w, h) * stageScale
            return SIMD2(Float((location.x - w * 0.5) / minDim),
                         Float((location.y - h * 0.5) / minDim))
        }

        private var rawPourPoint: (point: CGPoint, direct: Bool, time: TimeInterval)?
        private func remember(_ touch: UITouch) {
            rawPourPoint = (touch.location(in: self), touch.type == .direct, touch.timestamp)
        }
        func refreshPourTarget(at time: TimeInterval, toward touch: UITouch?) {
            guard let raw = rawPourPoint, model?.hasPourFinger == true, model?.craftTool == .pour else { return }
            var point = raw.point
            if let touch, touch.timestamp > raw.time {
                let end = touch.location(in: self)
                let t = CGFloat(min(1, max(0, (time - raw.time) / (touch.timestamp - raw.time))))
                point.x += (end.x - point.x) * t
                point.y += (end.y - point.y) * t
            }
            model?.touchMoved(samples: [cupPoint(at: point, direct: raw.direct)])
        }
        private func consumePourLocation(_ touch: UITouch) {
            guard touch.timestamp >= (rawPourPoint?.time ?? 0) else { return }
            coordinator?.advanceFinger(to: touch.timestamp, toward: touch)
            remember(touch)
            model?.touchMoved(samples: [cupPoint(for: touch)])
        }
        private func cupPoint(for touch: UITouch) -> SIMD2<Float> {
            cupPoint(at:touch.location(in:self),direct:touch.type == .direct)
        }
        // A second hand can take over height or flow mid-stroke. Do not shift a stationary finger.
        private var contactLift: CGFloat?
        private var manualFingerLift: CGFloat {
            cleanShowcase ? 0 : (contactLift ?? model?.manualPracticeFingerLift ?? 0)
        }
        private func cupPoint(at point: CGPoint, direct: Bool) -> SIMD2<Float> {
            let guided = model?.isRecordedGuideActive == true
            let trim: Float
            let lead: Bool
            if guided {
                // Recorded practice never inherits free-pour fingerOffset/trim.
                // Manual lift replaces (never adds to) the legacy 36pt switch.
                trim = direct ? (manualFingerLift > 0 ? -Float(manualFingerLift)
                    : (model?.recordedGuideStylusLift == true ? -36 : 0)) : 0
                lead = false
            } else {
                trim = direct && model?.craftTool == .pour ? Float(model?.touchVerticalTrim ?? 0) : 0
                lead = direct && model?.craftTool == .pour && model?.spreadMode != .still
            }
            let offset = SIMD2(Float(point.x - bounds.midX), Float(point.y - bounds.midY) + trim)
            let radius = Float(min(bounds.width, bounds.height) * stageScale) * LatteFluidEngine.fullLiquidRadius
            let rotation = model?.cupRotation ?? 0
            let axis = LatteFluidEngine.fixedAxis(degrees: model?.cupNozzleDegrees ?? 270)
            let liquidRadius = Float(min(bounds.width,bounds.height)*stageScale)*(model?.engine?.currentLiquidRadius ?? LatteFluidEngine.emptyLiquidRadius)
            return FingerPourInput.position(offset, fullRadius: radius, liquidRadius: liquidRadius, rotation: rotation,
                                            leadAlong: lead ? FingerPourInput.onScreen(hydraulicAxis:axis,rotation:rotation) : nil,
                                            offset: model?.nozzleLead(liquidRadius: liquidRadius) ?? 0)
        }

        private func isInsidePourZone(_ location: CGPoint, direct: Bool = false) -> Bool {
            let landing = CGPoint(x: location.x, y: location.y - (direct ? manualFingerLift : 0))
            return simd_length(viewPos(for: landing)) <= LatteFluidEngine.bowlInnerLipRadius * 0.99
        }

        private func isOnHandle(_ location: CGPoint) -> Bool {
            if model?.effectiveLook.cup == .glass || model?.effectiveLook.cup == .paperCup { return false }
            let rel = viewPos(for: location)
            let r = simd_length(rel)
            guard r >= LatteFluidEngine.bowlOuterRadius - 0.02 && r <= LatteFluidEngine.bowlOuterRadius + 0.16 else { return false }
            let hAng = Float.pi * 0.5 + (model?.cupRotation ?? 0)
            let hAxis = SIMD2<Float>(cos(hAng), sin(hAng))
            return simd_dot(rel / max(0.001, r), hAxis) > 0.85
        }

        override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
            if cleanShowcase { return true }
            return isInsidePourZone(point) || isInsidePourZone(point, direct: true) || isOnHandle(point)
        }

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
            if cleanShowcase { onTapCleanShowcase?(); return }
            for t in touches.sorted(by: { $0.timestamp < $1.timestamp }) {
                let loc = t.location(in: self)
                let manualContact = t.type == .direct && manualFingerLift > 0
                let inPourZone = isInsidePourZone(loc, direct: t.type == .direct)
                // The translated finger zone may overlap the visible handle: it pours, never rotates.
                if rotateTouch == nil && isOnHandle(loc) && !(manualContact && inPourZone) {
                    if t.tapCount == 2 {
                        model?.resetCupRotation()
                        continue
                    }
                    rotateTouch = t
                    let vp = viewPos(for: loc)
                    lastRotateAngle = atan2(vp.y, vp.x)
                } else if pourTouch == nil && inPourZone {
                    contactLift = t.type == .direct ? manualFingerLift : 0
                    pourTouch = t
                    samplePencilIfNeeded(t)
                    coordinator?.advanceFinger(to: t.timestamp)
                    remember(t)
                    model?.touchBegan(cupPoint: cupPoint(for: t))
                } else if t.type == .direct, pourTouch?.type == .direct, liftTouch == nil,
                          model?.inputTool == .touch, model?.craftTool == .pour,
                          model?.twoFingerLift == true, inPourZone {
                    coordinator?.advanceFinger(to: t.timestamp)
                    liftTouch = t
                    model?.secondFingerDown = true
                }
            }
        }

        override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
            guard !cleanShowcase else { return }
            if let rt = rotateTouch, touches.contains(rt) {
                coordinator?.advanceFinger(to: rt.timestamp)
                let vp = viewPos(for: rt.location(in: self))
                let ang = atan2(vp.y, vp.x)
                var delta = ang - lastRotateAngle
                if delta > .pi { delta -= .pi * 2 }
                if delta < -.pi { delta += .pi * 2 }
                lastRotateAngle = ang
                model?.rotateCup(by: delta)
            }
            if let pt = pourTouch, touches.contains(pt) || (rotateTouch.map(touches.contains) == true) {
                let coalesced = event?.coalescedTouches(for: pt) ?? [pt]
                if model?.craftTool == .pour {
                    for sample in coalesced {
                        samplePencilIfNeeded(sample)
                        consumePourLocation(sample)
                    }
                } else {
                    if let last = coalesced.last { samplePencilIfNeeded(last) }
                    model?.touchMoved(samples: coalesced.map { cupPoint(for: $0) })
                }
            }
        }

        private func samplePencilIfNeeded(_ touch: UITouch) {
            guard touch.type == .pencil else { return }
            let normForce: CGFloat? = touch.maximumPossibleForce > 0
                ? min(1, max(0, touch.force / touch.maximumPossibleForce))
                : nil
            let az = touch.azimuthUnitVector(in: self)
            model?.applyPencilDynamics(normalizedForce: normForce, altitude: touch.altitudeAngle, azimuth: az)
        }

        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
            finish(touches, cancelled: false)
        }

        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
            finish(touches, cancelled: true)
        }

        private func finish(_ touches: Set<UITouch>, cancelled: Bool) {
            if let rt = rotateTouch, touches.contains(rt) { rotateTouch = nil }
            if let pt = pourTouch, touches.contains(pt) {
                if model?.craftTool == .pour { consumePourLocation(pt) }
                pourTouch = nil
                rawPourPoint = nil
                liftTouch = nil
                if !cancelled, model?.craftTool != .pour { model?.touchMoved(samples: [cupPoint(for: pt)]) }
                model?.touchEnded(cancelled: cancelled)
                contactLift = nil
            } else if let second = liftTouch, touches.contains(second) {
                coordinator?.advanceFinger(to: second.timestamp)
                liftTouch = nil
                model?.secondFingerDown = false
            }
        }
    }
}

struct UnifiedHeightPad: UIViewRepresentable {
    let valueLabel: String
    let onBegan: () -> Void
    let onSlide: (Double) -> Void
    let onEnded: () -> Void
    let onDoubleTap: () -> Void

    func makeUIView(context: Context) -> PadView {
        let v = PadView()
        v.onBegan = onBegan
        v.onSlide = onSlide
        v.onEnded = onEnded
        v.onDoubleTap = onDoubleTap
        v.accessibilityValue = valueLabel
        return v
    }

    func updateUIView(_ uiView: PadView, context: Context) {
        uiView.onBegan = onBegan
        uiView.onSlide = onSlide
        uiView.onEnded = onEnded
        uiView.onDoubleTap = onDoubleTap
        uiView.accessibilityValue = valueLabel
    }

    final class PadView: UIView {
        var onBegan: (() -> Void)?
        var onSlide: ((Double) -> Void)?
        var onEnded: (() -> Void)?
        var onDoubleTap: (() -> Void)?

        private var activeTouch: UITouch?
        private var startY: CGFloat = 0
        private var didSlide = false

        override init(frame: CGRect) {
            super.init(frame: frame)
            backgroundColor = .clear
            isMultipleTouchEnabled = true
            isExclusiveTouch = false
            isAccessibilityElement = true
            accessibilityLabel = "壶高控制"
            accessibilityHint = "上下滑动自由锁定任意壶高，原地按住渐进抬高并在松手后平缓回落，双击回到贴面低壶"
            accessibilityIdentifier = "heightFader"
            accessibilityTraits = .adjustable
        }

        required init?(coder: NSCoder) { fatalError() }

        private func normalized(for y: CGFloat) -> Double {
            let padTop: CGFloat = 8, padBot: CGFloat = 8
            let usable = max(1, bounds.height - padTop - padBot)
            return min(1.0, max(0.0, 1.0 - Double((y - padTop) / usable)))
        }

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
            guard activeTouch == nil, let t = touches.first else { return }
            if t.tapCount == 2 {
                onDoubleTap?()
                return
            }
            activeTouch = t
            startY = t.location(in: self).y
            didSlide = false
            onBegan?()
        }

        override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
            guard let t = activeTouch, touches.contains(t) else { return }
            let y = t.location(in: self).y
            if !didSlide && abs(y - startY) > 6.5 { didSlide = true }
            if didSlide { onSlide?(normalized(for: y)) }
        }

        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
            guard let t = activeTouch, touches.contains(t) else { return }
            activeTouch = nil
            didSlide = false
            onEnded?()
        }

        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
            guard let t = activeTouch, touches.contains(t) else { return }
            activeTouch = nil
            didSlide = false
            onEnded?()
        }
    }
}

struct MultiTouchVerticalSlider: UIViewRepresentable {
    let minVal: Double
    let maxVal: Double
    let accessibilityId: String
    let accessibilityTitle: String
    let valueLabel: String
    let onChange: (Double) -> Void

    func makeUIView(context: Context) -> SliderTouchView {
        let v = SliderTouchView()
        v.minVal = minVal
        v.maxVal = maxVal
        v.onChange = onChange
        v.accessibilityIdentifier = accessibilityId
        v.accessibilityLabel = accessibilityTitle
        v.accessibilityValue = valueLabel
        return v
    }

    func updateUIView(_ uiView: SliderTouchView, context: Context) {
        uiView.minVal = minVal
        uiView.maxVal = maxVal
        uiView.onChange = onChange
        uiView.accessibilityValue = valueLabel
    }

    final class SliderTouchView: UIView {
        var minVal: Double = 0
        var maxVal: Double = 1
        var onChange: ((Double) -> Void)?
        private var activeTouch: UITouch?

        override init(frame: CGRect) {
            super.init(frame: frame)
            backgroundColor = .clear
            isMultipleTouchEnabled = true
            isExclusiveTouch = false
            isAccessibilityElement = true
            accessibilityTraits = .adjustable
        }

        required init?(coder: NSCoder) { fatalError() }

        private func emit(for touch: UITouch) {
            let padTop: CGFloat = 8, padBot: CGFloat = 8
            let usable = max(1, bounds.height - padTop - padBot)
            let norm = min(1.0, max(0.0, 1.0 - Double((touch.location(in: self).y - padTop) / usable)))
            onChange?(minVal + norm * (maxVal - minVal))
        }

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
            guard activeTouch == nil, let t = touches.first else { return }
            activeTouch = t
            emit(for: t)
        }

        override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
            guard let t = activeTouch, touches.contains(t) else { return }
            emit(for: t)
        }

        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
            guard let t = activeTouch, touches.contains(t) else { return }
            activeTouch = nil
        }

        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
            guard let t = activeTouch, touches.contains(t) else { return }
            activeTouch = nil
        }
    }
}
