import SwiftUI

// MARK: - 主按钮（实心胶囊 + 立体底边）

struct GamePrimaryButtonStyle: ButtonStyle {
    var tint: Color = GameTheme.primary
    var tintDeep: Color = GameTheme.primaryDeep
    var fontSize: CGFloat = 15

    func makeBody(configuration: Configuration) -> some View {
        GameButtonBody(
            configuration: configuration,
            kind: .primary(tint: tint, tintDeep: tintDeep),
            fontSize: fontSize
        )
    }
}

// MARK: - 次按钮（奶白胶囊 + 描边）

struct GameSecondaryButtonStyle: ButtonStyle {
    var fontSize: CGFloat = 15

    func makeBody(configuration: Configuration) -> some View {
        GameButtonBody(configuration: configuration, kind: .secondary, fontSize: fontSize)
    }
}

private struct GameButtonBody: View {
    enum Kind {
        case primary(tint: Color, tintDeep: Color)
        case secondary
    }

    let configuration: ButtonStyleConfiguration
    let kind: Kind
    let fontSize: CGFloat
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        configuration.label
            .font(.game(fontSize, weight: .bold))
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .foregroundStyle(foreground)
            .padding(.horizontal, 16)
            .frame(minHeight: 44)
            .background(
                Capsule()
                    .fill(background)
                    .shadow(color: shadow, radius: 0, x: 0, y: pressed ? 0 : 3)
            )
            .overlay(Capsule().strokeBorder(stroke, lineWidth: 1.5))
            .offset(y: pressed ? 3 : 0)
            .opacity(isEnabled ? 1 : 0.55)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: configuration.isPressed)
            .animation(.easeOut(duration: 0.15), value: isEnabled)
    }

    private var pressed: Bool { isEnabled && configuration.isPressed }

    private var foreground: Color {
        switch kind {
        case .primary: return .white
        case .secondary: return GameTheme.textPrimary
        }
    }

    private var background: Color {
        switch kind {
        case .primary(let tint, let tintDeep):
            return pressed ? tintDeep : tint
        case .secondary:
            return pressed ? GameTheme.track.opacity(0.6) : GameTheme.card
        }
    }

    private var stroke: Color {
        switch kind {
        case .primary: return .clear
        case .secondary: return GameTheme.cardStroke.opacity(0.8)
        }
    }

    private var shadow: Color {
        guard isEnabled else { return .clear }
        switch kind {
        case .primary(_, let tintDeep): return tintDeep.opacity(0.9)
        case .secondary: return GameTheme.cardShadow
        }
    }
}

#Preview {
    ZStack {
        GameBackground()
        VStack(spacing: 16) {
            Button("开始") {}
                .buttonStyle(GamePrimaryButtonStyle())
            Button("挑战") {}
                .buttonStyle(GamePrimaryButtonStyle(tint: GameTheme.leaf, tintDeep: GameTheme.leafDeep))
            Button("重置存档") {}
                .buttonStyle(GamePrimaryButtonStyle(tint: GameTheme.danger, tintDeep: GameTheme.dangerDeep))
            Button("取消") {}
                .buttonStyle(GameSecondaryButtonStyle())
            Button("未达门槛") {}
                .buttonStyle(GameSecondaryButtonStyle())
                .disabled(true)
        }
    }
}
