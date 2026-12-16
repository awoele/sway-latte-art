import SwiftUI

struct PourSource: Codable {
    let author: String
    let title: String
    let url: String
    let kind: String
    var originalHTTPSURL: URL? {
        guard let link = URL(string: url), link.scheme?.lowercased() == "https",
              let host = link.host, !host.isEmpty,
              link.user == nil, link.password == nil else { return nil }
        return link
    }
}
struct PourPrecedent: Codable {
    let status: String // direct, family, or study
    let observation: String
    let difference: String
    let sources: [PourSource]
    // 同族可链接原作者，但模拟杯要有直接同款证据才进入正式跟练。
    var teachable: Bool {
        status == "direct" && sources.contains { $0.originalHTTPSURL != nil }
    }
    var badge: String {
        switch status { case "direct": return "同款实拍依据"; case "family": return "同族手法 · 非同款"; default: return "创作试作 · 非教学" }
    }
}
enum BaristaEvidence {
    static let fallback = PourPrecedent(status: "study", observation: "这是 Sway 的手势实验，不作真实教学范本。", difference: "", sources: [])
    private static let all: [String: PourPrecedent] = {
        guard let u = Bundle.main.url(forResource: "BaristaSources", withExtension: "json"),
              let d = try? Data(contentsOf: u), let decoded = try? JSONDecoder().decode([String: PourPrecedent].self, from: d) else { return [:] }
        return decoded
    }()
    static func item(_ id: String) -> PourPrecedent { all[id] ?? fallback }
}
/// Only link to the creator's original. No rehosted photographs, no synthetic "real-life" examples.
struct BaristaReferenceCard: View {
    let asset: String
    private var item: PourPrecedent { BaristaEvidence.item(asset) }
    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text(item.status == "direct" && item.teachable ? "同款实拍出处" : (item.status == "family" ? "手法出处 · 不是同款示范" : "创作试作 · 来源仅供对照"))
                .font(.headline).foregroundStyle(StudioTheme.cream)
            Text(item.observation).font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            ForEach(Array(item.sources.enumerated()), id: \.offset) { _, source in
                if let url = source.originalHTTPSURL {
                    Link(destination: url) {
                        VStack(alignment:.leading, spacing:3) {
                            Label("\(source.author) · \(source.kind)",systemImage:"arrow.up.right.square").font(.subheadline.weight(.semibold))
                            Text(source.title).font(.caption).multilineTextAlignment(.leading)
                        }.frame(maxWidth:.infinity,alignment:.leading).padding(.vertical,4)
                    }
                    .accessibilityIdentifier("baristaSource-\(asset)")
                }
            }
            if !item.difference.isEmpty {
                Text("看模拟时留意：\(item.difference)").font(.caption).foregroundStyle(StudioTheme.muted).fixedSize(horizontal:false,vertical:true)
            }
        }
        .padding(14).frame(maxWidth:.infinity,alignment:.leading)
        .background(StudioTheme.glass,in:RoundedRectangle(cornerRadius:16))
        .overlay(RoundedRectangle(cornerRadius:16).strokeBorder(StudioTheme.glassBorder,lineWidth:0.6))
        .accessibilityElement(children:.contain)
    }
}
