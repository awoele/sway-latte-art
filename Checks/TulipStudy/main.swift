// macOS: swiftc -O Core/LatteFluidEngine.swift Phone/CupRecording.swift Checks/TulipStudy/main.swift -o study
// study recipes.json output/ [full] — all images come directly from the unmodified production solver.
import Foundation
import CoreGraphics
import ImageIO
import simd
struct Recipe:Codable { var id:String;var base:Int;var baseQ:Float;var start:[Float];var push:[Float];var ticks:[Int];var q:[Float];var amp:Float;var cycles:Float;var spread:Int;var cutEnd:Float;var cutFrames:Int;var cutQ:Float;var cutLead:Int;var cutH:Float;var offset:Float;var crown:Float?;var cutRise:Float?;var notch:Float? }
let args=CommandLine.arguments, full=args.count>3, out=URL(fileURLWithPath:args[2],isDirectory:true)
let recipes=try JSONDecoder().decode([Recipe].self,from:Data(contentsOf:URL(fileURLWithPath:args[1])))
let e=LatteFluidEngine(seed:6)!, dt:Float=1/60
var options=LatteFluidEngine.RenderOptions(); options.cupRotation = -.pi/2;options.stageScale=0.87
func save(_ cg:CGImage,_ dest:URL){let d=CGImageDestinationCreateWithURL(dest as CFURL,"public.png" as CFString,1,nil)!;CGImageDestinationAddImage(d,cg,nil);precondition(CGImageDestinationFinalize(d))}
for r in recipes {
 e.reset(newSeed:false);let dir=out.appendingPathComponent(r.id,isDirectory:true);try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
 var rec=[RecordedStep](), breaks=[Int]();let ctrl=LatteFluidEngine.PourControls(angleDegrees:270);let spread=LatteFluidEngine.SpreadMode(rawValue:r.spread)!
 func sample(_ point:SIMD2<Float>?,_ q:Float,_ h:Float){e.stepTouch(diskRel:point,flow:q,height:h,directionMode:.straight,spreadMode:spread,dt:dt,recordUndo:false,controls:ctrl);rec.append(.init(diskRel:point,flow:q,height:h,dirMode:.straight,spread:spread,tool:.pour,dt:dt,touchTarget:true,controls:ctrl))}
 func release(_ n:Int){e.releaseTouch();rec.append(.init(diskRel:nil,flow:0,height:0.06,dirMode:.straight,spread:spread,tool:.pour,dt:0,touchTarget:true,controls:ctrl));for _ in 0..<n{sample(nil,0,0.06)}}
 func frame(_ name:String){breaks.append(rec.count);if full {save(e.snapshotImage(size:1000,options:options)!,dir.appendingPathComponent(name+".png"))}}
 func pos(_ y:Float,_ x:Float=0)->SIMD2<Float>{SIMD2(-y+r.offset,x)} // rendered axial progress points downward; phone jet pushes left.
 for i in 0..<r.base {let t=Float(i)/Float(r.base-1),a=t*4*Float.pi;sample(SIMD2(0.33*cos(a)*(1-0.5*t),0.33*sin(a)*(1-0.5*t)),r.baseQ,0.96)};release(12)
 for j in 0..<3 {
  for i in 0..<r.ticks[j] {let u=Float(i)/Float(r.ticks[j]-1),z=u*u*(3-2*u),w=j==0 ? r.amp*sin(u*2*Float.pi*r.cycles)*sin(Float.pi*u):(j==2 ? (r.crown ?? 0)*sin(2*Float.pi*u)*sin(Float.pi*u):0);let dip=j==2 ? (r.notch ?? 0)*sin(2*Float.pi*u)*sin(2*Float.pi*u):0; sample(pos(r.start[j]+r.push[j]*z-dip,w),r.q[j],0.05)}
  frame(["base","second","third"][j]);if j != 2 {release(13)}
 }
 let y=r.start[2]+r.push[2]
 for i in 0..<r.cutLead {let t=Float(i+1)/Float(r.cutLead);sample(pos(y),r.q[2]+(r.cutQ-r.q[2])*t,0.05+(r.cutH-0.05)*t)}
 for i in 0..<r.cutFrames {let t=Float(i+1)/Float(r.cutFrames);sample(pos(y+(r.cutEnd-y)*t),r.cutQ*(1-0.55*t),min(1,r.cutH+(r.cutRise ?? 0.6)*t))};release(20)
 let target=e.snapshotImage(size:full ? 1000:400,options:options)!;save(target,dir.appendingPathComponent("final.png"));precondition(e.milkML<89.7)
 if full { let recording=CupRecording(seed:6,rotation:options.cupRotation,steps:rec);try recording.validate();let data=try JSONEncoder().encode(recording);try data.write(to:dir.appendingPathComponent("pour.json"));let player=CupPlayback(try JSONDecoder().decode(CupRecording.self,from:data),device:e.device)!;player.advance(by:Double(rec.count)/60+1);precondition(player.finished && player.engine.snapshotImage(size:1000,options:options)!.dataProvider!.data! as Data == target.dataProvider!.data! as Data);try JSONSerialization.data(withJSONObject:["steps":rec.count,"breaks":breaks,"milkML":e.milkML,"frameRate":60,"angleDegrees":270,"tool":"pour","cutAndRelease":true,"replayPixelIdentical":true],options:.prettyPrinted).write(to:dir.appendingPathComponent("verification.json")) }
 print(r.id,String(format:"%.1f",e.milkML),"mL");fflush(stdout)
}
