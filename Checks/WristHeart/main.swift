// macOS + Metal. Synthetic wrist kinematics only (not a replay of a person's motion).
// swiftc -O Core/LatteFluidEngine.swift Wrist/WristPourCore.swift Wrist/RelativeLift.swift Checks/WristHeart/main.swift -o /tmp/wrist-heart
import CoreGraphics
import Foundation
import simd

let dt = 1.0/50, down = SIMD3<Double>(0,0,-1), pitch = SIMD3<Double>(0,1,0), vertical = SIMD3<Double>(0,0,1)
func rot(_ deg:Double,_ axis:SIMD3<Double>) -> simd_quatd { simd_quatd(angle:deg * .pi/180,axis:axis) }
func smooth(_ f:Double)->Double { let u=min(1,max(0,f)); return u*u*(3-2*u) }
func accel(_ d:Double,_ t:Double,_ duration:Double)->Double { let u = t/duration; guard u>0 && u<1 else {return 0}; return d*(60*u-180*u*u+120*u*u*u)/(duration*duration*9.80665) }
func pixels(_ engine:LatteFluidEngine) -> Data { var options=LatteFluidEngine.RenderOptions(); options.showCup=false; let image=engine.snapshotImage(size:256,options:options)!; return image.dataProvider!.data! as Data }
func expect(_ ok:Bool, _ label:String) { if !ok {fputs("FAIL: \(label)\n",stderr);exit(1)} }
guard let engine=LatteFluidEngine() else {fputs("Metal unavailable\n",stderr);exit(1)}
var bilateral:[(Double,Data)] = []
for hand in PourHand.allCases {
    engine.reset(newSeed:false)
    var core=WristPourCore(hand:hand,crownOnLeft:false), lift=RelativeLift(), t=10.0, prev=rot(0,pitch)
    // Compose a cup tip and an independent lateral swing. Derive gravity/rotation in the watch's coordinates.
    func sample(_ tip:Double=0, _ yaw:Double=0, _ up:Double=0, render:Bool=false) {
        let q=rot(yaw,vertical)*rot(tip*hand.polarity,pitch), g=q.inverse.act(down), d=(prev.inverse*q).normalized
        let spin=simd_length(d.imag)>1e-8 ? simd_normalize(d.imag)*(2*atan2(simd_length(d.imag),d.real)/dt) : .zero
        t += dt; core.ingest(.init(attitude:q,gravity:g,still:simd_length(spin)<0.35 && abs(up)<0.17,time:t)); prev=q
        let run=core.phase == .running && core.released
        lift.sample(acceleration:g*up,gravity:g,rotation:spin,time:t,enabled:run || core.phase == .ready)
        if render { let flow=run ? Float(core.flow) : 0; let p=SIMD2<Float>(Float(core.x/0.95),Float(core.y/0.95)); engine.step(diskRel:flow>0.025 ? p:nil,flow:flow,height:Float(lift.height),dt:Float(dt),waitUntilCompleted:true) }
    }
    core.calibrate(); for _ in 0..<30 {sample()}; for _ in 0..<32 {sample(34)}; expect(core.phase == .ready,"calibrated")
    let empty=pixels(engine);for n in 0..<55 {sample(28,18*sin(Double(n)*0.09),render:true)}
    expect(pixels(engine)==empty && engine.milkML==0,"no marks from tilted dry rehearsal")
    core.begin(); for _ in 0..<24 {sample(render:true)};expect(core.released,"upright first")
    for i in 0..<42 {let s=Double(i)*dt;sample(25*smooth(s/0.35),-7,accel(0.13,s,0.70),render:true)}
    let mixHeight=lift.height;expect(mixHeight>0.65 && engine.milkML>1,"raised mix")
    for _ in 0..<18 {sample(25,-7,render:true)}
    for i in 0..<43 {let s=Double(i)*dt;sample(25+8*smooth(s/0.65),-7,accel(-0.13,s,0.70),render:true)}
    expect(lift.height<0.26,"lower continuously for white bloom")
    for i in 0..<105 {sample(33,-7+3*smooth(Double(i)/104),render:true)}
    let bloom=pixels(engine), before=engine.milkML, fullFlow=core.flow, startX=core.x
    for i in 0..<66 {let s=Double(i)*dt;sample(33-13*smooth(s/0.44),-4+30*smooth(s/1.27),accel(0.13,s,0.70),render:true)}
    let cut=pixels(engine)
    expect(lift.height>0.65 && core.flow<fullFlow*0.6 && core.flow>0.08 && abs(core.x-startX)>0.50,"raised thin moving cut")
    expect(engine.milkML>before+0.2 && cut != bloom && bloom != empty,"real rendered bloom and cut are distinct")
    for _ in 0..<30 {sample(0,26,render:true)};let end=engine.milkML, stopped=pixels(engine)
    for _ in 0..<40 {sample(0,20,render:true)}
    expect(core.flow==0 && end==engine.milkML && stopped==pixels(engine),"upright freezes milk and cup surface")
    bilateral.append((end,stopped));print(String(format:"PASS %@ synthetic wrist: high %.2f, final %.2f, deposited %.2f mL; thin cut and stopped pixels checked",hand.rawValue,mixHeight,lift.height,end))
}
expect(abs(bilateral[0].0-bilateral[1].0)<0.05,"same intended path deposits equal volume with either hand")
print("PASS: bilateral mixed wrist-to-Metal gesture; not a physical hand-feel or shape-quality claim.")
