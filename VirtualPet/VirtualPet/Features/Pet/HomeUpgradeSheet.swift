import SwiftUI

struct HomeUpgradeSheet: View {
    let store: GameStore
    @State private var showConfirm = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            GameBackground()
            VStack(spacing: 0) {
                header
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 12) {
                        if let state = store.state {
                            content(state)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 4)
                    .padding(.bottom, 24)
                }
                .scrollIndicators(.hidden)
            }
        }
        .presentationDetents([.medium, .large])
        .gameDialog(confirmDialog)
    }

    private var header: some View {
        HStack {
            Text("家园")
                .font(.game(20, weight: .heavy))
                .foregroundStyle(GameTheme.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            Button("完成") { dismiss() }
                .buttonStyle(GameSecondaryButtonStyle(fontSize: 13))
        }
        .padding(.horizontal, 20)
        .padding(.top, 16)
        .padding(.bottom, 8)
    }

    private var confirmDialog: Binding<GameDialogConfig?> {
        Binding(
            get: {
                guard showConfirm else { return nil }
                guard let next = store.state.flatMap({ HomeCatalog.next(after: $0.homeLevel) }) else { return nil }
                return GameDialogConfig(
                    title: "确认升级家园？",
                    message: "花费 \(next.upgradeCost) 贝壳升级为\(next.name)",
                    primaryTitle: "升级",
                    secondaryTitle: "取消",
                    onPrimary: { _ = store.upgradeHome() }
                )
            },
            set: { newValue in
                if newValue == nil { showConfirm = false }
            }
        )
    }

    @ViewBuilder
    private func content(_ state: GameState) -> some View {
        let current = state.home
        let next = HomeCatalog.next(after: state.homeLevel)
        GameSectionTitle(title: "当前等级")
        GameCard(padding: 12) {
            HStack(spacing: 10) {
                GameIconBadge(symbol: current.symbolName, tint: GameTheme.leaf)
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(current.name) Lv.\(current.level)")
                        .font(.game(15, weight: .bold))
                        .foregroundStyle(GameTheme.textPrimary)
                    Text(current.effectText)
                        .font(.gameCaption)
                        .foregroundStyle(GameTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
        }
        GameSectionTitle(title: "下一级")
            .padding(.top, 4)
        if let next {
            GameCard(padding: 12) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 10) {
                        GameIconBadge(symbol: next.symbolName, tint: GameTheme.primary)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(next.name) Lv.\(next.level)")
                                .font(.game(15, weight: .bold))
                                .foregroundStyle(GameTheme.textPrimary)
                            Text(next.effectText)
                                .font(.gameCaption)
                                .foregroundStyle(GameTheme.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 0)
                    }
                    HStack(spacing: 6) {
                        Image(systemName: "fossil.shell.fill")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(GameTheme.goldDeep)
                        Text("费用 \(next.upgradeCost) 贝壳")
                            .font(.gameBold)
                            .foregroundStyle(GameTheme.textPrimary)
                        Spacer(minLength: 4)
                        Button("升级") { showConfirm = true }
                            .buttonStyle(GamePrimaryButtonStyle(fontSize: 13))
                            .disabled(!store.canUpgradeHome)
                    }
                }
            }
        } else {
            GameCard(padding: 20) {
                Text("已达最高等级")
                    .font(.gameBody)
                    .foregroundStyle(GameTheme.textSecondary)
                    .frame(maxWidth: .infinity)
            }
        }
        GameCard(padding: 12) {
            HStack {
                Text("贝壳余额")
                    .font(.gameBold)
                    .foregroundStyle(GameTheme.textPrimary)
                Spacer()
                HStack(spacing: 4) {
                    Image(systemName: "fossil.shell.fill")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(GameTheme.goldDeep)
                    Text("\(state.currency)")
                        .font(.game(16, weight: .heavy))
                        .foregroundStyle(GameTheme.textPrimary)
                        .monospacedDigit()
                }
            }
            .accessibilityElement(children: .combine)
        }
    }
}

#Preview {
    HomeUpgradeSheet(store: .preview())
}
