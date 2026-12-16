import Foundation
import CoreGraphics
import ImageIO
import simd

// Offline only. No stencil, compositing, alternate shader, or lesson identifier is passed to the engine.
// Run with: swiftc -O Core/LatteFluidEngine.swift Checks/AtlasEdition/main.swift -o /tmp/sway-atlas
// /tmp/sway-atlas /tmp/sway-frames [optional asset names]
typealias V = SIMD2<Float>
typealias Direction = LatteFluidEngine.PourDirectionMode
typealias Spread = LatteFluidEngine.SpreadMode
let output = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory:true)
try FileManager.default.createDirectory(at:output, withIntermediateDirectories:true)
guard let e = LatteFluidEngine() else { fatalError("Metal required") }
let pi = Float.pi
let dt: Float = 1/60
func mix(_ a:Float,_ b:Float,_ t:Float) -> Float {a+(b-a)*t}
func along(_ a:V,_ b:V,_ u:Float) -> V {a+(b-a)*u}
func polar(_ r:Float,_ a:Float)->V{V(cos(a),sin(a))*r}
func bez(_ a:V,_ b:V,_ c:V,_ d:V,_ t:Float)->V {let u=1-t;return a*(u*u*u) + b*(3*u*u*t) + c*(3*u*t*t) + d*(t*t*t)}
func run(_ n:Int,_ body:(Float)->Void){for i in 0..<n{body(Float(i)/Float(max(1,n-1)))}}
var frameCount=0, strokes=0, needleFrames=0
func lift(){e.lift(); strokes += 1}
func feed(_ p:V,_ q:Float,_ h:Float,_ direction:Direction = .straight,_ spread:Spread = .normal,_ tool:LatteFluidEngine.CraftTool = .pour){
    precondition(simd_length(p)<1.0 && h >= 0 && h <= 1 && q>=0 && q<=1)
    e.step(diskRel: V(-p.y,p.x), flow:q, height:h, directionMode:direction, spreadMode:spread, tool:tool, dt:dt, recordUndo:false, waitUntilCompleted:true)
    frameCount += 1; if tool == .etch {needleFrames += 1}
}
func base(_ n:Int=72){lift();run(n){t in feed(polar(0.36*(1-t),2*pi*1.4*t),0.64,0.92,.free)};lift()}
func push(_ y:Float,_ advance:Float,_ n:Int,_ q:Float, x:Float=0){lift();run(n){u in feed(V(x,y+advance*u),q,0.045)}}
func cut(_ start:V,_ end:V,_ n:Int=55,_ q:Float=0.52){run(n){t in feed(along(start,end,t),mix(q,0.19,t),0.065+0.865*min(1,t*4.5))};lift()}
func needle(_ a:V,_ b:V, _ n:Int=26){lift();run(n){t in feed(along(a,b,t),0,0.48,.free,.tight,.etch)};lift()}
func fern(_ n:Int, y0:Float, y1:Float, amp:Float, cycles:Float, flow:Float, cx:Float=0){lift();run(n){t in feed(V(cx+amp*(1-0.43*t)*sin(2*pi*cycles*t),mix(y0,y1,t)),flow,0.045)}}
func smallLine(_ n:Int,_ q:Float,_ h:Float,_ track:(Float)->V){lift();run(n){t in feed(track(t),q,h,.free,.tight)};lift()}
func heart(){
 run(81){t in let a=t*2*pi;feed(V(0.22*sin(a)*(1-t),-0.19+0.16*(1-cos(a))*(1-t)),0.55,0.87)}
 run(24){t in feed(V(0,-0.19-0.03*t),0.55+0.31*t,0.87-0.83*t)}
 run(145){t in feed(V(0,-0.22+0.11*t),0.86,0.04)}
 run(21){t in feed(V(0,-0.11+0.14*t),0.86-0.42*t,0.04+0.77*t)}
 run(43){t in feed(V(0,0.03+0.53*t),0.44-0.18*t,0.81+0.15*t)}
}
// Barrel stays above the same small area; alternating wrist movement makes the rings.
func rippleHeart(){
 run(81){t in let a=t*2*pi;feed(V(0.22*sin(a)*(1-t),-0.19+0.16*(1-cos(a))*(1-t)),0.55,0.87)}
 run(24){t in feed(V(0,-0.19+0.255*t),0.55+0.31*t,0.87-0.83*t)}
 run(126){t in let a=(0.145-0.035*t)*sin(2*pi*4.5*t);feed(V(a,0.065-0.18*t),0.68,0.055)}
 run(44){t in feed(V(0,-0.115+0.025*t),0.74-0.10*t,0.05)}
 run(21){t in feed(V(0,-0.09+0.14*t),0.64-0.27*t,0.05+0.73*t)}
 run(43){t in feed(V(0,0.05+0.51*t),0.37-0.16*t,0.78+0.17*t)}
}
func branch(_ start:V,_ end:V,_ side:Float){
 let axis=simd_normalize(end-start), normal=V(-axis.y,axis.x);lift();run(123){t in
  let center=along(start,end,t)+V(side*0.075*sin(pi*t),0);feed(center+normal*((0.104-0.043*t)*sin(2*pi*4.25*t)),0.47,0.10,.free,.tight)
 }; cut(end,start,43,0.31)
}
let all=["AtlasHeart","AtlasRippleHeart","AtlasTulip2","AtlasTulip3","AtlasRosetta","AtlasWingedTulip","AtlasSwan","AtlasQuint","AtlasTwin","AtlasWreath","AtlasRipple","AtlasBloom","AtlasSpiral"]
let filter=Set(CommandLine.arguments.dropFirst(2));var manifest:[[String:Any]]=[]
for id in all where filter.isEmpty || filter.contains(id){e.reset(newSeed:false);frameCount=0;strokes=1;needleFrames=0
 switch id {
 case "AtlasHeart":heart()
 case "AtlasRippleHeart":rippleHeart()
 case "AtlasTulip2":base();push(0.15,0.12,93,0.81);push(-0.29,0.14,87,0.72);cut(V(0,-0.15),V(0,0.62))
 case "AtlasTulip3":base();push(0.18,0.11,76,0.77);push(-0.18,0.13,65,0.7);push(-0.46,0.14,53,0.63);cut(V(0,-0.32),V(0,0.66))
 case "AtlasRosetta":base();fern(203,y0:0.24,y1:-0.55,amp:0.193,cycles:7,flow:0.72);cut(V(0,-0.55),V(0,0.66))
 case "AtlasWingedTulip":base();fern(123,y0:0.22,y1:-0.06,amp:0.235,cycles:4,flow:0.70);push(-0.19,0.10,59,0.65);push(-0.42,0.135,49,0.57);cut(V(0,-0.285),V(0,0.67))
 case "AtlasSwan":base();branch(V(-0.04,0.38),V(-0.48,-0.27),-1);lift();run(87){t in feed(bez(V(-0.26,0.20),V(-0.12,0.53),V(0.24,0.46),V(0.32,0.18),t),0.52,0.11,.free,.tight)};run(125){t in feed(bez(V(0.32,0.18),V(0.47,-0.02),V(-0.02,-0.38),V(0.21,-0.52),t),0.28,0.22+0.08*t,.free,.tight)};run(18){t in feed(V(0.21+0.06*t,-0.52),0.43,0.06,.free,.tight)};needle(V(0.27,-0.52),V(0.47,-0.48),25)
 case "AtlasQuint":base(); for (i,y) in [Float(0.39),0.13,-0.13,-0.37,-0.60].enumerated(){push(y,0.052,58-6*i,0.59-0.032*Float(i))};cut(V(0,-0.548),V(0,0.75),59,0.41)
 case "AtlasTwin":base();for sign:Float in [-1,1]{lift();run(154){t in let center=sign*(0.19+0.23*t);feed(V(center+(0.122-0.035*t)*sin(2*pi*5*t),0.25-0.72*t),0.54,0.065,.straight,.tight)};cut(V(sign*0.42,-0.47),V(sign*0.02,0.47),48,0.36)};needle(V(0,0.39),V(0,0.62),25)
 case "AtlasWreath":base(); for side:Float in [-1,1]{smallLine(100,0.26,0.28){t in V(side*0.54*sin(2.55*t),0.54-1.06*t)};for i in 0..<5{let t=Float(i)/5.3+0.08;let p=V(side*0.54*sin(2.55*t),0.54-1.06*t);let end=p+V(side*(0.15-0.07*t),-0.14);lift();run(13){u in feed(along(end,p,u),0.38,0.12,.free,.tight)};needle(p,end+V(side*0.05,-0.05),17)}}
 case "AtlasRipple":base(); for i in 0..<7 {let y = -0.53+0.174*Float(i);let w=sqrt(max(0.02,0.66*0.66-y*y));smallLine(57,0.40,0.20){t in V(mix(-w,w,t),y)}};for i in 0..<9{let x = -0.53+Float(i)*0.132, y=sqrt(max(0.02,0.72*0.72-x*x));if i%2==0{needle(V(x,-y),V(x,y),42)}else{needle(V(x,y),V(x,-y),42)}}
 case "AtlasBloom":base();for r:Float in [0.24,0.47,0.66]{smallLine(Int(150*r/0.5),0.47,0.18){t in polar(r,t*2*pi)}};for i in 0..<12 {let a=Float(i)*pi/6;needle(polar(0.75,a),polar(0.085,a),37);needle(polar(0.10,a+pi/12),polar(0.76,a+pi/12),38)};smallLine(18,0.43,0.07){_ in V(0,0)}
 case "AtlasSpiral":base();smallLine(325,0.46,0.17){t in polar(0.055+0.64*t,2*pi*(2.8*t-0.1))};for i in 0..<7{let a=Float(i)*2*pi/7;lift();run(50){t in feed(polar(0.72-0.50*t,a+0.52*t*t),0,0.45,.free,.tight,.etch)}}
 default:fatalError()
 }
 e.lift();precondition(e.milkML>4 && e.milkML<89.99, "Bad fill \(id): \(e.milkML)");var o=LatteFluidEngine.RenderOptions();o.cupRotation = -.pi/2;o.stageScale=0.856
 let image=e.snapshotImage(size:900,options:o)!;let dest=CGImageDestinationCreateWithURL(output.appendingPathComponent(id+".jpg") as CFURL,"public.jpeg" as CFString,1,nil)!;CGImageDestinationAddImage(dest,image,[kCGImageDestinationLossyCompressionQuality:0.94] as CFDictionary);precondition(CGImageDestinationFinalize(dest));print("\(id) \(String(format:"%.1f",e.milkML)) mL, \(frameCount) frames, \(needleFrames) etch frames");fflush(stdout)
 manifest.append(["asset":id,"milkML":e.milkML,"frames":frameCount,"needleFrames":needleFrames])
}
if filter.isEmpty {try JSONSerialization.data(withJSONObject:manifest,options:[.prettyPrinted,.sortedKeys]).write(to:output.appendingPathComponent("manifest.json"))}
