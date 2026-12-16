import Foundation
import CoreGraphics
import ImageIO
import simd
// Run at project root. This exercises 60 Hz engine readings, not repetitions of the 12 fps motion samples.
let base = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
var all = true
for id in ["heart","tulip","leaf","wing","duotulip","quadtulip","twinheart"] {
 let record = try JSONDecoder().decode(CupRecording.self, from: Data(contentsOf: base.appendingPathComponent("Phone/Assets.xcassets/Pour_\(id).dataset/cup.json")))
 let track = try GuidedMotionTrack.decode(Data(contentsOf:base.appendingPathComponent("Phone/Assets.xcassets/Coach_\(id).dataset/cup.json")))
 let engine = LatteFluidEngine(seed:record.seed)!; var coach = GuidedPourCoach(track: track)
 var rawTick=0; var stalled:[String]=[]
 for s in record.steps {
  if s.dt == 0 { engine.releaseTouch();coach.released();continue }
  engine.stepTouch(diskRel:s.diskRel,flow:s.flow,height:s.height,directionMode:s.dirMode,spreadMode:s.spread,dt:s.dt,recordUndo:false,flowFollowsHeight:s.flowFollowsHeight,controls:s.controls ?? .standard)
  let before=coach.cursor
  coach.consume(.init(point:s.diskRel == nil ? nil : engine.nozzleReading?.position,height:Double(s.height),flow:Double(s.flow),down:s.diskRel != nil,dt:Double(s.dt),amount:engine.milkML))
  if rawTick % 30 == 0 && coach.cursor == before && !coach.completed {stalled.append("\(rawTick):\(coach.cursor) \(coach.hint)")};rawTick+=1
 }
 let replay = CupPlayback(record,device:engine.device)!;replay.advance(by:Double(rawTick)/60+1)
 var opts=LatteFluidEngine.RenderOptions(); opts.cupRotation = record.rotation;opts.stageScale=0.88
 let pic = engine.snapshotImage(size:1000,options:opts)!.dataProvider!.data! as Data
 let replayPic = replay.engine.snapshotImage(size:1000,options:opts)!.dataProvider!.data! as Data
 print("\(id): \(rawTick) live ticks, coach \(coach.cursor)/\(track.count), phases \(coach.phaseNumber)/\(coach.phaseCount), milk \(engine.milkML), identical replay \(pic==replayPic); \(coach.hint)")
 if !coach.completed {print(stalled.joined(separator:" | "))}; all = all && coach.completed && replay.finished && pic == replayPic
 // Closed-loop imitation: the learner follows the on-screen cues, not the recording.
 // Use the phone's exact fader response and projection. This is a simulated learner, not a person.
 let copy=LatteFluidEngine(seed:record.seed)!;var guide=GuidedPourCoach(track:track);var h=guide.initialPour.h
 var tip=guide.fingerTarget ?? .zero,previousDown=false,steps=0,mistake=false,recovered=false
 let dt=1.0/60.0
 while let t=guide.target,steps<track.count*5 {
  h=PitcherHeightControl.sliding(target:t.h).advance(from:h,base:t.h,dt:dt)
  var contact:SIMD2<Float>?=nil;let flow=t.down ? t.inputQ : 0
  if let raw=guide.fingerTarget {
   let radius:Float=360*0.95*copy.currentLiquidRadius,fullRadius:Float=360*0.95*LatteFluidEngine.fullLiquidRadius
   // A few pixels of human-like positioning error and a short intentional detour during placement.
   let displacement:Float=(steps >= 15 && steps<24) ? 0.21 : 0.012
   let desired=raw+SIMD2(displacement*cos(Float(steps)*0.32),displacement*sin(Float(steps)*0.27));tip=previousDown ? tip+(desired-tip)*0.82 : desired
   let fixedAxis=FingerPourInput.onScreen(hydraulicAxis:LatteFluidEngine.fixedAxis(degrees:270),rotation:0)
   let lead=min(45,radius*0.24);let screenFinger=tip*radius-fixedAxis*lead
   let target=FingerPourInput.position(screenFinger,fullRadius:fullRadius,liquidRadius:radius,rotation:0,leadAlong:fixedAxis,offset:lead)
   contact=FingerPourInput.liquidPosition(target,radiusRatio:copy.currentLiquidRadius/LatteFluidEngine.fullLiquidRadius,limit:0.985)
  } else if previousDown { copy.releaseTouch();guide.released() }
  copy.stepTouch(diskRel:contact,flow:Float(flow),height:Float(h),directionMode:record.steps[0].dirMode,spreadMode:t.spread.flatMap(LatteFluidEngine.SpreadMode.init(rawValue:)) ?? record.steps[0].spread,dt:Float(dt),recordUndo:false,flowFollowsHeight:false,controls:record.steps[0].controls ?? .standard)
  let at=guide.cursor;guide.consume(.init(point:contact == nil ? nil : copy.nozzleReading?.position,height:h,flow:flow,down:t.down,dt:dt,amount:copy.milkML))
  if steps>=15 && steps<24 && guide.cursor==at {mistake=true};if steps>=24 && mistake && guide.cursor>at {recovered=true}
  previousDown=t.down;steps+=1
 }
 let result=copy.snapshotImage(size:1000,options:opts)!, bytes=result.dataProvider!.data! as Data
 // Only within the coffee disk. White milk is bright in all three channels, unlike brown crema.
 var common=0,combined=0;let aa=[UInt8](pic),bb=[UInt8](bytes)
 for y in 180..<820 {for x in 180..<820 where (x-500)*(x-500)+(y-500)*(y-500)<315*315 {
  let i=(y*1000+x)*4;let u=min(aa[i],aa[i+1],aa[i+2])>180,v=min(bb[i],bb[i+1],bb[i+2])>180
  if u && v {common+=1};if u || v {combined+=1}
 }};let iou=Double(common)/Double(max(1,combined))
 if CommandLine.arguments.count>1 {let url=URL(fileURLWithPath:CommandLine.arguments[1]).appendingPathComponent(id+".png");let output=CGImageDestinationCreateWithURL(url as CFURL,"public.png" as CFString,1,nil)!;CGImageDestinationAddImage(output,result,nil);precondition(CGImageDestinationFinalize(output))}
 print("\(id) guided imitation \(guide.cursor)/\(track.count), recovered: \(recovered), milk \(copy.milkML), milk-mask IoU \(iou), \(guide.hint)");all = all && guide.completed && recovered && iou>0.55
};exit(all ? 0 : 1)
