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
let checkpoints=[79:"1-mix",145:"2-bloom",245:"3-push",280:"4-cut",317:"5-tip"]
reset();for n in 0...318 { apply(hand(n));if let k=checkpoints[n]{snap(k)};if movie && n%3==0 {snap(String(format:"frame-%03d",n/3),480)}};finish();snap("heart")
if controls {
 for variant in ["no-cut","high-only","offset","free","stack","fern"] { reset()
  if variant=="fern" {for i in 0..<192{let t=Float(i)/191;apply(Hand(p:.init((0.18-0.07*t)*sin(2 * .pi*7*t),0.20-0.76*t),h:0.04,q:0.73))};for i in 0..<50 {let t=Float(i)/49;apply(Hand(p:.init(0,-0.56+1.19*t),h:0.08+0.85*min(1,t*4),q:0.50-0.25*t))}}
  else if variant=="stack" {for (start,move,num,q):(Float,Float,Int,Float) in [(0.16,0.10,70,0.76),(-0.20,0.12,55,0.68),(-0.46,0.14,53,0.64)] {eng.lift();for i in 0..<num{let u=Float(i)/Float(num-1);apply(Hand(p:.init(0,start+move*u),h:0.04,q:q))}};for i in 0..<62{let t=Float(i)/61;apply(Hand(p:.init(0,-0.32+1.04*t),h:0.06+0.88*min(1,t*4),q:0.62-0.38*t))}}
  else {for n in 0...318{var s=hand(n);if variant=="no-cut" && n>245 {break};if variant=="high-only" {s.h=0.98};if variant=="offset" {let t=Float(n)/318;s.p.x += 0.22 + 0.04*sin(t*9);s.p.y-=0.13};if variant=="free" {let t=Float(n)/318;s.p=SIMD2<Float>(0.48*cos(t*7.5),0.40*sin(t*13));s.h = 0.24 + 0.20*sin(t*15);s.q = 0.49};apply(s,variant=="free" ? .free : .straight)}}
  finish();snap(variant)
 }
};print("Rendered to \(out.path)")
