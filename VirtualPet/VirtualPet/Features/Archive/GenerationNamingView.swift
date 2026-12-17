import SwiftUI

struct GenerationNamingView: View {
    let store: GameStore
    let previousName: String
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var errorText: String?
    @State private var pendingName: String?

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        if let pendingName {
            HatchPerformanceView(
                name: pendingName,
                onSound: { store.playUISound($0) },
                onFinished: { completeBreed(pendingName) }
            )
        } else {
            namingForm
        }
    }

    private var namingForm: some View {
        ZStack {
            GameBackground()
            VStack(spacing: 24) {
                HStack {
                    Button("取消") { dismiss() }
                        .buttonStyle(GameSecondaryButtonStyle(fontSize: 13))
                    Spacer()
                }
                Spacer()
                Ellipse()
                    .fill(Color(red: 0.96, green: 0.93, blue: 0.82))
                    .frame(width: 120, height: 150)
                    .overlay(Ellipse().stroke(GameTheme.cardStroke, lineWidth: 2))
                TextField("给新一代取名", text: $name)
                    .font(.game(16, weight: .bold))
                    .foregroundStyle(GameTheme.textPrimary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 16)
                    .frame(minHeight: 48)
                    .frame(maxWidth: 280)
                    .background(GameTheme.card, in: Capsule())
                    .overlay(Capsule().strokeBorder(GameTheme.cardStroke.opacity(0.7), lineWidth: 1.5))
                    .submitLabel(.done)
                if let errorText {
                    Text(errorText)
                        .font(.gameCaptionBold)
                        .foregroundStyle(GameTheme.danger)
                }
                Button("确认") { confirm() }
                    .buttonStyle(GamePrimaryButtonStyle())
                    .disabled(trimmedName.isEmpty)
                Spacer()
            }
            .padding()
        }
    }

    private func confirm() {
        guard let valid = GameRules.validateGenerationName(name, previousName: previousName) else {
            errorText = "名字不能为空或与上一代相同"
            return
        }
        errorText = nil
        pendingName = valid
    }

    private func completeBreed(_ newName: String) {
        if store.breedNextGeneration(name: newName) {
            dismiss()
        } else {
            pendingName = nil
        }
    }
}

#Preview {
    GenerationNamingView(store: .preview(), previousName: "小龟")
}
