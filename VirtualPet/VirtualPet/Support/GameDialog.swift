import SwiftUI

/// 游戏风弹窗配置（替代系统 alert，见 spec 8.6）
struct GameDialogConfig: Identifiable {
    let title: String
    var message: String?
    let primaryTitle: String
    var primaryIsDestructive = false
    var secondaryTitle: String?
    let onPrimary: () -> Void
    var onSecondary: (() -> Void)?

    var id: String { "\(title)|\(message ?? "")|\(primaryTitle)" }
}

extension View {
    /// 覆盖式游戏风弹窗（卡片 + 弹入动画 + 美术化按钮）
    func gameDialog(_ config: Binding<GameDialogConfig?>) -> some View {
        modifier(GameDialogModifier(config: config))
    }
}

private struct GameDialogModifier: ViewModifier {
    @Binding var config: GameDialogConfig?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .overlay {
                if let config {
                    GameDialogView(config: config) {
                        self.config = nil
                    }
                    .transition(
                        reduceMotion ? .opacity : .scale(scale: 0.88).combined(with: .opacity)
                    )
                }
            }
            .animation(reduceMotion ? nil : .spring(duration: 0.3, bounce: 0.3), value: config?.id)
    }
}

private struct GameDialogView: View {
    let config: GameDialogConfig
    let dismiss: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.38)
                .ignoresSafeArea()
                .onTapGesture { cancel() }
                .accessibilityHidden(true)
            card
                .padding(24)
        }
        .accessibilityAddTraits(.isModal)
    }

    private var card: some View {
        VStack(spacing: 14) {
            Text(config.title)
                .font(.game(20, weight: .heavy))
                .foregroundStyle(GameTheme.textPrimary)
                .multilineTextAlignment(.center)
            if let message = config.message, !message.isEmpty {
                Text(message)
                    .font(.game(14, weight: .regular))
                    .foregroundStyle(GameTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: 10) {
                if let secondaryTitle = config.secondaryTitle {
                    Button {
                        cancel()
                    } label: {
                        Text(secondaryTitle)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(GameSecondaryButtonStyle())
                }
                Button {
                    config.onPrimary()
                    dismiss()
                } label: {
                    Text(config.primaryTitle)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(
                    config.primaryIsDestructive
                        ? GamePrimaryButtonStyle(tint: GameTheme.danger, tintDeep: GameTheme.dangerDeep)
                        : GamePrimaryButtonStyle()
                )
            }
            .padding(.top, 4)
        }
        .padding(20)
        .frame(maxWidth: 340)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(GameTheme.card)
                .shadow(color: GameTheme.cardShadow, radius: 0, x: 0, y: 4)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(GameTheme.cardStroke.opacity(0.7), lineWidth: 1.5)
        )
    }

    private func cancel() {
        config.onSecondary?()
        dismiss()
    }
}

#Preview {
    struct Demo: View {
        @State private var config: GameDialogConfig? = GameDialogConfig(
            title: "确认升级家园？",
            message: "花费 120 贝壳升级为落叶小屋",
            primaryTitle: "升级",
            secondaryTitle: "取消",
            onPrimary: {}
        )
        var body: some View {
            ZStack {
                GameBackground()
                Button("打开弹窗") {
                    config = GameDialogConfig(
                        title: "确认升级家园？",
                        message: "花费 120 贝壳升级为落叶小屋",
                        primaryTitle: "升级",
                        secondaryTitle: "取消",
                        onPrimary: {}
                    )
                }
                .buttonStyle(GamePrimaryButtonStyle())
            }
            .gameDialog($config)
        }
    }
    return Demo()
}
