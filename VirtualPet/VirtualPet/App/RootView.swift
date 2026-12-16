import SwiftUI

struct RootView: View {
    let store: GameStore
    @State private var selectedTab = 0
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
            while !Task.isCancelled {
                store.tick()
                try? await Task.sleep(for: .seconds(1))
            }
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                store.handleForeground()
            } else if newPhase == .background {
                store.handleBackground()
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
            PetHomeView(store: store, selectedTab: $selectedTab)
                .tabItem { Label("宠物", systemImage: "pawprint.fill") }
                .tag(0)
            ShopView(store: store)
                .tabItem { Label("商店", systemImage: "cart.fill") }
                .tag(1)
        }
    }
}

#Preview {
    RootView(store: .preview())
}
