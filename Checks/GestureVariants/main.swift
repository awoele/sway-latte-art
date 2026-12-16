import Foundation
import CoreGraphics
import ImageIO
import simd
let args=CommandLine.arguments
let out=URL(fileURLWithPath:args[1]); try! FileManager.default.createDirectory(at:out, withIntermediateDirectories:true)
let eng=LatteFluidEngine()!
let fps=60
let controls = !args.contains("--just-heart")
let movie = args.contains("--sequence")
func snap(_ name:String,_ size:Int=640){var opt=LatteFluidEngine.RenderOptions();opt.cupRotation = -.pi/2;opt.stageScale=0.88
 let image=eng.snapshotImage(size:size,options:opt)!;let sink=CGImageDestinationCreateWithURL(out.appendingPathComponent(name+".png") as CFURL,"public.png" as CFString,1,nil)!;CGImageDestinationAddImage(sink,image,nil);precondition(CGImageDestinationFinalize(sink))}
struct Hand {var p:SIMD2<Float>;var h:Float;var q:Float}
let dt:Float=1/60
func hand(_ n:Int)->Hand{let t=Float(n)/60
 if t<1.35 {let u=t/1.35;let a=u*2 * .pi;return Hand(p:.init(0.22*sin(a)*(1-u),-0.19+0.16*(1-cos(a))*(1-u)),h:.init(0.87),q:.init(0.55))}
 if t<1.75 {let u=(t-1.35)/0.4;return Hand(p:.init(0,-0.19-0.03*u),h:0.87-0.83*u,q:0.55+0.31*u)}
 if t<4.1 {let u=(t-1.75)/2.35;return Hand(p:.init(0,-0.22+0.11*u),h:0.04,q:0.86)}
 if t<4.45 {let u=(t-4.1)/0.35;return Hand(p:.init(0,-0.11+0.14*u),h:0.04+0.77*u,q:0.86-0.42*u)}
 let u=min(1,(t-4.45)/0.85);return Hand(p:.init(0,0.03+0.66*u),h:0.81+0.15*u,q:0.44-0.18*u)}
func apply(_ s:Hand,_ mode:LatteFluidEngine.PourDirectionMode = .straight){eng.step(diskRel:.init(-s.p.y,s.p.x),flow:s.q,height:s.h,directionMode:mode,dt:dt,waitUntilCompleted:true)}
func reset(){eng.reset(newSeed:false)}
func finish(){eng.lift();for _ in 0..<16 {eng.step(diskRel:nil,flow:0,height:0,dt:dt,recordUndo:false,waitUntilCompleted:true)}}
let records:[(String,Int,Float,Float,Float,Float)] = [("standard",192,7,0.18,0.73,1),("slow",258,5,0.17,0.57,1),("mirror",192,7,0.18,0.73,-1),("wide",174,6,0.24,0.68,1),("straight",192,0,0,0.73,1)]
for (tag,count,cycles,amp,q,sign) in records {reset();for i in 0..<count {let t=Float(i)/Float(count-1);apply(Hand(p:.init(sign*(amp*(1-0.389*t))*sin(2 * .pi*cycles*t),0.20-0.76*t),h:0.04,q:q));if i==count/3-1 {snap(tag+"-one")}};snap(tag+"-pre");for i in 0..<50{let t=Float(i)/49;apply(Hand(p:.init(0,-0.56+1.19*t),h:0.08+0.85*min(1,t*4),q:0.5-0.25*t))};finish();snap(tag+"-post")};print("Gesture variations produced; arbitrary x/y/height/flow only")
