import SwiftUI

enum CareInteractionKind: Equatable {
    case feed, bath, play
}

struct CareInteractionRequest: Identifiable, Equatable {
    let id = UUID()
    let kind: CareInteractionKind
    let itemID: String
}

struct CareInteractionOverlay: View {
    let kind: CareInteractionKind
    let onSuccess: () -> Void
    let onCancel: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.35).ignoresSafeArea()
            switch kind {
            case .feed:
                FeedInteractionView(onSuccess: onSuccess)
            case .bath:
                BathInteractionView(onSuccess: onSuccess)
            case .play:
                PlayInteractionView(onSuccess: onSuccess)
            }
            VStack {
                HStack {
                    Spacer()
                    Button("取消") { onCancel() }
                        .buttonStyle(GameSecondaryButtonStyle(fontSize: 13))
                        .padding()
                }
                Spacer()
            }
        }
    }
}

private struct FeedInteractionView: View {
    let onSuccess: () -> Void
    @State private var offset: CGSize = .zero
    @State private var didComplete = false

    var body: some View {
        ZStack {
            Circle()
                .strokeBorder(Color.white.opacity(0.85), lineWidth: 2)
                .frame(width: 72, height: 72)
                .offset(y: -80)
            Circle()
                .fill(.white)
                .frame(width: 64, height: 64)
                .overlay(Image(systemName: "leaf.fill").font(.title2).foregroundStyle(.green))
                .offset(y: 110)
                .offset(offset)
                .gesture(
                    DragGesture()
                        .onChanged { value in
                            guard !didComplete else { return }
                            offset = value.translation
                        }
                        .onEnded { value in
                            guard !didComplete else { return }
                            if CareInteractionRules.isFeedDragComplete(
                                dx: Double(value.translation.width),
                                dy: Double(value.translation.height)
                            ) {
                                didComplete = true
                                onSuccess()
                            } else {
                                withAnimation(.spring()) { offset = .zero }
                            }
                        }
                )
        }
    }
}

private struct BathInteractionView: View {
    let onSuccess: () -> Void
    @State private var distance: Double = 0
    @State private var lastTranslation: CGSize = .zero
    @State private var didComplete = false

    private var progress: Double {
        min(1, distance / CareInteractionRules.bathRequiredDistance)
    }

    private let bubbleOffsets: [CGSize] = [
        CGSize(width: -70, height: -60),
        CGSize(width: 60, height: -70),
        CGSize(width: -40, height: 30),
        CGSize(width: 75, height: 40),
        CGSize(width: 0, height: 90)
    ]

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 24)
                .fill(Color.white.opacity(0.15))
                .frame(width: 240, height: 240)
            ForEach(0..<bubbleOffsets.count, id: \.self) { index in
                Circle()
                    .fill(Color.white.opacity(0.9))
                    .frame(width: 40, height: 40)
                    .offset(bubbleOffsets[index])
                    .opacity(1 - progress)
            }
            Color.clear
                .contentShape(Rectangle())
                .frame(width: 280, height: 280)
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            guard !didComplete else { return }
                            let dx = Double(value.translation.width - lastTranslation.width)
                            let dy = Double(value.translation.height - lastTranslation.height)
                            distance = CareInteractionRules.accumulatedBathDistance(current: distance, dx: dx, dy: dy)
                            lastTranslation = value.translation
                            if CareInteractionRules.isBathComplete(distance: distance) {
                                didComplete = true
                                onSuccess()
                            }
                        }
                        .onEnded { _ in
                            lastTranslation = .zero
                        }
                )
        }
    }
}

private struct PlayInteractionView: View {
    let onSuccess: () -> Void
    @State private var offset: CGSize = .zero
    @State private var didComplete = false

    var body: some View {
        ZStack {
            Circle()
                .fill(.white)
                .frame(width: 56, height: 56)
                .overlay(Image(systemName: "circle.fill").font(.title2).foregroundStyle(.orange))
                .offset(y: 100)
                .offset(offset)
                .gesture(
                    DragGesture()
                        .onChanged { value in
                            guard !didComplete else { return }
                            offset = value.translation
                        }
                        .onEnded { value in
                            guard !didComplete else { return }
                            if CareInteractionRules.isPlayDragComplete(dy: Double(value.translation.height)) {
                                didComplete = true
                                onSuccess()
                            } else {
                                withAnimation(.spring()) { offset = .zero }
                            }
                        }
                )
        }
    }
}

#Preview {
    CareInteractionOverlay(kind: .feed, onSuccess: {}, onCancel: {})
}
