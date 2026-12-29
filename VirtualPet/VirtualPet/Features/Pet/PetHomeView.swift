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
    @State private var rewards: [FloatingReward] = []
    @State private var stageBounceTrigger = 0
    @State private var interactionSuccessTrigger = 0
    @State private var levelPulse = false
    @State private var cancelRemainingConfirmation = false
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// 素材是否入库在进程内恒定；`GameStore.tick()` 每秒重绘舞台，缓存掉重复的 `UIImage(named:)` 查表
    private static var assetExistsCache: [String: Bool] = [:]

    private var isLocked: Bool {
        isBusy || interaction != nil
    }

    var body: some View {
        ZStack {
            GameBackground()
            if let state = store.state {
                content(state)
            }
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
        .onChange(of: store.state?.growthXp) { oldXp, newXp in
            handleGrowthChange(from: oldXp, to: newXp)
        }
        .onChange(of: store.state?.activeOccupation?.remainingCount ?? 0) { _, newValue in
            if newValue == 0 { cancelRemainingConfirmation = false }
        }
        .gameDialog(cancelRemainingDialog)
        .sensoryFeedback(.impact(weight: .light), trigger: interactionSuccessTrigger)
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
        VStack(spacing: 8) {
            topHUD(state)
            StatsView(stats: state.stats, isSick: state.isSick)
            stage(state)
            Spacer(minLength: 0)
            actionBar(state)
        }
        .padding(.horizontal, 14)
        .padding(.top, 4)
        .padding(.bottom, 6)
        .frame(maxWidth: 600)
        .frame(maxWidth: .infinity)
    }

    // MARK: - 顶部 HUD

    private func topHUD(_ state: GameState) -> some View {
        VStack(spacing: 2) {
            HStack(spacing: 6) {
                Text(state.petName)
                    .font(.game(21, weight: .heavy))
                    .foregroundStyle(GameTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                hudPill(state.displayTitle, foreground: GameTheme.primaryDeep, background: GameTheme.primary.opacity(0.16))
                Spacer(minLength: 6)
                HStack(spacing: 8) {
                    currencyPill(state)
                    settingsButton
                }
            }
            HStack(spacing: 6) {
                hudPill(
                    "\(state.stage.displayName) Lv.\(state.level)",
                    foreground: GameTheme.leafDeep,
                    background: GameTheme.leaf.opacity(0.22)
                )
                .scaleEffect(levelPulse ? 1.14 : 1)
                .animation(reduceMotion ? nil : .spring(duration: 0.3, bounce: 0.45), value: levelPulse)
                GameProgressBar(progress: levelProgress(state), height: 8)
                    .frame(minWidth: 36, maxWidth: 92)
                    .accessibilityLabel("等级进度")
                Text("\(state.growthXp % 100)/100")
                    .font(.game(11, weight: .bold))
                    .foregroundStyle(GameTheme.textSecondary)
                    .monospacedDigit()
                    .fixedSize(horizontal: true, vertical: false)
                    .accessibilityHidden(true)
                Spacer(minLength: 6)
                homeButton(state)
            }
            Text(store.todayTide.displayText)
                .font(.game(11, weight: .bold))
                .foregroundStyle(GameTheme.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func hudPill(_ text: String, foreground: Color, background: Color) -> some View {
        Text(text)
            .font(.game(11, weight: .bold))
            .foregroundStyle(foreground)
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(background, in: Capsule())
    }

    private func currencyPill(_ state: GameState) -> some View {
        HStack(spacing: 4) {
            Image(systemName: "fossil.shell.fill")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(GameTheme.goldDeep)
                .symbolEffect(.bounce, value: state.currency)
            Text("\(state.currency)")
                .font(.game(16, weight: .heavy))
                .foregroundStyle(GameTheme.textPrimary)
                .monospacedDigit()
                .fixedSize(horizontal: true, vertical: false)
                .contentTransition(.numericText(value: Double(state.currency)))
                .animation(reduceMotion ? nil : .spring(duration: 0.35, bounce: 0.4), value: state.currency)
        }
        .padding(.horizontal, 12)
        .frame(minHeight: 36)
        .background(
            Capsule()
                .fill(GameTheme.card)
                .shadow(color: GameTheme.cardShadow, radius: 0, x: 0, y: 2)
        )
        .overlay(Capsule().strokeBorder(GameTheme.cardStroke.opacity(0.6), lineWidth: 1.5))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("贝壳 \(state.currency)")
    }

    private var settingsButton: some View {
        Button {
            store.playUISound(.tap)
            showSettings = true
        } label: {
            Image(systemName: "gearshape.fill")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(GameTheme.textSecondary)
                .frame(width: 36, height: 36)
                .background(
                    Circle()
                        .fill(GameTheme.card)
                        .shadow(color: GameTheme.cardShadow, radius: 0, x: 0, y: 2)
                )
                .overlay(Circle().strokeBorder(GameTheme.cardStroke.opacity(0.6), lineWidth: 1.5))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(GamePressStyle(scale: 0.9))
        .accessibilityLabel("设置")
        .accessibilityHint("打开设置页")
    }

    private func homeButton(_ state: GameState) -> some View {
        Button {
            store.playUISound(.tap)
            showHomeSheet = true
        } label: {
            HStack(spacing: 5) {
                Image(systemName: state.home.symbolName)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(GameTheme.primaryDeep)
                Text("\(state.home.name) Lv.\(state.homeLevel)")
                    .font(.game(12, weight: .bold))
                    .foregroundStyle(GameTheme.textPrimary)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                Image(systemName: "chevron.up.circle.fill")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(GameTheme.primary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(
                Capsule()
                    .fill(GameTheme.card)
                    .shadow(color: GameTheme.cardShadow, radius: 0, x: 0, y: 2)
            )
            .overlay(Capsule().strokeBorder(GameTheme.cardStroke.opacity(0.6), lineWidth: 1.5))
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(GamePressStyle(scale: 0.95))
        .accessibilityLabel("家园 \(state.home.name) Lv.\(state.homeLevel)")
        .accessibilityHint("打开家园升级面板")
    }

    // MARK: - 场景舞台

    private func stage(_ state: GameState) -> some View {
        ZStack {
            Image(decorative: stageImageName(state))
                .resizable()
                .scaledToFill()
                .id(stageImageName(state))
                .transition(.opacity)
            PetStageView(
                loop: loop(for: state),
                action: stageAction,
                stageScale: state.stage.scale,
                bounceTrigger: stageBounceTrigger,
                actionPrefix: { $0.animationPrefix(hasFrames: hasAllFrames) }
            )
                .allowsHitTesting(false)
            if state.activeOccupation == nil {
                decorationsOverlay(state.ownedDecorations)
            }
            if state.activity == .sleeping {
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
                        lowStatBubbleView(bubble)
                    }
                    Spacer()
                }
                .padding(16)
                .allowsHitTesting(false)
            }
            ZStack {
                ForEach(rewards) { reward in
                    FloatingRewardView(reward: reward)
                }
            }
            .allowsHitTesting(false)
        }
        .frame(maxWidth: .infinity)
        .aspectRatio(1, contentMode: .fit)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.3), value: stageImageName(state))
        .mask(sceneFadeMask)
        .mask(sceneFadeMaskHorizontal)
        .overlay(alignment: .top) {
            if state.isSick, !isLocked {
                sicknessBanner(state)
                    .padding(.top, 4)
            }
        }
        .overlay {
            if let interaction {
                CareInteractionOverlay(
                    request: interaction,
                    stageScale: state.stage.scale,
                    onSuccessGesture: { interactionSuccessTrigger += 1 },
                    onSuccess: { complete(interaction) },
                    onCancel: { self.interaction = nil }
                )
            }
        }
    }

    private var sceneFadeMask: some View {
        LinearGradient(
            stops: [
                .init(color: .clear, location: 0),
                .init(color: .black, location: 0.10),
                .init(color: .black, location: 0.86),
                .init(color: .clear, location: 1)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    private var sceneFadeMaskHorizontal: some View {
        LinearGradient(
            stops: [
                .init(color: .clear, location: 0),
                .init(color: .black, location: 0.05),
                .init(color: .black, location: 0.95),
                .init(color: .clear, location: 1)
            ],
            startPoint: .leading,
            endPoint: .trailing
        )
    }

    private func lowStatBubbleView(_ bubble: String) -> some View {
        Text(bubble)
            .font(.game(13, weight: .bold))
            .foregroundStyle(GameTheme.textPrimary)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(
                Capsule()
                    .fill(GameTheme.card)
                    .shadow(color: GameTheme.cardShadow, radius: 0, x: 0, y: 2)
            )
            .overlay(Capsule().strokeBorder(GameTheme.cardStroke.opacity(0.6), lineWidth: 1.5))
    }

    private func sicknessBanner(_ state: GameState) -> some View {
        HStack(spacing: 6) {
            Label("生病", systemImage: "cross.case.fill")
                .font(.game(12, weight: .bold))
                .foregroundStyle(.white)
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(GameTheme.danger, in: Capsule())
            Spacer(minLength: 2)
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
        .padding(.leading, 8)
        .padding(.trailing, 4)
        .background(
            Capsule()
                .fill(GameTheme.card)
                .shadow(color: GameTheme.cardShadow, radius: 0, x: 0, y: 2)
        )
        .overlay(Capsule().strokeBorder(GameTheme.danger.opacity(0.45), lineWidth: 1.5))
        .padding(.horizontal, 10)
    }

    private func bannerButton(_ title: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.game(12, weight: .bold))
        }
        .buttonStyle(GameSecondaryButtonStyle(fontSize: 12))
        .disabled(!enabled)
    }

    private func homeImageName(_ state: GameState) -> String {
        let name = state.home.imageName
        if state.homeLevel > 1 && !assetExists(name) {
            return HomeCatalog.home(level: 1).imageName
        }
        return name
    }

    private func assetExists(_ name: String) -> Bool {
        if let cached = Self.assetExistsCache[name] { return cached }
        let exists = UIImage(named: name) != nil
        Self.assetExistsCache[name] = exists
        return exists
    }

    /// 忙碌时切活动地点场景（素材缺失回退家园场景）；空闲 / 睡眠用家园场景
    private func stageImageName(_ state: GameState) -> String {
        if let sceneName = state.activeOccupation?.sceneName, assetExists(sceneName) {
            return sceneName
        }
        return homeImageName(state)
    }

    /// 忙碌时播放活动专属循环：4 帧 imageset 须全部存在，任一缺失回退待机
    private func hasAllFrames(prefix: String) -> Bool {
        (1...4).allSatisfy { index in
            assetExists(String(format: "%@_%02d", prefix, index))
        }
    }

    private func decorationsOverlay(_ owned: [String]) -> some View {
        let items = ItemCatalog.ownedDecorations(in: owned)
        let hanging = items.filter { $0.category != .standing }
        let standing = items.filter { $0.category == .standing }
        return VStack {
            HStack(spacing: 4) {
                ForEach(hanging) { decorationArt($0) }
                Spacer()
            }
            Spacer()
            HStack(spacing: 4) {
                ForEach(standing) { decorationArt($0) }
                Spacer()
            }
        }
        .padding(12)
        .allowsHitTesting(false)
    }

    private func decorationArt(_ item: DecorationItem) -> some View {
        Image(item.assetName)
            .resizable()
            .scaledToFit()
            .frame(width: 44, height: 44)
            .shadow(color: GameTheme.cardShadow, radius: 2, x: 0, y: 2)
            .accessibilityHidden(true)
    }

    // MARK: - 动作栏

    @ViewBuilder
    private func actionBar(_ state: GameState) -> some View {
        if let occupation = state.activeOccupation {
            GameCard(padding: 12) {
                ActivityProgressView(
                    occupation: occupation,
                    onCancelRemaining: occupation.remainingCount > 0
                        ? { cancelRemainingConfirmation = true }
                        : nil
                )
            }
            .accessibilityElement(children: occupation.remainingCount > 0 ? .contain : .combine)
        } else if state.activity == .sleeping {
            Button {
                let beforeXp = store.state?.growthXp ?? 0
                if store.wake() {
                    let gained = (store.state?.growthXp ?? 0) - beforeXp
                    showReward("成长 +\(gained)", tint: GameTheme.lilac)
                }
            } label: {
                Label("唤醒", systemImage: "sun.max.fill")
            }
            .buttonStyle(GamePrimaryButtonStyle())
            .disabled(!store.canWake || isLocked)
        } else {
            HStack(spacing: 4) {
                actionButton("打招呼", "hand.wave.fill", tint: GameTheme.primary, enabled: store.canGreet && !isLocked) {
                    let before = store.state?.stats
                    let beforeXp = store.state?.growthXp ?? 0
                    if store.greet() {
                        playStage(.hello, duration: 1.5)
                        if let before {
                            showReward(
                                rewardText(before: before, after: store.state?.stats, xpGain: (store.state?.growthXp ?? 0) - beforeXp),
                                tint: GameTheme.primary
                            )
                        }
                    }
                }
                actionButton("喂食", "fork.knife", tint: GameTheme.warning, enabled: store.canFeed && !isLocked) {
                    pickerKind = .food
                }
                actionButton("洗澡", "drop.fill", tint: GameTheme.sky, enabled: store.canBath && !isLocked) {
                    pickerKind = .cleaner
                }
                actionButton("玩耍", "gamecontroller.fill", tint: GameTheme.leaf, enabled: store.canPlay && !isLocked) {
                    pickerKind = .toy
                }
                actionButton("睡觉", "moon.zzz.fill", tint: GameTheme.lilac, enabled: store.canSleep && !isLocked) {
                    _ = store.sleep()
                }
            }
        }
    }

    private func actionButton(
        _ title: String,
        _ symbol: String,
        tint: Color,
        enabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                ZStack {
                    Circle()
                        .fill(enabled ? GameTheme.card : GameTheme.track)
                        .shadow(color: enabled ? GameTheme.cardShadow : .clear, radius: 0, x: 0, y: 3)
                    Circle()
                        .strokeBorder(GameTheme.cardStroke.opacity(enabled ? 0.6 : 0.3), lineWidth: 1.5)
                    Image(systemName: symbol)
                        .font(.system(size: 21, weight: .bold))
                        .foregroundStyle(enabled ? tint : GameTheme.textSecondary.opacity(0.55))
                }
                .frame(width: 54, height: 54)
                Text(title)
                    .font(.game(11, weight: .bold))
                    .foregroundStyle(enabled ? GameTheme.textPrimary : GameTheme.textSecondary.opacity(0.6))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(GamePressStyle(scale: 0.9))
        .disabled(!enabled)
        .accessibilityLabel(title)
    }

    private var cancelRemainingDialog: Binding<GameDialogConfig?> {
        Binding(
            get: {
                guard cancelRemainingConfirmation,
                      let remaining = store.state?.activeOccupation?.remainingCount,
                      remaining > 0 else { return nil }
                return GameDialogConfig(
                    title: "取消剩余 \(remaining) 次？",
                    message: "当前正在进行的 1 次会照常完成",
                    primaryTitle: "确认取消",
                    primaryIsDestructive: true,
                    secondaryTitle: "取消",
                    onPrimary: { _ = store.cancelRemainingActivity() }
                )
            },
            set: { newValue in
                if newValue == nil { cancelRemainingConfirmation = false }
            }
        )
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
        if let occupation = state.activeOccupation,
           hasAllFrames(prefix: "turtle_\(occupation.animationTheme)") {
            return .busy(animationTheme: occupation.animationTheme)
        }
        return state.activity == .sleeping ? .sleep : .idle
    }

    // MARK: - 交互与飘字

    /// 成长值增长触发的阶段 / 等级反馈：阶段提升宠物弹跳，等级提升数字跳动（轻提示 / 音效由 GameEvent toast 承担）
    private func handleGrowthChange(from oldXp: Int?, to newXp: Int?) {
        guard let oldXp, let newXp, newXp > oldXp else { return }
        if GrowthStage.forXp(newXp) > GrowthStage.forXp(oldXp) {
            stageBounceTrigger += 1
        }
        if GameRules.level(forGrowthXp: newXp) > GameRules.level(forGrowthXp: oldXp), !reduceMotion {
            levelPulse = true
            Task {
                try? await Task.sleep(for: .milliseconds(220))
                levelPulse = false
            }
        }
    }

    private func handlePickerDismiss() {
        if let pending = pendingSelection {
            interaction = pending
            pendingSelection = nil
        }
    }

    private func complete(_ request: CareInteractionRequest) {
        interaction = nil
        let before = store.state?.stats
        let beforeXp = store.state?.growthXp ?? 0
        let succeeded: Bool
        let nextAction: StageAction
        switch request.kind {
        case .feed:
            succeeded = store.feed(itemID: request.itemID)
            nextAction = .eat(itemID: request.itemID)
        case .bath:
            succeeded = store.bath(itemID: request.itemID)
            nextAction = .bath
        case .play:
            succeeded = store.play(itemID: request.itemID)
            nextAction = .play(itemID: request.itemID)
        }
        guard succeeded else { return }
        playStage(nextAction, duration: 1.2)
        if let before {
            let tint: Color = switch request.kind {
            case .feed: GameTheme.warning
            case .bath: GameTheme.sky
            case .play: GameTheme.leaf
            }
            showReward(
                rewardText(before: before, after: store.state?.stats, xpGain: (store.state?.growthXp ?? 0) - beforeXp),
                tint: tint
            )
        }
    }

    private func rewardText(before: PetStats, after: PetStats?, xpGain: Int) -> String {
        var parts: [String] = []
        if let after {
            let satiety = Int((after.satiety - before.satiety).rounded())
            if satiety > 0 { parts.append("饱食 +\(satiety)") }
            let cleanliness = Int((after.cleanliness - before.cleanliness).rounded())
            if cleanliness > 0 { parts.append("清洁 +\(cleanliness)") }
            let mood = Int((after.mood - before.mood).rounded())
            if mood > 0 { parts.append("心情 +\(mood)") }
            let energy = Int((after.energy - before.energy).rounded())
            if energy < 0 { parts.append("精力 \(energy)") }
        }
        if xpGain > 0 { parts.append("成长 +\(xpGain)") }
        return parts.joined(separator: " · ")
    }

    private func showReward(_ text: String, tint: Color) {
        guard !text.isEmpty else { return }
        let reward = FloatingReward(text: text, tint: tint)
        rewards.append(reward)
        Task {
            try? await Task.sleep(for: .seconds(1.05))
            rewards.removeAll { $0.id == reward.id }
        }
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

private struct FloatingReward: Identifiable {
    let id = UUID()
    let text: String
    let tint: Color
}

private struct FloatingRewardView: View {
    let reward: FloatingReward
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var lifted = false

    var body: some View {
        Text(reward.text)
            .font(.game(15, weight: .heavy))
            .foregroundStyle(.white)
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(
                Capsule()
                    .fill(reward.tint)
                    .shadow(color: Color.black.opacity(0.18), radius: 0, x: 0, y: 2)
            )
            .overlay(Capsule().strokeBorder(.white.opacity(0.55), lineWidth: 1.5))
            .offset(y: reduceMotion ? 0 : (lifted ? -48 : 8))
            .opacity(lifted ? 0 : 1)
            .onAppear {
                withAnimation(.easeOut(duration: reduceMotion ? 0.5 : 0.95)) {
                    lifted = true
                }
            }
            .accessibilityHidden(true)
    }
}

private struct SleepingBadge: View {
    @State private var risen = false

    var body: some View {
        Text("Zzz")
            .font(.game(18, weight: .heavy))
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
