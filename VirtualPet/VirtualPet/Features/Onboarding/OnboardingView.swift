import SwiftUI

enum OnboardingAct: Int, CaseIterable {
    case meet, naming, hatching, firstMeet

    var stepIndex: Int { rawValue }
}

struct OnboardingView: View {
    let store: GameStore
    @State private var act: OnboardingAct = .meet
    @State private var name = ""
    @State private var createFailed = false
    @FocusState private var isNameFocused: Bool
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        ZStack {
            switch act {
            case .meet:
                meetAct
            case .naming:
                namingAct
            case .hatching:
                HatchPerformanceView(
                    name: trimmedName,
                    onSound: { store.playUISound($0) },
                    onFinished: { act = .firstMeet }
                )
            case .firstMeet:
                firstMeetAct
            }
        }
        .animation(.easeInOut(duration: 0.35), value: act)
        .gameDialog(failureDialog)
    }

    private var failureDialog: Binding<GameDialogConfig?> {
        Binding(
            get: {
                guard createFailed else { return nil }
                return GameDialogConfig(
                    title: "提示",
                    message: "名字不能为空，请重新取一个名字。",
                    primaryTitle: "好",
                    onPrimary: {}
                )
            },
            set: { newValue in
                if newValue == nil { createFailed = false }
            }
        )
    }

    // MARK: - 幕 1 相遇

    private var meetAct: some View {
        ZStack {
            AdoptionSceneView(sparkleOpacity: 0.5) { size in
                BreathingEggView()
                    .frame(width: size.width * AdoptionSceneMetrics.eggWidthRatio,
                           height: size.width * AdoptionSceneMetrics.eggWidthRatio)
            }
            VStack(spacing: 16) {
                OnboardingStepDots(current: act.stepIndex)
                    .padding(.top, 8)
                Spacer()
                NarrationCard(text: OnboardingCopy.actMeetNarration)
                    .padding(.horizontal, 24)
                PrimaryActionButton(title: OnboardingCopy.actMeetButton) {
                    store.playUISound(.tap)
                    act = .naming
                }
                .padding(.bottom, 16)
            }
        }
    }

    // MARK: - 幕 2 取名

    private var namingAct: some View {
        ZStack {
            AdoptionSceneView(sparkleOpacity: 0.5) { size in
                BreathingEggView()
                    .frame(width: size.width * AdoptionSceneMetrics.eggWidthRatio,
                           height: size.width * AdoptionSceneMetrics.eggWidthRatio)
            }
            VStack(spacing: 0) {
                OnboardingStepDots(current: act.stepIndex)
                    .padding(.top, 8)
                Spacer(minLength: 12)
                namingControlsContainer
            }
        }
        .task {
            try? await Task.sleep(for: .milliseconds(350))
            isNameFocused = true
        }
    }

    @ViewBuilder
    private var namingControlsContainer: some View {
        if verticalSizeClass == .compact {
            ScrollView {
                namingControls
            }
            .scrollDismissesKeyboard(.interactively)
        } else {
            namingControls
        }
    }

    private var namingControls: some View {
        VStack(spacing: 12) {
            NarrationCard(text: OnboardingCopy.actNameNarration)
                .padding(.horizontal, 24)
            TextField(OnboardingCopy.actNamePlaceholder, text: $name)
                .textFieldStyle(.roundedBorder)
                .font(.title3)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 280)
                .focused($isNameFocused)
                .submitLabel(.done)
                .onSubmit(submitName)
                .padding(.horizontal, 24)
            Text(OnboardingCopy.actNameHint)
                .font(.footnote.weight(.medium))
                .foregroundStyle(.primary.opacity(0.75))
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(.regularMaterial, in: Capsule())
            PrimaryActionButton(
                title: OnboardingCopy.actNameButton,
                isEnabled: !trimmedName.isEmpty,
                action: submitName
            )
            .padding(.top, 4)
        }
        .padding(.bottom, 16)
    }

    private func submitName() {
        guard !trimmedName.isEmpty else { return }
        store.playUISound(.tap)
        isNameFocused = false
        act = .hatching
    }

    // MARK: - 幕 4 初见

    private var firstMeetAct: some View {
        ZStack {
            AdoptionSceneView(
                sparkleOpacity: 0.8,
                anchor: AdoptionSceneMetrics.turtleAnchor,
                showsNestShadow: false,
                showsNestCover: false
            ) { size in
                PetStageView(loop: .idle, action: nil, stageScale: 1.15)
                    .frame(width: size.width * AdoptionSceneMetrics.turtleWidthRatio,
                           height: size.width * AdoptionSceneMetrics.turtleWidthRatio)
                    .allowsHitTesting(false)
            }
            VStack(spacing: 12) {
                OnboardingStepDots(current: act.stepIndex)
                    .padding(.top, 8)
                Spacer()
                SpeechBubble(text: OnboardingCopy.fill(OnboardingCopy.actFirstMeetBubble, name: trimmedName))
                    .padding(.horizontal, 24)
                NarrationCard(text: OnboardingCopy.fill(OnboardingCopy.actFirstMeetNarration, name: trimmedName))
                    .padding(.horizontal, 24)
                PrimaryActionButton(
                    title: OnboardingCopy.fill(OnboardingCopy.actFirstMeetButton, name: trimmedName)
                ) {
                    store.playUISound(.tap)
                    if !store.completeOnboarding(name: name) {
                        createFailed = true
                    }
                }
                .padding(.top, 4)
                .padding(.bottom, 16)
            }
        }
    }
}

// MARK: - 共享子组件

private struct OnboardingStepDots: View {
    let current: Int
    private let total = 4

    var body: some View {
        HStack(spacing: 8) {
            ForEach(0..<total, id: \.self) { index in
                Capsule()
                    .fill(dotColor(index))
                    .frame(width: index == current ? 22 : 8, height: 8)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: current)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("领养进度 \(current + 1) / \(total)")
    }

    private func dotColor(_ index: Int) -> Color {
        if index == current { return .accentColor }
        if index < current { return .accentColor.opacity(0.45) }
        return .secondary.opacity(0.3)
    }
}

private struct PrimaryActionButton: View {
    let title: String
    var isEnabled = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.headline)
                .frame(maxWidth: 280)
                .frame(minHeight: 44)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .disabled(!isEnabled)
    }
}

private struct BreathingEggView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var breathing = false

    var body: some View {
        Image("turtle_egg_01")
            .resizable()
            .scaledToFit()
            .scaleEffect(breathing ? 1.02 : 1.0)
            .animation(
                reduceMotion ? nil : .easeInOut(duration: 1.2).repeatForever(autoreverses: true),
                value: breathing
            )
            .task { breathing = true }
            .accessibilityHidden(true)
    }
}

#Preview("领养开场") {
    OnboardingView(store: .preview(state: nil))
}
