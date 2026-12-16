import Foundation
import simd

typealias V = SIMD2<Float>
let dt:Float=1/60
let e=LatteFluidEngine(seed:0)!
func centroid(_ rotation:Float) -> V {
    var opt=LatteFluidEngine.RenderOptions(); opt.cupRotation=rotation
    let n=240, im=e.snapshotImage(size:n,options:opt)!, b=im.dataProvider!.data! as Data
    var sum=V.zero, w:Float=0
    for y in 0..<n {for x in 0..<n {
        let p=V(Float(x)+0.5-Float(n)/2,Float(y)+0.5-Float(n)/2)
        guard simd_length(p)<Float(n)*e.currentLiquidRadius*0.93 else {continue}
        let i=(y*n+x)*4
        guard b[i+1]>145 && b[i+2]>100 && Int(b[i])-Int(b[i+2])<96 else {continue}
        sum+=p;w+=1
    }}
    precondition(w>150,"no real foam detected"); return sum/w
}
for degrees:Float in [0,90,180,270] {
    e.reset(newSeed:false)
    for _ in 0..<70 { e.stepTouch(diskRel:.zero,flow:0.84,height:0,dt:dt,recordUndo:false,controls:.init(angleDegrees:degrees)) }
    let read=e.nozzleReading!; precondition(read.inContact && read.flow>0.8 && simd_length(read.position)<0.00001)
    for rot:Float in [0,.pi/2,0.41] {
        let expected=FingerPourInput.onScreen(hydraulicAxis:read.hydraulicAxis,rotation:rot), actual=centroid(rot)
        print("\(Int(degrees))° cup \(rot) → white offset \(actual), dot \(simd_dot(expected,actual))")
        precondition(simd_dot(expected,actual)>2 && simd_dot(expected,simd_normalize(actual))>0.93,"foam did not travel in displayed direction")
    }
}
e.reset(newSeed:false)
let follow=LatteFluidEngine.PourControls(continuousFollow:true)
func step(_ p:V){e.stepTouch(diskRel:p,flow:0.8,height:0,directionMode:.free,dt:dt,recordUndo:false,controls:follow)}
for k in 0..<40 { step(V(0,-0.3+Float(k)*0.012)) }
precondition(e.nozzleReading!.hydraulicAxis.y < -0.99,"follow must reverse an exactly opposed initial heading")
for k in 0..<40 { step(V(Float(k)*0.012,0.168)) }
precondition(e.nozzleReading!.hydraulicAxis.x > 0.98,"follow must track turns")
let heading=e.retainedHydraulicAxis
for _ in 0..<25 {step(V(0.468,0.168))}
precondition(simd_dot(heading,e.retainedHydraulicAxis)>0.98)
e.releaseTouch();precondition(!e.nozzleReading!.inContact)
let old=try JSONDecoder().decode(LatteFluidEngine.PourControls.self,from:Data("{\"angleDegrees\":20,\"pace\":1}".utf8));precondition(old.continuousFollow==nil)
print("PASS: GPU foam projection, live hydraulic axis, 180° follow, retention on pause and old recording defaults")

// The display and solver must agree at TOUCH DOWN, throughout a retreat and after rotating the cup.
for a:Float in [270,45,90] {
    for rotation:Float in [0,.pi/2,-0.73] {
        e.reset(newSeed:false)
        let local=FingerPourInput.localGripDegrees(screenDegrees:a,rotation:rotation)
        let ctrl=LatteFluidEngine.PourControls(fingerBearing:local)
        let unrotated=FingerPourInput.onScreen(hydraulicAxis:LatteFluidEngine.fixedAxis(degrees:a), rotation:0)
        for i in 0..<110 {
            let x:Float = i<24 ? 0 : i<54 ? -Float(i-24)*1.1 : i<84 ? -33+Float(i-54)*1.6 : 15
            let p=V(x,8), projected=FingerPourInput.position(p,fullRadius:140,liquidRadius:108,rotation:rotation,leadAlong:unrotated,offset:45)
            let lead=FingerPourInput.rotate(projected*140,by:rotation)-p
            precondition(simd_length(lead-unrotated*45)<0.0002,"wrong side of finger")
            e.stepTouch(diskRel:projected,flow:0.82,height:0.04,directionMode:.free,dt:dt,recordUndo:false,controls:ctrl)
            let screen=FingerPourInput.onScreen(hydraulicAxis:e.nozzleReading!.hydraulicAxis,rotation:rotation)
            precondition(simd_dot(screen,unrotated) > 0.9999,"grip flipped on contact or retreat: \(i)")
        }
        e.releaseTouch()
    }
}
// The bearing survives Codable/save/load; recorded image matches the real free-mode cup.
e.reset(newSeed:false)
var frames:[RecordedStep]=[]
for i in 0..<96 {
    let p=V(0.2-abs(Float(i-48))/120,0.05),ctrl=LatteFluidEngine.PourControls(fingerBearing:i<70 ? 270:232)
    e.stepTouch(diskRel:p,flow:0.70,height:0.10,directionMode:.free,spreadMode:.normal,dt:dt,recordUndo:false,controls:ctrl)
    frames.append(.init(diskRel:p,flow:0.70,height:0.10,dirMode:.free,spread:.normal,tool:.pour,dt:dt,touchTarget:true,controls:ctrl))
}
let c=CupRecording(seed:0,rotation:0,steps:frames);precondition(c.version==3);try c.validate()
let player=CupPlayback(try JSONDecoder().decode(CupRecording.self,from:JSONEncoder().encode(c)),device:e.device)!;player.advance(by:2)
precondition(player.finished && player.engine.snapshotImage(size:400)!.dataProvider!.data! as Data == e.snapshotImage(size:400)!.dataProvider!.data! as Data)
print("PASS: projected lead / actual hydraulic axis at first touch, hold, retreat, side-sweep, three orientations, rotated cup, manual reorientation and pixel-identical v3 replay")
