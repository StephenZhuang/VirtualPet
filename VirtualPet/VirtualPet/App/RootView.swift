import SwiftUI

struct RootView: View {
    let store: GameStore
    let settingsStore: SettingsStore
    let audio: AudioController
    @State private var selectedTab: AppTab = .pet
    /// 自绘导航栏块高度（含上下留白）：首帧取默认值，渲染后由实测值校正
    @State private var tabBarHeight: CGFloat = 66
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            if store.isBlocked {
                blockedView
            } else if store.state == nil {
                OnboardingView(store: store)
            } else {
                mainTabs
            }
        }
        .task {
            store.onSound = { effect in audio.play(effect) }
            audio.applySettings(settingsStore.settings)
            while !Task.isCancelled {
                store.tick()
                try? await Task.sleep(for: .seconds(1))
            }
        }
        .onChange(of: settingsStore.settings) { _, newSettings in
            audio.applySettings(newSettings)
        }
        .onChange(of: selectedTab) { _, _ in
            store.playUISound(.tap)
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                store.handleForeground()
                audio.handleForeground()
            } else if newPhase == .background {
                store.handleBackground()
                audio.handleBackground()
            }
        }
        .gameDialog(noticeDialog)
    }

    private var blockedView: some View {
        ZStack {
            GameBackground()
            GameCard {
                Text("存档版本过高，无法读取")
                    .font(.gameCardTitle)
                    .foregroundStyle(GameTheme.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .center)
            }
            .padding(.horizontal, 24)
        }
    }

    private var noticeDialog: Binding<GameDialogConfig?> {
        Binding(
            get: {
                guard let notice = store.notice else { return nil }
                return GameDialogConfig(
                    title: "提示",
                    message: notice,
                    primaryTitle: "好",
                    onPrimary: { store.clearNotice() }
                )
            },
            set: { newValue in
                if newValue == nil { store.clearNotice() }
            }
        )
    }

    private var mainTabs: some View {
        TabView(selection: $selectedTab) {
            TabPage(bottomInset: tabBarHeight) {
                PetHomeView(
                    store: store,
                    settingsStore: settingsStore,
                    audio: audio,
                    selectedTab: $selectedTab
                )
            }
            .tabItem { Label("宠物", systemImage: "pawprint.fill") }
            .tag(AppTab.pet)
            .toolbar(.hidden, for: .tabBar)
            TabPage(bottomInset: tabBarHeight) {
                GrowthView(store: store)
            }
            .tabItem { Label("成长", systemImage: "chart.line.uptrend.xyaxis") }
            .tag(AppTab.growth)
            .toolbar(.hidden, for: .tabBar)
            TabPage(bottomInset: tabBarHeight) {
                ShopView(store: store)
            }
            .tabItem { Label("商店", systemImage: "cart.fill") }
            .tag(AppTab.shop)
            .toolbar(.hidden, for: .tabBar)
            TabPage(bottomInset: tabBarHeight) {
                TasksView(store: store)
            }
            .tabItem { Label("任务", systemImage: "checklist") }
            .tag(AppTab.tasks)
            .toolbar(.hidden, for: .tabBar)
            TabPage(bottomInset: tabBarHeight) {
                ArchiveView(store: store)
            }
            .tabItem { Label("档案", systemImage: "book.closed.fill") }
            .tag(AppTab.archive)
            .toolbar(.hidden, for: .tabBar)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            GameTabBar(selection: $selectedTab, badgeTabs: tabBadgeTabs)
                .padding(.horizontal, 20)
                .padding(.top, 6)
                .padding(.bottom, 2)
                .onGeometryChange(for: CGFloat.self) { proxy in
                    proxy.size.height
                } action: { newHeight in
                    tabBarHeight = newHeight
                }
        }
        .overlay(alignment: .top) {
            ToastOverlay(store: store)
        }
    }

    private var tabBadgeTabs: Set<AppTab> {
        store.hasClaimableTaskReward ? [.tasks] : []
    }
}

/// Tab 页容器：TabView 不会把外层 safeAreaInset 传进各页面的安全区，
/// 这里按导航栏高度给页面内容补一块底部安全区，避免动作栏 / 滚动内容被胶囊导航遮挡
private struct TabPage<Content: View>: View {
    let bottomInset: CGFloat
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .safeAreaInset(edge: .bottom, spacing: 0) {
                Color.clear
                    .frame(height: bottomInset)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
    }
}

private struct ToastOverlay: View {
    let store: GameStore

    var body: some View {
        VStack(spacing: 6) {
            ForEach(store.toasts) { toast in
                Button {
                    store.dismissToast(toast.id)
                } label: {
                    Text(toast.text)
                        .font(.game(14, weight: .bold))
                        .foregroundStyle(GameTheme.textPrimary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .background(
                            Capsule()
                                .fill(GameTheme.card)
                                .shadow(color: GameTheme.cardShadow, radius: 0, x: 0, y: 2)
                        )
                        .overlay(Capsule().strokeBorder(GameTheme.cardStroke.opacity(0.7), lineWidth: 1.5))
                }
                .buttonStyle(.plain)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .padding(.top, 4)
        .frame(maxWidth: 480)
        .animation(.easeInOut(duration: 0.25), value: store.toasts)
        .allowsHitTesting(!store.toasts.isEmpty)
    }
}

#Preview {
    RootView(store: .preview(), settingsStore: .preview(), audio: AudioController())
}
