import SwiftUI

enum HatchPhase: Equatable {
    case wobble, cracked, hatched
}

/// 可复用破壳演出：场景背景 + 蛋三态 + 粒子 + 小龟出场 + 三句旁白（同一时间线驱动，约 4 秒）
struct HatchPerformanceView: View {
    let name: String
    let onSound: (SoundEffect) -> Void
    let onFinished: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var phase: HatchPhase = .wobble
    @State private var phaseStart = Date()
    @State private var showTurtle = false
    @State private var stageAction: StageAction?
    @State private var burstStart: Date?

    var body: some View {
        ZStack {
            AdoptionSceneView(sparkleOpacity: phase == .hatched ? 1.0 : 0.45) { size in
                let side = size.width * AdoptionSceneMetrics.turtleWidthRatio
                ZStack {
                    if showTurtle {
                        PetStageView(loop: .idle, action: stageAction, stageScale: 1.15)
                            .frame(width: side, height: side)
                            .offset(y: -size.width * 0.05)
                            .allowsHitTesting(false)
                            .transition(reduceMotion ? .opacity : .scale(scale: 0.5).combined(with: .opacity))
                    }
                    HatchEggView(phase: phase, phaseStart: phaseStart)
                        .frame(
                            width: size.width * AdoptionSceneMetrics.eggWidthRatio,
                            height: size.width * AdoptionSceneMetrics.eggWidthRatio
                        )
                    if let burstStart {
                        HatchBurstView(startDate: burstStart)
                            .frame(width: side, height: side)
                            .allowsHitTesting(false)
                    }
                }
            }
            VStack {
                Spacer()
                NarrationCard(text: narration)
                    .padding(.horizontal, 24)
                    .padding(.bottom, 40)
            }
        }
        .task { await runSequence() }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(narration)
    }

    private var narration: String {
        switch phase {
        case .wobble:
            return OnboardingCopy.hatchWobble
        case .cracked:
            return OnboardingCopy.hatchCrack
        case .hatched:
            return OnboardingCopy.fill(OnboardingCopy.hatchBorn, name: name)
        }
    }

    private func runSequence() async {
        try? await Task.sleep(for: .seconds(1.0))
        guard !Task.isCancelled else { return }
        withAnimation(.easeInOut(duration: 0.2)) {
            phaseStart = Date()
            phase = .cracked
        }
        onSound(.crack)
        try? await Task.sleep(for: .seconds(1.0))
        guard !Task.isCancelled else { return }
        let popAnimation: Animation = reduceMotion
            ? .easeInOut(duration: 0.2)
            : .spring(response: 0.35, dampingFraction: 0.55)
        withAnimation(popAnimation) {
            phaseStart = Date()
            phase = .hatched
            showTurtle = true
            burstStart = Date()
        }
        onSound(.hatch)
        try? await Task.sleep(for: .seconds(0.45))
        guard !Task.isCancelled else { return }
        stageAction = .hello
        try? await Task.sleep(for: .seconds(1.4))
        guard !Task.isCancelled else { return }
        onFinished()
    }
}

/// 宠物蛋三态 + 摇晃 / 呼吸 / 裂纹白闪（TimelineView 驱动；减弱动态效果时静止）
struct HatchEggView: View {
    let phase: HatchPhase
    let phaseStart: Date
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: reduceMotion)) { context in
            let t = max(0, context.date.timeIntervalSince(phaseStart))
            let rotation = reduceMotion ? 0 : sin(t * (phase == .cracked ? 15 : 9)) * amplitude
            let shakeX = (!reduceMotion && phase == .cracked) ? sin(t * 42) * 2.5 : 0
            let breathe = reduceMotion ? 1.0 : 1.0 + 0.02 * sin(t * 2.6)
            let flash = (!reduceMotion && phase == .cracked) ? max(0, 1 - t / 0.25) * 0.8 : 0
            Image(imageName)
                .resizable()
                .scaledToFit()
                .rotationEffect(.degrees(rotation))
                .offset(x: shakeX)
                .scaleEffect(breathe)
                .brightness(flash)
                .accessibilityHidden(true)
        }
    }

    private var amplitude: Double {
        switch phase {
        case .wobble: return 4
        case .cracked: return 8
        case .hatched: return 0
        }
    }

    private var imageName: String {
        switch phase {
        case .wobble: return "turtle_egg_01"
        case .cracked: return "turtle_egg_02"
        case .hatched: return "turtle_egg_03"
        }
    }
}

/// 破壳瞬间的光环 + 星光粒子爆开（程序绘制；减弱动态效果时隐藏）
struct HatchBurstView: View {
    let startDate: Date
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if reduceMotion {
            Color.clear
        } else {
            TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
                Canvas { canvas, size in
                    let t = context.date.timeIntervalSince(startDate)
                    let progress = min(max(t / 0.9, 0), 1)
                    guard progress > 0, progress < 1 else { return }
                    let center = CGPoint(x: size.width / 2, y: size.height / 2)
                    let eased = 1 - pow(1 - progress, 3)
                    let ringRadius = CGFloat(30 + eased * 130)
                    let ringRect = CGRect(
                        x: center.x - ringRadius,
                        y: center.y - ringRadius,
                        width: ringRadius * 2,
                        height: ringRadius * 2
                    )
                    canvas.stroke(
                        Path(ellipseIn: ringRect),
                        with: .color(.white.opacity((1 - progress) * 0.6)),
                        lineWidth: 3
                    )
                    for index in 0..<18 {
                        let angle = Double(index) / 18 * .pi * 2 + 0.3
                        let distance = 90 + Double(index % 3) * 34
                        let x = center.x + CGFloat(eased * cos(angle) * distance)
                        let y = center.y + CGFloat(eased * sin(angle) * distance * 0.8)
                        let radius = CGFloat(3 + Double((index * 7) % 5))
                        let rect = CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)
                        canvas.fill(Path(ellipseIn: rect), with: .color(.yellow.opacity((1 - progress) * 0.9)))
                    }
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}

#Preview("破壳演出") {
    HatchPerformanceView(name: "丸子", onSound: { _ in }, onFinished: {})
}
