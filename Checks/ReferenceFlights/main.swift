import Foundation
import ImageIO
import CoreGraphics
import simd

// Offline curriculum renderer. Recipes below are recorded controls, never a rendered texture or stencil.
// No code from this directory is part of the iOS/watchOS target.
typealias V = SIMD2<Float>
typealias D = LatteFluidEngine.PourDirectionMode
typealias S = LatteFluidEngine.SpreadMode
struct Input { var p:V?;var q:Float;var h:Float;var d:D;var s:S;var tool:LatteFluidEngine.CraftTool }
let pi = Float.pi
var stream=[Input]()
func lift(){stream.append(.init(p:nil,q:0,h:0,d:.straight,s:.normal,tool:.pour))}
func add(_ p:V,_ q:Float,_ h:Float,_ d:D = .straight,_ s:S = .normal,_ tool:LatteFluidEngine.CraftTool = .pour){precondition(simd_length(p)<0.99 && q>=0 && q<=1 && h>=0 && h<=1);stream.append(.init(p:p,q:q,h:h,d:d,s:s,tool:tool))}
func play(_ n:Int,_ f:(Float)->Void){for i in 0..<n{f(Float(i)/Float(max(1,n-1)))}}
func lerp(_ a:V,_ b:V,_ t:Float)->V {a+(b-a)*t}
func bez(_ a:V,_ b:V,_ c:V,_ d:V,_ t:Float)->V {let u=1-t;return a*(u*u*u)+b*(3*u*u*t)+c*(3*u*t*t)+d*(t*t*t)}
func fusion(){play(48){t in add(V(0.24*(1-t)*sin(t*2*pi),0.18*(1-t)*cos(t*2*pi)),0.57,0.92,.free)};lift()}
func wave(_ begin:V,_ end:V,_ frames:Int,_ cycles:Float,_ amp0:Float,_ amp1:Float,_ q:Float,_ bend:Float=0){lift();play(frames){t in let p=lerp(begin,end,t); add(p+V((amp0+(amp1-amp0)*t)*sin(2*pi*cycles*t)+bend*sin(pi*t),0),q,0.052,.straight,.normal)}}
func dot(_ p:V,_ end:V,_ frames:Int,_ q:Float,_ spread:S = .normal){lift();play(frames){t in add(lerp(p,end,t),q,0.045,.straight,spread)}}
func cut(_ a:V,_ b:V,_ frames:Int=48,_ q:Float=0.47){play(frames){t in add(lerp(a,b,t),q-(q-0.22)*t,0.063+0.865*min(1,t*4.3))};lift()}
func needle(_ a:V,_ b:V){lift();play(18){t in add(lerp(a,b,t),0,0.50,.free,.tight,.etch)};lift()}
func birdNeck(_ root:V,_ bend1:V,_ bend2:V,_ crown:V,_ beak:V){
 lift();play(109){t in add(bez(root,bend1,bend2,crown,t),0.34-0.12*t,0.13+0.19*t,.free,.tight)}
 let head=crown+V(-0.073,0.063);play(43){t in add(bez(crown,crown+V(-0.08,-0.045),head+V(-0.044,-0.11),head,t),0.37,0.10,.free,.tight)};needle(head,beak)
}
func make(_ id:String){stream.removeAll(keepingCapacity:true);fusion();switch id {
case "RefWheat":
 wave(V(0,0.39),V(0,0.12),118,4.5,0.253,0.19,0.65);lift();wave(V(0,0.025),V(0,-0.54),136,4,0.154,0.064,0.63);play(16){t in add(V(0,-0.54+0.028*t),0.56,0.048)};cut(V(0,-0.512),V(0,0.72),54,0.45)
case "RefSwan":
 wave(V(-0.12,0.30),V(-0.31,0.035),105,4,0.15,0.112,0.59,-0.055);lift();
 wave(V(0.10,0.27),V(0.47,-0.49),160,5.5,0.151,0.068,0.59,0.05);cut(V(0.47,-0.49),V(-0.03,0.38),45,0.38);
 birdNeck(V(-0.06,0.34),V(-0.44,0.04),V(0.17,-0.41),V(-0.14,-0.59),V(-0.33,-0.35))
case "RefLeaf":
 wave(V(0,0.34),V(0,-0.57),237,8,0.253,0.085,0.67);play(18){t in add(V(0,-0.57+0.036*t),0.62,0.045)};cut(V(0,-0.534),V(0,0.73),62,0.46)
case "RefRippleTulip":
 wave(V(0,0.35),V(0,0.04),128,4.5,0.24,0.155,0.63);dot(V(0,-0.105),V(0,-0.004),70,0.64);dot(V(0,-0.355),V(0,-0.255),54,0.62);dot(V(0,-0.59),V(0,-0.50),40,0.55);cut(V(0,-0.50),V(0,0.76),53,0.43)
case "RefPhoenix":
 wave(V(0,0.56),V(0,0.365),101,4,0.26,0.16,0.62);dot(V(0,0.23),V(0,0.30),31,0.52);cut(V(0,0.30),V(0,0.76),31,0.38);
 wave(V(0.12,-0.085),V(0.435,-0.59),115,4.5,0.134,0.056,0.50,0.055);cut(V(0.435,-0.59),V(-0.036,0.025),38,0.32);
 lift();play(85){t in add(bez(V(0.27,-0.065),V(-0.04,0.15),V(-0.45,0.025),V(-0.28,-0.23),t),0.47,0.13,.free,.tight)};
 play(105){t in add(bez(V(-0.28,-0.23),V(-0.05,-0.36),V(-0.023,-0.62),V(-0.27,-0.65),t),0.26,0.24,.free,.tight)};
 play(45){t in add(bez(V(-0.27,-0.65),V(-0.55,-0.68),V(-0.52,-0.39),V(-0.36,-0.44),t),0.29,0.13,.free,.tight)};needle(V(-0.36,-0.44),V(-0.19,-0.47))
case "RefHearts":
 wave(V(0,0.40),V(0,0.16),100,4,0.27,0.17,0.60);dot(V(0,-0.04),V(0,0.065),91,0.76);dot(V(0,-0.49),V(0,-0.375),57,0.63);cut(V(0,-0.375),V(0,0.75),57,0.49)
case "RefTulip":
 wave(V(0,0.39),V(0,0.21),83,3,0.205,0.14,0.60);dot(V(0,0.073),V(0,0.138),52,0.63);dot(V(0,-0.10),V(0,-0.038),48,0.59);dot(V(0,-0.285),V(0,-0.218),48,0.58);dot(V(0,-0.47),V(0,-0.402),39,0.56);dot(V(0,-0.625),V(0,-0.555),35,0.51);cut(V(0,-0.555),V(0,0.735),54,0.41)
default:fatalError(id)
}}
let all=["RefWheat","RefSwan","RefLeaf","RefRippleTulip","RefPhoenix","RefHearts","RefWhiteHeart","RefTulip"]
let out=URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true);let only=Set(CommandLine.arguments.dropFirst(2));try FileManager.default.createDirectory(at:out,withIntermediateDirectories:true)
guard let engine=LatteFluidEngine() else {fatalError("Metal unavailable")};var opt=LatteFluidEngine.RenderOptions();opt.cupRotation = -.pi/2;opt.stageScale=0.856
func save(_ url:URL,_ pixels:Int){let im=engine.snapshotImage(size:pixels,options:opt)!;let sink=CGImageDestinationCreateWithURL(url as CFURL,"public.jpeg" as CFString,1,nil)!;CGImageDestinationAddImage(sink,im,[kCGImageDestinationLossyCompressionQuality:0.95] as CFDictionary);precondition(CGImageDestinationFinalize(sink))}
struct HeartTape: Decodable {
    struct Sample: Decodable { let x, y, q, h: Float; let down: Bool }
    let frames: [Sample]
    let fps: Float
}

func renderWhiteHeart(in folder: URL) throws {
    let tapeURL = URL(fileURLWithPath: "Checks/SoftPour/white-heart.json")
    let tape = try JSONDecoder().decode(HeartTape.self, from: Data(contentsOf: tapeURL))
    // More observations near the end so the lift and taper can be scrubbed separately.
    let captures = [0, 110, 218, 228, 241, 254, 267, 280, 295, 309, 322, 336, 352, 362, 370, tape.frames.count - 1]
    let savedOptions = opt
    defer { opt = savedOptions }
    opt.cupRotation = .pi
    opt.stageScale = 0.88
    opt.backgroundColor = SIMD3(244.0/255, 239.0/255, 231.0/255)
    for (index, sample) in tape.frames.enumerated() {
        engine.stepTouch(diskRel: sample.down ? V(sample.x, sample.y) : nil,
                         flow: sample.q, height: sample.h, directionMode: .straight,
                         spreadMode: .soft, dt: 1 / tape.fps, recordUndo: false)
        if let slot = captures.firstIndex(of: index) {
            save(folder.appendingPathComponent(String(format: "%02d.jpg", slot)), 400)
        }
    }
    save(out.appendingPathComponent("RefWhiteHeart.jpg"), 900)
}

for id in all where only.isEmpty || only.contains(id){engine.reset(newSeed:false);let folder=out.appendingPathComponent(id,isDirectory:true);try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true);
 if id == "RefWhiteHeart" { try renderWhiteHeart(in: folder); continue }
 make(id)
 let ids=(0..<16).map{Int((Double($0)*Double(stream.count)/15).rounded())};save(folder.appendingPathComponent("00.jpg"),400);var index=1
 for (i,s) in stream.enumerated(){engine.step(diskRel:s.p.map{V(-$0.y,$0.x)},flow:s.q,height:s.h,directionMode:s.d,spreadMode:s.s,tool:s.tool,dt:1/60,recordUndo:false,waitUntilCompleted:true); if index<16 && i+1==ids[index]{if index==15{engine.lift()};save(folder.appendingPathComponent(String(format:"%02d.jpg",index)),400);index+=1}}
 engine.lift();precondition(engine.milkML>12 && engine.milkML<89.9 && index==16);save(out.appendingPathComponent(id+".jpg"),900);print(id,stream.count,"samples",String(format:"%.2f",engine.milkML),"mL");fflush(stdout)
}
