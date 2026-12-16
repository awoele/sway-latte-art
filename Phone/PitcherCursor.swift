import UIKit

enum PourMarkerStyle: Int, CaseIterable, Codable, Identifiable {
    case pointer = 0  // 极简双弧准星
    case jug = 1      // 精致俯视不锈钢奶壶嘴

    var id: Int { rawValue }
    var title: String {
        switch self {
        case .pointer: return "极简准星"
        case .jug: return "奶壶嘴"
        }
    }
}

/// Light on the milk stream and its point of contact, in screen points.
/// The fluid solver alone places milk on the cup.
final class PitcherCursor {
    var markerStyle: PourMarkerStyle = .pointer {
        didSet {
            // A style change must also clear a released or paused marker.
            if markerStyle != oldValue { hide() }
        }
    }
    var reduceMotion = false

    private let guide = CAShapeLayer()
    private let jugRoot = CALayer()
    private let jugBody = CAGradientLayer()
    private let jugMask = CAShapeLayer()
    private let jugRim = CAShapeLayer()
    private let jugMilk = CAShapeLayer()
    private var guideReleased: CFTimeInterval?
    private var guideStrength: Float = 0
    private let root = CALayer()
    private let ribbon = CAGradientLayer()
    private let ribbonMask = CAShapeLayer()
    private let contact = CAGradientLayer()
    private var isPouring = false
    private var transitionStart: CFTimeInterval = 0
    private var lastPoint = CGPoint.zero
    private var lastSource = CGPoint.zero
    private var lastWidth: CGFloat = 0
    private var lastStrength: Float = 0

    init(on host: CALayer) {
        // Leave the centre open so a new white petal remains visible between the arcs.
        let arcs = UIBezierPath()
        for start in [CGFloat.pi * 0.15, CGFloat.pi * 1.15] {
            let radius: CGFloat = 19
            arcs.move(to: CGPoint(x: radius * cos(start), y: radius * sin(start)))
            arcs.addArc(withCenter: .zero, radius: radius, startAngle: start,
                        endAngle: start + .pi * 0.67, clockwise: true)
        }
        guide.path = arcs.cgPath
        guide.fillColor = nil
        guide.strokeColor = UIColor(red: 1.0, green: 0.84, blue: 0.28, alpha: 1).cgColor
        guide.lineWidth = 0.95
        guide.lineCap = .round
        guide.shadowColor = UIColor(red: 0.10, green: 0.05, blue: 0.02, alpha: 1).cgColor
        guide.shadowOffset = .zero
        guide.shadowRadius = 1.25
        guide.shadowOpacity = 0.62
        guide.isHidden = true
        host.addSublayer(guide)

        // Refined overhead brushed-stainless barista jug spout (tip at origin, extends along -Y before rotation)
        jugRoot.bounds = CGRect(x: 0, y: 0, width: 64, height: 84)
        jugRoot.anchorPoint = CGPoint(x: 0.5, y: 0.08)
        jugRoot.shadowColor = UIColor.black.cgColor
        jugRoot.shadowOffset = CGSize(width: 2, height: 5)
        jugRoot.shadowRadius = 7
        jugRoot.shadowOpacity = 0.34
        jugRoot.isHidden = true

        let spout = UIBezierPath()
        spout.move(to: CGPoint(x: 32, y: 6))
        spout.addQuadCurve(to: CGPoint(x: 47, y: 26), controlPoint: CGPoint(x: 39, y: 12))
        spout.addCurve(to: CGPoint(x: 56, y: 74), controlPoint1: CGPoint(x: 57, y: 40), controlPoint2: CGPoint(x: 59, y: 58))
        spout.addQuadCurve(to: CGPoint(x: 8, y: 74), controlPoint: CGPoint(x: 32, y: 84))
        spout.addCurve(to: CGPoint(x: 17, y: 26), controlPoint1: CGPoint(x: 5, y: 58), controlPoint2: CGPoint(x: 7, y: 40))
        spout.addQuadCurve(to: CGPoint(x: 32, y: 6), controlPoint: CGPoint(x: 25, y: 12))
        spout.close()

        jugBody.frame = jugRoot.bounds
        jugBody.startPoint = CGPoint(x: 0.15, y: 0.1)
        jugBody.endPoint = CGPoint(x: 0.88, y: 0.85)
        jugBody.colors = [
            UIColor(red: 0.88, green: 0.90, blue: 0.93, alpha: 0.86).cgColor,
            UIColor(red: 0.62, green: 0.65, blue: 0.70, alpha: 0.78).cgColor,
            UIColor(red: 0.80, green: 0.82, blue: 0.86, alpha: 0.84).cgColor,
            UIColor(red: 0.42, green: 0.45, blue: 0.50, alpha: 0.82).cgColor
        ]
        jugBody.locations = [0, 0.36, 0.66, 1]
        jugMask.frame = jugRoot.bounds
        jugMask.path = spout.cgPath
        jugBody.mask = jugMask
        jugRoot.addSublayer(jugBody)

        let innerMilk = UIBezierPath()
        innerMilk.move(to: CGPoint(x: 32, y: 13))
        innerMilk.addQuadCurve(to: CGPoint(x: 44, y: 31), controlPoint: CGPoint(x: 38, y: 19))
        innerMilk.addCurve(to: CGPoint(x: 49, y: 68), controlPoint1: CGPoint(x: 50, y: 42), controlPoint2: CGPoint(x: 51, y: 56))
        innerMilk.addQuadCurve(to: CGPoint(x: 15, y: 68), controlPoint: CGPoint(x: 32, y: 76))
        innerMilk.addCurve(to: CGPoint(x: 20, y: 31), controlPoint1: CGPoint(x: 13, y: 56), controlPoint2: CGPoint(x: 14, y: 42))
        innerMilk.addQuadCurve(to: CGPoint(x: 32, y: 13), controlPoint: CGPoint(x: 26, y: 19))
        innerMilk.close()
        jugMilk.frame = jugRoot.bounds
        jugMilk.path = innerMilk.cgPath
        jugMilk.fillColor = UIColor(red: 0.98, green: 0.96, blue: 0.91, alpha: 0.88).cgColor
        jugRoot.addSublayer(jugMilk)

        jugRim.frame = jugRoot.bounds
        jugRim.path = spout.cgPath
        jugRim.fillColor = nil
        jugRim.strokeColor = UIColor.white.withAlphaComponent(0.72).cgColor
        jugRim.lineWidth = 1.15
        jugRoot.addSublayer(jugRim)
        host.addSublayer(jugRoot)

        root.anchorPoint = .zero
        root.isHidden = true
        host.addSublayer(root)

        ribbon.colors = [
            UIColor(white: 0.99, alpha: 0).cgColor,
            UIColor(red: 1, green: 0.98, blue: 0.93, alpha: 0.56).cgColor,
            UIColor(red: 1, green: 0.98, blue: 0.94, alpha: 0.97).cgColor
        ]
        ribbon.locations = [0, 0.36, 1]
        ribbonMask.fillColor = UIColor.black.cgColor
        ribbon.mask = ribbonMask
        root.addSublayer(ribbon)

        contact.type = .radial
        contact.startPoint = CGPoint(x: 0.50, y: 0.43)
        contact.endPoint = CGPoint(x: 1, y: 0.95)
        contact.colors = [UIColor(white: 1, alpha: 0.68).cgColor,
                          UIColor(white: 1, alpha: 0.22).cgColor,
                          UIColor(white: 1, alpha: 0).cgColor]
        contact.locations = [0, 0.46, 1]
        root.addSublayer(contact)
    }

    func showGuide(at point: CGPoint, axis: SIMD2<Float> = SIMD2(-1, 0), height: CGFloat = 0.04, flow: CGFloat, waiting: Bool = false) {
        let amount = min(1, max(0, flow))
        if markerStyle == .jug {
            guideReleased = nil
            let angle = CGFloat(atan2(axis.x, -axis.y))
            let reach = waiting ? 8.0 : (6.0 + 24.0 * height)
            let spoutTip = CGPoint(x: point.x - CGFloat(axis.x) * reach,
                                   y: point.y - CGFloat(axis.y) * reach - 5.0 * height)
            let scale = (waiting ? 0.72 : 0.78) + 0.30 * height
            let strength: Float = waiting ? 0.62 : Float(0.84 - amount * 0.10)
            let transform = CGAffineTransform(rotationAngle: angle).scaledBy(x: scale, y: scale)
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            guide.isHidden = true
            jugRoot.isHidden = false
            jugRoot.position = spoutTip
            jugRoot.opacity = strength
            jugRoot.setAffineTransform(transform)
            CATransaction.commit()
            guideStrength = strength
            return
        }
        let strength = Float(waiting ? 0.78 : 0.85 - amount * 0.46)
        let scale = waiting ? 0.68 : 1.2 - amount * 0.16
        let transform = CGAffineTransform(scaleX: scale, y: scale)
        guideReleased = nil
        guard guide.isHidden || !jugRoot.isHidden || guide.position != point || guide.opacity != strength ||
              guide.affineTransform() != transform else { return }
        guideStrength = strength
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        jugRoot.isHidden = true
        guide.isHidden = false
        guide.position = point
        guide.opacity = strength
        guide.setAffineTransform(transform)
        CATransaction.commit()
    }

    func releaseGuide(now: CFTimeInterval) {
        if markerStyle == .pointer { hide(); return }
        guard !guide.isHidden || !jugRoot.isHidden else { return }
        let start = guideReleased ?? now
        guideReleased = start
        let remaining = (reduceMotion || UIAccessibility.isReduceMotionEnabled) ? 0 : max(0, 1 - (now - start) / 0.14)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        guide.opacity = guideStrength * Float(remaining)
        guide.isHidden = guide.isHidden || remaining == 0
        jugRoot.opacity = guideStrength * Float(remaining)
        jugRoot.isHidden = jugRoot.isHidden || remaining == 0
        CATransaction.commit()
    }

    func hide() {
        guard !guide.isHidden || !jugRoot.isHidden || !root.isHidden else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        guide.isHidden = true
        jugRoot.isHidden = true
        CATransaction.commit()
        guideReleased = nil
        hideStream()
    }

    private func hideStream() {
        guard !root.isHidden else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        root.isHidden = true
        CATransaction.commit()
        isPouring = false
    }

    func pour(at point: CGPoint, axis: SIMD2<Float>, height: CGFloat, flow: CGFloat, now: CFTimeInterval) {
        // The first dry frames belong to the engine's pressure ramp.
        guard flow > 0.012 else { withdraw(now: now); return }
        if !isPouring {
            transitionStart = now
            isPouring = true
        }
        let approach = (reduceMotion || UIAccessibility.isReduceMotionEnabled) ? 1 : min(1, CGFloat(now - transitionStart) / 0.09)
        let reach = (4 + 25 * height) * (0.55 + 0.45 * approach)
        let source = CGPoint(x: point.x - CGFloat(axis.x) * reach,
                             y: point.y - CGFloat(axis.y) * reach - 6 * height)
        let width = 0.75 + 2.7 * flow * (1 - 0.62 * height)
        lastPoint = point
        lastSource = source
        lastWidth = width
        lastStrength = Float(min(1, 0.18 + 2.3 * flow) * (0.55 + 0.45 * approach))
        draw(from: source, to: point, width: width, strength: lastStrength)
    }

    func withdraw(now: CFTimeInterval) {
        // The pointer marks the actual contact only; it has no synthetic lift-off tail.
        if markerStyle == .pointer { hideStream(); return }
        guard !root.isHidden else { return }
        if isPouring {
            isPouring = false
            transitionStart = now
        }
        let t = CGFloat(max(0, (now - transitionStart) / 0.15))
        guard t < 1, !(reduceMotion || UIAccessibility.isReduceMotionEnabled) else { hideStream(); return }
        let remaining = (1 - t) * (1 - t)
        let source = CGPoint(x: lastPoint.x + (lastSource.x - lastPoint.x) * remaining,
                             y: lastPoint.y + (lastSource.y - lastPoint.y) * remaining)
        draw(from: source, to: lastPoint, width: lastWidth * (1 - 0.6 * t),
             strength: lastStrength * Float(1 - t))
    }

    private func draw(from source: CGPoint, to point: CGPoint, width: CGFloat, strength: Float) {
        // Space around the curve allows the feathered upper end to point in any direction.
        let frame = CGRect(x: min(source.x, point.x), y: min(source.y, point.y),
                           width: abs(source.x - point.x), height: abs(source.y - point.y)).insetBy(dx: -5, dy: -5)
        let a = CGPoint(x: source.x - frame.minX, y: source.y - frame.minY)
        let b = CGPoint(x: point.x - frame.minX, y: point.y - frame.minY)
        let dx = b.x - a.x, dy = b.y - a.y, length = max(0.1, hypot(dx, dy))
        let nx = -dy / length * width * 0.5, ny = dx / length * width * 0.5
        let mid = CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2 + length * 0.055)
        let path = CGMutablePath()
        path.move(to: CGPoint(x: a.x + nx * 0.4, y: a.y + ny * 0.4))
        path.addQuadCurve(to: CGPoint(x: b.x + nx, y: b.y + ny), control: CGPoint(x: mid.x + nx, y: mid.y + ny))
        path.addQuadCurve(to: CGPoint(x: b.x - nx, y: b.y - ny), control: CGPoint(x: b.x + dx / length, y: b.y + dy / length))
        path.addQuadCurve(to: CGPoint(x: a.x - nx * 0.4, y: a.y - ny * 0.4), control: CGPoint(x: mid.x - nx, y: mid.y - ny))
        path.closeSubpath()

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        root.isHidden = false
        root.opacity = strength
        ribbon.isHidden = markerStyle == .pointer
        ribbon.frame = frame
        ribbon.startPoint = CGPoint(x: a.x / frame.width, y: a.y / frame.height)
        ribbon.endPoint = CGPoint(x: b.x / frame.width, y: b.y / frame.height)
        ribbonMask.frame = ribbon.bounds
        ribbonMask.path = path
        contact.bounds.size = CGSize(width: 2 + width * 1.65, height: 1 + width)
        contact.position = point
        CATransaction.commit()
    }
}
