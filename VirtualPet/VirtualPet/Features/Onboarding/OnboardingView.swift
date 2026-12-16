import SwiftUI

struct OnboardingView: View {
    let store: GameStore
    @State private var name = ""
    @State private var isHatching = false

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        VStack(spacing: 24) {
            Spacer()
            if isHatching {
                EggHatchAnimation()
            } else {
                Ellipse()
                    .fill(Color(red: 0.96, green: 0.93, blue: 0.82))
                    .frame(width: 120, height: 150)
                    .overlay(Ellipse().stroke(Color.brown.opacity(0.25), lineWidth: 2))
                TextField("给宠物取名", text: $name)
                    .textFieldStyle(.roundedBorder)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 280)
                    .submitLabel(.done)
                Button("确认") {
                    isHatching = true
                    Task {
                        try? await Task.sleep(for: .seconds(1.2))
                        if !store.completeOnboarding(name: name) {
                            isHatching = false
                        }
                    }
                }
                .buttonStyle(.borderedProminent)
                .frame(minHeight: 44)
                .disabled(trimmedName.isEmpty)
            }
            Spacer()
        }
        .padding()
    }
}

private struct EggHatchAnimation: View {
    @State private var wobble = false

    var body: some View {
        VStack(spacing: 12) {
            Ellipse()
                .fill(Color(red: 0.96, green: 0.93, blue: 0.82))
                .frame(width: 120, height: 150)
                .overlay(Ellipse().stroke(Color.brown.opacity(0.25), lineWidth: 2))
                .rotationEffect(.degrees(wobble ? 8 : -8))
                .animation(.easeInOut(duration: 0.15).repeatCount(8, autoreverses: true), value: wobble)
                .onAppear { wobble = true }
            ProgressView()
        }
    }
}

#Preview {
    OnboardingView(store: .preview(state: nil))
}
