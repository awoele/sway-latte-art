import Foundation
import Combine
import WatchConnectivity

struct PourFrame: Codable {
    var version: Int = 2
    var epoch: UUID? = nil
    var run: UUID
    var seq: Int
    var sent: Double
    var x,y,flow,height: Double
    var preview: Bool? = nil
    var armed: Bool
    var valid: Bool { version == 2 && seq >= 0 && sent.isFinite && [x,y,flow,height].allSatisfy{$0.isFinite && (0...1).contains($0)} }
}

/// Each packet includes only unacknowledged samples from a short bounded window.
/// No background delivery APIs: a stale packet cannot replay an old cup.
final class PourLink: NSObject, ObservableObject, WCSessionDelegate {
    @Published private(set) var reachable = false
    private(set) var receivedAt = 0.0
    private(set) var lag = 0.0
    private var wc: WCSession?, remote: UUID?, retired=Set<UUID>()
    private var pending=[PourFrame](), incoming=[PourFrame]()
    private var seq=0, lastReceived = -1, ticket=0, lastSentSeq = -1
    private var busy=false
    private var epoch=UUID(), peerEpoch:UUID?, lastAckTicket = -1
    private let run=UUID()
    func start(){guard WCSession.isSupported(),wc==nil else{return};let s=WCSession.default;wc=s;s.delegate=self;s.activate()}
    /// Drop any queued input at a local pause/mode change; ignore earlier input even if delivered late.
    func fence(){epoch=UUID();incoming.removeAll();receivedAt=0}
    func drain()->[PourFrame]{let batch=incoming;incoming.removeAll(keepingCapacity:true);return batch}
    func send(x:Double,y:Double,flow:Double,height:Double,armed:Bool,preview:Bool = false){
        if !Thread.isMainThread{DispatchQueue.main.async{self.send(x:x,y:y,flow:flow,height:height,armed:armed,preview:preview)};return}
        guard let s=wc,s.activationState == .activated,s.isReachable else{return};func c(_ v:Double)->Double{v.isFinite ? max(0,min(1,v)):0};seq+=1
        pending.append(PourFrame(epoch:peerEpoch,run:run,seq:seq,sent:Date().timeIntervalSince1970,x:c(x),y:c(y),flow:armed && !preview ? c(flow):0,height:c(height),preview:preview ? true:nil,armed:armed && !preview));if pending.count>32{pending.removeFirst(pending.count-32)};flush()
    }
    private func flush(){
        guard !busy,let s=wc,s.activationState == .activated,s.isReachable,let newest=pending.last,newest.seq>lastSentSeq,let d=try? JSONEncoder().encode(pending) else{return}
        lastSentSeq=newest.seq;busy=true;ticket+=1;let t=ticket
        s.sendMessageData(d,replyHandler:{[weak self] reply in DispatchQueue.main.async{
            guard let self else{return}
            if t>self.lastAckTicket, let str=String(data:reply,encoding:.utf8),let token=UUID(uuidString:str){
                self.lastAckTicket=t
                if self.peerEpoch != token {self.peerEpoch=token;self.pending.removeAll()}
            };self.pending.removeAll{$0.seq<=newest.seq};if self.ticket==t{self.busy=false;self.flush()}
        }},errorHandler:{ [weak self] _ in DispatchQueue.main.async{guard let self,self.ticket==t else{return};self.busy=false;self.flush()} })
        DispatchQueue.main.asyncAfter(deadline:.now()+0.22){[weak self] in guard let self,self.ticket==t,self.busy else{return};self.busy=false;self.flush()}
    }
    // Only an explicit user action can take ownership; a resumed preview can only retain it.
    #if os(watchOS)
    func requestCanvas(retaining: Bool = false, _ reply: @escaping (Bool) -> Void) {
        guard let wc, wc.activationState == .activated, wc.isReachable else { reply(false); return }
        var finished = false
        let settle: (Bool, UUID?) -> Void = { [weak self] ok, token in DispatchQueue.main.async {
            guard !finished else { return }; finished = true
            // The phone may have fenced its input while switching from touch on this very request.
            // Start the first dry frame in that epoch instead of waiting for a later data reply.
            if ok, let self, let token, self.peerEpoch != token {
                self.peerEpoch = token; self.pending.removeAll(); self.busy = false
                self.ticket += 1; self.lastAckTicket = self.ticket
            }
            reply(ok)
        } }
        wc.sendMessage(["action":retaining ? "pour.preview.resume.v1" : "pour.canvas.v1"], replyHandler: { m in
            settle(m["ready"] as? Bool == true, (m["epoch"] as? String).flatMap(UUID.init(uuidString:)))
        }, errorHandler: { _ in settle(false,nil) })
        DispatchQueue.main.asyncAfter(deadline:.now()+2) { settle(false,nil) }
    }
    #elseif os(iOS)
    var onCanvasRequest: ((Bool) -> Bool)?
    func session(_ session: WCSession, didReceiveMessage message: [String:Any], replyHandler: @escaping ([String:Any])->Void) {
        DispatchQueue.main.async {
            let accepted: Bool
            switch message["action"] as? String {
            case "pour.canvas.v1": accepted = self.onCanvasRequest?(false) == true
            case "pour.preview.resume.v1": accepted = self.onCanvasRequest?(true) == true
            default: accepted = false
            }
            replyHandler(["ready":accepted,"epoch":self.epoch.uuidString])
        }
    }
    #endif
    func session(_ session:WCSession,didReceiveMessageData data:Data,replyHandler:@escaping(Data)->Void){accept(data);DispatchQueue.main.async {replyHandler(Data(self.epoch.uuidString.utf8))}}
    func session(_ session:WCSession,didReceiveMessageData data:Data){accept(data)}
    private func accept(_ data:Data){guard data.count<16000,let b=try? JSONDecoder().decode([PourFrame].self,from:data),!b.isEmpty,b.count<=32 else{return}
        DispatchQueue.main.async{let now=Date().timeIntervalSince1970;guard let end=b.last,end.valid,end.epoch==self.epoch,now-end.sent < 2.6,now-end.sent > -0.4,!self.retired.contains(end.run) else{return}
            if self.remote != end.run {if let old=self.remote{self.retired.insert(old)};self.remote=end.run;self.lastReceived = -1;self.incoming.removeAll()}
            for f in b where f.valid && f.epoch==self.epoch && f.run==end.run && f.seq>self.lastReceived && now-f.sent<3.0 && now-f.sent > -0.4 {
                self.incoming.append(f);self.lastReceived=f.seq;self.receivedAt=ProcessInfo.processInfo.systemUptime;self.lag=max(0,now-f.sent)
            };if self.incoming.count>72{self.incoming.removeFirst(self.incoming.count-72)}
        }
    }
    private func update(_ s:WCSession){DispatchQueue.main.async{self.reachable=s.activationState == .activated && s.isReachable;if !self.reachable{self.fence();self.pending.removeAll();self.peerEpoch=nil;self.busy=false;self.ticket+=1;self.lastAckTicket=self.ticket}}}
    func session(_ session:WCSession,activationDidCompleteWith activationState:WCSessionActivationState,error:Error?){update(session)}
    func sessionReachabilityDidChange(_ session:WCSession){update(session)}
    #if os(iOS)
    func sessionDidBecomeInactive(_ session:WCSession){update(session)}
    func sessionDidDeactivate(_ session:WCSession){update(session);session.activate()}
    func sessionWatchStateDidChange(_ session:WCSession){update(session)}
    #endif
}
