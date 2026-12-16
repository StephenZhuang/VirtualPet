import SwiftUI
import UIKit

struct PetHomeView: View {
    let store: GameStore
    let settingsStore: SettingsStore
    let audio: AudioController
    @Binding var selectedTab: AppTab

    @State private var pickerKind: ItemPickerKind?
    @State private var pendingSelection: CareInteractionRequest?
    @State private var interaction: CareInteractionRequest?
    @State private var stageAction: StageAction?
    @State private var isBusy = false
    @State private var showHomeSheet = false
    @State private var showSettings = false
    @Environment(\.verticalSizeClass) private var verticalSizeClass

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
                    selectedTab = .shop
                }
            )
        }
        .sheet(isPresented: $showHomeSheet) {
            HomeUpgradeSheet(store: store)
        }
        .sheet(isPresented: $showSettings) {
            SettingsView(store: store, settingsStore: settingsStore, audio: audio)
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
        if verticalSizeClass == .compact {
            ScrollView {
                mainColumn(state)
            }
        } else {
            mainColumn(state)
        }
    }

    private func mainColumn(_ state: GameState) -> some View {
        VStack(spacing: 10) {
            header(state)
            StatsView(stats: state.stats, isSick: state.isSick)
            if state.isSick {
                sicknessBanner(state)
            }
            stage(state)
            Spacer(minLength: 0)
            actionBar(state)
        }
        .padding()
        .frame(maxWidth: 720)
        .frame(maxWidth: .infinity)
    }

    private func header(_ state: GameState) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(state.petName)
                    .font(.title2.bold())
                    .lineLimit(1)
                Text("\(state.stage.displayName) Lv.\(state.level)")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer(minLength: 8)
                Label("\(state.currency)", systemImage: "shell.fill")
                    .font(.headline)
            }
            HStack(spacing: 10) {
                ProgressView(value: levelProgress(state))
                    .accessibilityLabel("等级进度")
                Text("\(state.growthXp % 100)/100")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                Text(state.displayTitle)
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(.quaternary, in: Capsule())
            }
            HStack {
                Button {
                    showHomeSheet = true
                } label: {
                    Label("\(state.home.name) Lv.\(state.homeLevel)", systemImage: state.home.symbolName)
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(.quaternary))
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("家园 \(state.home.name) Lv.\(state.homeLevel)")
                .accessibilityHint("打开家园升级面板")
                Spacer()
                Button {
                    store.playUISound(.tap)
                    showSettings = true
                } label: {
                    Image(systemName: "gearshape.fill")
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("设置")
                .accessibilityHint("打开设置页")
            }
            .frame(height: 44)
        }
    }

    private func sicknessBanner(_ state: GameState) -> some View {
        HStack(spacing: 8) {
            Label("生病", systemImage: "cross.case.fill")
                .font(.caption.bold())
                .foregroundStyle(.white)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Capsule().fill(.red))
            Spacer(minLength: 4)
            bannerButton("吃药", enabled: store.canTakeMedicine) {
                _ = store.takeMedicine()
            }
            bannerButton("去医院", enabled: store.canHospital) {
                _ = store.goHospital()
            }
            if state.currency < ItemCatalog.aidCurrencyThreshold {
                bannerButton("求助", enabled: store.canRequestAid) {
                    _ = store.requestAid()
                }
            }
        }
        .padding(.leading, 10)
        .padding(.trailing, 4)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 12))
    }

    private func bannerButton(_ title: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 6)
                .frame(minHeight: 44)
        }
        .buttonStyle(.bordered)
        .disabled(!enabled)
    }

    private func stage(_ state: GameState) -> some View {
        ZStack {
            Image(homeImageName(state))
                .resizable()
                .scaledToFill()
            PetStageView(loop: loop(for: state), action: stageAction, stageScale: state.stage.scale)
                .allowsHitTesting(false)
            decorationsOverlay(state.ownedDecorations)
            if let occupation = state.activeOccupation {
                busyOverlay(occupation)
            } else if state.activity == .sleeping {
                VStack {
                    HStack {
                        Spacer()
                        SleepingBadge()
                    }
                    Spacer()
                }
                .padding(14)
            } else if state.activity == .idle, !isLocked, !state.isSick, let bubble = lowStatBubble(state) {
                VStack {
                    HStack {
                        Spacer()
                        Text(bubble)
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(.regularMaterial, in: Capsule())
                    }
                    Spacer()
                }
                .padding(12)
                .allowsHitTesting(false)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 260)
        .clipShape(RoundedRectangle(cornerRadius: 20))
    }

    private func homeImageName(_ state: GameState) -> String {
        let name = state.home.imageName
        if state.homeLevel > 1 && UIImage(named: name) == nil {
            return HomeCatalog.home(level: 1).imageName
        }
        return name
    }

    private func busyOverlay(_ occupation: ActiveOccupation) -> some View {
        ZStack {
            Color.black.opacity(0.45)
            VStack(spacing: 6) {
                Image(systemName: occupation.symbolName)
                    .font(.title2)
                Text(occupation.title)
                    .font(.headline)
                CountdownText(endAt: occupation.endAt, font: .title3.monospacedDigit(), color: .white)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background(.black.opacity(0.35), in: RoundedRectangle(cornerRadius: 16))
        }
        .allowsHitTesting(false)
        .accessibilityElement(children: .combine)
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
        if let occupation = state.activeOccupation {
            ActivityProgressView(occupation: occupation)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 14))
                .frame(minHeight: 56)
                .accessibilityElement(children: .combine)
        } else if state.activity == .sleeping {
            Button("唤醒") {
                _ = store.wake()
            }
            .buttonStyle(.borderedProminent)
            .disabled(!store.canWake || isLocked)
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

    private func levelProgress(_ state: GameState) -> Double {
        Double(state.growthXp % 100) / 100
    }

    private func lowStatBubble(_ state: GameState) -> String? {
        let candidates: [(value: Double, text: String)] = [
            (state.stats.satiety, "肚子饿了"),
            (state.stats.cleanliness, "想洗澡"),
            (state.stats.mood, "想玩"),
            (state.stats.energy, "困了")
        ]
        guard let lowest = candidates.min(by: { $0.value < $1.value }), lowest.value < 50 else { return nil }
        return lowest.text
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

private struct SleepingBadge: View {
    @State private var risen = false

    var body: some View {
        Text("Zzz")
            .font(.title3.bold())
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.4), radius: 2)
            .offset(x: risen ? 6 : -2, y: risen ? -10 : 4)
            .opacity(risen ? 0.95 : 0.55)
            .animation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true), value: risen)
            .onAppear { risen = true }
            .accessibilityHidden(true)
    }
}

#Preview {
    PetHomeView(
        store: .preview(),
        settingsStore: .preview(),
        audio: AudioController(),
        selectedTab: .constant(.pet)
    )
}
