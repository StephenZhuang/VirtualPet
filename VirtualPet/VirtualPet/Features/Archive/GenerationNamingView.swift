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
        VStack(spacing: 24) {
            HStack {
                Button("取消") { dismiss() }
                    .frame(minWidth: 44, minHeight: 44)
                Spacer()
            }
            Spacer()
            Ellipse()
                .fill(Color(red: 0.96, green: 0.93, blue: 0.82))
                .frame(width: 120, height: 150)
                .overlay(Ellipse().stroke(Color.brown.opacity(0.25), lineWidth: 2))
            TextField("给新一代取名", text: $name)
                .textFieldStyle(.roundedBorder)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 280)
                .submitLabel(.done)
            if let errorText {
                Text(errorText)
                    .font(.caption)
                    .foregroundStyle(.red)
            }
            Button("确认") { confirm() }
                .buttonStyle(.borderedProminent)
                .frame(minHeight: 44)
                .disabled(trimmedName.isEmpty)
            Spacer()
        }
        .padding()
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
