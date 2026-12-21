import SwiftUI

enum CareInteractionKind: Equatable {
    case feed, bath, play
}

struct CareInteractionRequest: Identifiable, Equatable {
    let id = UUID()
    let kind: CareInteractionKind
    let itemID: String
}

/// 舞台内轻交互层：挂在舞台方形区域（渐隐遮罩之后）的 `.overlay`，围绕乌龟定位，元素使用所选道具美术
struct CareInteractionOverlay: View {
    let request: CareInteractionRequest
    let stageScale: Double
    let onSuccessGesture: () -> Void
    let onSuccess: () -> Void
    let onCancel: () -> Void

    @State private var isCompleting = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var item: ConsumableItem? {
        ItemCatalog.consumable(id: request.itemID)
    }

    private var itemName: String {
        item?.name ?? request.itemID
    }

    private var itemAssetName: String {
        item?.assetName ?? "item_\(request.itemID)"
    }

    private var itemTint: Color {
        item?.tint ?? GameTheme.primary
    }

    var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height)
            ZStack {
                interactionView(side: side)
                topBar
                    .padding(.horizontal, 10)
                    .padding(.top, 4)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
        }
    }

    @ViewBuilder
    private func interactionView(side: CGFloat) -> some View {
        let petSide = side * 0.55 * stageScale
        switch request.kind {
        case .feed:
            FeedStageInteractionView(
                assetName: itemAssetName,
                tint: itemTint,
                accessibilityText: "\(itemName)，拖到小龟嘴边喂食",
                side: side,
                petSide: petSide,
                reduceMotion: reduceMotion,
                onBeginCompletion: beginCompletion,
                onSuccess: onSuccess
            )
        case .bath:
            BathStageInteractionView(
                assetName: itemAssetName,
                side: side,
                petSide: petSide,
                reduceMotion: reduceMotion,
                onBeginCompletion: beginCompletion,
                onSuccess: onSuccess
            )
        case .play:
            PlayStageInteractionView(
                assetName: itemAssetName,
                tint: itemTint,
                accessibilityText: "\(itemName)，上滑抛出",
                side: side,
                reduceMotion: reduceMotion,
                onBeginCompletion: beginCompletion,
                onSuccess: onSuccess
            )
        }
    }

    private var topBar: some View {
        HStack(alignment: .center) {
            StageHintLabel(text: itemName)
            Spacer(minLength: 4)
            Button("取消") { onCancel() }
                .buttonStyle(GameSecondaryButtonStyle(fontSize: 13))
                .disabled(isCompleting)
                .accessibilityLabel("取消")
        }
    }

    private func beginCompletion() {
        isCompleting = true
        onSuccessGesture()
    }
}

/// 舞台内短胶囊标签（道具名 / 操作提示），沿用 HUD 胶囊外观
private struct StageHintLabel: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.game(11, weight: .bold))
            .foregroundStyle(GameTheme.textPrimary)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(
                Capsule()
                    .fill(GameTheme.card)
                    .shadow(color: GameTheme.cardShadow, radius: 0, x: 0, y: 2)
            )
            .overlay(Capsule().strokeBorder(GameTheme.cardStroke.opacity(0.6), lineWidth: 1.5))
            .accessibilityHidden(true)
    }
}

// MARK: - 喂食

private struct FeedStageInteractionView: View {
    let assetName: String
    let tint: Color
    let accessibilityText: String
    let side: CGFloat
    let petSide: CGFloat
    let reduceMotion: Bool
    let onBeginCompletion: () -> Void
    let onSuccess: () -> Void

    @State private var dragOffset: CGSize = .zero
    @State private var isCompleting = false
    @State private var isPulsing = false

    private var foodSide: CGFloat { side * 0.20 }
    private var targetRadius: CGFloat { side * CGFloat(CareInteractionRules.feedTargetRadiusRatio) }
    private var foodStart: CGPoint { CGPoint(x: side * 0.5, y: side * 0.86) }
    private var mouthTarget: CGPoint {
        let origin = CGPoint(x: side * 0.5 - petSide / 2, y: side * 0.68 - petSide / 2)
        return CGPoint(x: origin.x + petSide * 0.40, y: origin.y + petSide * 0.37)
    }

    private var isOverTarget: Bool {
        let center = CGPoint(
            x: foodStart.x + dragOffset.width,
            y: foodStart.y + dragOffset.height
        )
        return hitsTarget(center: center)
    }

    var body: some View {
        ZStack {
            targetRing
            StageHintLabel(text: "拖到嘴边")
                .position(x: mouthTarget.x, y: mouthTarget.y - targetRadius - 18)
            foodView
        }
        .frame(width: side, height: side)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) {
                isPulsing = true
            }
        }
    }

    private var targetRing: some View {
        ZStack {
            Circle()
                .fill(isOverTarget ? tint.opacity(0.40) : Color.white.opacity(0.16))
            Circle()
                .strokeBorder(
                    Color.white.opacity(isOverTarget ? 1 : 0.85),
                    style: StrokeStyle(lineWidth: isOverTarget ? 3 : 2, dash: [7, 6])
                )
        }
        .frame(width: targetRadius * 2, height: targetRadius * 2)
        .scaleEffect(isOverTarget ? 1.15 : (isPulsing ? 1.05 : 1))
        .animation(reduceMotion ? nil : .spring(duration: 0.2, bounce: 0.3), value: isOverTarget)
        .position(x: mouthTarget.x, y: mouthTarget.y)
        .accessibilityHidden(true)
    }

    private var foodView: some View {
        Image(assetName)
            .resizable()
            .scaledToFit()
            .frame(width: foodSide, height: foodSide)
            .frame(width: max(44, foodSide), height: max(44, foodSide))
            .contentShape(Rectangle())
            .scaleEffect(isCompleting ? 0.7 : (isOverTarget ? 1.08 : 1))
            .shadow(color: GameTheme.cardShadow, radius: 3, x: 0, y: 2)
            .accessibilityLabel(accessibilityText)
            .position(x: foodStart.x, y: foodStart.y)
            .offset(dragOffset)
            .gesture(foodDrag)
    }

    private var foodDrag: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                guard !isCompleting else { return }
                dragOffset = value.translation
            }
            .onEnded { value in
                guard !isCompleting else { return }
                let center = CGPoint(
                    x: foodStart.x + value.translation.width,
                    y: foodStart.y + value.translation.height
                )
                if hitsTarget(center: center) {
                    complete()
                } else {
                    withAnimation(reduceMotion ? nil : .spring(duration: 0.3, bounce: 0.35)) {
                        dragOffset = .zero
                    }
                }
            }
    }

    private func hitsTarget(center: CGPoint) -> Bool {
        let dx = Double(center.x - mouthTarget.x)
        let dy = Double(center.y - mouthTarget.y)
        let distance = (dx * dx + dy * dy).squareRoot()
        return CareInteractionRules.isFeedDropComplete(distanceFromTarget: distance, stageSide: Double(side))
    }

    private func complete() {
        onBeginCompletion()
        guard !reduceMotion else {
            onSuccess()
            return
        }
        let gather = CGSize(width: mouthTarget.x - foodStart.x, height: mouthTarget.y - foodStart.y)
        withAnimation(.easeIn(duration: 0.15)) {
            isCompleting = true
            dragOffset = gather
        }
        Task {
            try? await Task.sleep(for: .seconds(0.15))
            onSuccess()
        }
    }
}

// MARK: - 洗澡

private struct BathStageInteractionView: View {
    let assetName: String
    let side: CGFloat
    let petSide: CGFloat
    let reduceMotion: Bool
    let onBeginCompletion: () -> Void
    let onSuccess: () -> Void

    @State private var distance: Double = 0
    @State private var lastTranslation: CGSize = .zero
    @State private var isCompleting = false

    private static let bubbleOffsets: [CGPoint] = [
        CGPoint(x: -0.30, y: -0.26),
        CGPoint(x: 0.24, y: -0.30),
        CGPoint(x: -0.36, y: -0.04),
        CGPoint(x: 0.34, y: -0.02),
        CGPoint(x: -0.16, y: 0.18),
        CGPoint(x: 0.18, y: 0.16)
    ]

    private var cleanerSide: CGFloat { side * 0.17 }
    private var bubbleSide: CGFloat { petSide * 0.13 }
    private var bubbleCenter: CGPoint { CGPoint(x: side * 0.5, y: side * 0.68) }
    private var progress: Double {
        let required = CareInteractionRules.bathRequiredDistance(stageSide: Double(side))
        guard required > 0 else { return 1 }
        return min(1, distance / required)
    }
    private var poppedCount: Int {
        CareInteractionRules.poppedBubbleCount(progress: progress)
    }

    var body: some View {
        ZStack {
            ForEach(Array(Self.bubbleOffsets.enumerated()), id: \.offset) { index, offset in
                bubbleView(index: index, offset: offset)
            }
            Image(assetName)
                .resizable()
                .scaledToFit()
                .frame(width: cleanerSide, height: cleanerSide)
                .shadow(color: GameTheme.cardShadow, radius: 3, x: 0, y: 2)
                .position(x: side * 0.5, y: side * 0.90)
                .accessibilityHidden(true)
            StageHintLabel(text: "滑动擦泡泡")
                .position(x: side * 0.5, y: side * 0.34)
            Color.clear
                .contentShape(Rectangle())
                .gesture(swipeGesture)
        }
        .frame(width: side, height: side)
    }

    private func bubbleView(index: Int, offset: CGPoint) -> some View {
        let popped = index < poppedCount
        let center = CGPoint(
            x: bubbleCenter.x + offset.x * petSide,
            y: bubbleCenter.y + offset.y * petSide
        )
        return ZStack {
            Circle().fill(Color.white.opacity(0.30))
            Circle().strokeBorder(Color.white.opacity(0.9), lineWidth: 2)
            Circle()
                .fill(Color.white.opacity(0.85))
                .frame(width: bubbleSide * 0.22, height: bubbleSide * 0.22)
                .offset(x: -bubbleSide * 0.18, y: -bubbleSide * 0.18)
        }
        .frame(width: bubbleSide, height: bubbleSide)
        .scaleEffect(popped ? 1.6 : 1)
        .opacity(popped ? 0 : 1)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: popped)
        .position(x: center.x, y: center.y)
        .accessibilityHidden(true)
    }

    private var swipeGesture: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                guard !isCompleting else { return }
                let dx = Double(value.translation.width - lastTranslation.width)
                let dy = Double(value.translation.height - lastTranslation.height)
                distance = CareInteractionRules.accumulatedBathDistance(current: distance, dx: dx, dy: dy)
                lastTranslation = value.translation
                if CareInteractionRules.isBathComplete(distance: distance, stageSide: Double(side)) {
                    complete()
                }
            }
            .onEnded { _ in
                lastTranslation = .zero
            }
    }

    private func complete() {
        isCompleting = true
        onBeginCompletion()
        guard !reduceMotion else {
            onSuccess()
            return
        }
        Task {
            try? await Task.sleep(for: .milliseconds(180))
            onSuccess()
        }
    }
}

// MARK: - 玩耍

private struct PlayStageInteractionView: View {
    let assetName: String
    let tint: Color
    let accessibilityText: String
    let side: CGFloat
    let reduceMotion: Bool
    let onBeginCompletion: () -> Void
    let onSuccess: () -> Void

    @State private var dragOffset: CGSize = .zero
    @State private var isCompleting = false
    @State private var flightStart: CGPoint?
    @State private var flightProgress: CGFloat = 0

    private var toySide: CGFloat { side * 0.20 }
    private var toyStart: CGPoint { CGPoint(x: side * 0.5, y: side * 0.86) }
    private var targetCenter: CGPoint { CGPoint(x: side * 0.5, y: side * 0.32) }
    private var targetRadius: CGFloat { side * 0.10 }

    private var toyScale: CGFloat {
        flightStart == nil ? (isCompleting ? 0.9 : 1) : 1 - 0.5 * flightProgress
    }

    private var toyOpacity: Double {
        flightStart == nil ? 1 : Double(1 - flightProgress)
    }

    private var toyOffset: CGSize {
        guard let flightStart else { return dragOffset }
        let point = arcPoint(from: flightStart, to: targetCenter, progress: flightProgress)
        return CGSize(width: point.x - toyStart.x, height: point.y - toyStart.y)
    }

    private var toyRotationDegrees: Double {
        guard !reduceMotion, flightStart == nil, side > 0 else { return 0 }
        let ratio = Double(dragOffset.width / side)
        return max(-12, min(12, ratio * 60))
    }

    var body: some View {
        ZStack {
            trajectoryLine
            PlaySwipeHint(
                start: CGPoint(x: toyStart.x, y: toyStart.y - toySide / 2 - 14),
                end: CGPoint(x: targetCenter.x, y: targetCenter.y + targetRadius + 8),
                reduceMotion: reduceMotion
            )
            targetMarker
            StageHintLabel(text: "上滑抛出")
                .position(x: targetCenter.x, y: targetCenter.y + targetRadius + 30)
            toyView
        }
        .frame(width: side, height: side)
    }

    private var trajectoryLine: some View {
        Path { path in
            path.move(to: CGPoint(x: toyStart.x, y: toyStart.y - toySide / 2 - 8))
            path.addLine(to: CGPoint(x: targetCenter.x, y: targetCenter.y + targetRadius + 8))
        }
        .stroke(Color.white.opacity(0.85), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, dash: [8, 7]))
        .accessibilityHidden(true)
    }

    private var targetMarker: some View {
        ZStack {
            Circle().fill(tint.opacity(0.20))
            Circle().strokeBorder(Color.white.opacity(0.9), style: StrokeStyle(lineWidth: 2, dash: [6, 5]))
            Image(systemName: "star.fill")
                .font(.system(size: targetRadius * 0.55, weight: .bold))
                .foregroundStyle(tint)
        }
        .frame(width: targetRadius * 2, height: targetRadius * 2)
        .position(x: targetCenter.x, y: targetCenter.y)
        .accessibilityHidden(true)
    }

    private var toyView: some View {
        Image(assetName)
            .resizable()
            .scaledToFit()
            .frame(width: toySide, height: toySide)
            .frame(width: max(44, toySide), height: max(44, toySide))
            .contentShape(Rectangle())
            .rotationEffect(.degrees(toyRotationDegrees))
            .scaleEffect(toyScale)
            .opacity(toyOpacity)
            .shadow(color: GameTheme.cardShadow, radius: 3, x: 0, y: 2)
            .accessibilityLabel(accessibilityText)
            .position(x: toyStart.x, y: toyStart.y)
            .offset(toyOffset)
            .gesture(toyDrag)
    }

    private var toyDrag: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                guard !isCompleting else { return }
                dragOffset = value.translation
            }
            .onEnded { value in
                guard !isCompleting else { return }
                if CareInteractionRules.isPlayDragComplete(
                    dy: Double(value.translation.height),
                    stageSide: Double(side)
                ) {
                    complete(from: value.translation)
                } else {
                    withAnimation(reduceMotion ? nil : .spring(duration: 0.3, bounce: 0.35)) {
                        dragOffset = .zero
                    }
                }
            }
    }

    private func complete(from translation: CGSize) {
        onBeginCompletion()
        guard !reduceMotion else {
            onSuccess()
            return
        }
        let start = CGPoint(x: toyStart.x + translation.width, y: toyStart.y + translation.height)
        isCompleting = true
        flightStart = start
        withAnimation(.easeInOut(duration: 0.25)) {
            flightProgress = 1
        }
        Task {
            try? await Task.sleep(for: .seconds(0.25))
            onSuccess()
        }
    }

    private func arcPoint(from start: CGPoint, to end: CGPoint, progress: CGFloat) -> CGPoint {
        let control = CGPoint(x: (start.x + end.x) / 2 + side * 0.14, y: min(start.y, end.y) - side * 0.08)
        let t = progress
        let u = 1 - t
        return CGPoint(
            x: u * u * start.x + 2 * u * t * control.x + t * t * end.x,
            y: u * u * start.y + 2 * u * t * control.y + t * t * end.y
        )
    }
}

/// 上滑手势提示：箭头沿玩具到目标的轨迹循环上移淡出（减弱动态效果时静止居中）
private struct PlaySwipeHint: View {
    let start: CGPoint
    let end: CGPoint
    let reduceMotion: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion)) { context in
            let phase = reduceMotion
                ? 0.5
                : context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 0.9) / 0.9
            Image(systemName: "arrow.up")
                .font(.system(size: 24, weight: .heavy))
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.28), radius: 1.5, y: 1)
                .opacity(0.95 - 0.65 * phase)
                .position(x: start.x + (end.x - start.x) * CGFloat(phase), y: start.y + (end.y - start.y) * CGFloat(phase))
        }
        .accessibilityHidden(true)
    }
}

#Preview {
    ZStack {
        GameBackground()
        CareInteractionOverlay(
            request: CareInteractionRequest(kind: .play, itemID: "frisbee"),
            stageScale: 1,
            onSuccessGesture: {},
            onSuccess: {},
            onCancel: {}
        )
        .aspectRatio(1, contentMode: .fit)
    }
}
