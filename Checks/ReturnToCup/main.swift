import Foundation
import simd
let I=simd_quatd(angle:0,axis:SIMD3(0,1,0)), down=SIMD3<Double>(0,0,-1)
func rot(_ deg:Double,_ axis:SIMD3<Double>)->simd_quatd{simd_quatd(angle:deg * .pi/180,axis:axis)}
func check(_ value:Bool,_ label:String){ if !value { fatalError(label) } }
for h in PourHand.allCases {
 var c=WristPourCore(hand:h,crownOnLeft:false), t=10.0
 func feed(_ att:simd_quatd,_ n:Int,_ world:simd_quatd = I){ for _ in 0..<n { t+=0.02; let a=world*att;c.ingest(.init(attitude:a,gravity:a.inverse.act(down),still:true,time:t)) } }
 let tilt=rot(h.polarity*32,SIMD3(0,1,0)); c.calibrate();feed(I,29);feed(tilt,29);check(c.phase == .ready,"two-step setup");c.begin();feed(I,15);feed(tilt,4);check(c.flow>0,"prior live pour");c.pause();let saved=c
 t+=8;check(c.resumeIfPossible(gap:8,samePlacement:true,now:t),"short break");let yaw=rot(82,SIMD3(0,0,1));feed(tilt,20,yaw);check(c.phase == .recenter && c.flow==0,"tilted return never arms");feed(I,30,yaw);check(c.phase == .ready && !c.released && c.flow==0,"recenter without second tilt"); feed(rot(18,SIMD3(0,0,1)),8,yaw);check(abs(c.x)>0.1 && c.flow==0,"preview tracks swing without milk");feed(tilt,20,yaw);check(c.flow==0,"no automatic resumption, even if tipped");c.begin();feed(I,16,yaw);feed(tilt,4,yaw);check(c.flow>0,"explicit start after re-anchor produces correct sign")
 c=saved;check(!c.resumeIfPossible(gap:46,samePlacement:true,now:t) && c.phase == .neutral,"long interruption requires two poses");c=saved;check(!c.resumeIfPossible(gap:1,samePlacement:false,now:t),"changed wrist/mount disallows shortcut");c=saved;check(c.resumeIfPossible(gap:1,samePlacement:true,now:t),"recenter available");feed(tilt,265);check(c.phase == .neutral && c.flow==0,"unmatched grip expires safely")
}
print("PASS bilateral quick return, changed session heading, dry cursor movement, no automatic milk, explicit restart, different wrist, timeouts.")
