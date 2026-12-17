import SwiftUI

struct ArchiveView: View {
    let store: GameStore
    @State private var segment = 0
    @State private var showBreedConfirm = false
    @State private var showBreedNaming = false
    @State private var breedPreviousName = ""

    private let segments = [
        GameSegment(id: 0, title: "图鉴"),
        GameSegment(id: 1, title: "称号"),
        GameSegment(id: 2, title: "成就"),
        GameSegment(id: 3, title: "回忆录"),
        GameSegment(id: 4, title: "世代")
    ]

    var body: some View {
        ZStack {
            GameBackground()
            if let state = store.state {
                content(state)
            }
        }
        .gameDialog(breedDialog)
        .fullScreenCover(isPresented: $showBreedNaming) {
            GenerationNamingView(store: store, previousName: breedPreviousName)
        }
    }

    private var breedDialog: Binding<GameDialogConfig?> {
        Binding(
            get: {
                guard showBreedConfirm else { return nil }
                return GameDialogConfig(
                    title: "确认生蛋？",
                    message: "保留：贝壳、背包、家园等级、装饰品、图鉴、段位徽章、成就、称号、回忆录、世代历史\n"
                        + "重置：饱食、清洁、心情、精力、健康、成长值、学历；属性继承上一代 10%\n"
                        + "取名确认前可取消，不丢进度",
                    primaryTitle: "继续",
                    secondaryTitle: "取消",
                    onPrimary: {
                        breedPreviousName = store.state?.petName ?? ""
                        showBreedNaming = true
                    }
                )
            },
            set: { newValue in
                if newValue == nil { showBreedConfirm = false }
            }
        )
    }

    private func content(_ state: GameState) -> some View {
        VStack(spacing: 0) {
            GamePageHeader(title: "档案")
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    if store.canBreed {
                        breedButton
                    }
                    GameSegmentedBar(segments: segments, selected: $segment)
                    switch segment {
                    case 0:
                        codexContent(state)
                    case 1:
                        titleContent(state)
                    case 2:
                        achievementContent(state)
                    case 3:
                        memoirContent(state)
                    default:
                        generationContent(state)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 24)
                .frame(maxWidth: 700)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
        }
    }

    private var breedButton: some View {
        Button {
            store.playUISound(.tap)
            showBreedConfirm = true
        } label: {
            Label("生蛋", systemImage: "sparkles")
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(GamePrimaryButtonStyle(tint: GameTheme.lilac, tintDeep: GameTheme.lilacDeep))
    }

    // MARK: - 图鉴

    @ViewBuilder
    private func codexContent(_ state: GameState) -> some View {
        ForEach(CodexSection.allCases, id: \.self) { section in
            codexBlock(section, state: state)
        }
    }

    @ViewBuilder
    private func codexBlock(_ section: CodexSection, state: GameState) -> some View {
        let progress = GameRules.codexProgress(section, state: state)
        let lit = Set(GameRules.codexLitIDs(for: section, state: state))
        let columns = [GridItem(.adaptive(minimum: 76), spacing: 8)]
        GameSectionTitle(title: section.displayName, trailing: "\(progress.lit)/\(progress.total)")
            .padding(.top, 4)
        LazyVGrid(columns: columns, spacing: 8) {
            switch section {
            case .foods:
                ForEach(ItemCatalog.foods) { item in
                    codexTile(symbol: "fork.knife", name: item.name, lit: lit.contains(item.id))
                }
            case .jobs:
                ForEach(JobCatalog.jobs) { job in
                    codexTile(symbol: job.symbolName, name: job.name, lit: lit.contains(job.id))
                }
            case .adventure:
                ForEach(AdventureCatalog.locations) { location in
                    codexTile(symbol: location.symbolName, name: location.name, lit: lit.contains(location.id))
                }
                ForEach(AdventureCatalog.souvenirs) { souvenir in
                    codexTile(symbol: souvenir.symbolName, name: souvenir.name, lit: lit.contains(souvenir.id))
                }
            case .medals:
                ForEach(LeagueEvent.allCases) { event in
                    ForEach(LeagueTier.allCases) { tier in
                        let medalID = LeagueCatalog.medalID(event: event, tier: tier)
                        codexTile(
                            symbol: event.symbolName,
                            name: LeagueCatalog.medalName(medalID),
                            lit: lit.contains(medalID)
                        )
                    }
                }
            }
        }
        Text("完成奖励：\(section.rewardText)")
            .font(.gameCaption)
            .foregroundStyle(GameTheme.textSecondary)
            .padding(.horizontal, 4)
    }

    private func codexTile(symbol: String, name: String, lit: Bool) -> some View {
        VStack(spacing: 4) {
            ZStack {
                Circle()
                    .fill(lit ? GameTheme.primary.opacity(0.18) : GameTheme.track.opacity(0.7))
                Image(systemName: symbol)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(lit ? GameTheme.primaryDeep : GameTheme.textSecondary.opacity(0.55))
            }
            .frame(width: 36, height: 36)
            .overlay(alignment: .bottomTrailing) {
                if lit {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(GameTheme.leaf)
                        .background(GameTheme.card, in: Circle())
                        .offset(x: 2, y: 2)
                }
            }
            Text(name)
                .font(.game(11, weight: .bold))
                .foregroundStyle(lit ? GameTheme.textPrimary : GameTheme.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .padding(.horizontal, 4)
        .background(GameTheme.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(GameTheme.cardStroke.opacity(0.45), lineWidth: 1.2)
        )
        .opacity(lit ? 1 : 0.8)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lit ? "\(name)，已点亮" : "\(name)，未点亮")
    }

    // MARK: - 称号

    @ViewBuilder
    private func titleContent(_ state: GameState) -> some View {
        let unlockedCount = TitleCatalog.titles.filter { state.unlockedTitles.contains($0.id) }.count
        GameSectionTitle(title: "称号", trailing: "\(unlockedCount)/\(TitleCatalog.titles.count)")
        ForEach(TitleCatalog.titles) { title in
            titleCard(title, state: state)
        }
    }

    private func titleCard(_ title: TitleDefinition, state: GameState) -> some View {
        let unlocked = state.unlockedTitles.contains(title.id)
        return GameCard(padding: 12) {
            HStack(spacing: 10) {
                GameIconBadge(
                    symbol: title.symbolName,
                    tint: unlocked ? GameTheme.primary : GameTheme.textSecondary.opacity(0.7)
                )
                VStack(alignment: .leading, spacing: 2) {
                    Text(title.name)
                        .font(.game(15, weight: .bold))
                        .foregroundStyle(unlocked ? GameTheme.textPrimary : GameTheme.textSecondary)
                    Text(title.conditionText)
                        .font(.gameCaption)
                        .foregroundStyle(GameTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 4)
                titleAccessory(title, state: state)
            }
        }
    }

    @ViewBuilder
    private func titleAccessory(_ title: TitleDefinition, state: GameState) -> some View {
        let unlocked = state.unlockedTitles.contains(title.id)
        let equipped = state.equippedTitle == title.id
        if equipped {
            VStack(alignment: .trailing, spacing: 6) {
                statusPill("佩戴中", foreground: GameTheme.leafDeep, background: GameTheme.leaf.opacity(0.2))
                Button("卸下") {
                    _ = store.equipTitle(id: nil)
                }
                .buttonStyle(GameSecondaryButtonStyle(fontSize: 12))
            }
        } else if unlocked {
            Button("佩戴") {
                _ = store.equipTitle(id: title.id)
            }
            .buttonStyle(GamePrimaryButtonStyle(fontSize: 13))
        } else {
            statusPill("未获得", foreground: GameTheme.textSecondary, background: GameTheme.track.opacity(0.7))
        }
    }

    private func statusPill(_ text: String, foreground: Color, background: Color) -> some View {
        Text(text)
            .font(.game(11, weight: .bold))
            .foregroundStyle(foreground)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(background, in: Capsule())
    }

    // MARK: - 成就

    @ViewBuilder
    private func achievementContent(_ state: GameState) -> some View {
        let achievedCount = AchievementCatalog.achievements.filter { state.achievements.contains($0.id) }.count
        GameSectionTitle(title: "成就", trailing: "\(achievedCount)/\(AchievementCatalog.achievements.count)")
        ForEach(AchievementCatalog.achievements) { achievement in
            achievementCard(achievement, achieved: state.achievements.contains(achievement.id))
        }
    }

    private func achievementCard(_ achievement: AchievementDefinition, achieved: Bool) -> some View {
        GameCard(padding: 12) {
            HStack(spacing: 10) {
                GameIconBadge(
                    symbol: achievement.symbolName,
                    tint: achieved ? GameTheme.goldDeep : GameTheme.textSecondary.opacity(0.7)
                )
                VStack(alignment: .leading, spacing: 2) {
                    Text(achievement.name)
                        .font(.game(15, weight: .bold))
                        .foregroundStyle(achieved ? GameTheme.textPrimary : GameTheme.textSecondary)
                    Text(achievement.detail)
                        .font(.gameCaption)
                        .foregroundStyle(GameTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 4)
                Image(systemName: achieved ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(achieved ? GameTheme.goldDeep : GameTheme.textSecondary.opacity(0.4))
            }
        }
        .opacity(achieved ? 1 : 0.85)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(achieved ? "\(achievement.name)，已达成" : "\(achievement.name)，未达成")
    }

    // MARK: - 回忆录

    @ViewBuilder
    private func memoirContent(_ state: GameState) -> some View {
        let entries = state.memoir.sorted { $0.date > $1.date }
        GameSectionTitle(title: "回忆录", trailing: "\(entries.count)")
        if entries.isEmpty {
            GameCard(padding: 20) {
                Text("暂无记录")
                    .font(.gameBody)
                    .foregroundStyle(GameTheme.textSecondary)
                    .frame(maxWidth: .infinity)
            }
        } else {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                    timelineRow(
                        text: GameRules.memoirLine(for: entry, state: state),
                        isLast: index == entries.count - 1
                    )
                }
            }
        }
    }

    private func timelineRow(text: String, isLast: Bool) -> some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(spacing: 0) {
                Circle()
                    .fill(GameTheme.primary)
                    .frame(width: 10, height: 10)
                    .padding(.top, 6)
                if !isLast {
                    Rectangle()
                        .fill(GameTheme.cardStroke.opacity(0.5))
                        .frame(width: 2)
                        .frame(maxHeight: .infinity)
                }
            }
            .frame(width: 12)
            GameCard(padding: 12) {
                Text(text)
                    .font(.gameBody)
                    .foregroundStyle(GameTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.bottom, isLast ? 0 : 8)
        }
    }

    // MARK: - 世代

    @ViewBuilder
    private func generationContent(_ state: GameState) -> some View {
        GameSectionTitle(title: "当前")
        GameCard(padding: 12) {
            HStack(spacing: 10) {
                GameIconBadge(symbol: "tortoise.fill", tint: GameTheme.leaf)
                VStack(alignment: .leading, spacing: 2) {
                    Text("第 \(state.generation) 代　\(state.petName)")
                        .font(.game(15, weight: .bold))
                        .foregroundStyle(GameTheme.textPrimary)
                    Text("\(state.stage.displayName) Lv.\(state.level)")
                        .font(.gameCaption)
                        .foregroundStyle(GameTheme.textSecondary)
                }
                Spacer(minLength: 0)
            }
        }
        GameSectionTitle(title: "历代")
            .padding(.top, 4)
        if state.lineage.isEmpty {
            GameCard(padding: 20) {
                Text("暂无历代记录")
                    .font(.gameBody)
                    .foregroundStyle(GameTheme.textSecondary)
                    .frame(maxWidth: .infinity)
            }
        } else {
            ForEach(state.lineage, id: \.generation) { record in
                lineageCard(record)
            }
        }
    }

    private func lineageCard(_ record: LineageRecord) -> some View {
        GameCard(padding: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("第 \(record.generation) 代　\(record.name)")
                    .font(.game(15, weight: .bold))
                    .foregroundStyle(GameTheme.textPrimary)
                Text(
                    "\(record.startedAt.formatted(date: .numeric, time: .omitted))"
                        + " – \(record.retiredAt.formatted(date: .numeric, time: .omitted))"
                )
                .font(.gameCaption)
                .foregroundStyle(GameTheme.textSecondary)
                Text("\(record.finalStage.displayName) Lv.\(record.finalLevel)")
                    .font(.gameCaptionBold)
                    .foregroundStyle(GameTheme.leafDeep)
            }
        }
    }
}

#Preview {
    ArchiveView(store: .preview())
}
