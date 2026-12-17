import SwiftUI

/// 领养场景（1024×1536 竖构图）的公共尺寸与锚点
enum AdoptionSceneMetrics {
    /// 场景图纵向被裁切（横屏）时锚点尽量保持的可见高度比例
    static let anchorVisibleY: CGFloat = 0.58
    /// 蛋（方图中心）在场景图中的归一化锚点：蛋体对准窝口、蛋底沉进窝沿
    static let eggAnchor = UnitPoint(x: 0.5176, y: 0.555)
    /// 小龟舞台在场景图中的归一化锚点
    static let turtleAnchor = UnitPoint(x: 0.5, y: 0.63)
    /// 蛋方图边长占场景图宽度的比例
    static let eggWidthRatio: CGFloat = 0.55
    /// 小龟舞台边长占场景图宽度的比例
    static let turtleWidthRatio: CGFloat = 0.60
    /// 窝前圈宽弧（椭圆）：弧以下显示场景图，遮住蛋底一截，像坐进窝里
    static let nestCoverCenter = UnitPoint(x: 0.5195, y: 0.6289)
    static let nestCoverRadiusX: CGFloat = 0.2100
    static let nestCoverRadiusY: CGFloat = 0.0260
    /// 蛋底接触阴影椭圆（宽度按场景宽、高度按场景高）
    static let eggShadowCenter = UnitPoint(x: 0.5195, y: 0.6517)
    static let eggShadowWidthRatio: CGFloat = 0.2238
    static let eggShadowHeightRatio: CGFloat = 0.0491
    static let eggShadowBlurRatio: CGFloat = 0.0137
}

/// 场景图 1024×1536 等比铺满（等效 scaledToFill）后在屏幕坐标系中的映射
struct AdoptionSceneLayout {
    let proxySize: CGSize
    let imageSize: CGSize
    let shiftY: CGFloat
    let anchor: UnitPoint

    init(proxySize: CGSize, anchor: UnitPoint) {
        self.proxySize = proxySize
        self.anchor = anchor
        let scale = max(proxySize.width / 1024, proxySize.height / 1536)
        imageSize = CGSize(width: 1024 * scale, height: 1536 * scale)
        let naturalAnchorY = proxySize.height / 2 + (anchor.y - 0.5) * imageSize.height
        let overflowY = max(0, imageSize.height - proxySize.height)
        shiftY = min(
            max(AdoptionSceneMetrics.anchorVisibleY * proxySize.height - naturalAnchorY, -overflowY / 2),
            overflowY / 2
        )
    }

    /// 前景锚点在屏幕中的位置
    var anchorPoint: CGPoint { imagePoint(x: anchor.x, y: anchor.y) }

    /// 场景图归一化坐标（0…1）在屏幕中的位置
    func imagePoint(x: CGFloat, y: CGFloat) -> CGPoint {
        CGPoint(
            x: proxySize.width / 2 + (x - 0.5) * imageSize.width,
            y: proxySize.height / 2 + (y - 0.5) * imageSize.height + shiftY
        )
    }
}

/// 领养场景组合：场景背景 + 蛋底接触阴影 + 前景（蛋或小龟）+ 窝前圈遮挡 + 星光粒子
struct AdoptionSceneView<Foreground: View>: View {
    var sparkleOpacity: Double = 0.5
    var anchor: UnitPoint = AdoptionSceneMetrics.eggAnchor
    var showsNestShadow = true
    var showsNestCover = true
    let foreground: (CGSize) -> Foreground
    @State private var appeared = false

    init(
        sparkleOpacity: Double = 0.5,
        anchor: UnitPoint = AdoptionSceneMetrics.eggAnchor,
        showsNestShadow: Bool = true,
        showsNestCover: Bool = true,
        @ViewBuilder foreground: @escaping (CGSize) -> Foreground
    ) {
        self.sparkleOpacity = sparkleOpacity
        self.anchor = anchor
        self.showsNestShadow = showsNestShadow
        self.showsNestCover = showsNestCover
        self.foreground = foreground
    }

    var body: some View {
        GeometryReader { proxy in
            let layout = AdoptionSceneLayout(proxySize: proxy.size, anchor: anchor)
            ZStack {
                Color(red: 0.97, green: 0.93, blue: 0.85)
                sceneImage(layout)
                if showsNestShadow {
                    NestContactShadow()
                        .frame(
                            width: layout.imageSize.width * AdoptionSceneMetrics.eggShadowWidthRatio,
                            height: layout.imageSize.height * AdoptionSceneMetrics.eggShadowHeightRatio
                        )
                        .blur(radius: layout.imageSize.width * AdoptionSceneMetrics.eggShadowBlurRatio)
                        .position(layout.imagePoint(
                            x: AdoptionSceneMetrics.eggShadowCenter.x,
                            y: AdoptionSceneMetrics.eggShadowCenter.y
                        ))
                }
                SparkleParticles()
                    .frame(width: proxy.size.width, height: proxy.size.height)
                    .opacity(sparkleOpacity)
                foreground(layout.imageSize)
                    .position(layout.anchorPoint)
                if showsNestCover {
                    sceneImage(layout)
                        .mask(NestFrontCoverShape())
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .clipped()
        }
        .ignoresSafeArea(.all, edges: .all)
        .opacity(appeared ? 1 : 0)
        .task {
            withAnimation(.easeOut(duration: 0.4)) { appeared = true }
        }
    }

    private func sceneImage(_ layout: AdoptionSceneLayout) -> some View {
        Image("adopt_nest")
            .resizable()
            .frame(width: layout.imageSize.width, height: layout.imageSize.height)
            .position(layout.imagePoint(x: 0.5, y: 0.5))
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// 蛋底接触阴影：暖深棕椭圆（外层加高斯模糊）
private struct NestContactShadow: View {
    var body: some View {
        Ellipse()
            .fill(Color(red: 30 / 255, green: 16 / 255, blue: 4 / 255).opacity(0.42))
            .accessibilityHidden(true)
    }
}

/// 窝前圈遮挡罩：窝口前缘宽椭圆弧以下区域（遮住蛋底一截）
struct NestFrontCoverShape: Shape {
    private let steps = 32

    func path(in rect: CGRect) -> Path {
        let cx = rect.width * AdoptionSceneMetrics.nestCoverCenter.x
        let cy = rect.height * AdoptionSceneMetrics.nestCoverCenter.y
        let rx = rect.width * AdoptionSceneMetrics.nestCoverRadiusX
        let ry = rect.height * AdoptionSceneMetrics.nestCoverRadiusY
        var path = Path()
        path.move(to: CGPoint(x: cx - rx, y: cy))
        for step in 1...steps {
            let angle = Double(step) / Double(steps) * .pi
            path.addLine(to: CGPoint(x: cx - rx * CGFloat(cos(angle)), y: cy + ry * CGFloat(sin(angle))))
        }
        path.addLine(to: CGPoint(x: cx + rx, y: rect.maxY))
        path.addLine(to: CGPoint(x: cx - rx, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

/// 柔和漂浮星光（SwiftUI 程序绘制，不依赖素材；减弱动态效果时隐藏）
private struct SparkleParticles: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date()

    var body: some View {
        if reduceMotion {
            Color.clear
        } else {
            TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
                Canvas { canvas, size in
                    let t = max(0, context.date.timeIntervalSince(start))
                    for index in 0..<14 {
                        let seed = Double(index) * 0.618
                        let fx = CGFloat((seed * 7.13).truncatingRemainder(dividingBy: 1.0))
                        let speed = 0.06 + 0.08 * (seed * 3.7).truncatingRemainder(dividingBy: 1.0)
                        let phase = (t * speed + seed).truncatingRemainder(dividingBy: 1.0)
                        let fy = CGFloat(1.0 - 0.92 * phase)
                        let opacity = sin(phase * .pi) * 0.6
                        let radius = CGFloat(2.0 + 3.0 * (seed * 5.3).truncatingRemainder(dividingBy: 1.0))
                        let center = CGPoint(x: size.width * (0.08 + 0.84 * fx), y: size.height * fy)
                        let rect = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
                        canvas.fill(Path(ellipseIn: rect), with: .color(.white.opacity(opacity)))
                    }
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}

/// 绘本感旁白卡片（圆角材质底，深色模式可读）
struct NarrationCard: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.body.weight(.medium))
            .multilineTextAlignment(.center)
            .foregroundStyle(.primary)
            .padding(.horizontal, 20)
            .padding(.vertical, 14)
            .frame(maxWidth: 420)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .shadow(color: .black.opacity(0.08), radius: 6, y: 2)
            .contentTransition(.opacity)
            .accessibilityAddTraits(.isStaticText)
    }
}

/// 小龟台词气泡
struct SpeechBubble: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.headline)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(Color.accentColor.opacity(0.3), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.08), radius: 5, y: 2)
    }
}

#Preview {
    AdoptionSceneView { size in
        Image("turtle_egg_01")
            .resizable()
            .scaledToFit()
            .frame(width: size.width * AdoptionSceneMetrics.eggWidthRatio)
    }
}
