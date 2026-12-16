// macOS Metal diagnostic only. Two builds receive byte-identical inputs; the app has no pattern inputs.
import Foundation
import CoreGraphics
import ImageIO
import simd
typealias V = SIMD2<Float>
struct Sample { let p:V; let q,h:Float }
let out=URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true)
let profile=CommandLine.arguments.count>2 ? CommandLine.arguments[2]:"classic"
var tape=[Sample]();func run(_ n:Int,_ fn:(Float)->Sample){for i in 0..<n {tape.append(fn(Float(i)/Float(n-1)))}}
func put(_ x:Float,_ y:Float,_ q:Float,_ h:Float)->Sample{Sample(p:V(x,y),q:q,h:h)}
let pi=Float.pi
if profile == "classic" || profile == "ripple" {
 run(81){t in let a=t*2*pi;return put(0.22*sin(a)*(1-t),-0.19+0.16*(1-cos(a))*(1-t),0.55,0.87)}
 if profile == "classic" {
  run(24){t in put(0,-0.19-0.03*t,0.55+0.31*t,0.87-0.83*t)};run(145){t in put(0,-0.22+0.11*t,0.86,0.04)};run(21){t in put(0,-0.11+0.14*t,0.86-0.42*t,0.04+0.77*t)};run(43){t in put(0,0.03+0.53*t,0.44-0.18*t,0.81+0.15*t)}
 } else {
  run(24){t in put(0,-0.19+0.255*t,0.55+0.31*t,0.87-0.83*t)};run(126){t in put((0.145-0.035*t)*sin(2*pi*4.5*t),0.065-0.18*t,0.68,0.055)};run(44){t in put(0,-0.115+0.025*t,0.74-0.10*t,0.05)};run(21){t in put(0,-0.09+0.14*t,0.64-0.27*t,0.05+0.73*t)};run(43){t in put(0,0.05+0.51*t,0.37-0.16*t,0.78+0.17*t)}
 }
} else {
 // Wider freehand integration before the same drop, hover, lift and sweep. No outline is traced.
 let mirror:Float = profile=="mirror" ? -1:1
 run(114){t in let a=2*pi*(1.58*t+0.12);let amp=0.33-0.19*t;return put(mirror*amp*cos(a),-0.03+amp*sin(a),0.64,0.72+0.10*t)}
 let p=tape.last!.p;run(29){t in put(p.x*(1-t)+mirror*0.012*t,p.y*(1-t)-0.17*t,0.64+0.15*t,0.82-0.76*t)}
 run(129){t in put(mirror*(0.012-0.031*t),-0.17+0.145*t,0.79-0.045*t,0.06)}
 run(24){t in put(mirror*(-0.019+0.008*t),-0.025+0.14*t,0.745-0.43*t,0.06+0.73*t)}
 run(45){t in put(mirror*(-0.011+0.025*t),0.115+0.436*t,0.315-0.167*t,0.79+0.16*t)}
}
try FileManager.default.createDirectory(at:out,withIntermediateDirectories:true)
let tapeData=tape.flatMap {[$0.p.x,$0.p.y,$0.q,$0.h]}.withUnsafeBytes{Data($0)};try tapeData.write(to:out.appendingPathComponent("input.float32"))
let e=LatteFluidEngine()!;var o=LatteFluidEngine.RenderOptions();o.cupRotation = -.pi/2;o.stageScale=0.856
func save(_ n:Int,_ size:Int=540){let im=e.snapshotImage(size:size,options:o)!;let u=out.appendingPathComponent(String(format:"%04d.jpg",n));let w=CGImageDestinationCreateWithURL(u as CFURL,"public.jpeg" as CFString,1,nil)!;CGImageDestinationAddImage(w,im,[kCGImageDestinationLossyCompressionQuality:0.95] as CFDictionary);precondition(CGImageDestinationFinalize(w))}
save(0);for (i,s) in tape.enumerated(){e.step(diskRel:V(-s.p.y,s.p.x),flow:s.q,height:s.h,dt:1/60,recordUndo:false,waitUntilCompleted:true);if (i+1)%5==0 && i+1 < tape.count {save(i+1)}};e.lift();save(tape.count);print("\(profile): \(tape.count) matched samples; \(String(format:"%.2f",e.milkML)) mL")
