import SwiftUI

/// Explore-only reference gallery. Embed in the caller's existing NavigationStack.
/// This catalog never starts lessons, changes the engine, or enables templates.
struct ShowpieceGallery: View {
    private let columns = [
        GridItem(.flexible(minimum: 0), spacing: 12, alignment: .top),
        GridItem(.flexible(minimum: 0), spacing: 12, alignment: .top)
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("六杯原创模拟实验，不是咖啡师示范课。点开可看这杯的制作动作。")
                    .font(.subheadline)
                    .foregroundStyle(StudioTheme.muted)
                    .fixedSize(horizontal: false, vertical: true)

                LazyVGrid(columns: columns, alignment: .center, spacing: 12) {
                    ForEach(ShowpieceReference.all) { showpiece in
                        NavigationLink {
                            ShowpieceDetail(showpiece: showpiece)
                        } label: {
                            ShowpieceCard(showpiece: showpiece)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(showpiece.title)，\(showpiece.englishName)")
                        .accessibilityHint("查看完整杯面和可尝试的动作")
                        .accessibilityIdentifier("showpiece-\(showpiece.assetName)")
                    }
                }
            }
            .padding(16)
            .frame(maxWidth: 720)
            .frame(maxWidth: .infinity)
        }
        .background(StudioTheme.slate.ignoresSafeArea())
        .navigationTitle("进阶作品馆")
        .navigationBarTitleDisplayMode(.inline)
        .tint(StudioTheme.cream)
        .preferredColorScheme(.dark)
    }
}

// Independent from LatteCurriculum: identities match the six image assets.
private struct ShowpieceReference: Identifiable {
    let assetName: String
    let title: String
    let englishName: String
    let technique: String
    let actions: [String]

    var id: String { assetName }

    static let all: [ShowpieceReference] = [
        ShowpieceReference(
            assetName: "AtlasQuint",
            title: "五层推叠",
            englishName: "Five Stacks",
            technique: "引擎实倒 · 低壶推叠",
            actions: [
                "先高壶融合底色，再贴近液面轻推第一层，给后面四层留出空间。",
                "每层断流后退回咖啡区重新落点，逐层缩短停留，让引擎中的奶流推开前一层。",
                "最后保持细流并抬壶，沿中线穿过五层，刚过边缘就断流。"
            ]
        ),
        ShowpieceReference(
            assetName: "AtlasTwin",
            title: "双羽对开",
            englishName: "Twin Feathers",
            technique: "引擎实倒 · 双侧摆纹",
            actions: [
                "贴面小幅摆动并缓慢后退，先用实际奶流铺出一侧羽纹。",
                "断流后换到另一侧，以相近的摆幅和速度再倒一片，杯心留一道咖啡色间隙。",
                "两侧分别收细流、抬壶穿出叶脉，观察退速怎样改变羽纹疏密。"
            ]
        ),
        ShowpieceReference(
            assetName: "AtlasWreath",
            title: "月桂环",
            englishName: "Laurel Ring",
            technique: "实倒底纹 + 雕针叶尖",
            actions: [
                "低壶沿杯心外围分段铺出弧形奶纹，保留中间的咖啡色空隙。",
                "切到雕花针，从白纹边缘向外轻拉短笔，把现有纹理带出小叶尖。",
                "沿两侧弧线重复短拉，留出环口；叶纹来自雕针拖动，不是自动生成。"
            ]
        ),
        ShowpieceReference(
            assetName: "AtlasRipple",
            title: "千层梳纹",
            englishName: "Combed Ripples",
            technique: "实倒条纹 + 雕针梳纹",
            actions: [
                "低壶、细流，逐行铺出平行白线。每倒完一行就断流，行间留出咖啡色。",
                "切到雕花针，横穿条纹轻拉一笔，再在旁边反向拉回。",
                "保持每笔间距接近，让雕针拖动的现有纹理形成交错梳纹。"
            ]
        ),
        ShowpieceReference(
            assetName: "AtlasBloom",
            title: "放射花冠",
            englishName: "Radial Bloom",
            technique: "同心白环 + 径向雕针",
            actions: [
                "低壶细流，从小到大分三次倒出同心白环，不要把环间的咖啡色填满。",
                "把圆面想成钟面。用雕针从外环向内拉，再从旁边向外拉，像折扇一样交替一圈。",
                "花瓣收拢后换回倒奶，在中心点一小滴奶作花心。"
            ]
        ),
        ShowpieceReference(
            assetName: "AtlasSpiral",
            title: "双色旋涡",
            englishName: "Two-Tone Spiral",
            technique: "螺旋细流 + 弧线雕针",
            actions: [
                "保持细流，从杯心连续绕向外围。每一圈都比上一圈大些，圈与圈之间留咖啡色。",
                "换雕针，从外圈沿弧线向内拉，离花心一点就停。",
                "沿杯口换几个起点，向同一方向弯着拉。别反复划过上一道，旋纹的边缘才清楚。"
            ]
        )
    ]
}

private struct ShowpieceCard: View {
    let showpiece: ShowpieceReference

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ShowpieceCupImage(assetName: showpiece.assetName)
                .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))

            VStack(alignment: .leading, spacing: 4) {
                Text(showpiece.title)
                    .font(.headline)
                    .foregroundStyle(StudioTheme.cream)
                Text(showpiece.englishName)
                    .font(.caption)
                    .foregroundStyle(StudioTheme.muted)
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(StudioTheme.glassBorder, lineWidth: 0.6)
        }
    }
}

/// Fit rather than fill: neither grid nor detail crops the complete cup surface.
private struct ShowpieceCupImage: View {
    let assetName: String

    var body: some View {
        Color.black.opacity(0.18)
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                Image(assetName)
                    .resizable()
                    .scaledToFit()
                    .padding(4)
            }
            .accessibilityHidden(true)
    }
}

private struct ShowpieceDetail: View {
    let showpiece: ShowpieceReference

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                ShowpieceCupImage(assetName: showpiece.assetName)
                    .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .strokeBorder(StudioTheme.glassBorder, lineWidth: 0.6)
                    }
                    .accessibilityHidden(false)
                    .accessibilityLabel("\(showpiece.title)完整杯面参考图")

                VStack(alignment: .leading, spacing: 6) {
                    Text(showpiece.title)
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(StudioTheme.cream)
                    Text(showpiece.englishName)
                        .font(.subheadline)
                        .foregroundStyle(StudioTheme.muted)
                    Text(showpiece.technique)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(StudioTheme.amber)
                        .padding(.top, 4)
                }
                .fixedSize(horizontal: false, vertical: true)

                VStack(alignment: .leading, spacing: 14) {
                    Text("这杯的创作动作")
                        .font(.headline)
                        .foregroundStyle(StudioTheme.cream)
                    ForEach(Array(showpiece.actions.enumerated()), id: \.offset) { index, action in
                        HStack(alignment: .top, spacing: 10) {
                            Text("\(index + 1)")
                                .font(.caption.weight(.semibold).monospacedDigit())
                                .foregroundStyle(StudioTheme.amber)
                                .frame(width: 24, height: 24)
                                .background(StudioTheme.glass, in: Circle())
                                .accessibilityHidden(true)
                            Text(action)
                                .font(.body)
                                .foregroundStyle(StudioTheme.cream)
                                .lineSpacing(4)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(StudioTheme.glassBorder, lineWidth: 0.6)
                }

                Text("自由探索参考 · 不启动课程，也不启用自动出花或模板。")
                    .font(.footnote)
                    .foregroundStyle(StudioTheme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(16)
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
        .background(StudioTheme.slate.ignoresSafeArea())
        .navigationTitle(showpiece.title)
        .navigationBarTitleDisplayMode(.inline)
        .tint(StudioTheme.cream)
        .preferredColorScheme(.dark)
        .accessibilityIdentifier("detail-\(showpiece.assetName)")
    }
}
