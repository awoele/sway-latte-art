#if DEBUG && targetEnvironment(simulator)
import SwiftUI
import Combine
import simd
private final class Steps: ObservableObject {
    @Published var n = 0; var requesting = false, handshake = 0, lift = RelativeLift()
    func height(at n: Int) -> Double {
        // Physical height changes over 0.8 s; these are device-frame accelerations in g.
        // Use the same sensor and packet frequencies as the application (50/25 Hz).
        for sub in 0..<2 {
            let t = Double(n*2 + sub)*0.020
            let start = 5.0, lower = 8.0, period = 0.8
            let up = t >= start && t < start+period, down = t >= lower && t < lower+period
            let u = (t-(up ? start : lower))/period
            let vertical = up || down ? (down ? -1.0 : 1.0)*0.13*sin(2*Double.pi*u) : 0
            let gravity=SIMD3<Double>(0,0,-1)
            lift.sample(acceleration:vertical*gravity,gravity:gravity,rotation:.zero,time:t,enabled:n<260)
        }; return lift.height
    }
}
/// Only the simulator renders this diagnostic. The radio path, lift estimator and iPhone rendering are production code.
struct PairDiagnostics: View {
    @ObservedObject var link: PourLink
    @StateObject private var count = Steps()
    let clock = Timer.publish(every:0.04,on:.main,in:.common).autoconnect()
    var body: some View { Text("通信测试 · \(count.n)").onAppear{link.start()}.onReceive(clock){_ in
        let n=count.n; guard link.reachable, n<295 else { return }
        guard count.handshake == 3 else {
            guard !count.requesting, count.handshake >= 0 else { return }; count.requesting=true
            // Phase 0 must not acquire an untouched phone; phase 1 is the deliberate tap;
            // phase 2 must be accepted only now that the phone already uses wrist input.
            let step = count.handshake
            link.requestCanvas(retaining:step != 1) { ok in
                count.requesting=false
                if step == 0 && ok { count.handshake = -1; return }
                if (step == 0 && !ok) || (step != 0 && ok) { count.handshake += 1 }
            }; return
        }
        let dry=n<75, on=(90..<115).contains(n) || (125..<170).contains(n) || (185..<225).contains(n) || (235..<253).contains(n)
        let x = dry ? (n<38 ? 0.29 : 0.71) : (n<121 ? 0.32 : 0.68)
        link.send(x:x,y:n<121 ? 0.4:0.6,flow:on ? 0.65:0,height:count.height(at:n),armed:!dry && n<260,preview:dry)
        count.n += 1
    } }
}
#endif
