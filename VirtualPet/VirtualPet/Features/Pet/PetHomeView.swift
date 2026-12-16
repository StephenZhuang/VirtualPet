import SwiftUI

struct PetHomeView: View {
    let store: GameStore
    @Binding var selectedTab: Int

    @State private var pickerKind: ItemPickerKind?
    @State private var pendingSelection: CareInteractionRequest?
    @State private var interaction: CareInteractionRequest?
    @State private var stageAction: StageAction?
    @State private var isBusy = false

    private var isLocked: Bool {
        isBusy || interaction != nil
    }

    var body: some View {
        NavigationStack {
            Group {
                if let state = store.state {
                    content(state)
                } else {
                    Color.clear
                }
            }
            .toolbar(.hidden, for: .navigationBar)
        }
        .sheet(item: $pickerKind, onDismiss: handlePickerDismiss) { kind in
            ItemPickerSheet(
                kind: kind,
                store: store,
                onSelect: { itemID in
                    pendingSelection = CareInteractionRequest(kind: kind.interactionKind, itemID: itemID)
                    pickerKind = nil
                },
                onGoShop: {
                    pendingSelection = nil
                    pickerKind = nil
                    selectedTab = 1
                }
            )
        }
        .overlay {
            if let interaction {
                CareInteractionOverlay(
                    kind: interaction.kind,
                    onSuccess: { complete(interaction) },
                    onCancel: { self.interaction = nil }
                )
            }
        }
    }

    @ViewBuilder
    private func content(_ state: GameState) -> some View {
        VStack(spacing: 12) {
            header(state)
            StatsView(stats: state.stats)
            stage(state)
            Spacer(minLength: 0)
            actionBar(state)
        }
        .padding()
    }

    private func header(_ state: GameState) -> some View {
        HStack(spacing: 12) {
            Text(state.petName)
                .font(.title2.bold())
            Spacer()
            Label("\(state.currency)", systemImage: "shell.fill")
            Text("纸箱小窝 Lv.1")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func stage(_ state: GameState) -> some View {
        ZStack {
            Image("home_lv1_cardboard")
                .resizable()
                .scaledToFill()
            PetStageView(loop: loop(for: state), action: stageAction)
                .allowsHitTesting(false)
            decorationsOverlay(state.ownedDecorations)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 260)
        .clipShape(RoundedRectangle(cornerRadius: 20))
    }

    private func decorationsOverlay(_ owned: [String]) -> some View {
        let items = ItemCatalog.ownedDecorations(in: owned)
        let hanging = items.filter { $0.categoryName != "摆件" }
        let standing = items.filter { $0.categoryName == "摆件" }
        return VStack {
            HStack {
                ForEach(hanging) { item in
                    Image(systemName: item.symbolName)
                        .font(.title3)
                        .foregroundStyle(.white)
                        .padding(4)
                        .background(.black.opacity(0.25), in: Circle())
                }
                Spacer()
            }
            Spacer()
            HStack {
                ForEach(standing) { item in
                    Image(systemName: item.symbolName)
                        .font(.title3)
                        .foregroundStyle(.white)
                        .padding(4)
                        .background(.black.opacity(0.25), in: Circle())
                }
                Spacer()
            }
        }
        .padding(12)
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private func actionBar(_ state: GameState) -> some View {
        if state.activity == .sleeping {
            Button("唤醒") {
                _ = store.wake()
            }
            .buttonStyle(.borderedProminent)
            .frame(minWidth: 44, minHeight: 44)
        } else {
            HStack(spacing: 6) {
                actionButton("打招呼", "hand.wave.fill", enabled: store.canGreet && !isLocked) {
                    if store.greet() {
                        playStage(.hello, duration: 1.5)
                    }
                }
                actionButton("喂食", "fork.knife", enabled: store.canFeed && !isLocked) {
                    pickerKind = .food
                }
                actionButton("洗澡", "drop.fill", enabled: store.canBath && !isLocked) {
                    pickerKind = .cleaner
                }
                actionButton("玩耍", "gamecontroller.fill", enabled: store.canPlay && !isLocked) {
                    pickerKind = .toy
                }
                actionButton("睡觉", "moon.zzz.fill", enabled: store.canSleep && !isLocked) {
                    _ = store.sleep()
                }
            }
        }
    }

    private func actionButton(
        _ title: String,
        _ symbol: String,
        enabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: symbol)
                Text(title)
                    .font(.caption2)
            }
            .frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(.bordered)
        .disabled(!enabled)
    }

    private func loop(for state: GameState) -> StageLoop {
        state.activity == .sleeping ? .sleep : .idle
    }

    private func handlePickerDismiss() {
        if let pending = pendingSelection {
            interaction = pending
            pendingSelection = nil
        }
    }

    private func complete(_ request: CareInteractionRequest) {
        interaction = nil
        let succeeded: Bool
        let nextAction: StageAction
        switch request.kind {
        case .feed:
            succeeded = store.feed(itemID: request.itemID)
            nextAction = .eat
        case .bath:
            succeeded = store.bath(itemID: request.itemID)
            nextAction = .bath
        case .play:
            succeeded = store.play(itemID: request.itemID)
            nextAction = .play
        }
        guard succeeded else { return }
        playStage(nextAction, duration: 1.2)
    }

    private func playStage(_ action: StageAction, duration: Double) {
        isBusy = true
        stageAction = action
        Task {
            try? await Task.sleep(for: .seconds(duration))
            stageAction = nil
            isBusy = false
        }
    }
}

private struct StatsView: View {
    let stats: PetStats

    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
            statRow("饱食", "fork.knife", stats.satiety)
            statRow("清洁", "drop.fill", stats.cleanliness)
            statRow("心情", "face.smiling", stats.mood)
            statRow("精力", "bolt.fill", stats.energy)
        }
    }

    private func statRow(_ title: String, _ symbol: String, _ value: Double) -> some View {
        HStack(spacing: 6) {
            Image(systemName: symbol)
                .frame(width: 18)
            Text(title)
                .font(.caption)
            ProgressView(value: value, total: 100)
            Text("\(Int(value.rounded()))")
                .font(.caption.monospacedDigit())
                .frame(minWidth: 26, alignment: .trailing)
        }
    }
}

#Preview {
    PetHomeView(store: .preview(), selectedTab: .constant(0))
}
