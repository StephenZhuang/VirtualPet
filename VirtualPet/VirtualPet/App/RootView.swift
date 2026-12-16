import SwiftUI

struct RootView: View {
    let store: GameStore
    let settingsStore: SettingsStore
    let audio: AudioController
    @State private var selectedTab: AppTab = .pet
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            if store.isBlocked {
                Text("存档版本过高，无法读取")
                    .font(.headline)
                    .padding()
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
        .alert(
            "提示",
            isPresented: Binding(
                get: { store.notice != nil },
                set: { if !$0 { store.clearNotice() } }
            )
        ) {
            Button("好", role: .cancel) { store.clearNotice() }
        } message: {
            Text(store.notice ?? "")
        }
    }

    private var mainTabs: some View {
        TabView(selection: $selectedTab) {
            PetHomeView(
                store: store,
                settingsStore: settingsStore,
                audio: audio,
                selectedTab: $selectedTab
            )
            .tabItem { Label("宠物", systemImage: "pawprint.fill") }
            .tag(AppTab.pet)
            GrowthView(store: store)
                .tabItem { Label("成长", systemImage: "chart.line.uptrend.xyaxis") }
                .tag(AppTab.growth)
            ShopView(store: store)
                .tabItem { Label("商店", systemImage: "cart.fill") }
                .tag(AppTab.shop)
            TasksView(store: store)
                .tabItem { Label("任务", systemImage: "checklist") }
                .tag(AppTab.tasks)
            ArchiveView(store: store)
                .tabItem { Label("档案", systemImage: "book.closed.fill") }
                .tag(AppTab.archive)
        }
        .overlay(alignment: .top) {
            ToastOverlay(store: store)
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
                        .font(.subheadline.weight(.medium))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(.regularMaterial, in: Capsule())
                        .shadow(color: .black.opacity(0.15), radius: 4, y: 2)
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
