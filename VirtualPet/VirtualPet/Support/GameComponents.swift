import SwiftUI

// MARK: - 卡片

/// 奶白圆角卡片（暖棕描边 + 立体底阴影）
struct GameCard<Content: View>: View {
    var padding: CGFloat = 14
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(GameTheme.card)
                    .shadow(color: GameTheme.cardShadow, radius: 0, x: 0, y: 3)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(GameTheme.cardStroke.opacity(0.6), lineWidth: 1.5)
            )
    }
}

// MARK: - 页头

/// 页面标题行（取代系统大标题）
struct GamePageHeader<Trailing: View>: View {
    let title: String
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            Text(title)
                .font(.gamePageTitle)
                .foregroundStyle(GameTheme.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            trailing()
        }
        .padding(.horizontal, 20)
        .padding(.top, 6)
        .padding(.bottom, 2)
    }
}

extension GamePageHeader where Trailing == EmptyView {
    init(title: String) {
        self.init(title: title, trailing: { EmptyView() })
    }
}

// MARK: - 板块标题

/// 分组板块标题（圆点装饰 + 可选右侧计数）
struct GameSectionTitle: View {
    let title: String
    var trailing: String?

    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            Circle()
                .fill(GameTheme.primary)
                .frame(width: 8, height: 8)
            Text(title)
                .font(.game(17, weight: .bold))
                .foregroundStyle(GameTheme.textPrimary)
            Spacer(minLength: 8)
            if let trailing {
                Text(trailing)
                    .font(.game(13, weight: .bold))
                    .foregroundStyle(GameTheme.textSecondary)
                    .monospacedDigit()
            }
        }
        .padding(.horizontal, 4)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - 进度条

/// 圆角胶囊进度条（0...1）
struct GameProgressBar: View {
    let progress: Double
    var tint: Color = GameTheme.primary
    var height: CGFloat = 10

    private var clamped: Double { min(1, max(0, progress)) }

    var body: some View {
        Capsule()
            .fill(GameTheme.track)
            .frame(height: height)
            .overlay(alignment: .leading) {
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [tint.opacity(0.82), tint],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .scaleEffect(x: CGFloat(clamped), anchor: .leading)
            }
            .animation(.easeOut(duration: 0.35), value: clamped)
            .accessibilityHidden(true)
    }
}

// MARK: - 胶囊分段条

struct GameSegment: Identifiable, Equatable {
    let id: Int
    let title: String
}

/// 胶囊分段条（取代系统分段 Picker）
struct GameSegmentedBar: View {
    let segments: [GameSegment]
    @Binding var selected: Int
    @Namespace private var selectionNamespace
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 2) {
            ForEach(segments) { segment in
                segmentButton(segment)
            }
        }
        .padding(4)
        .background(GameTheme.card.opacity(0.85), in: Capsule())
        .overlay(Capsule().strokeBorder(GameTheme.cardStroke.opacity(0.55), lineWidth: 1.5))
    }

    private func segmentButton(_ segment: GameSegment) -> some View {
        let isSelected = segment.id == selected
        return Button {
            guard selected != segment.id else { return }
            withAnimation(reduceMotion ? nil : .spring(duration: 0.28, bounce: 0.2)) {
                selected = segment.id
            }
        } label: {
            Text(segment.title)
                .font(.game(14, weight: isSelected ? .bold : .regular))
                .foregroundStyle(isSelected ? Color.white : GameTheme.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, minHeight: 36)
                .background {
                    if isSelected {
                        Capsule()
                            .fill(GameTheme.primary)
                            .matchedGeometryEffect(id: "segment.selection", in: selectionNamespace)
                    }
                }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// MARK: - 图标徽章

/// 圆角方块图标徽章（浅色底 + 符号）
struct GameIconBadge: View {
    let symbol: String
    var tint: Color = GameTheme.primary
    var size: CGFloat = 40

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
                .fill(tint.opacity(0.18))
            Image(systemName: symbol)
                .font(.system(size: size * 0.45, weight: .bold))
                .foregroundStyle(tint)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

// MARK: - 商品美术缩略图

/// 商品美术图（透明底 PNG + 浅色圆角底）
struct GameItemArt: View {
    let assetName: String
    var tint: Color = GameTheme.primary
    var size: CGFloat = 44

    var body: some View {
        Image(assetName)
            .resizable()
            .scaledToFit()
            .padding(size * 0.08)
            .frame(width: size, height: size)
            .background(
                RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
                    .fill(tint.opacity(0.18))
            )
            .accessibilityHidden(true)
    }
}

// MARK: - 按压缩放

struct GamePressStyle: ButtonStyle {
    var scale: CGFloat = 0.94

    func makeBody(configuration: Configuration) -> some View {
        GamePressBody(configuration: configuration, scale: scale)
    }

    private struct GamePressBody: View {
        let configuration: ButtonStyleConfiguration
        let scale: CGFloat
        @Environment(\.accessibilityReduceMotion) private var reduceMotion

        var body: some View {
            configuration.label
                .scaleEffect(configuration.isPressed ? scale : 1)
                .animation(
                    reduceMotion ? nil : .spring(duration: 0.22, bounce: 0.45),
                    value: configuration.isPressed
                )
        }
    }
}

#Preview {
    ZStack {
        GameBackground()
        VStack(spacing: 16) {
            GamePageHeader(title: "标题")
            GameSectionTitle(title: "日常任务", trailing: "2/4")
            GameCard {
                VStack(alignment: .leading, spacing: 8) {
                    Text("卡片标题").font(.gameCardTitle).foregroundStyle(GameTheme.textPrimary)
                    Text("卡片说明文字").font(.gameBody).foregroundStyle(GameTheme.textSecondary)
                    GameProgressBar(progress: 0.6)
                }
            }
            .padding(.horizontal)
            GameSegmentedBar(
                segments: [GameSegment(id: 0, title: "打工"), GameSegment(id: 1, title: "学习")],
                selected: .constant(0)
            )
            .padding(.horizontal)
        }
    }
}
