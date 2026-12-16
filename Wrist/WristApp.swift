import SwiftUI

@main
@MainActor
struct WristApp: App {
    @StateObject private var link = PourLink()
    @StateObject private var motion = WristMotion()
    var body: some Scene {
        WindowGroup {
            #if DEBUG && targetEnvironment(simulator)
            if ProcessInfo.processInfo.arguments.contains("--pair-wire-check") { PairDiagnostics(link:link) } else { WristControlView(link:link,motion:motion) }
            #else
            WristControlView(link:link,motion:motion)
            #endif
        }
    }
}

@MainActor
private struct WristControlView: View {
    @ObservedObject var link: PourLink
    @ObservedObject var motion: WristMotion
    @Environment(\.scenePhase) private var scenePhase
    private let amber = Color(red:0.94,green:0.72,blue:0.48)
    private let cream = Color(red:0.98,green:0.94,blue:0.87)
    private var screen: Int { motion.hand == nil ? 0 : (!motion.wristConfirmed ? 1 : (motion.phase == .running ? 4 : (motion.phase == .ready ? 3 : 2))) }

    var body: some View {
        ScrollViewReader { reader in
            ScrollView {
                VStack(alignment:.leading,spacing:7) {
                    HStack(spacing:5) {
                        Image(systemName:"drop.fill").foregroundStyle(amber)
                        Text("腕上奶壶").fontWeight(.semibold)
                        Spacer(minLength:0)
                    }.font(.caption2).foregroundStyle(cream.opacity(0.82)).id("top")
                    switch screen {
                    case 0: handChoice
                    case 1: preparation
                    case 2: calibration
                    case 3: ready
                    default: pouring
                    }
                }.padding(.horizontal,5).padding(.bottom,8).frame(maxWidth:.infinity,alignment:.leading)
            }.onChange(of:screen) { _, _ in reader.scrollTo("top",anchor:.top) }
        }
        .containerBackground(.black.gradient, for:.navigation)
        .onAppear { motion.attach(link); if scenePhase == .active { motion.activate() } }
        .onChange(of:link.reachable) { _,v in motion.connectionChanged(v) }
        .onChange(of:scenePhase) { _,p in if p == .active { motion.activate() } else { motion.deactivate() } }
        .onDisappear { motion.deactivate() }
    }
    @ViewBuilder private var handChoice: some View {
        title("哪只手拿杯？")
        sub("用你习惯倒奶的那只手。")
        action("左手", "hand.raised.fill", "hand.left", flip:true) { motion.choose(.left) }
        action("右手", "hand.raised.fill", "hand.right") { motion.choose(.right) }
    }
    @ViewBuilder private var preparation: some View {
        if let hand = motion.hand {
            title("\(hand.name)拿空杯")
            sub("把表戴在\(hand.wrist)，杯口朝上。")
            if hand != motion.deviceWrist { sub("系统设置为\(motion.deviceWrist.wrist)。请确认表实际戴在\(hand.wrist)。", highlight:true) }
            action("已戴在\(hand.wrist)","checkmark","wrist.confirm",primary:true) { motion.confirmWrist() }
            changeHand
        }
    }
    @ViewBuilder private var calibration: some View {
        let tip = motion.phase == .tip, quick = motion.phase == .recenter
        title(quick ? "扶正就能回来" : (tip ? "像倒奶一样倾杯" : "先把空杯扶正"))
        Label(quick ? "回到原来的握姿" : (tip ? "2 / 2 · 试倾" : "1 / 2 · 零点"), systemImage:tip ? "drop" : "cup.and.saucer").font(.caption2).foregroundStyle(amber)
        sub(quick ? "对准手机杯心，稳住半秒。无需再试倾，也不会自动出奶。" : (tip ? "向倒奶方向倾约 30°，停半秒。校准不会出奶。" : "杯口朝上，对准杯心，稳住半秒。这是起始低位。"))
        if quick { action("已换握法，重校", "scope", "wrist.changedGrip") { motion.startCalibration() } }
        if !motion.note.isEmpty { sub(motion.note,highlight:true) }
        if !motion.sensorAvailable || motion.phase == .idle { action("重试校准","arrow.clockwise","wrist.retry") { motion.startCalibration() } }
        changeHand
    }
    @ViewBuilder private var ready: some View {
        title(motion.previewing ? "试摆中 · 不出奶" : "可以拉花了")
        sub(motion.previewing ? "看着 iPhone 的金色细圈摆腕。即使倾杯也不出奶。" : "先试摆看落点，也可以直接开始。")
        if !link.reachable { sub("请在配对的 iPhone 上打开 Sway，回到杯面。",highlight:true) }
        if !motion.note.isEmpty { sub(motion.note,highlight:true) }
        if !motion.previewing { action("只试落点","scope","wrist.tryAim") { motion.tryAim() }.disabled(!motion.canStart) }
        action("开始拉花","play.fill","wrist.begin",primary:true) { motion.begin() }.disabled(!motion.canStart)
        action("重新校准","scope","wrist.recalibrate") { motion.startCalibration() }
        changeHand
    }
    @ViewBuilder private var pouring: some View {
        HStack(alignment:.firstTextBaseline) {
            title(!motion.released ? "先扶正" : (motion.flow > 0.015 ? "出奶中" : "已停奶"))
            Spacer(minLength:0); Text("\(Int((motion.flow*100).rounded()))%").font(.headline.monospacedDigit()).foregroundStyle(amber)
        }
        ProgressView(value:motion.flow).tint(amber).accessibilityLabel("流量")
        sub(!motion.released ? "回到刚才的起始握姿。" : "摆腕移动落点，倾杯调流量。")
        HStack { Image(systemName:"arrow.up.and.down"); Text("壶高 · 只读"); Spacer(); Text("\(Int((motion.height*100).rounded()))%").monospacedDigit() }
            .font(.caption2).padding(.horizontal,9).frame(minHeight:35).background(.white.opacity(0.1),in:Capsule())
            .accessibilityElement(children:.ignore)
            .accessibilityLabel("壶高，只读").accessibilityValue("\(Int((motion.height*100).rounded()))%")
            .accessibilityIdentifier("wristHeightReadout")
        sub("垂直抬杯升，下放降，停手保持。")
        action("暂停","pause.fill","wrist.pause",primary:true) { motion.pause() }
    }
    private var changeHand: some View {
        Button("更换持杯手") { motion.changeHand() }.font(.caption2).buttonStyle(.plain).foregroundStyle(amber)
            .frame(maxWidth:.infinity,minHeight:30).accessibilityIdentifier("hand.change")
    }
    private func title(_ text: String) -> some View { Text(text).font(.title3.weight(.bold)).foregroundStyle(cream).fixedSize(horizontal:false,vertical:true) }
    private func sub(_ text: String, highlight: Bool = false) -> some View { Text(text).font(.footnote).foregroundStyle(highlight ? amber : .secondary).fixedSize(horizontal:false,vertical:true) }
    private func action(_ name:String,_ icon:String,_ id:String,primary:Bool = false,flip:Bool = false,_ perform:@escaping ()->Void) -> some View {
        Button(action:perform) {
            HStack(spacing:8) { Image(systemName:icon).scaleEffect(x:flip ? -1 : 1,y:1).accessibilityHidden(true); Text(name).fontWeight(.semibold); Spacer(minLength:0) }
                .font(.body).padding(.horizontal,11).frame(maxWidth:.infinity,minHeight:39)
                .foregroundStyle(primary ? .black : cream).background(primary ? amber : Color.white.opacity(0.13),in:Capsule())
        }.buttonStyle(.plain).accessibilityIdentifier(id)
    }
}
