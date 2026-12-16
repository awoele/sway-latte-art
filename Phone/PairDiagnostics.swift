#if DEBUG && targetEnvironment(simulator)
import Foundation

/// Read the values actually consumed by the cup. Height and aim must also work when the spout is closed.
final class PairProbe {
    private var seen = 0, lastSeq: Int?, minX = Float(1), maxX = Float(-1)
    private var dryML = 0.0, leftML = 0.0, rightML = 0.0, lastML = 0.0, high = 0.0, lowAfter = 1.0
    private var highSince: Double?, held = false, intermediate = Set<Int>(), stopML: Double?, stopAt: Double?, extraMilk = 0.0
    private var trace: [[Double]] = []
    func sample(_ f: PourFrame, deposited: Double, flow: Double, cursor: SIMD2<Float>?, shownHeight: Double) {
        guard lastSeq != f.seq else { return }; lastSeq = f.seq; seen += 1
        let added = max(0, deposited-lastML); lastML = deposited
        if f.preview == true {
            if let p = cursor { minX = min(minX,p.x); maxX = max(maxX,p.x) }; dryML = max(dryML,deposited)
        }
        if f.armed {
            if let p = cursor, flow > 0 { if p.x < -0.1 { leftML += added }; if p.x > 0.1 { rightML += added } }
            high = max(high,shownHeight)
            if high > 0.6 { lowAfter = min(lowAfter,shownHeight) }
            if shownHeight > 0.6 {
                if let since = highSince, let prev = trace.last, abs(prev[2]-shownHeight) < 0.003 { held = held || f.sent-since >= 0.25 }
                else { highSince = f.sent }
            } else { highSince = nil }
            if (0.18...0.65).contains(shownHeight) { intermediate.insert(Int(shownHeight*100)) }
        }
        trace.append([Double(f.seq),f.sent,shownHeight,flow,added]); if trace.count>256 { trace.removeFirst() }
        if rightML>0 && !f.armed && f.preview != true && flow==0 {
            if stopML == nil { stopML = deposited; stopAt = f.sent }
            extraMilk = max(extraMilk,abs(deposited-(stopML ?? deposited)))
            guard f.sent-(stopAt ?? f.sent) >= 0.40 else { return }
            let dry = minX < -0.2 && maxX > 0.2
            let ok = leftML > 0.1 && rightML > 0.1 && dry && dryML == 0 && high > 0.60 && lowAfter < 0.30 && held && intermediate.count >= 4 && extraMilk == 0
            let d: [String: Any] = ["received":seen,"ml":deposited,"left":leftML>0.1,"right":rightML>0.1,"leftML":leftML,"rightML":rightML,"dryAim":dry,"dryMilkML":dryML,"high":high,"held":held,"lowAfter":lowAfter,"intermediate":intermediate.count,"stopped":true,"afterStopML":extraMilk,"passed":ok,"trace":trace]
            if let url = FileManager.default.urls(for:.documentDirectory,in:.userDomainMask).first?.appendingPathComponent("pair-check.json"), let bytes = try? JSONSerialization.data(withJSONObject:d) { try? bytes.write(to:url,options:.atomic) }
        }
    }
}
#endif
