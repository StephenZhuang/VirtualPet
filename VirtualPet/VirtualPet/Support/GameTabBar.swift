import SwiftUI

/// 自绘底部导航：胶囊悬浮条（spec 8.6，替代系统 Tab 栏外观）
struct GameTabBar: View {
    @Binding var selection: AppTab
    @Namespace private var selectionNamespace
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 2) {
            ForEach(AppTab.allCases) { tab in
                tabButton(tab)
            }
        }
        .padding(5)
        .background(
            Capsule()
                .fill(GameTheme.card)
                .shadow(color: GameTheme.cardShadow, radius: 0, x: 0, y: 3)
        )
        .overlay(Capsule().strokeBorder(GameTheme.cardStroke.opacity(0.7), lineWidth: 1.5))
    }

    private func tabButton(_ tab: AppTab) -> some View {
        let isSelected = selection == tab
        return Button {
            guard selection != tab else { return }
            withAnimation(reduceMotion ? nil : .spring(duration: 0.3, bounce: 0.25)) {
                selection = tab
            }
        } label: {
            VStack(spacing: 2) {
                Image(systemName: tab.symbolName)
                    .font(.system(size: 17, weight: .bold))
                    .frame(height: 20)
                Text(tab.title)
                    .font(.game(10, weight: .bold))
            }
            .foregroundStyle(isSelected ? Color.white : GameTheme.textSecondary)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 48)
            .background {
                if isSelected {
                    Capsule()
                        .fill(GameTheme.primary)
                        .matchedGeometryEffect(id: "tabbar.selection", in: selectionNamespace)
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(GamePressStyle(scale: 0.92))
        .accessibilityLabel(tab.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

#Preview {
    ZStack(alignment: .bottom) {
        GameBackground()
        GameTabBar(selection: .constant(.pet))
            .padding(.horizontal, 20)
            .padding(.bottom, 8)
    }
}
