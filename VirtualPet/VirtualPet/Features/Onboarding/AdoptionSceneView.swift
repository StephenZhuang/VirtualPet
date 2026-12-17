import SwiftUI

/// 领养场景（1024×1536 竖构图）的公共尺寸与锚点
enum AdoptionSceneMetrics {
    /// 场景图中软垫蛋窝锚点的纵向位置（相对场景图高度；验收对位偏差时微调）
    static let nestAnchorY: CGFloat = 0.63
    /// 场景图纵向被裁切（横屏）时蛋窝锚点尽量保持的可见高度比例
    static let anchorVisibleY: CGFloat = 0.58
    /// 蛋宽占场景图宽度的比例
    static let eggWidthRatio: CGFloat = 0.26
    /// 小龟舞台边长占场景图宽度的比例
    static let turtleWidthRatio: CGFloat = 0.60
}

/// 领养场景组合：场景背景 + 前景（蛋或小龟）+ 星光粒子
struct AdoptionSceneView<Foreground: View>: View {
    var sparkleOpacity: Double = 0.5
    let foreground: (CGSize) -> Foreground
    @State private var appeared = false

    init(sparkleOpacity: Double = 0.5, @ViewBuilder foreground: @escaping (CGSize) -> Foreground) {
        self.sparkleOpacity = sparkleOpacity
        self.foreground = foreground
    }

    var body: some View {
        GeometryReader { proxy in
            let scale = max(proxy.size.width / 1024, proxy.size.height / 1536)
            let imageSize = CGSize(width: 1024 * scale, height: 1536 * scale)
            let naturalAnchorY = proxy.size.height / 2 + (AdoptionSceneMetrics.nestAnchorY - 0.5) * imageSize.height
            let overflowY = max(0, imageSize.height - proxy.size.height)
            let shiftY = min(
                max(AdoptionSceneMetrics.anchorVisibleY * proxy.size.height - naturalAnchorY, -overflowY / 2),
                overflowY / 2
            )
            ZStack {
                Color(red: 0.97, green: 0.93, blue: 0.85)
                Image("adopt_nest")
                    .resizable()
                    .frame(width: imageSize.width, height: imageSize.height)
                    .position(x: proxy.size.width / 2, y: proxy.size.height / 2 + shiftY)
                    .accessibilityHidden(true)
                SparkleParticles()
                    .frame(width: proxy.size.width, height: proxy.size.height)
                    .opacity(sparkleOpacity)
                foreground(imageSize)
                    .position(x: proxy.size.width / 2, y: naturalAnchorY + shiftY)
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
