import SwiftUI
import UIKit

// 实操栏仍使用这些名称；作品展册不展示课程内容。
enum AtlasPracticeLabels {
    static func title(for id: String) -> String {
        switch id {
        case "classic-heart": return "定点铺团与穿心"
        case "two-tulip": return "两次推叠"
        case "three-tulip": return "三层推叠与收尾"
        case "winged-rosetta": return "摆动、后退与穿心"
        case "winged-tulip": return "包底摆动与推叠"
        case "etch-swan": return "分段转向与雕花"
        default: return "模拟手法练习"
        }
    }

    static func summary(for id: String) -> String {
        switch id {
        case "classic-heart": return "稳住落点铺出白团，连续收细并穿心。"
        case "two-tulip": return "分次落点，体会退步与轻推。"
        case "three-tulip": return "控制每层大小，为下一层留出空间。"
        case "winged-rosetta": return "协调小幅摆动与后退，再沿中轴收尾。"
        case "winged-tulip": return "先铺包围底座，再叠入中央花心。"
        case "etch-swan": return "拆练羽翼、换落点与雕花针精修。"
        default: return "观察虚拟杯面的动作与输出。"
        }
    }
}

private enum WorkCategory: String, CaseIterable {
    case christmas, classic, plants, animals, scenes, sky

    var title: String {
        switch self {
        case .christmas: return "圣诞作品"
        case .classic: return "经典花型"
        case .plants: return "花草植物"
        case .animals: return "动物"
        case .scenes: return "山海风景"
        case .sky: return "天空星象"
        }
    }
}

struct AtlasWork: Decodable, Identifiable {
    let id: String
    let title: String
    let asset: String
    let collection: String?
    let drillID: String?
    fileprivate var category: WorkCategory { WorkCategory(rawValue: collection ?? "") ?? .classic }
    let focus, study, practiceTitle: String
    let practiceID: String?
}

enum AtlasWorkCatalog {
    static let works: [AtlasWork] = {
        guard let data = NSDataAsset(name: "WorkCatalog")?.data,
              let works = try? JSONDecoder().decode([AtlasWork].self, from: data) else {
            return []
        }
        return works
    }()
}

struct PhotoAtlas: View {
    let onPractice: (RecordedPracticeRequest) -> Void
    let onWholePractice: (AtlasWork) -> Void
    let onStartDrill: (RecordedDrill) -> Void
    @State private var selectedCategory: WorkCategory?
    private let works = AtlasWorkCatalog.works
    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if works.isEmpty {
                Text("作品正在整理中")
                    .font(.subheadline)
                    .foregroundStyle(StudioTheme.muted)
                    .frame(maxWidth: .infinity, minHeight: 180)
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 76), spacing: 6)], spacing: 6) {
                    categoryButton(nil)
                    ForEach(WorkCategory.allCases, id: \.self) { category in
                        categoryButton(category)
                    }
                }
                ForEach(WorkCategory.allCases.filter { selectedCategory == nil || $0 == selectedCategory }, id: \.self) { category in
                    workSection(category.title, works: works.filter { $0.category == category })
                }
            }
        }
        .accessibilityIdentifier("workCatalog")
    }

    private func categoryButton(_ category: WorkCategory?) -> some View {
        let selected = selectedCategory == category
        return Button { selectedCategory = category } label: {
            Text(category?.title ?? "全部")
                .font(.caption.weight(.semibold))
                .frame(maxWidth: .infinity, minHeight: 36)
                .foregroundStyle(selected ? StudioTheme.slate : StudioTheme.cream)
                .background(selected ? StudioTheme.cream : StudioTheme.glass, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("workCategory-" + (category?.rawValue ?? "all"))
    }

    @ViewBuilder
    private func workSection(_ title: String, works: [AtlasWork]) -> some View {
        if !works.isEmpty {
            Text("\(title) · \(works.count) 杯").font(.headline).foregroundStyle(StudioTheme.cream)
            LazyVGrid(columns: columns, alignment: .center, spacing: 18) {
                ForEach(Array(works.enumerated()), id: \.element.id) { index, work in
                    NavigationLink {
                        WorkGalleryDetail(works: works, initialIndex: index, onPractice: onPractice, onWholePractice: onWholePractice, onStartDrill: onStartDrill)
                    } label: {
                        VStack(alignment: .leading, spacing: 0) {
                            Image(work.asset)
                                .resizable()
                                .scaledToFit()
                                .frame(maxWidth: .infinity)
                                .aspectRatio(1, contentMode: .fit)
                                .background(StudioTheme.slate)
                                .accessibilityHidden(true)
                            Text(work.title)
                                .font(.system(.headline, design: .serif))
                                .lineLimit(1)
                                .padding(.horizontal, 13)
                                .padding(.top, 11)
                            Text(work.focus)
                                .font(.caption).foregroundStyle(StudioTheme.muted)
                                .padding(.horizontal, 13).padding(.bottom, 12)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .foregroundStyle(StudioTheme.cream)
                        .background(StudioTheme.glass)
                        .clipShape(RoundedRectangle(cornerRadius: 18))
                        .overlay {
                            RoundedRectangle(cornerRadius: 18)
                                .strokeBorder(StudioTheme.cream.opacity(0.10), lineWidth: 1)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("work-\(work.id)")
                    .accessibilityLabel("\(work.title)，查看作品大图")
                }
            }
        }
    }
}

private struct WorkGalleryDetail: View {
    let works: [AtlasWork]
    @State private var selectedIndex: Int

    let onPractice: (RecordedPracticeRequest) -> Void
    let onWholePractice: (AtlasWork) -> Void
    let onStartDrill: (RecordedDrill) -> Void
    @State private var inspecting = false

    init(works: [AtlasWork], initialIndex: Int, onPractice: @escaping (RecordedPracticeRequest) -> Void,
         onWholePractice: @escaping (AtlasWork) -> Void, onStartDrill: @escaping (RecordedDrill) -> Void) {
        self.works = works
        self.onPractice = onPractice
        self.onWholePractice = onWholePractice
        self.onStartDrill = onStartDrill
        _selectedIndex = State(initialValue: initialIndex)
    }

    var body: some View {
        let work = works[selectedIndex]
        GeometryReader { geo in
            let heroSide = min(geo.size.width, max(320, geo.size.height * 0.72))
            ScrollView {
                VStack(spacing: 0) {
                    TabView(selection: $selectedIndex) {
                        ForEach(Array(works.enumerated()), id: \.element.id) { index, item in
                            Button { inspecting = true } label: {
                                Image(item.asset).resizable().scaledToFit()
                                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("\(item.title)，放大观察")
                            .accessibilityIdentifier(selectedIndex == index ? "workHero" : "workImage-\(item.id)")
                            .tag(index)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: heroSide)
                    .tabViewStyle(.page(indexDisplayMode: .never))
                    .padding(.top, 6)

                    if works.count > 1 {
                        HStack(spacing: 7) {
                            ForEach(works.indices, id: \.self) { index in
                                Button {
                                    withAnimation(.snappy(duration: 0.24)) { selectedIndex = index }
                                } label: {
                                    Capsule()
                                        .fill(index == selectedIndex ? StudioTheme.cream : StudioTheme.cream.opacity(0.24))
                                        .frame(width: index == selectedIndex ? 18 : 6, height: 6)
                                        .padding(.vertical, 6)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("切换到第\(index + 1)杯，\(works[index].title)")
                            }
                        }
                        .padding(.top, 14)
                        .accessibilityElement(children: .contain)
                        .accessibilityIdentifier("workPageDots")
                    }

                    Spacer(minLength: 16)

                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 8) {
                            Text(work.category.title)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(StudioTheme.amber)
                            Spacer(minLength: 4)
                            Text("\(selectedIndex + 1) / \(works.count) · 点图放大")
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(StudioTheme.muted)
                        }
                        Text(work.focus)
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(StudioTheme.cream)
                        Text(work.study)
                            .font(.subheadline)
                            .foregroundStyle(StudioTheme.cream.opacity(0.88))
                            .lineSpacing(3)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: 640, alignment: .leading)
                    .padding(16)
                    .background(StudioTheme.glass, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .strokeBorder(StudioTheme.cream.opacity(0.10), lineWidth: 0.8)
                    )
                    .padding(.horizontal, 18)
                    .padding(.bottom, 16)
                }
                .frame(maxWidth: .infinity, minHeight: geo.size.height)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 10) {
                HStack(spacing: 10) {
                    NavigationLink {
                        WorkPourReplay(workID: work.id, title: work.title)
                    } label: {
                        Label("看完整回放", systemImage: "play.rectangle")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(StudioTheme.cream)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                            .frame(maxWidth: .infinity, minHeight: 46)
                            .padding(.horizontal, 10)
                            .background(StudioTheme.glass, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .strokeBorder(StudioTheme.cream.opacity(0.12), lineWidth: 0.6)
                            )
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("workRecording")

                    NavigationLink {
                        if let id = work.drillID, let drill = RecordedDrill.all.first(where: { $0.id == id }) {
                            DrillLesson(drill: drill, onStart: onStartDrill)
                        } else if let id = work.practiceID {
                            WorkPracticeLesson(id: id, onPractice: onPractice)
                        }
                    } label: {
                        Label(work.practiceTitle, systemImage: "play.circle")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(StudioTheme.cream)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                            .frame(maxWidth: .infinity, minHeight: 46)
                            .padding(.horizontal, 10)
                            .background(StudioTheme.glass, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .strokeBorder(StudioTheme.cream.opacity(0.12), lineWidth: 0.6)
                            )
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("workTechnique")
                }

                Button { onWholePractice(work) } label: {
                    Label("从空杯开始整杯跟练", systemImage: "hand.draw")
                        .font(.headline).foregroundStyle(StudioTheme.slate)
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .background(StudioTheme.cream, in: Capsule())
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("workFullPractice")
                .accessibilityHint("回到主界面开始\(work.title)整杯跟练，带杯面轨线与控壶提示")
            }
            .frame(maxWidth: 640)
            .padding(.horizontal, 18)
            .padding(.top, 12)
            .padding(.bottom, 10)
            .frame(maxWidth: .infinity)
            .background(StudioTheme.slate)
            .overlay(alignment: .top) {
                Rectangle().fill(StudioTheme.cream.opacity(0.08)).frame(height: 0.5)
            }
        }
        .background(StudioTheme.slate.ignoresSafeArea())
        .navigationTitle(work.title)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $inspecting) {
            NavigationStack {
                ZoomableWork(asset: work.asset).ignoresSafeArea(edges: .bottom)
                    .navigationTitle(work.title).navigationBarTitleDisplayMode(.inline)
                    .toolbar { Button("完成") { inspecting = false } }
            }
        }
    }
}

private struct ZoomableWork: UIViewRepresentable {
    let asset: String
    func makeUIView(context: Context) -> ZoomView { ZoomView(asset: asset) }
    func updateUIView(_ view: ZoomView, context: Context) {}
    final class ZoomView: UIScrollView, UIScrollViewDelegate {
        let picture = UIImageView()
        private var fittedSize = CGSize.zero
        init(asset: String) {
            super.init(frame: .zero)
            backgroundColor = UIColor(red: 24/255, green: 30/255, blue: 41/255, alpha: 1)
            picture.image = UIImage(named: asset)
            picture.contentMode = .scaleAspectFit
            addSubview(picture)
            delegate = self
            maximumZoomScale = 3
            contentInsetAdjustmentBehavior = .never
            let tap = UITapGestureRecognizer(target: self, action: #selector(toggleZoom(_:)))
            tap.numberOfTapsRequired = 2
            addGestureRecognizer(tap)
        }
        required init?(coder: NSCoder) { fatalError() }
        override func layoutSubviews() {
            super.layoutSubviews()
            guard bounds.size != fittedSize else { return }
            fittedSize = bounds.size
            setZoomScale(1, animated: false)
            let side = min(bounds.width, bounds.height)
            picture.frame = CGRect(x: 0, y: 0, width: side, height: side)
            contentSize = picture.bounds.size
            centerPicture()
        }
        func viewForZooming(in scrollView: UIScrollView) -> UIView? { picture }
        func scrollViewDidZoom(_ scrollView: UIScrollView) { centerPicture() }
        private func centerPicture() {
            let x = max(0, (bounds.width - contentSize.width) / 2)
            let y = max(0, (bounds.height - contentSize.height) / 2)
            contentInset = UIEdgeInsets(top: y, left: x, bottom: y, right: x)
        }
        @objc private func toggleZoom(_ tap: UITapGestureRecognizer) {
            if zoomScale > 1 { setZoomScale(1, animated: true); return }
            let p = tap.location(in: picture)
            let w = bounds.width / 2.5, h = bounds.height / 2.5
            zoom(to: CGRect(x: p.x - w / 2, y: p.y - h / 2, width: w, height: h), animated: true)
        }
    }
}
