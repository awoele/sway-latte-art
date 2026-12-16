import CoreGraphics
import Foundation
import Metal
import simd

/// Native Metal adapter for the free-pour path of PourLatte 3161eb5084.
/// PourLatte (c) vonimatic. All rights reserved.
/// Ported from the supplied derive/step, init/a/b, mask1/mask2 and show sources.
/// The cup shell, interactive controls, direction modes, undo and snapshots belong to Sway.
public final class LatteFluidEngine {
  public enum PourDirectionMode: Int, Codable {
    case straight = 0  // Cup-relative heading; 0° is up, 90° is right with the handle at the bottom
    case free = 1      // Explicit grip axis on current direct touch; historical recordings keep their own filter
  }

  public struct PourControls: Codable, Equatable {
    public var angleDegrees: Float = 0
    public var pace: Float = 1
    // nil preserves the old directional filter when replaying saved cups.
    public var continuousFollow: Bool? = nil
    // v20: user-set grip bearing in cup space, not an inferred finger azimuth or drag velocity.
    public var fingerBearing: Float? = nil
    // Whole-work lessons reserve the rest of the cup for subsequent strokes.
    // This ceiling applies to liquid level only; the surface still responds to the live stream.
    public var strokeFillLimitML: Double? = nil
    // Reference travel speed in liquid radii/second for fine, non-advecting linework.
    public var detailStrokeSpeed: Float? = nil
    public var lineSpeedCeiling: Float? = nil
    // When true, the cup holds a generous fixed fill level without locking out at 90 mL (infinite practice).
    public var lockLiquidLevel: Bool? = nil
    public static let standard = PourControls()
    var valid: Bool {
      angleDegrees.isFinite && (fingerBearing?.isFinite ?? true) && (0.5...1).contains(pace)
        && (strokeFillLimitML.map { (0...LatteFluidEngine.cupCapacityML).contains($0) } ?? true)
        && (lineSpeedCeiling.map { $0.isFinite && $0 >= 0 } ?? true)
        && (detailStrokeSpeed.map { $0.isFinite && $0 >= 0 && strokeFillLimitML != nil } ?? true)
    }
  }

  public enum SpreadMode: Int, CaseIterable, Codable {
    case tight = 0     // 聚拢：细腻集中，适合多层精致郁金香
    case normal = 1    // 标准：均衡包边与层次
    case wide = 2      // 宽展：强劲推开，轻松包满全杯
    case soft = 3     // 柔和：减弱前推，让收流带动邻近浮沫
    case still = 4
    public var title: String {
      switch self {
      case .tight: return "聚拢"
      case .normal: return "标准"
      case .wide: return "宽展"
      case .soft: return "柔和"
      case .still: return "定点"
      }
    }
  }

  public enum CraftTool: Int, CaseIterable, Codable, Identifiable {
    case pour = 0            // 倒奶
    case etch = 1            // 雕花针（纯拉丝，不加奶）
    case etchFoam = 2        // 蘸白沫雕花针（细线补白）
    case etchCrema = 3       // 蘸油脂雕花针（细线描边/五官）
    case spoon = 4           // 奶泡勺（轻推并铺立体蓬松奶泡）
    case chocolateSauce = 5  // 巧克力酱（高光立体，可被雕花针拉丝）
    case caramelSauce = 6    // 焦糖酱（琥珀高光，可被雕花针拉丝）
    case cocoaDust = 7       // 可可粉（柔和细密撒粉，随流体自然散开）
    case cinnamonDust = 8    // 肉桂粉（暖棕香料撒粉，随流体自然散开）

    public var id: Int { rawValue }
    public var isDecorLayerTool: Bool { rawValue >= 5 }
    public var isStylusLike: Bool { self != .pour }

    public var title: String {
      switch self {
      case .pour: return "倒奶"
      case .etch: return "雕花针"
      case .etchFoam: return "蘸白沫"
      case .etchCrema: return "蘸油脂"
      case .spoon: return "奶泡勺"
      case .chocolateSauce: return "巧克力酱"
      case .caramelSauce: return "焦糖酱"
      case .cocoaDust: return "可可粉"
      case .cinnamonDust: return "肉桂粉"
      }
    }

    public var shortTitle: String {
      switch self {
      case .pour: return "倒奶"
      case .etch: return "雕花针"
      case .etchFoam: return "蘸白沫"
      case .etchCrema: return "蘸油脂"
      case .spoon: return "奶泡勺"
      case .chocolateSauce: return "巧酱"
      case .caramelSauce: return "焦糖酱"
      case .cocoaDust: return "可可粉"
      case .cinnamonDust: return "肉桂粉"
      }
    }

    public var icon: String {
      switch self {
      case .pour: return "drop.fill"
      case .etch: return "pencil.tip"
      case .etchFoam: return "eyedropper"
      case .etchCrema: return "paintbrush.pointed"
      case .spoon: return "oval.portrait.fill"
      case .chocolateSauce: return "scribble.variable"
      case .caramelSauce: return "wand.and.rays"
      case .cocoaDust: return "aqi.medium"
      case .cinnamonDust: return "sparkles"
      }
    }
  }

  public enum DrinkStyle: Int, CaseIterable, Codable, Identifiable {
    case coffee = 0
    case matcha = 1
    case mocha = 2
    case hojicha = 3
    case taro = 4
    case chai = 5

    public var id: Int { rawValue }
    public var title: String {
      switch self {
      case .coffee: return "意式咖啡"
      case .matcha: return "宇治抹茶"
      case .mocha: return "可可摩卡"
      case .hojicha: return "焙茶拿铁"
      case .taro: return "香芋紫薯"
      case .chai: return "香料红茶"
      }
    }
  }

  public enum RoastLevel: Int, CaseIterable, Codable, Identifiable {
    case light = 0
    case medium = 1
    case dark = 2

    public var id: Int { rawValue }
    public var title: String {
      switch self {
      case .light: return "浅烘"
      case .medium: return "中烘"
      case .dark: return "深烘"
      }
    }
  }

  public enum CupStyle: Int, CaseIterable, Codable, Identifiable {
    case porcelain = 0
    case matteBlack = 1
    case warmClay = 2
    case sageGreen = 3
    case glass = 4
    case paperCup = 5

    public var id: Int { rawValue }
    public var title: String {
      switch self {
      case .porcelain: return "经典白瓷"
      case .matteBlack: return "曜石黑陶"
      case .warmClay: return "手作暖陶"
      case .sageGreen: return "鼠尾草绿"
      case .glass: return "透明玻璃"
      case .paperCup: return "外带纸杯"
      }
    }
  }

  public struct CupLook: Codable, Equatable {
    public var drink: DrinkStyle = .coffee
    public var roast: RoastLevel = .medium
    public var cup: CupStyle = .porcelain
    public static let classic = CupLook()
    public init(drink: DrinkStyle = .coffee, roast: RoastLevel = .medium, cup: CupStyle = .porcelain) {
      self.drink = drink; self.roast = roast; self.cup = cup
    }
  }

  /// Right-hand presentation for finished cups. The live workspace starts at zero (handle down).
  public static let servingRotation: Float = -.pi / 2

  public struct RenderOptions {
    public var backgroundColor: SIMD3<Float> = SIMD3(24.0 / 255.0, 30.0 / 255.0, 41.0 / 255.0)
    public var cupRotation: Float = 0.0  // Radians; 0 puts handle at 6 o'clock (bottom)
    public var showCup: Bool = true
    public var stageScale: Float = 1.0
    public var look: CupLook = .classic
    public var isLightTheme: Bool = false
    public var cupTilt: SIMD2<Float> = .zero      // CoreMotion phone tilt (-1..1)
    public var sloshOffset: SIMD2<Float> = .zero  // Spring-damped liquid surface slosh
    public init() {}
  }

  private typealias V = SIMD2<Float>
  private typealias F4 = SIMD4<Float>
  private static let R: Float = 0.045004
  private let dyeSize = 512
  public let simCupRadius: Float = 1 / 2.08
  public static let bowlOuterRadius: Float = 0.436
  public static let bowlInnerLipRadius: Float = 0.392
  public static let fullLiquidRadius: Float = 0.388
  public static let emptyLiquidRadius = fullLiquidRadius * radiusAt(0.25)
  public let device: MTLDevice
  private let queue: MTLCommandQueue
  private let initialize, predict, correct, maskDown, maskBlur, renderCupPSO: MTLComputePipelineState
  private let decorClear, decorPredict, decorCorrect: MTLComputePipelineState
  private var dyeA, dyeB: MTLTexture
  private var decorA, decorB: MTLTexture
  private var hasDecorLayer = false
  public var lighterSim: Bool = false
  public var lockLiquidLevel: Bool = false
  private let hat, lo, hi, m0, m1: MTLTexture
  private var offscreenTex: MTLTexture?
  public private(set) var seed: Float = 0
  private struct Dynamics {
    var t: Double = 0
    var vSlow = V.zero, dir = V(0,1), lastP = V.zero
    var hasLast = false, on = false
    var layer: Float = 1, circ: Float = 0, stir: Float = 0, axis: Float = 0, wiggle: Float = 0
    var peak: Float = 0, prevFlow: Float = 0, detail: Float = 0, thinSpeed: Float = 0
  }
  private struct Point { var p: V; var q, h: Float }
  private struct Frame {
    var posPrev, velDir, smoothImg, source, returnSink, gains, deposit, tint, locality: F4
    var e0, e1, e2, e3, w0, w1, w2, w3: F4
    var toolExtra: F4
  }
  private struct DisplayParams {
    var bg, cupMetrics, activeJet: F4
    var cremaDark, cremaLight, midTone, foamTone: F4
    var cupTintA, cupTintB, cupBounce: F4
  }
  private var memory = Dynamics(), previous: Point?, residual: Double = 0, open = false
  // PourLatte pi/Qo: sample raw finger targets at 60 Hz, independently of the display.
  // The physical solver still interpolates those observations at 120 Hz.
  private struct Nozzle {
    var hasPosition = false, down = false, contact = false
    var p = V.zero, flow: Float = 0, height: Float = 1, hold = 0
    var remainder: Double = 0
  }
  private var nozzle = Nozzle()
  static func fixedAxis(degrees: Float) -> SIMD2<Float> {
    let a = degrees * .pi / 180
    return SIMD2(sin(a),cos(a))
  }
  struct NozzleReading {
    let position, hydraulicAxis: SIMD2<Float>
    let flow, height: Float
    let inContact: Bool
  }
  var nozzleReading: NozzleReading? {
    guard nozzle.hasPosition else { return nil }
    return NozzleReading(position: nozzle.p, hydraulicAxis: memory.dir, flow: nozzle.flow, height: nozzle.height, inContact: nozzle.contact)
  }
  var retainedHydraulicAxis: SIMD2<Float> { memory.dir }
  var surfaceIsAtRest: Bool { settle <= 0 && nozzle.flow == 0 }
  private var settle: Float = 0
  private struct Snapshot {
    var tex: MTLTexture
    var decorTex: MTLTexture?
    var hasDecor: Bool
    var state: Dynamics
    var volume, remainder: Double
    var settle: Float
    var nozzle: Nozzle
    var previous: Point?
  }
  private var undoStack: [Snapshot] = []
  public var canUndo: Bool { !undoStack.isEmpty }
  public private(set) var milkML: Double = 0
  public static let cupCapacityML: Double = 90
  public let capacityML = LatteFluidEngine.cupCapacityML
  private static func radiusAt(_ z: Float) -> Float { 1 - 0.5 * pow(1 - min(1,max(0,z)),1.6) }
  private static let volumes: [Float] = {
    var a: [Float] = [0]; for i in 1...200 { let r = radiusAt((Float(i)-0.5)/200); a.append(a.last! + r*r) }; let scale = a.last!; return a.map { $0 / scale }
  }()
  private static func level(milkML: Double) -> Float {
    let v = Self.volumes, u = v[50] + (1-v[50])*Float(milkML/cupCapacityML)
    var a=0,b=200; while b-a>1 { let m=(a+b)/2; if v[m]<=u {a=m} else {b=m} }; return (Float(a)+(u-v[a])/(v[b]-v[a]))/200
  }
  public static func liquidRadius(milkML: Double) -> Float { fullLiquidRadius * radiusAt(level(milkML: milkML)) }
  public var currentLiquidRadius: Float { Self.liquidRadius(milkML: lockLiquidLevel ? max(milkML, 78.0) : milkML) }
  public var fillRatio: Float { min(1,max(0,(currentLiquidRadius-Self.emptyLiquidRadius)/(Self.fullLiquidRadius-Self.emptyLiquidRadius))) }
  public func simUV(fromLiquidDisk diskRel: SIMD2<Float>) -> SIMD2<Float> { V(repeating:0.5)+V(diskRel.x,-diskRel.y)*simCupRadius }
  public init?(device: MTLDevice? = MTLCreateSystemDefaultDevice(), seed: Float = 0) {
    self.seed = seed
    guard let d=device, let q=d.makeCommandQueue() else {return nil}; self.device=d; queue=q
    do {
      let lib=try d.makeLibrary(source: Self.metalSource,options:nil)
      func pipe(_ n:String) throws -> MTLComputePipelineState { guard let f=lib.makeFunction(name:n) else {throw NSError(domain:"Sway.PourLatte",code:1,userInfo:[NSLocalizedDescriptionKey:n])};return try d.makeComputePipelineState(function:f) }
      initialize=try pipe("plInit");predict=try pipe("plPredict");correct=try pipe("plCorrect");maskDown=try pipe("plOldMask");maskBlur=try pipe("plBlur");renderCupPSO=try pipe("renderCup")
      decorClear=try pipe("plDecorClear");decorPredict=try pipe("plDecorPredict");decorCorrect=try pipe("plDecorCorrect")
    } catch {NSLog("Sway Metal: %@",String(describing:error));return nil}
    func texture(_ fmt:MTLPixelFormat, _ n:Int) -> MTLTexture? { let desc=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:fmt,width:n,height:n,mipmapped:false);desc.usage=[.shaderRead,.shaderWrite];desc.storageMode = .private;return d.makeTexture(descriptor:desc) }
    guard let a=texture(.rgba32Float,512),let b=texture(.rgba32Float,512),let da=texture(.rgba16Float,512),let db=texture(.rgba16Float,512),let c=texture(.rgba32Float,512),let l=texture(.rgba32Float,512),let h=texture(.rgba32Float,512),let m=texture(.r8Unorm,128),let s=texture(.r8Unorm,128) else{return nil}
    dyeA=a;dyeB=b;decorA=da;decorB=db;hat=c;lo=l;hi=h;m0=m;m1=s;reset(newSeed:false)
  }
  public func displayCommandBuffer() -> MTLCommandBuffer? {queue.makeCommandBuffer()}
  public func reset(seed referenceSeed: Float) {
    seed = referenceSeed
    reset(newSeed: false)
  }
  public func reset(newSeed:Bool=true) {
    if newSeed {seed=(seed+1).truncatingRemainder(dividingBy:97)};milkML=0;memory=Dynamics();nozzle=Nozzle();previous=nil;residual=0;open=false;settle=0;hasDecorLayer=false;undoStack.removeAll()
    guard let cb=queue.makeCommandBuffer(), let e=cb.makeComputeCommandEncoder() else{return}
    e.setComputePipelineState(initialize);e.setTexture(dyeA,index:0);var s=seed;e.setBytes(&s,length:4,index:0);dispatch(e,w:dyeSize,h:dyeSize)
    e.setComputePipelineState(decorClear);e.setTexture(decorA,index:0);dispatch(e,w:dyeSize,h:dyeSize)
    e.setTexture(decorB,index:0);dispatch(e,w:dyeSize,h:dyeSize)
    e.endEncoding();cb.commit();cb.waitUntilCompleted()
  }
  public func lift(){nozzle=Nozzle();open=false;previous=nil;memory.hasLast=false;memory.on=false}
  private func copyState(_ from:MTLTexture,_ to:MTLTexture,_ wait:Bool)->Bool {
    guard let cb=queue.makeCommandBuffer(),let b=cb.makeBlitCommandEncoder() else{return false};b.copy(from:from,sourceSlice:0,sourceLevel:0,sourceOrigin:.init(x:0,y:0,z:0),sourceSize:.init(width:dyeSize,height:dyeSize,depth:1),to:to,destinationSlice:0,destinationLevel:0,destinationOrigin:.init(x:0,y:0,z:0));b.endEncoding();cb.commit();if wait {cb.waitUntilCompleted();return cb.status == .completed};return true
  }
  func checkpoint(){
    let d=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba32Float,width:dyeSize,height:dyeSize,mipmapped:false);d.storageMode = .private;d.usage = .shaderRead
    guard let t=device.makeTexture(descriptor:d),copyState(dyeA,t,false) else{return}
    var dtCopy: MTLTexture? = nil
    if hasDecorLayer {
      let dd=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba16Float,width:dyeSize,height:dyeSize,mipmapped:false);dd.storageMode = .private;dd.usage = .shaderRead
      if let dt=device.makeTexture(descriptor:dd), copyState(decorA,dt,false) { dtCopy = dt }
    }
    undoStack.append(.init(tex:t,decorTex:dtCopy,hasDecor:hasDecorLayer,state:memory,volume:milkML,remainder:residual,settle:settle,nozzle:nozzle,previous:previous))
    if undoStack.count>10{undoStack.removeFirst()}
  }
  @discardableResult public func undo()->Bool{
    guard let s=undoStack.last,copyState(s.tex,dyeA,true) else{return false}
    if let dt = s.decorTex {
      _ = copyState(dt, decorA, true)
    } else if hasDecorLayer {
      if let cb=queue.makeCommandBuffer(), let e=cb.makeComputeCommandEncoder() {
        e.setComputePipelineState(decorClear);e.setTexture(decorA,index:0);dispatch(e,w:dyeSize,h:dyeSize);e.endEncoding();cb.commit();cb.waitUntilCompleted()
      }
    }
    hasDecorLayer = s.hasDecor
    undoStack.removeLast();memory=s.state;milkML=s.volume;residual=s.remainder;settle=s.settle;nozzle=s.nozzle;previous=s.previous;open=false;return true
  }
  private func sat(_ x:Float)->Float {min(1,max(0,x))}
  private func ease(_ x:Float,_ a:Float,_ b:Float)->Float{let t=sat((x-a)/(b-a));return t*t*(3-2*t)}
  // Port of derive/step for the MINE_NEXT free-pour path. Physical positions and velocities use metres and m/s.
  private func uniforms(_ p:V,_ q:Float,_ height:Float,_ aim:PourDirectionMode,_ spread:SpreadMode,_ tool:CraftTool,_ activeTool:Bool,_ toolFlow:Float,_ dt:Float,_ controls:PourControls)->Frame {
    let etch = activeTool && tool != .pour
    let r=Self.R, r2=r*r, prev=memory.hasLast ? memory.lastP:p, v=(p-prev)/dt
    if aim == .straight {
      memory.dir = Self.fixedAxis(degrees: controls.angleDegrees)
    } else if let a = controls.fingerBearing, a.isFinite {
      memory.dir = Self.fixedAxis(degrees: a)
    } else if controls.continuousFollow == true {
      // Shortest-arc turning (a normalized linear blend cannot reverse 180°).
      // Ignore tiny drift as the liquid level rises under a stationary finger.
      if memory.hasLast && simd_length(v) > 0.0025 {
        let desired = simd_normalize(v), old = memory.dir
        let delta = atan2(old.x*desired.y-old.y*desired.x,simd_dot(old,desired))
        let t = delta * (1-exp(-dt/0.065)), c = cos(t), s = sin(t)
        memory.dir = simd_normalize(V(c*old.x-s*old.y,s*old.x+c*old.y))
      }
    } else if simd_length(v)>0.0002 {
      let d=memory.dir+(simd_normalize(v)-memory.dir)*(1-exp(-dt/0.08));if simd_length(d)>0.001{memory.dir=simd_normalize(d)}
    } else if !memory.hasLast && simd_length(p)>0.003 && aim == .free {memory.dir = -simd_normalize(p)}
    let dir=memory.dir, side=V(dir.y,-dir.x), low=1-ease(0.006+0.054*height,0.015,0.045), high=1-low
    let delta=q-memory.prevFlow;memory.prevFlow=q
    memory.peak=max(q,memory.peak*(delta < -0.05*dt ? 1:exp(-dt/0.4)))
    let targetDetail=1-sat((memory.peak-0.6)/0.2)
    if q==0 {memory.detail=0} else if targetDetail<memory.detail {memory.detail=targetDetail} else if delta<=1.5*dt {memory.detail+=(targetDetail-memory.detail)*min(1,dt/0.05)}
    memory.vSlow += (v-memory.vSlow)*(1-exp(-dt/0.25));let speed=simd_length(v);memory.thinSpeed+=(speed-memory.thinSpeed)*min(1,dt/0.05)
    memory.wiggle+=(abs(simd_dot(v,side))-memory.wiggle)*min(1,dt/0.2);memory.axis+=(simd_dot(v,dir)-memory.axis)*min(1,dt/0.7)
    let soft = spread == .soft
    let jetScale: Float = soft ? 0.62 : 1
    let pullRadius: Float = soft ? 0.0044 : 0.0012
    let detail=memory.detail, spreadK:Float = (soft || spread == .tight) ? 0.4 : (spread == .wide ? 1.18:1)
    let extra=2*max(1-spreadK,0)*detail, total=spreadK+extra, mirror=spreadK/total, pushFactor=1+detail*(q-1)
    let handSpeed = controls.lineSpeedCeiling.map { min(memory.thinSpeed, $0 * r) } ?? memory.thinSpeed
    let detailSpeed = max(handSpeed, (controls.detailStrokeSpeed ?? 0) * r)
    let thin=min(1,max(0.3,0.035/max(detailSpeed,0.000001)))
    let spot=(0.003404+(0.005-0.003404)*detail)*(1+detail*(sqrt(max(q,0.05))-1))*(1+detail*(thin-1))
    let relative=sat((Self.level(milkML: milkML)-0.25)/0.75), stirring=high*(1-ease(relative,0.2,0.5))
    let ros=1-sat((relative-0.45)/0.35)*(1-sat((-memory.axis-0.003)/0.004)*0.3)
    let push=0.52*low*total*pushFactor*r2*q*0.5*(1-0.4*relative*(1-ros))
    let k=push-0.03*stirring*r2*q*0.5, bal=0.9*push*(1-ros)*mirror
    let home:Float=0.6*(1-ros)*0.52*spreadK*low*r2*q*0.5
    let spacing:Float=0.0091275, core:Float=0.009
    let forward=0.03825*q*(low+0.25*high)*total*2*pushFactor
    let kLocal=jetScale*forward*(spacing*spacing+core*core)/(2*spacing)
    let target=(0.015+(0.03475-0.015)*ros)*q*low*spreadK
    memory.circ += (target-memory.circ)*min(1,dt/(q>0.02 ? 0.8:0.2))
    let spin=0.8*q*stirring*(p.x*memory.vSlow.y-p.y*memory.vSlow.x)
    memory.stir+=(spin-memory.stir)*min(1,dt/(q<=0.02 ? 0.2:(q*stirring>0 ? 0.5:0.1)))
    let bigSpace=0.55*r,bigCore=0.35*r,kBig=jetScale*memory.circ*(bigSpace*bigSpace+bigCore*bigCore)/(2*bigSpace)
    let blend=abs(memory.stir)/max(1e-15,abs(kBig)+abs(memory.stir))
    var center=p*(1-max(ros,sat((-memory.axis-0.0045)/0.002)));if simd_length(center)>0.3*r {center=simd_normalize(center)*0.3*r};center *= 1-blend
    func eddy(_ center:V,_ space:Float,_ core2:Float,_ weight:Float,_ iw:Float,_ sign:Float)->(F4,F4){let c=center+side*(space*sign)+V(0.00001,0),j=c*(r2/max(simd_length_squared(c),1e-9));return (F4(c.x,c.y,j.x,j.y),F4(weight,iw,core2,0))}
    let (e0,w0)=eddy(p,spacing,core*core,-kLocal,kLocal*mirror,1), (e1,w1)=eddy(p,spacing,core*core,kLocal,-kLocal*mirror,-1)
    let big0 = -kBig+memory.stir*0.5,big1=kBig+memory.stir*0.5
    let (e2,w2)=eddy(center,bigSpace*(1-blend),bigCore*bigCore,big0,-big0,1), (e3,w3)=eddy(center,bigSpace*(1-blend),bigCore*bigCore,big1,-big1,-1)
    let shifted=p+V(0.00001,0), image=shifted*(r2/max(simd_length_squared(shifted),1e-9)), on=q>0.02
    if on && !memory.on{memory.layer+=1};memory.on=on;memory.t+=Double(dt);memory.lastP=p;memory.hasLast=true
    let time=Float(memory.t), loc=extra>0 ? pow(max(1-spreadK,0)/0.006,2):0
    // A stationary guided drop can land on an already white crossing (e.g. a ribbon knot).
    let stillMode: Float = controls.detailStrokeSpeed == 0 ? -2 : -1
    let decorMode: Float
    if !activeTool {
      decorMode = 0
    } else {
      switch tool {
      case .pour, .etch: decorMode = 0
      case .etchFoam: decorMode = 1
      case .etchCrema: decorMode = 2
      case .spoon: decorMode = 3
      case .chocolateSauce: decorMode = 4
      case .caramelSauce: decorMode = 5
      case .cocoaDust: decorMode = 6
      case .cinnamonDust: decorMode = 7
      }
    }
    let modeFlag: Float = etch ? (decorMode >= 4 ? 2 : 1) : (spread == .still ? stillMode : 0)
    return Frame(posPrev:F4(p.x,p.y,prev.x,prev.y),velDir:F4(v.x,v.y,dir.x,dir.y),smoothImg:F4(memory.vSlow.x,memory.vSlow.y,image.x,image.y),source:F4(k,(k-bal)/r2,bal,home),returnSink:F4(dt,high*q*0.03,high*q,0.5*stirring*q),gains:F4(low,q,sat((memory.wiggle-0.012)/0.02),modeFlag),deposit:F4(spot,0.479875,40,memory.layer),tint:F4(0.007,2,1-(sin(time*10*2*Float.pi+sin(time*0.9)*1.7)*0.5+0.5)*0.55,stirring>0 ? 0.012:0.004),locality:F4(loc,loc*0.36,extra/total,pullRadius),e0:e0,e1:e1,e2:e2,e3:e3,w0:w0,w1:w1,w2:w2,w3:w3,toolExtra:F4(decorMode,sat(toolFlow),height,time))
  }
  public func releaseTouch() { nozzle.contact = false; nozzle.down = false }

  // diskRel is y-down in cup space. The author's P and velocity are y-up.
  // Pointer lift is a pressure release (with a short tail), not an interruption.
  public func stepTouch(diskRel: SIMD2<Float>?, flow: Float, height: Float,
                        directionMode: PourDirectionMode = .straight, spreadMode: SpreadMode = .normal,
                        dt: Float, recordUndo: Bool = true, flowFollowsHeight: Bool = false, controls: PourControls = .standard) {
    guard dt.isFinite, dt > 0, flow.isFinite, height.isFinite else { return }
    let down = diskRel.map { $0.x.isFinite && $0.y.isFinite && simd_length_squared($0) < 1 } ?? false
    if down && !nozzle.contact && recordUndo { checkpoint() }
    nozzle.contact = down
    // Preserve a short release between target frames without synthesizing milk.
    if !down { nozzle.down = false }
    if !nozzle.hasPosition && !down { return }
    if !down && nozzle.flow == 0 && settle <= 0 { return }
    let tick = 1.0/60.0
    nozzle.remainder += Double(min(dt, 0.05))
    let count = Int(floor((nozzle.remainder + 1e-8) / tick))
    nozzle.remainder = max(0, nozzle.remainder - Double(count)*tick)
    for _ in 0..<count {
      let t = Float(tick), targetH = sat(height)
      if down, let input = diskRel {
        let n = simd_length(input), p = input * (n > 0.985 ? 0.985/n : 1)
        if !nozzle.down && nozzle.flow < 0.05 {
          nozzle.p = p; nozzle.height = targetH; nozzle.flow = 0; nozzle.hold = 3
        }
        nozzle.hasPosition = true
        nozzle.p += (p-nozzle.p) * (1-exp(-t/0.012))
      }
      nozzle.down = down
      // 6 to 60 mm in 250 ms for the author's non-pen/manual height setting.
      nozzle.height += min(4*t,max(-4*t,targetH-nozzle.height))
      let heightFactor: Float = flowFollowsHeight ? 1 - 0.5 * ease(nozzle.height, 0, 1) : 1
      let target = down && nozzle.hold == 0 ? sat(flow) * heightFactor : 0
      nozzle.hold = max(0,nozzle.hold-1)
      nozzle.flow += (target-nozzle.flow)*(1-exp(-t/(target > nozzle.flow ? 0.08 : 0.025)))
      if nozzle.flow < 0.0001 { nozzle.flow = 0 }
      advance(diskRel:nozzle.p,flow:nozzle.flow,height:nozzle.height,directionMode:directionMode,
              spreadMode:spreadMode,tool:.pour,dt:t,recordUndo:false,waitUntilCompleted:false,tracked:true,controls:controls)
    }
  }
  public func step(diskRel: SIMD2<Float>?, flow: Float, height: Float, directionMode:PourDirectionMode = .straight, spreadMode:SpreadMode = .normal, tool:CraftTool = .pour, dt:Float, recordUndo:Bool=true, waitUntilCompleted:Bool=false, controls: PourControls = .standard) {
    advance(diskRel:diskRel,flow:flow,height:height,directionMode:directionMode,spreadMode:spreadMode,
      tool:tool,dt:dt,recordUndo:recordUndo,waitUntilCompleted:waitUntilCompleted,tracked:false,controls:controls)
  }
  private func advance(diskRel: SIMD2<Float>?, flow: Float, height: Float, directionMode:PourDirectionMode = .straight, spreadMode:SpreadMode = .normal, tool:CraftTool = .pour, dt rawDT:Float, recordUndo:Bool=true, waitUntilCompleted:Bool, tracked:Bool, controls:PourControls) {
    guard rawDT.isFinite,rawDT>0,height.isFinite,flow.isFinite else{return};let dt=Double(min(0.05,rawDT) * controls.pace),h=sat(height)
    let lockedFill = lockLiquidLevel || (controls.lockLiquidLevel == true)
    if lockedFill && !lockLiquidLevel { lockLiquidLevel = true }
    let screen=diskRel ?? .zero, p=V(screen.x,-screen.y), norm=simd_length(p);let active=diskRel != nil && norm.isFinite && norm<1 && (tracked || tool != .pour || (flow>0.02 && (lockedFill || controls.strokeFillLimitML != nil || milkML<capacityML-0.000001)))
    if !active {lift();if settle<=0{return};settle=max(0,settle-Float(dt))} else if !open {if recordUndo{checkpoint()};open=true}
    if active && tool.isDecorLayerTool { hasDecorLayer = true }
    let point=active ? p*(Self.R*(norm>0.985 ? 0.985/norm:1)):memory.lastP
    let b=Point(p:point,q:active && tool == .pour ? sat(flow):0,h:h),a=previous ?? (tracked ? Point(p:(controls.continuousFollow == true || controls.fingerBearing != nil) ? b.p : .zero,q:0,h:1):b)
    let tick = lighterSim ? (1.0 / 60.0) : (1.0 / 120.0), old=residual;residual+=dt
    let ticks=Int(floor((residual+1e-9)/tick));residual=max(0,residual-Double(ticks)*tick)
    if active{if !tracked || b.q>0.0001 {settle=1.5} else {settle=max(0,settle-Float(dt))};previous=b}
    guard ticks>0,let cb=queue.makeCommandBuffer(),let e=cb.makeComputeCommandEncoder() else{return}
    for i in 0..<ticks {
      let t=sat(Float((Double(i+1)*tick-old)/dt)),target=a.p+(b.p-a.p)*t
      let stream = active && tool == .pour ? a.q + (b.q-a.q)*t : 0
      let q: Float
      if lockedFill {
        q = stream
        milkML = min(capacityML, milkML + Double(q) * 11.25 * tick)
      } else if let limit = controls.strokeFillLimitML {
        q = stream
        // Returning to an earlier stroke must never lower the existing surface.
        let room = max(0, min(capacityML, limit) - milkML)
        milkML += min(room, Double(q)*11.25*tick)
      } else {
        q = min(stream, Float((capacityML-milkML)/(11.25*tick)))
        milkML = min(capacityML, milkML+Double(q)*11.25*tick)
      }
      let curH = a.h+(b.h-a.h)*t
      var u=uniforms(target,max(0,q),curH,directionMode,spreadMode,tool,active,flow,Float(tick),controls)
      func dispatchPass(_ pipe:MTLComputePipelineState,_ tex:[MTLTexture],_ n:Int){e.setComputePipelineState(pipe);for (j,t) in tex.enumerated(){e.setTexture(t,index:j)};e.setBytes(&u,length:MemoryLayout<Frame>.stride,index:0);dispatch(e,w:n,h:n);e.memoryBarrier(scope:.textures)}
      let isDecorOnlyDeposit = active && tool.isDecorLayerTool
      if !isDecorOnlyDeposit {
        if u.gains.w >= 0 {
          if u.locality.z>0 {dispatchPass(maskDown,[dyeA,m0],128);dispatchPass(maskBlur,[m0,m1],128)}
          dispatchPass(predict,[dyeA,hat,lo,hi,m1],dyeSize)
        }
        dispatchPass(correct,[dyeA,hat,lo,hi,dyeB,m1],dyeSize);swap(&dyeA,&dyeB)
      }
      if hasDecorLayer {
        if !isDecorOnlyDeposit && u.gains.w >= 0 {
          dispatchPass(decorPredict,[decorA,hat,lo,hi,m1],dyeSize)
        }
        dispatchPass(decorCorrect,[decorA,hat,lo,hi,decorB,m1],dyeSize);swap(&decorA,&decorB)
      }
    }
    e.endEncoding();cb.commit();if waitUntilCompleted{cb.waitUntilCompleted();if let err=cb.error{NSLog("PourLatte step: %@",err.localizedDescription)}}
  }

  private static func palette(for look: CupLook) -> (dark: SIMD3<Float>, light: SIMD3<Float>, mid: SIMD3<Float>, foam: SIMD3<Float>, bounce: SIMD3<Float>) {
    switch look.drink {
    case .coffee:
      switch look.roast {
      case .medium:
        return (SIMD3(0.27889426, 0.08228271, 0.00913406),
                SIMD3(0.64447968, 0.30054379, 0.07036010),
                SIMD3(0.67954247, 0.43415364, 0.21952620),
                SIMD3(0.89626935, 0.84687323, 0.76815115),
                SIMD3(0.84, 0.56, 0.28))
      case .light:
        return (SIMD3(0.395, 0.155, 0.025),
                SIMD3(0.775, 0.438, 0.132),
                SIMD3(0.765, 0.542, 0.305),
                SIMD3(0.915, 0.868, 0.790),
                SIMD3(0.90, 0.67, 0.38))
      case .dark:
        return (SIMD3(0.145, 0.036, 0.004),
                SIMD3(0.435, 0.180, 0.036),
                SIMD3(0.560, 0.335, 0.155),
                SIMD3(0.885, 0.835, 0.755),
                SIMD3(0.66, 0.40, 0.18))
      }
    case .matcha:
      return (SIMD3(0.058, 0.168, 0.028),
              SIMD3(0.182, 0.365, 0.078),
              SIMD3(0.435, 0.565, 0.255),
              SIMD3(0.915, 0.905, 0.828),
              SIMD3(0.48, 0.68, 0.34))
    case .mocha:
      return (SIMD3(0.118, 0.034, 0.011),
              SIMD3(0.318, 0.122, 0.046),
              SIMD3(0.535, 0.328, 0.198),
              SIMD3(0.898, 0.850, 0.782),
              SIMD3(0.64, 0.40, 0.24))
    case .hojicha:
      return (SIMD3(0.215, 0.100, 0.030),
              SIMD3(0.480, 0.270, 0.105),
              SIMD3(0.655, 0.468, 0.278),
              SIMD3(0.910, 0.868, 0.792),
              SIMD3(0.78, 0.55, 0.32))
    case .taro:
      return (SIMD3(0.218, 0.098, 0.295),
              SIMD3(0.445, 0.262, 0.545),
              SIMD3(0.665, 0.520, 0.742),
              SIMD3(0.935, 0.902, 0.922),
              SIMD3(0.72, 0.56, 0.82))
    case .chai:
      return (SIMD3(0.305, 0.122, 0.028),
              SIMD3(0.618, 0.338, 0.115),
              SIMD3(0.735, 0.525, 0.308),
              SIMD3(0.918, 0.872, 0.795),
              SIMD3(0.84, 0.58, 0.32))
    }
  }

  private static func cupMaterial(for style: CupStyle) -> (tintA: SIMD4<Float>, tintB: SIMD4<Float>) {
    switch style {
    case .porcelain:
      return (SIMD4(0.76, 0.755, 0.748, 1.0), SIMD4(0.975, 0.97, 0.96, 1.0))
    case .matteBlack:
      return (SIMD4(0.115, 0.122, 0.135, 0.38), SIMD4(0.235, 0.242, 0.258, 1.0))
    case .warmClay:
      return (SIMD4(0.635, 0.555, 0.472, 0.45), SIMD4(0.868, 0.798, 0.710, 1.0))
    case .sageGreen:
      return (SIMD4(0.365, 0.468, 0.405, 0.78), SIMD4(0.585, 0.688, 0.620, 1.0))
    case .glass:
      return (SIMD4(0.68, 0.74, 0.78, 1.55), SIMD4(0.93, 0.96, 0.98, 0.0))
    case .paperCup:
      return (SIMD4(0.78, 0.74, 0.68, 0.22), SIMD4(0.955, 0.935, 0.900, 0.0))
    }
  }

  public func encodeDisplay(
    into target: MTLTexture,
    commandBuffer: MTLCommandBuffer,
    options: RenderOptions = RenderOptions()
  ) {
    guard let enc = commandBuffer.makeComputeCommandEncoder() else { return }
    let pal = Self.palette(for: options.look)
    let mat = Self.cupMaterial(for: options.look.cup)
    var disp = DisplayParams(
      bg: SIMD4(
        options.backgroundColor.x, options.backgroundColor.y, options.backgroundColor.z,
        options.cupRotation),
      cupMetrics: SIMD4(
        simCupRadius, fillRatio, options.showCup ? options.stageScale : -options.stageScale, Float(memory.t)
      ),
      activeJet: SIMD4(options.cupTilt.x, options.cupTilt.y, options.sloshOffset.x, options.sloshOffset.y),
      cremaDark: SIMD4(pal.dark.x, pal.dark.y, pal.dark.z, hasDecorLayer ? 1 : 0),
      cremaLight: SIMD4(pal.light.x, pal.light.y, pal.light.z, Float(options.look.cup.rawValue)),
      midTone: SIMD4(pal.mid.x, pal.mid.y, pal.mid.z, options.isLightTheme ? 1 : 0),
      foamTone: SIMD4(pal.foam.x, pal.foam.y, pal.foam.z, 0),
      cupTintA: mat.tintA,
      cupTintB: mat.tintB,
      cupBounce: SIMD4(pal.bounce.x, pal.bounce.y, pal.bounce.z, 0)
    )
    enc.setComputePipelineState(renderCupPSO)
    enc.setTexture(dyeA, index: 0)
    enc.setTexture(target, index: 1)
    enc.setTexture(decorA, index: 2)
    enc.setBytes(&disp, length: MemoryLayout<DisplayParams>.stride, index: 0)
    dispatch(enc, w: target.width, h: target.height)
    enc.endEncoding()
  }

  public func snapshotImage(size side: Int = 1024, options: RenderOptions = RenderOptions()) -> CGImage? {
    guard side > 0, side <= 8192 else {return nil}
    if offscreenTex?.width != side || offscreenTex?.height != side {
      let d = MTLTextureDescriptor.texture2DDescriptor(
        pixelFormat: .rgba8Unorm, width: side, height: side, mipmapped: false)
      d.usage = [.shaderWrite, .shaderRead]
      d.storageMode = .shared
      offscreenTex = device.makeTexture(descriptor: d)
    }
    guard let tex = offscreenTex, let cmd = queue.makeCommandBuffer() else { return nil }
    encodeDisplay(into: tex, commandBuffer: cmd, options: options)
    cmd.commit()
    cmd.waitUntilCompleted()
    guard cmd.status == .completed else { return nil }

    var data = Data(count: side * side * 4)
    data.withUnsafeMutableBytes { buf in
      tex.getBytes(
        buf.baseAddress!, bytesPerRow: side * 4, from: MTLRegionMake2D(0, 0, side, side),
        mipmapLevel: 0)
    }
    guard let provider = CGDataProvider(data: data as CFData),
          let cs = CGColorSpace(name: CGColorSpace.sRGB)
    else { return nil }
    return CGImage(
      width: side, height: side, bitsPerComponent: 8, bitsPerPixel: 32,
      bytesPerRow: side * 4, space: cs,
      bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue).union(.byteOrder32Big),
      provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent
    )
  }

  private func dispatch(_ enc: MTLComputeCommandEncoder, w: Int, h: Int) {
    let tg = MTLSize(width: min(16, w), height: min(16, h), depth: 1)
    let grid = MTLSize(width: (w + tg.width - 1) / tg.width, height: (h + tg.height - 1) / tg.height, depth: 1)
    enc.dispatchThreadgroups(grid, threadsPerThreadgroup: tg)
  }

  private static let metalSource = """
    #include <metal_stdlib>
    using namespace metal;
    // PourLatte (c) vonimatic. All rights reserved. Port of snapshot 3161eb5084.
    // MINE_NEXT: no pickup, cut trail, steady shape fill, layer lines, dust, or sauce.
    struct PL {float4 posPrev,velDir,smoothImg,source,returnSink,gains,deposit,tint,locality;float4 eddy[4],weight[4];float4 toolExtra;};
    struct DisplayParams {float4 bg,cupMetrics,activeJet,cremaDark,cremaLight,midTone,foamTone,cupTintA,cupTintB,cupBounce;};
    constant float R=0.045004f, SIZE=0.045004f*2.08f;
    constexpr sampler linearMask(coord::normalized,address::clamp_to_edge,filter::linear);
    inline float2 posOf(uint2 ij){return (float2(ij)/511.f-0.5f)*SIZE;}
    inline float gaussian(float d2,float r){return exp(-0.5f*d2/(r*r));}
    inline float2 twist(float2 p){return float2(-p.y,p.x);}
    inline float2 field(float2 pos,constant PL& u,texture2d<float,access::sample> mask){
      float2 d=pos-u.posPrev.xy;float d2=dot(d,d);float rq2=d2+.0048425f*.0048425f;
      if(u.gains.w>1.5f)return float2(0.f);
      if(u.gains.w>0.5f){
        if(abs(u.toolExtra.x-3.f)<0.5f) return u.velDir.xy*0.52f*gaussian(d2,.0034f);
        return u.velDir.xy*gaussian(d2,.0012f); // Sway's separate stylus; never used for pouring.
      }
      float2 j=pos-u.smoothImg.zw;float2 v=d*(u.source.x/rq2)+j*(u.source.x/(dot(j,j)+1e-12f))-pos*u.source.y;
      float weight=rq2*u.locality.x;v/=1.f+weight*weight*weight;
      float2 dir=u.velDir.zw;float2 ds=u.posPrev.xy-dir*.006f-pos;v+=ds*(u.source.z/(dot(ds,ds)+.0048425f*.0048425f));
      float2 dp=u.posPrev.xy+dir*.004f-pos;v+=dp*(u.source.w*smoothstep(0.f,R*.1f,dot(dp,dir))/(dot(dp,dp)+.0048425f*.0048425f));
      float loc=1.f/(1.f+rq2*u.locality.y);
      if(u.locality.z>0.f){float2 uv=(pos/SIZE+0.5f)*(511.f/512.f)+.5f/512.f;float h=(4.f/512.f)*(511.f/512.f);
        float4 a=float4(mask.sample(linearMask,uv+float2(h,0)).r,mask.sample(linearMask,uv-float2(h,0)).r,mask.sample(linearMask,uv+float2(0,h)).r,mask.sample(linearMask,uv-float2(0,h)).r);
        loc*=1.f-u.locality.z*dot(smoothstep(.03f,.25f,a),float4(.25f));}
      for(int i=0;i<4;i++){float f=i<2?loc:1.f;float2 g=pos-u.eddy[i].xy,img=pos-u.eddy[i].zw;
        v+=twist(g)*(f*u.weight[i].x/(dot(g,g)+u.weight[i].z));v+=twist(img)*(f*u.weight[i].y/(dot(img,img)+1e-12f));}
      v+=(u.smoothImg.xy-v)*(u.returnSink.w*gaussian(d2,u.tint.w));
      v+=(u.velDir.xy-v)*(u.returnSink.z*gaussian(d2,u.locality.w));
      float dist=length(d)+1e-9f;float2 radial=d/dist;float t=min(dist/.01028f,1.f);
      float w=(1.f-smoothstep(0.f,1.f,t))*(1.f-t)*max(1.f-1.5f*dot(radial,u.velDir.xy)/max(length(u.velDir.xy),1e-6f),0.f);
      v-=radial*(w*u.returnSink.y);float r=length(pos);float2 n=pos/max(r,1e-9f);return v-n*(max(dot(v,n),0.f)*smoothstep(R*.8f,R,r));
    }
    inline float2 adv(float2 p,constant PL& u,texture2d<float,access::sample> mask){return field(p-field(p,u,mask)*(.5f*u.returnSink.x),u,mask);}
    inline float4 interp(texture2d<float,access::read> s,float2 at,thread float4& lo,thread float4& hi){float2 ix=clamp((at/SIZE+.5f)*511.f,float2(0),float2(510.999f));uint2 i=uint2(floor(ix));float2 f=fract(ix);
      float4 a=s.read(i),b=s.read(i+uint2(1,0)),c=s.read(i+uint2(0,1)),d=s.read(i+1u);lo=min(min(a,b),min(c,d));hi=max(max(a,b),max(c,d));return mix(mix(a,b,f.x),mix(c,d,f.x),f.y);}
    inline float4 value(texture2d<float,access::read> s,float2 at){float4 lo,hi;return interp(s,at,lo,hi);}
    kernel void plPredict(texture2d<float,access::read> a [[texture(0)]],texture2d<float,access::write> hat [[texture(1)]],texture2d<float,access::write> mn [[texture(2)]],texture2d<float,access::write> mx [[texture(3)]],texture2d<float,access::sample> mask [[texture(4)]],constant PL& u [[buffer(0)]],uint2 i [[thread_position_in_grid]]){
      if(any(i>=512u)) return;float2 p=posOf(i);float4 l,h;float4 v=interp(a,p-adv(p,u,mask)*u.returnSink.x,l,h);hat.write(v,i);mn.write(l,i);mx.write(h,i);}
    kernel void plCorrect(texture2d<float,access::read> a [[texture(0)]],texture2d<float,access::read> hat [[texture(1)]],texture2d<float,access::read> mn [[texture(2)]],texture2d<float,access::read> mx [[texture(3)]],texture2d<float,access::write> out [[texture(4)]],texture2d<float,access::sample> mask [[texture(5)]],constant PL& u [[buffer(0)]],uint2 i [[thread_position_in_grid]]){
      if(any(i>=512u))return;float2 p=posOf(i);float4 s=a.read(i);
      // Still deposits onto the existing material without advecting neighbouring foam.
      if(u.gains.w>=0.f)s=clamp(hat.read(i)+.5f*(a.read(i)-value(hat,p+adv(p,u,mask)*u.returnSink.x)),mn.read(i),mx.read(i));
      if(u.gains.w>.5f){
        float dm = u.toolExtra.x;
        if(dm > 0.5f && dm < 3.5f){
          float2 ab=u.posPrev.xy-u.posPrev.zw;
          float t=saturate(dot(p-u.posPrev.zw,ab)/max(dot(ab,ab),1e-12f));
          float dist=length(p-(u.posPrev.zw+ab*t));
          float tf=u.toolExtra.y, th=u.toolExtra.z;
          if(dm < 1.5f){
            float rr=mix(.00068f,.00165f,tf);
            float ww=1.f-smoothstep(rr*.42f,rr,dist);
            s.r=max(s.r,ww*1.04f);
            if(ww>.3f) s.a=u.deposit.w;
          } else if(dm < 2.5f){
            float rr=mix(.00062f,.00155f,tf);
            float ww=1.f-smoothstep(rr*.42f,rr,dist);
            s.r*=1.f-ww*.92f;
            s.g*=1.f-ww*.82f;
          } else {
            float rr=mix(.0038f,.0086f,0.55f*tf+0.45f*(1.f-th));
            float ww=1.f-smoothstep(rr*.30f,rr,dist);
            float addRate=saturate((0.5f+1.8f*tf)*u.returnSink.x*9.f);
            s.r=max(s.r,mix(s.r,1.12f*ww,ww*addRate));
            s.r=max(s.r,ww*min(0.65f+0.45f*tf,1.08f));
            if(ww>.25f) s.a=u.deposit.w;
          }
        }
        out.write(s,i);return;
      }
      float2 ab=u.posPrev.xy-u.posPrev.zw;float t=saturate(dot(p-u.posPrev.zw,ab)/max(dot(ab,ab),1e-12f));float dist=length(p-(u.posPrev.zw+ab*t));
      float low=u.gains.x,q=u.gains.y,opq=u.gains.z;float lowA=mix(low,smoothstep(0.f,.3f,low),opq),r=u.deposit.x*mix(1.f,mix(.35f,1.f,low),opq);
      float w=(1.f-smoothstep(r*(1.f-u.deposit.y),r,dist))*lowA,spot=w*min(q*2.f,1.f);
      bool layeredDrop=u.gains.w < -1.5f && s.r > .6f && (s.a < u.deposit.w-.5f || s.r > 1.f);
      s.r=max(s.r,spot);s.r=max(s.r,s.r+(w-s.r)*saturate(q*u.deposit.z*u.returnSink.x));
      if(layeredDrop && q>.02f && w>.3f) s.r=max(s.r,1.f+.18f*w*w*smoothstep(.02f,.32f,q));
      if(max(spot,w*step(.0200001f,q))>=.3000001f||s.r<.05f)s.a=u.deposit.w;
      s.g+=(u.tint.z-s.g)*saturate(gaussian(dist*dist,u.tint.x)*q*u.tint.y*u.returnSink.x);out.write(s,i);}
    kernel void plOldMask(texture2d<float,access::read> state [[texture(0)]],texture2d<float,access::write> out [[texture(1)]],constant PL& u [[buffer(0)]],uint2 i [[thread_position_in_grid]]){if(any(i>=128u))return;float m=0;for(uint y=0;y<4;y++)for(uint x=0;x<4;x++){float4 s=state.read(i*4+uint2(x,y));m=max(m,saturate((s.r-.02f)*5.f)*step(s.a,u.deposit.w-.5f));}out.write(float4(m),i);}
    kernel void plBlur(texture2d<float,access::read> src [[texture(0)]],texture2d<float,access::write> out [[texture(1)]],uint2 p [[thread_position_in_grid]]){if(any(p>=128u))return;float a=0.f;for(int j=-3;j<=3;j++)for(int i=-3;i<=3;i++){uint2 t=uint2(clamp(int2(p)+int2(i,j),int2(0),int2(127)));a+=src.read(t).r*float((4-abs(j))*(4-abs(i)));}out.write(float4(a/256.f),p);}
    // init.frag: the five gradient-noise octaves are material coordinates, advected with the surface.
    inline float2 hash2(float2 p){p=float2(dot(p,float2(127.1f,311.7f)),dot(p,float2(269.5f,183.3f)));return -1.f+2.f*fract(sin(p)*43758.5453f);}
    inline float gnoise(float2 p){float2 i=floor(p),f=fract(p),u=f*f*(3.f-2.f*f);return mix(mix(dot(hash2(i),f),dot(hash2(i+float2(1,0)),f-float2(1,0)),u.x),mix(dot(hash2(i+float2(0,1)),f-float2(0,1)),dot(hash2(i+1.f),f-1.f),u.x),u.y);}
    kernel void plInit(texture2d<float,access::write> out [[texture(0)]],constant float& seed [[buffer(0)]],uint2 i [[thread_position_in_grid]]){if(any(i>=512u))return;float2 p=posOf(i)*53.8675f+seed*float2(1.73f,.91f);float n=0,a=1,tot=0;for(int j=0;j<5;j++){n+=a*gnoise(p);tot+=a;p*=2.f;a*=.5f;}out.write(float4(0,0,.5f+.75f*n/tot,0),i);}
    kernel void plDecorClear(texture2d<float,access::write> out [[texture(0)]],uint2 i [[thread_position_in_grid]]){if(any(i>=512u))return;out.write(float4(0.f),i);}
    kernel void plDecorPredict(texture2d<float,access::read> a [[texture(0)]],texture2d<float,access::write> hat [[texture(1)]],texture2d<float,access::write> mn [[texture(2)]],texture2d<float,access::write> mx [[texture(3)]],texture2d<float,access::sample> mask [[texture(4)]],constant PL& u [[buffer(0)]],uint2 i [[thread_position_in_grid]]){
      if(any(i>=512u)) return;float2 p=posOf(i);float4 l,h;float4 v=interp(a,p-adv(p,u,mask)*u.returnSink.x,l,h);hat.write(v,i);mn.write(l,i);mx.write(h,i);}
    kernel void plDecorCorrect(texture2d<float,access::read> a [[texture(0)]],texture2d<float,access::read> hat [[texture(1)]],texture2d<float,access::read> mn [[texture(2)]],texture2d<float,access::read> mx [[texture(3)]],texture2d<float,access::write> out [[texture(4)]],texture2d<float,access::sample> mask [[texture(5)]],constant PL& u [[buffer(0)]],uint2 i [[thread_position_in_grid]]){
      if(any(i>=512u)) return;float2 p=posOf(i);float4 d=a.read(i);
      float dm=u.toolExtra.x;
      if(dm < 3.5f && u.gains.w >= 0.f){
        d=clamp(hat.read(i)+.5f*(a.read(i)-value(hat,p+adv(p,u,mask)*u.returnSink.x)),mn.read(i),mx.read(i));
      }
      if(dm > 3.5f){
        float2 ab=u.posPrev.xy-u.posPrev.zw;
        float t=saturate(dot(p-u.posPrev.zw,ab)/max(dot(ab,ab),1e-12f));
        float dist=length(p-(u.posPrev.zw+ab*t));
        float tf=u.toolExtra.y, th=u.toolExtra.z, tm=u.toolExtra.w;
        if(dm < 5.5f){
          float sr=mix(.00055f,.00148f,tf);
          float bead=1.f-smoothstep(sr*.42f,sr,dist);
          if(dm < 4.5f) d.r=max(d.r,bead*1.12f);
          else d.g=max(d.g,bead*1.12f);
        } else {
          float dr=mix(.0042f,.0132f,0.45f*tf+0.55f*th);
          float env=exp(-0.5f*(dist*dist)/(dr*dr));
          float grain=0.5f+0.5f*gnoise(p*860.f+float2(tm*17.3f,-tm*11.9f));
          float fine=0.5f+0.5f*gnoise(p*1920.f+float2(-tm*9.1f,tm*23.7f));
          float speck=smoothstep(0.28f,0.88f,0.55f*grain+0.45f*fine);
          float inc=env*speck*(0.65f+2.1f*tf)*u.returnSink.x*3.4f;
          if(dm < 6.5f) d.b=min(1.15f,d.b+inc);
          else d.a=min(1.15f,d.a+inc);
        }
      }
      out.write(d,i);
    }
    inline float3 plAppearance(texture2d<float,access::read> s,texture2d<float,access::read> decor,constant DisplayParams& dp,float2 p,float px,float rr,float liquidScale,float2 screenN,float2 light2D){
      float4 st=value(s,p);float d=.5f*SIZE/512.f;float2 a=float2(d,d),b=float2(-d,d);float f=.5f*st.r+.125f*(value(s,p+a).r+value(s,p-a).r+value(s,p+b).r+value(s,p-b).r);
      float h=max(px*1.6f,1.5f*SIZE/512.f);float seam=0;for(int i=0;i<4;i++){float2 v=(i==0?float2(1,0):i==1?float2(0,1):i==2?float2(.7071f,.7071f):float2(.7071f,-.7071f))*h;seam=max(seam,min(value(s,p+v).r,value(s,p-v).r));}
      f=max(f,smoothstep(.35f,.9f,seam)*.6f);const float3 cd=dp.cremaDark.rgb,cl=dp.cremaLight.rgb;
      float3 c=mix(cd,cl,saturate(st.g));c=mix(c,mix(cd,cl,.45f),smoothstep(.35f,.7f,st.b)*.45f);c=mix(c,dp.midTone.rgb,smoothstep(.04f,.4f,f)*.8f);c=mix(c,dp.foamTone.rgb,smoothstep(.35f,.6f,f));
      c=mix(c,float3(.998f,.978f,.935f),smoothstep(1.f,1.17f,f));
      if(dp.cremaDark.w > 0.5f){
        float4 dec=value(decor,p);
        float grain=0.86f+0.28f*(0.5f+0.5f*gnoise(p*1180.f));
        float cocoaA=saturate(dec.b*0.92f);
        if(cocoaA>0.002f) c=mix(c,float3(0.052f,0.020f,0.007f)*grain,cocoaA);
        float cinnA=saturate(dec.a*0.88f);
        if(cinnA>0.002f) c=mix(c,float3(0.245f,0.088f,0.022f)*grain,cinnA);
        float sChoc=dec.r, sCar=dec.g, sTot=sChoc+sCar;
        float2 shP=p+float2(-light2D.x,light2D.y)*0.00058f;
        float4 shD=value(decor,shP);
        float shAmt=saturate((shD.r+shD.g-sTot)*0.68f);
        c*=1.f-shAmt*0.26f;
        if(sTot>0.04f){
          float eps=1.35f*SIZE/512.f;
          float4 dR=value(decor,p+float2(eps,0)),dL=value(decor,p-float2(eps,0));
          float4 dU=value(decor,p+float2(0,eps)),dD=value(decor,p-float2(0,eps));
          float2 grad=float2((dR.r+dR.g)-(dL.r+dL.g),(dU.r+dU.g)-(dD.r+dD.g));
          float3 Ns=normalize(float3(-grad*3.8f,1.f));
          float3 Ls=normalize(float3(light2D.x*0.72f,-light2D.y*0.72f,0.69f));
          float3 Hs=normalize(Ls+float3(0,0,1));
          float spec=pow(max(dot(Ns,Hs),0.f),34.f)*0.55f;
          float carFrac=sCar/max(sTot,1e-5f);
          float3 chocCol=float3(0.026f,0.008f,0.0025f);
          float3 carCol=mix(c*0.55f+float3(0.24f,0.07f,0.008f),float3(0.38f,0.125f,0.014f),saturate(sCar*0.9f));
          float3 sauceCol=mix(chocCol,carCol,carFrac)+float3(0.95f,0.88f,0.78f)*spec;
          float maskS=smoothstep(0.06f,0.38f,sTot);
          c=mix(c,sauceCol,maskS);
        }
      }
      float edgeD=(1.f-rr)*R*liquidScale;
      c*=1.f-.2f*(1.f-smoothstep(0.f,1.f,edgeD/(.07f*R)))*(1.f-smoothstep(.2f,.6f,f));
      float3 srgb=select(12.92f*c,1.055f*pow(max(c,0.f),float3(1.f/2.4f))-.055f,c>=.0031308f);
      if(liquidScale<.9995f && edgeD>=0.f){float light=.5f+.5f*dot(-screenN,normalize(float2(-.6f+dp.activeJet.x*.45f,.8f-dp.activeJet.y*.45f)));float mw=max(R*.012f,px*liquidScale*1.5f);srgb=mix(srgb,min(srgb*1.25f+.03f,1.f),(1.f-smoothstep(0.f,mw,edgeD))*(.15f+.4f*light));}
      return srgb;
    }
    inline float sdMugHandle(float2 rel, float2 hAxis, float R_out) {
        float2 perp = float2(-hAxis.y, hAxis.x);
        float along = dot(rel, hAxis) - (R_out - 0.022f);
        float across = dot(rel, perp);
        float len = 0.094f;
        float t = clamp(along / len, 0.0f, 1.0f);
        float halfW = mix(0.054f, 0.051f, smoothstep(0.0f, 0.90f, t));
        float clampedAlong = clamp(along, 0.0f, len);
        return length(float2(along - clampedAlong, across)) - halfW;
    }

    kernel void renderCup(texture2d<float, access::read> dye [[texture(0)]],
                          texture2d<half, access::write> out [[texture(1)]],
                          texture2d<float, access::read> decor [[texture(2)]],
                          constant DisplayParams &d [[buffer(0)]],
                          uint2 tid [[thread_position_in_grid]]) {
        uint w = out.get_width(), h = out.get_height();
        if (tid.x >= w || tid.y >= h) return;

        float2 res = float2(w, h);
        float minDim = min(res.x, res.y);
        float stageScale = max(0.5f, abs(d.cupMetrics.z));
        float showCup = d.cupMetrics.z > 0.0f ? 1.0f : 0.0f;
        float2 viewPos = ((float2(tid) + 0.5f - 0.5f * res) / minDim) / stageScale;
        float px = 1.0f / (minDim * stageScale);

        float fill = clamp(d.cupMetrics.y, 0.0f, 1.0f);
        float cupRot = d.bg.w;

        float R_out    = 0.436f;
        float R_lip_in = 0.392f;
        float R_liq    = showCup > 0.5f ? mix(0.388f * (1.0f - 0.5f*pow(0.75f,1.6f)), 0.388f, fill) : 0.382f;

        float2 pNorm = (float2(tid) + 0.5f) / res - 0.5f;
        bool isLightBg = d.midTone.w > 0.5f;
        float vigStrength = isLightBg ? 0.08f : 0.22f;
        float vig = stageScale < 0.94f ? 1.0f : (1.0f - vigStrength * dot(pNorm, pNorm));
        float3 col = d.bg.rgb * vig;

        float2 tilt = d.activeJet.xy;
        float2 slosh = d.activeJet.zw;
        float2 rel = viewPos - tilt * 0.018f;
        float r = length(rel);

        float hAng = 1.5707963f + cupRot;
        float2 hAxis = float2(cos(hAng), sin(hAng));
        float2 perp  = float2(-hAxis.y, hAxis.x);
        float2 light2D = normalize(float2(-0.62f, -0.78f) + tilt * 0.26f);
        int cupStyle = int(round(d.cremaLight.w));
        bool hasHandle = d.cupTintB.w > 0.5f;
        float gloss = d.cupTintA.w;
        float3 cDark = d.cupTintA.rgb;
        float3 cLight = d.cupTintB.rgb;

        float dCupOuter = r - R_out;
        float dHandleRaw = hasHandle ? sdMugHandle(rel, hAxis, R_out) : 10.0f;
        float dSilhouette = min(dCupOuter, dHandleRaw);

        if (showCup > 0.5f) {
            float2 shShift = float2(0.020f, 0.030f) - tilt * 0.028f;
            float2 shCupRel = rel - shShift;
            float shCup = length(shCupRel) - (R_out * 0.985f);
            float2 shHandleRel = rel - (shShift * 1.4f);
            float shHandle = hasHandle ? (sdMugHandle(shHandleRel, hAxis, R_out) + 0.006f) : 10.0f;
            float shDist = min(shCup, shHandle);

            float shScale = isLightBg ? 0.58f : 1.0f;
            if (cupStyle == 4) shScale *= 0.08f;
            float ambientAO = smoothstep(0.028f, -0.004f, dSilhouette) * 0.20f * shScale;
            float castSoft  = smoothstep(0.085f, -0.012f, shDist) * 0.22f * shScale;
            float castCore  = smoothstep(0.024f, -0.008f, shDist) * 0.14f * shScale;
            col *= (1.0f - clamp(ambientAO + castSoft + castCore, 0.0f, 0.46f));
        }

        if (showCup > 0.5f && hasHandle) {
            float hMask = smoothstep(px * 1.4f, -px * 1.4f, dHandleRaw);
            if (hMask > 0.0f && r > R_out - 0.014f) {
                float along = clamp((dot(rel, hAxis) - R_out) / 0.124f, 0.0f, 1.0f);
                float across = clamp(dot(rel, perp) / 0.053f, -1.0f, 1.0f);
                float archSlope = (along - 0.48f) * 0.72f;
                float sideSlope = across * 0.78f;
                float nz = sqrt(max(0.16f, 1.0f - clamp(sideSlope * sideSlope + archSlope * archSlope * 0.48f, 0.0f, 0.84f)));
                float3 N = normalize(float3(perp * sideSlope + hAxis * archSlope, nz));
                float3 L = normalize(float3(light2D * 0.72f, 0.69f));
                float3 H = normalize(L + float3(0, 0, 1));
                float diff = clamp(dot(N, L), 0.0f, 1.0f);
                float spec = pow(clamp(dot(N, H), 0.0f, 1.0f), 30.0f);
                float underRimShadow = mix(0.68f, 1.0f, smoothstep(0.0f, 0.34f, along));
                float tipRoll = mix(1.0f, 0.84f, smoothstep(0.72f, 1.0f, along));
                float3 hDark = cupStyle == 0 ? float3(0.75f, 0.745f, 0.735f) : cDark * 0.98f;
                float3 hLight = cupStyle == 0 ? float3(0.97f, 0.965f, 0.955f) : cLight;
                float3 hCol = mix(hDark, hLight, 0.30f + 0.70f * diff) * underRimShadow * tipRoll;
                if (cupStyle == 2) {
                    float spk = smoothstep(0.62f, 0.92f, 0.5f + 0.5f * gnoise(rel * 110.f));
                    hCol *= (1.0f - spk * 0.14f);
                }
                hCol += float3(1.0f, 0.994f, 0.982f) * (spec * 0.18f * gloss * smoothstep(0.12f, 0.42f, along));
                col = mix(col, hCol, hMask);
            }
        }

        if (showCup > 0.5f) {
            float rOuterEff = cupStyle == 5 ? (R_out - 0.012f) : R_out;
            float rLipEff = cupStyle == 5 ? (R_lip_in + 0.008f) : R_lip_in;
            float cupOuterMask = smoothstep(rOuterEff + px * 1.4f, rOuterEff - px * 1.4f, r);
            if (cupOuterMask > 0.0f && r >= R_liq - px * 2.0f) {
                float2 dir = rel / max(r, 1e-4f);
                float3 L = normalize(float3(light2D * 0.72f, 0.69f));
                float3 H = normalize(L + float3(0, 0, 1));

                float lipT = clamp((r - rLipEff) / max(0.004f, rOuterEff - rLipEff), 0.0f, 1.0f);
                float tiltLip = (lipT - 0.46f) * 1.70f;
                float nzLip = sqrt(max(0.14f, 1.0f - clamp(tiltLip * tiltLip, 0.0f, 0.86f)));
                float3 nLip = normalize(float3(dir * tiltLip, nzLip));
                float diffLip = clamp(dot(nLip, L), 0.0f, 1.0f);
                float specLip = pow(clamp(dot(nLip, H), 0.0f, 1.0f), 44.0f);
                float outerTurn = mix(1.0f, 0.79f, smoothstep(0.68f, 1.0f, lipT) * (0.45f + 0.55f * (0.5f - 0.5f * dot(dir, light2D))));
                float3 lipDark = cupStyle == 0 ? float3(0.78f, 0.775f, 0.765f) : (cupStyle == 2 ? float3(0.49f, 0.37f, 0.27f) : cDark * 1.02f);
                float3 lipLight = cupStyle == 0 ? float3(0.975f, 0.97f, 0.96f) : (cupStyle == 2 ? float3(0.72f, 0.58f, 0.46f) : cLight);
                float3 lipCol = mix(lipDark, lipLight, 0.36f + 0.64f * diffLip) * outerTurn;
                float crest = exp(-pow((lipT - 0.48f) / 0.24f, 2.0f));
                lipCol += float3(1.0f, 0.995f, 0.985f) * (specLip * 0.22f * gloss * crest);

                float wallSpan = max(0.004f, rLipEff - R_liq);
                float wallT = clamp((r - R_liq) / wallSpan, 0.0f, 1.0f);
                float bowlDepth = 1.0f - fill;
                float slopeTilt = -mix(0.64f, 0.86f, wallT * 0.55f + bowlDepth * 0.45f);
                float nzWall = sqrt(max(0.18f, 1.0f - slopeTilt * slopeTilt));
                float3 nWall = normalize(float3(dir * slopeTilt, nzWall));
                float diffWall = clamp(dot(nWall, L), 0.0f, 1.0f);
                float lipShadow = smoothstep(-0.18f, 0.85f, dot(dir, light2D)) * (0.16f + 0.14f * bowlDepth);
                float cavityAO = mix(0.82f - 0.07f * bowlDepth, 0.97f, smoothstep(0.0f, 0.85f, wallT));
                float3 wDark = cupStyle == 0 ? float3(0.76f, 0.755f, 0.748f) : (cupStyle == 3 ? float3(0.76f, 0.745f, 0.705f) : cDark);
                float3 wLight = cupStyle == 0 ? float3(0.96f, 0.952f, 0.94f) : (cupStyle == 3 ? float3(0.945f, 0.928f, 0.885f) : cLight * 0.985f);
                float3 wallCol = mix(wDark, wLight, 0.32f + 0.68f * diffWall);
                if (cupStyle == 2) {
                    float spk = smoothstep(0.60f, 0.92f, 0.5f + 0.5f * gnoise(rel * 120.f));
                    wallCol *= (1.0f - spk * 0.16f);
                }
                wallCol *= cavityAO * (1.0f - lipShadow * smoothstep(0.08f, 0.92f, wallT));
                float bounceZone = smoothstep(0.36f, 0.0f, wallT);
                float bounceAmt = cupStyle == 1 ? 0.14f : 0.22f;
                wallCol = mix(wallCol, d.cupBounce.rgb, bounceZone * bounceAmt);
                float contactCrease = exp(-pow(wallT / 0.055f, 2.0f));
                wallCol *= (1.0f - contactCrease * 0.12f);

                float lipBlend = smoothstep(rLipEff - 0.011f, rLipEff + 0.010f, r);
                float3 shellCol = clamp(mix(wallCol, lipCol, lipBlend), 0.0f, 1.0f);
                if (cupStyle == 4) {
                    // Transmit the actual stage background; refract its existing vignette only.
                    float edgeWidth = max(px * 1.1f, 0.0028f);
                    float innerEdge = exp(-pow((r - rLipEff - 0.0026f) / edgeWidth, 2.0f));
                    float outerEdge = exp(-pow((r - (rOuterEff - edgeWidth * 1.35f)) / edgeWidth, 2.0f));
                    float edge = max(innerEdge, outerEdge);
                    float bend = mix(-0.003f * sin(wallT * 3.1415927f),
                                     0.005f * sin(lipT * 6.2831853f), lipBlend);
                    float2 refractedNorm = pNorm + dir * bend * stageScale * minDim / res;
                    float refractedVig = stageScale < 0.94f ? 1.0f : (1.0f - vigStrength * dot(refractedNorm, refractedNorm));
                    float3 transmitted = col + d.bg.rgb * (refractedVig - vig);
                    float reflection = (1.0f - lipBlend) * (0.018f + 0.095f * bounceZone + 0.11f * contactCrease);
                    float3 glass = mix(transmitted, d.cupBounce.rgb, reflection);
                    float facing = 0.5f + 0.5f * dot(dir, light2D);
                    glass *= 1.0f - lipBlend * 0.10f - edge * 0.12f;
                    glass += float3(1.0f) * (innerEdge * 0.30f + outerEdge * 0.48f) * (0.36f + 0.64f * facing);
                    glass += float3(1.0f) * (0.018f + specLip * crest * lipBlend * 0.36f);
                    shellCol = clamp(glass, 0.0f, 1.0f);
                }
                col = mix(col, shellCol, cupOuterMask);
            }
        }

        float2 liqRel = rel - slosh * 0.014f;
        float liqMask = smoothstep(R_liq + px * 1.4f, R_liq - px * 1.4f, r);
        if (liqMask > 0.0f) {
            float cr = cos(-cupRot), sr = sin(-cupRot);
            float2 unrot = float2(liqRel.x * cr - liqRel.y * sr, liqRel.x * sr + liqRel.y * cr);
            float2 diskRel = unrot / R_liq;
            float rr=length(diskRel);float2 p=float2(diskRel.x,-diskRel.y)*(R*min(1.f,.99f/max(rr,1e-9f)));
            float3 liquid=plAppearance(dye,decor,d,p,px*R/R_liq,rr,mix(1.f-.5f*pow(.75f,1.6f),1.f,fill),float2(rel.x,-rel.y)/max(r,1e-9f),light2D);
            col=mix(col,liquid,liqMask);
        }
        out.write(half4(half3(clamp(col,0.f,1.f)),1.h),tid);
    }
    """
}
