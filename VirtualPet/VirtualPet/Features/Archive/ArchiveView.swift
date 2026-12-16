import SwiftUI

struct ArchiveView: View {
    let store: GameStore
    @State private var segment = 0
    @State private var showBreedConfirm = false
    @State private var showBreedNaming = false
    @State private var breedPreviousName = ""

    var body: some View {
        NavigationStack {
            Group {
                if let state = store.state {
                    content(state)
                } else {
                    Color.clear
                }
            }
            .navigationTitle("档案")
        }
        .alert("确认生蛋？", isPresented: $showBreedConfirm) {
            Button("继续") {
                breedPreviousName = store.state?.petName ?? ""
                showBreedNaming = true
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text(
                "保留：贝壳、背包、家园等级、装饰品、图鉴、段位徽章、成就、称号、回忆录、世代历史\n"
                    + "重置：饱食、清洁、心情、精力、健康、成长值、学历；属性继承上一代 10%\n"
                    + "取名确认前可取消，不丢进度"
            )
        }
        .fullScreenCover(isPresented: $showBreedNaming) {
            GenerationNamingView(store: store, previousName: breedPreviousName)
        }
    }

    private func content(_ state: GameState) -> some View {
        VStack(spacing: 0) {
            if store.canBreed {
                Button {
                    showBreedConfirm = true
                } label: {
                    Label("生蛋", systemImage: "sparkles")
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.borderedProminent)
                .padding(.horizontal)
                .padding(.bottom, 8)
            }
            Picker("", selection: $segment) {
                Text("图鉴").tag(0)
                Text("称号").tag(1)
                Text("成就").tag(2)
                Text("回忆录").tag(3)
                Text("世代").tag(4)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)
            .padding(.bottom, 8)
            switch segment {
            case 0:
                codexList(state)
            case 1:
                titleList(state)
            case 2:
                achievementList(state)
            case 3:
                memoirList(state)
            default:
                generationList(state)
            }
        }
    }

    // MARK: - 图鉴

    private func codexList(_ state: GameState) -> some View {
        List {
            ForEach(CodexSection.allCases, id: \.self) { section in
                codexSection(section, state: state)
            }
        }
    }

    @ViewBuilder
    private func codexSection(_ section: CodexSection, state: GameState) -> some View {
        let progress = GameRules.codexProgress(section, state: state)
        let lit = Set(GameRules.codexLitIDs(for: section, state: state))
        Section {
            switch section {
            case .foods:
                ForEach(ItemCatalog.foods) { item in
                    codexRow(symbol: "fork.knife", name: item.name, lit: lit.contains(item.id))
                }
            case .jobs:
                ForEach(JobCatalog.jobs) { job in
                    codexRow(symbol: job.symbolName, name: job.name, lit: lit.contains(job.id))
                }
            case .adventure:
                ForEach(AdventureCatalog.locations) { location in
                    codexRow(symbol: location.symbolName, name: location.name, lit: lit.contains(location.id))
                }
                ForEach(AdventureCatalog.souvenirs) { souvenir in
                    codexRow(symbol: souvenir.symbolName, name: souvenir.name, lit: lit.contains(souvenir.id))
                }
            case .medals:
                ForEach(LeagueEvent.allCases) { event in
                    ForEach(LeagueTier.allCases) { tier in
                        codexRow(
                            symbol: event.symbolName,
                            name: LeagueCatalog.medalName(LeagueCatalog.medalID(event: event, tier: tier)),
                            lit: lit.contains(LeagueCatalog.medalID(event: event, tier: tier))
                        )
                    }
                }
            }
        } header: {
            HStack {
                Text(section.displayName)
                Spacer()
                Text("\(progress.lit)/\(progress.total)")
                    .monospacedDigit()
            }
        } footer: {
            Text("完成奖励：\(section.rewardText)")
        }
    }

    private func codexRow(symbol: String, name: String, lit: Bool) -> some View {
        HStack(spacing: 10) {
            Image(systemName: symbol)
                .frame(width: 24)
                .foregroundStyle(lit ? Color.accentColor : Color.secondary)
            Text(name)
                .foregroundStyle(lit ? Color.primary : Color.secondary)
            Spacer()
            Image(systemName: lit ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(lit ? Color.green : Color.secondary.opacity(0.5))
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(lit ? "\(name)，已点亮" : "\(name)，未点亮")
    }

    // MARK: - 称号

    private func titleList(_ state: GameState) -> some View {
        let unlockedCount = TitleCatalog.titles.filter { state.unlockedTitles.contains($0.id) }.count
        return List {
            Section {
                ForEach(TitleCatalog.titles) { title in
                    titleRow(title, state: state)
                }
            } header: {
                HStack {
                    Text("称号")
                    Spacer()
                    Text("\(unlockedCount)/\(TitleCatalog.titles.count)")
                        .monospacedDigit()
                }
            }
        }
    }

    private func titleRow(_ title: TitleDefinition, state: GameState) -> some View {
        let unlocked = state.unlockedTitles.contains(title.id)
        let equipped = state.equippedTitle == title.id
        return HStack(spacing: 10) {
            Image(systemName: title.symbolName)
                .font(.title3)
                .frame(width: 28)
                .foregroundStyle(unlocked ? Color.accentColor : Color.secondary)
            VStack(alignment: .leading, spacing: 2) {
                Text(title.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(unlocked ? Color.primary : Color.secondary)
                Text(title.conditionText)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 4)
            if equipped {
                Button("卸下") {
                    _ = store.equipTitle(id: nil)
                }
                .buttonStyle(.bordered)
            } else if unlocked {
                Button("佩戴") {
                    _ = store.equipTitle(id: title.id)
                }
                .buttonStyle(.borderedProminent)
            } else {
                Text("未获得")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - 成就

    private func achievementList(_ state: GameState) -> some View {
        let achievedCount = AchievementCatalog.achievements.filter { state.achievements.contains($0.id) }.count
        return List {
            Section {
                ForEach(AchievementCatalog.achievements) { achievement in
                    achievementRow(achievement, achieved: state.achievements.contains(achievement.id))
                }
            } header: {
                HStack {
                    Text("成就")
                    Spacer()
                    Text("\(achievedCount)/\(AchievementCatalog.achievements.count)")
                        .monospacedDigit()
                }
            }
        }
    }

    private func achievementRow(_ achievement: AchievementDefinition, achieved: Bool) -> some View {
        HStack(spacing: 10) {
            Image(systemName: achievement.symbolName)
                .font(.title3)
                .frame(width: 28)
                .foregroundStyle(achieved ? Color.accentColor : Color.secondary)
            VStack(alignment: .leading, spacing: 2) {
                Text(achievement.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(achieved ? Color.primary : Color.secondary)
                Text(achievement.detail)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Image(systemName: achieved ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(achieved ? Color.green : Color.secondary.opacity(0.5))
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(achieved ? "\(achievement.name)，已达成" : "\(achievement.name)，未达成")
    }

    // MARK: - 回忆录

    private func memoirList(_ state: GameState) -> some View {
        let entries = state.memoir.sorted { $0.date > $1.date }
        return List {
            if entries.isEmpty {
                Text("暂无记录")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(entries) { entry in
                    Text(GameRules.memoirLine(for: entry, state: state))
                        .font(.subheadline)
                }
            }
        }
    }

    // MARK: - 世代

    private func generationList(_ state: GameState) -> some View {
        List {
            Section("当前") {
                HStack(spacing: 10) {
                    Image(systemName: "tortoise.fill")
                        .font(.title3)
                        .frame(width: 28)
                        .foregroundStyle(.tint)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("第 \(state.generation) 代　\(state.petName)")
                            .font(.subheadline.weight(.semibold))
                        Text("\(state.stage.displayName) Lv.\(state.level)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            Section("历代") {
                if state.lineage.isEmpty {
                    Text("暂无历代记录")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(state.lineage, id: \.generation) { record in
                        lineageRow(record)
                    }
                }
            }
        }
    }

    private func lineageRow(_ record: LineageRecord) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("第 \(record.generation) 代　\(record.name)")
                .font(.subheadline.weight(.semibold))
            Text(
                "\(record.startedAt.formatted(date: .numeric, time: .omitted))"
                    + " – \(record.retiredAt.formatted(date: .numeric, time: .omitted))"
            )
            .font(.caption2)
            .foregroundStyle(.secondary)
            Text("\(record.finalStage.displayName) Lv.\(record.finalLevel)")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }
}

#Preview {
    ArchiveView(store: .preview())
}
