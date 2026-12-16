import Foundation

// Expected step-volume increments come from the author's non-pen pi/yn/step functions.
// Same stationary 0.86-flow finger target, 60 Hz observations, 120 Hz solver.
let e = LatteFluidEngine()!
let p = SIMD2<Float>(0.2, 0.16)
func image() -> Data { e.snapshotImage(size: 280)!.dataProvider!.data! as Data }
func sample(_ on: Bool, _ hz: Int, _ undo: Bool = false) {
    e.stepTouch(diskRel: on ? p : nil, flow: 0.86, height: 0, dt: 1/Float(hz), recordUndo: undo)
}
let empty = image()
for _ in 0..<3 { sample(true,60,true); precondition(e.milkML == 0) }
sample(true,60,true); precondition(abs(e.milkML-0.0227439485)<0.000001)
sample(true,60,true); precondition(abs(e.milkML-0.07153585)<0.000001)
for _ in 5..<45 { sample(true,60,true) }
e.releaseTouch(); let whenReleased=e.milkML
for _ in 0..<20 { sample(false,60) }
let final=image(), total=e.milkML
precondition(total > whenReleased && total-whenReleased < 0.5)
precondition(e.undo() && !e.canUndo && e.milkML==0 && image()==empty)
for _ in 0..<90 { sample(true,120,true) }; e.releaseTouch()
for _ in 0..<40 { sample(false,120) }
precondition(image()==final && abs(e.milkML-total)<1e-7)
precondition(e.undo() && !e.canUndo, "coalesced presses created more than one checkpoint")
for _ in 0..<45 { sample(true,60) }; e.releaseTouch()
for _ in 0..<20 { sample(false,60) }; precondition(image()==final)
print("PASS author touch onset, 25 ms release tail, one undo per contact, deterministic 60/120 Hz playback")
