import Foundation
import Combine
import CoreMotion
import WatchKit
import simd

@MainActor
final class WristMotion: ObservableObject {
    @Published private(set) var hand = UserDefaults.standard.string(forKey:"PourWrist.pouringHand").flatMap(PourHand.init(rawValue:))
    @Published private(set) var wristConfirmed = false
    @Published private(set) var deviceWrist: PourHand = .left
    @Published private(set) var phase: WristPourCore.Phase = .idle
    @Published private(set) var sensorAvailable = false
    @Published private(set) var released = false
    @Published private(set) var previewing = false
    @Published private(set) var height = 0.06
    @Published private(set) var flow = 0.0
    @Published private(set) var note = ""
    private var core = WristPourCore(hand:.left,crownOnLeft:false), lift = RelativeLift()
    private let manager = CMMotionManager()
    private weak var link: PourLink?
    private var startRequest: UUID?, timer: Timer?, active = false, connected = false, sampling = false
    private var generation = UUID(), lastArrival = -Double.infinity
    private var suspendedAt: Double?, suspendedCrown = false, suspendedWrist: PourHand?, suspendedHand: PourHand?
    private var restoreCanvas = false, canvasHadConsent = false, pendingAutoPreview = false
    private var clock: Double { ProcessInfo.processInfo.systemUptime }
    private var fresh: Bool { (0..<0.25).contains(clock-lastArrival) }
    var canStart: Bool { active && wristConfirmed && hand != nil && phase == .ready && sensorAvailable && connected }
    func attach(_ link: PourLink) { self.link = link; link.start(); connectionChanged(link.reachable) }
    func activate() {
        guard !active else { return }; active = true
        let d = WKInterfaceDevice.current(), crown = d.crownOrientation == .left
        deviceWrist = d.wristLocation == .right ? .right : .left; sensorAvailable = manager.isDeviceMotionAvailable
        note = ""; let same = suspendedHand == hand && suspendedWrist == deviceWrist && suspendedCrown == crown
        if let at = suspendedAt, hand != nil, sensorAvailable, core.resumeIfPossible(gap:clock-at,samePlacement:same,now:clock) {
            suspendedAt = nil; wristConfirmed = true; pendingAutoPreview = restoreCanvas; publish(); startSampling(); return
        }
        suspendedAt = nil; restoreCanvas = false; pendingAutoPreview = false; wristConfirmed = false; resetCore()
    }
    func choose(_ selected: PourHand) {
        cancelSession(); hand = selected; UserDefaults.standard.set(selected.rawValue,forKey:"PourWrist.pouringHand")
        wristConfirmed = false; note = ""; resetCore()
    }
    func changeHand() {
        cancelSession(); wristConfirmed = false; hand = nil; UserDefaults.standard.removeObject(forKey:"PourWrist.pouringHand"); note = ""; resetCore()
    }
    func confirmWrist() { guard active, hand != nil else { return }; wristConfirmed = true; startCalibration() }
    func startCalibration() {
        guard active, wristConfirmed, hand != nil else { return }; cancelSession(); resetCore(); core.calibrate(); publish()
        sensorAvailable = manager.isDeviceMotionAvailable
        guard sensorAvailable else { note = "未收到腕部动作。请在 Apple Watch 真机上校准。"; return }
        note = ""; startSampling()
    }
    func tryAim() { requestCanvas(previewOnly:true) }
    func begin() { requestCanvas(previewOnly:false) }
    private func requestCanvas(previewOnly: Bool, retaining: Bool = false) {
        guard canStart, fresh, link?.reachable == true else { note = "请打开 iPhone 杯面，握稳再试。"; return }
        guard startRequest == nil else { return }; let id = UUID(); startRequest = id; note = "正在连接手机杯面…"
        link?.requestCanvas(retaining:retaining) { [weak self] accepted in
            guard let self, self.startRequest == id else { return }; self.startRequest = nil
            guard accepted, self.canStart, self.fresh, self.link?.reachable == true else { self.note = retaining ? "已扶正，点「只试落点」或「开始拉花」接手。" : "请回到 iPhone 杯面；杯满时先换杯。"; return }
            self.note = ""; self.canvasHadConsent = true; self.previewing = previewOnly
            if !previewOnly { self.core.begin(); WKInterfaceDevice.current().play(.start) }
            self.publish(); self.send()
        }
    }
    func pause(_ why: String = "已暂停") {
        startRequest = nil; pendingAutoPreview = false; previewing = false; core.pause(); lift.reset(height:height); publish(); note = why; send()
    }
    func deactivate() {
        guard active else { return }
        if wristConfirmed, phase == .ready || phase == .running {
            suspendedAt = clock; suspendedHand = hand; suspendedWrist = deviceWrist
            suspendedCrown = WKInterfaceDevice.current().crownOrientation == .left; restoreCanvas = canvasHadConsent
        } else { suspendedAt = nil; restoreCanvas = false }
        pause(""); active = false; stopSampling(); wristConfirmed = false; canvasHadConsent = false
    }
    func connectionChanged(_ ok: Bool) {
        guard connected != ok else { return }; connected = ok
        if !ok { pause("与 iPhone 断开，已停奶。"); canvasHadConsent = false } else { note = "" }
    }
    private func cancelSession() { pause(""); stopSampling(); suspendedAt = nil; restoreCanvas = false; canvasHadConsent = false }
    private func resetCore() {
        core = WristPourCore(hand:hand ?? .left,crownOnLeft:WKInterfaceDevice.current().crownOrientation == .left)
        lift.reset(height:0.06); publish()
    }
    private func startSampling() {
        guard !sampling else { return }; sampling = true; generation = UUID(); let token = generation
        manager.deviceMotionUpdateInterval = 1/50
        manager.startDeviceMotionUpdates(using:.xArbitraryZVertical,to:.main) { [weak self] data,error in
            Task { @MainActor [weak self] in
                guard let self, self.active, self.sampling, self.generation == token else { return }
                if error != nil { self.failSensor(); return }; guard let d = data else { return }
                let q=d.attitude.quaternion, g=d.gravity, w=d.rotationRate, a=d.userAcceleration
                self.receive(.init(attitude:.init(ix:q.x,iy:q.y,iz:q.z,r:q.w),gravity:.init(g.x,g.y,g.z),still:simd_length(SIMD3(w.x,w.y,w.z))<0.35 && simd_length(SIMD3(a.x,a.y,a.z))<0.17,time:d.timestamp),acceleration:.init(a.x,a.y,a.z),rotation:.init(w.x,w.y,w.z))
            }
        }
        let t=Timer(timeInterval:1/25,repeats:true) { [weak self] _ in Task { @MainActor [weak self] in self?.tick() } }; timer=t; RunLoop.main.add(t,forMode:.common)
    }
    private func receive(_ s:CupReading, acceleration:SIMD3<Double>, rotation:SIMD3<Double>) {
        guard s.valid, simd_length(acceleration).isFinite, simd_length(rotation).isFinite else { failSensor(); return }
        guard s.time > core.lastTime, (0..<0.25).contains(clock-s.time) else { return }
        let before = core.phase; lastArrival = s.time; core.ingest(s)
        if before == .recenter && core.phase == .neutral { pendingAutoPreview = false; restoreCanvas = false; canvasHadConsent = false; lift.reset(height:0.06); note = "握姿已变化，请重新扶正、试倾。" }
        if before == .running && core.phase != .running { previewing = false; startRequest = nil }
        lift.sample(acceleration:acceleration,gravity:s.gravity,rotation:rotation,time:s.time,enabled:connected && wristConfirmed && ((core.phase == .running && core.released) || (core.phase == .ready && previewing)))
        publish()
        if before != phase {
            if phase == .tip { note = ""; WKInterfaceDevice.current().play(.click) }
            if phase == .ready { note = ""; WKInterfaceDevice.current().play(before == .running ? .stop : .success) }
        }
        if phase == .ready && pendingAutoPreview && connected { pendingAutoPreview = false; requestCanvas(previewOnly:true,retaining:true) }
    }
    private func stopSampling() { generation = UUID(); sampling = false; manager.stopDeviceMotionUpdates(); timer?.invalidate(); timer=nil; lastArrival = -.infinity }
    private func failSensor() { cancelSession(); sensorAvailable=false; resetCore(); note="动作读取中断，请检查运动权限并重新校准。" }
    private func tick() {
        guard active,sampling else { return }; if let link { connectionChanged(link.reachable) }
        if !fresh, phase == .running || previewing { pause("动作信号中断，已停奶。") }; send()
    }
    private func publish() {
        if phase != core.phase { phase = core.phase }; if released != core.released { released = core.released }; if flow != core.flow { flow = core.flow }; if height != lift.height { height = lift.height }
    }
    private func send() {
        let ok = active && connected && wristConfirmed && fresh
        let armed = ok && phase == .running && released, dry = ok && phase == .ready && previewing
        link?.send(x:(core.x+1)/2,y:(core.y+1)/2,flow:armed ? flow : 0,height:height,armed:armed,preview:dry)
    }
}
