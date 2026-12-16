import Foundation
import CoreGraphics
import ImageIO
import simd
// swiftc -O Core/LatteFluidEngine.swift Phone/CupRecording.swift Checks/VisualAtlas/main.swift -o atlas
// atlas manifest.json output/ [full]; all imagery comes from the app's touch solver.
struct Spec:Codable { let id:String,trace:String,seed:Float;let phases:[String],starts:[Int] }
struct Metric:Codable {let volume:Double;let spread:Int;let x,y,h,q,diskX,diskY,inputQ,fingerX,fingerY:Float;let down:Bool;let phase:Int}
struct Film:Codable {let fps:Double;let count,columns,rows:Int;let phases:[String];let samples:[Metric]}
func save(_ image:CGImage,_ dest:URL){let d=CGImageDestinationCreateWithURL(dest as CFURL,"public.png" as CFString,1,nil)!;CGImageDestinationAddImage(d,image,nil);precondition(CGImageDestinationFinalize(d))}
let args=CommandLine.arguments, full=args.count>3, src=URL(fileURLWithPath:args[1]),out=URL(fileURLWithPath:args[2],isDirectory:true)
let specs=try JSONDecoder().decode([Spec].self,from:Data(contentsOf:src));let encoder=JSONEncoder();encoder.outputFormatting=[.sortedKeys]
for spec in specs {
 let rec=try JSONDecoder().decode(CupRecording.self,from:Data(contentsOf:src.deletingLastPathComponent().appendingPathComponent(spec.trace)));try rec.validate();precondition(rec.seed==spec.seed && spec.starts.count==spec.phases.count && !spec.starts.isEmpty)
 let engine=LatteFluidEngine(seed:rec.seed)!;let dir=out.appendingPathComponent(spec.id);try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
 var work=LatteFluidEngine.RenderOptions();work.cupRotation = LatteFluidEngine.servingRotation;work.stageScale=0.88;var practice=work;practice.cupRotation=LatteFluidEngine.servingRotation;practice.stageScale=0.91
 var film=[Metric](), live=[Metric](), tick=0;let stride=5;var lastP=SIMD2<Float>(repeating:0.5)
 for (i,s) in rec.steps.enumerated(){precondition(s.touchTarget && s.tool == .pour && (s.dt==0 || abs(s.dt-1/60)<0.000001));if s.dt==0 {engine.releaseTouch();continue};engine.stepTouch(diskRel:s.diskRel,flow:s.flow,height:s.height,directionMode:s.dirMode,spreadMode:s.spread,dt:s.dt,recordUndo:false,flowFollowsHeight:s.flowFollowsHeight,controls:s.controls ?? .standard)
  if full {let ph=spec.starts.lastIndex(where:{$0<=i}) ?? 0;let read=engine.nozzleReading
   if let r=read {lastP=SIMD2(repeating:0.5)+SIMD2(r.position.y,-r.position.x)*(practice.stageScale*engine.currentLiquidRadius)}
   let contact=s.diskRel != nil && (read?.inContact ?? false);let v=Metric(volume:engine.milkML,spread:s.spread.rawValue,x:lastP.x,y:lastP.y,h:s.height,q:contact ? (read?.flow ?? 0):0,diskX:read?.position.x ?? 0,diskY:read?.position.y ?? 0,inputQ:s.flow,fingerX:s.diskRel?.x ?? 0,fingerY:s.diskRel?.y ?? 0,down:contact,phase:ph);live.append(v); if tick%stride==0 || i==rec.steps.count-1 {film.append(v);save(engine.snapshotImage(size:320,options:practice)!,dir.appendingPathComponent(String(format:"F%03d.png",film.count-1)))}
  };tick+=1
 }
 let side=full ? 1000:400;let img=engine.snapshotImage(size:side,options:work)!;save(img,dir.appendingPathComponent("final.png"));print(spec.id,String(format:"%.2f",engine.milkML));fflush(stdout)
 if full {let replay=CupPlayback(rec,device:engine.device)!;replay.advance(by:Double(tick)/60+1);precondition(replay.finished && replay.engine.snapshotImage(size:side,options:work)!.dataProvider!.data! as Data==img.dataProvider!.data! as Data);precondition(Set(film.map(\.phase))==Set(spec.phases.indices));let n=live.count;let dense=Film(fps:60,count:n,columns:n,rows:1,phases:spec.phases,samples:live);try encoder.encode(dense).write(to:dir.appendingPathComponent("coach.json"));let cols=Int(ceil(sqrt(Double(film.count))));let m=Film(fps:12,count:film.count,columns:cols,rows:(film.count+cols-1)/cols,phases:spec.phases,samples:film);try encoder.encode(m).write(to:dir.appendingPathComponent("motion.json"));try JSONSerialization.data(withJSONObject:["recordedEvents":rec.steps.count,"milkML":engine.milkML,"source":"LatteFluidEngine.stepTouch","pixelIdenticalReplay":true,"width":side,"workRotation":work.cupRotation,"practiceRotation":practice.cupRotation,"practiceFrames":film.count],options:.prettyPrinted).write(to:dir.appendingPathComponent("verification.json"))}
}
