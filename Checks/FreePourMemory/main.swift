import Foundation
import CoreGraphics
import simd
// Runtime-history contract: same strokes replay exactly, undo restores velocity and foam, longer pauses change the next pour.
typealias V=SIMD2<Float>;let dt:Float=1/60;let e=LatteFluidEngine()!
func snap()->Data {var o=LatteFluidEngine.RenderOptions();o.showCup=false;return e.snapshotImage(size:384,options:o)!.dataProvider!.data! as Data}
func prep(){e.reset(newSeed:false);for i in 0..<92 {let t=Float(i)/91;let a=t*2*Float.pi*1.32;e.step(diskRel:V(.zero+0.23*cos(a),0.20*sin(a)),flow:0.76,height:0.79,dt:dt,waitUntilCompleted:true)};e.lift()}
func idle(_ n:Int){for _ in 0..<n {e.step(diskRel:nil,flow:0,height:0.08,dt:dt,waitUntilCompleted:true)}}
func follow(){for i in 0..<93 {let t=Float(i)/92;e.step(diskRel:V(0.06-0.15*t,0.03+0.04*t),flow:0.73,height:0.065,dt:dt,waitUntilCompleted:true)};e.lift()}
func need(_ c:Bool,_ label:String){if !c {fputs("FAIL \(label)\n",stderr);exit(1)};print("PASS \(label)")}
prep();let base=snap(),initial=e.milkML;idle(9);need(base==snap() && e.milkML==initial,"paused cup does not add or draw material");follow();let after=snap(),ml=e.milkML
need(e.undo() && snap()==base && e.milkML==initial,"undo restores complete preceding surface");follow();need(snap()==after && abs(e.milkML-ml)<0.0001,"repeat after undo restores exact future, including projected flow and film arrival")
prep();idle(9);follow();need(snap()==after,"entire two-stroke tape reproduces all rendered pixels");prep();idle(105);follow();let late=snap();need(abs(e.milkML-ml)<0.001,"different gap never changes dose");let changed=zip(after,late).reduce(0){$0 + (abs(Int($1.0)-Int($1.1))>2 ? 1:0)};need(changed>700,"pause history changes next moving material at equal dose (\(changed) channels differ by >2)")
