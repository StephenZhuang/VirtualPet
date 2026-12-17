import SwiftUI

struct SettingsView: View {
    let store: GameStore
    let settingsStore: SettingsStore
    let audio: AudioController
    @Environment(\.dismiss) private var dismiss
    @State private var showResetConfirm = false

    private var appName: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
            ?? Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String
            ?? "VirtualPet"
    }

    private var versionText: String {
        let short = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "-"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "-"
        return "\(short) (\(build))"
    }

    var body: some View {
        ZStack {
            GameBackground()
            VStack(spacing: 0) {
                header
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        audioCard
                        saveCard
                        aboutCard
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 4)
                    .padding(.bottom, 24)
                }
                .scrollIndicators(.hidden)
            }
        }
        .gameDialog(resetDialog)
    }

    private var header: some View {
        HStack {
            Text("设置")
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

    private var audioCard: some View {
        GameCard(padding: 12) {
            VStack(spacing: 4) {
                Toggle("音效", isOn: Binding(
                    get: { settingsStore.settings.soundEnabled },
                    set: { value in
                        settingsStore.setSoundEnabled(value)
                        audio.applySettings(settingsStore.settings)
                        if value { audio.play(.tap) }
                    }
                ))
                .font(.gameBold)
                .foregroundStyle(GameTheme.textPrimary)
                .tint(GameTheme.primary)
                .frame(minHeight: 44)
                Divider()
                    .overlay(GameTheme.cardStroke.opacity(0.4))
                Toggle("BGM", isOn: Binding(
                    get: { settingsStore.settings.bgmEnabled },
                    set: { value in
                        settingsStore.setBGMEnabled(value)
                        audio.applySettings(settingsStore.settings)
                    }
                ))
                .font(.gameBold)
                .foregroundStyle(GameTheme.textPrimary)
                .tint(GameTheme.primary)
                .frame(minHeight: 44)
            }
        }
    }

    private var saveCard: some View {
        Button("重置存档") {
            showResetConfirm = true
        }
        .buttonStyle(GamePrimaryButtonStyle(tint: GameTheme.danger, tintDeep: GameTheme.dangerDeep, fontSize: 14))
        .frame(maxWidth: .infinity)
    }

    private var aboutCard: some View {
        GameCard(padding: 12) {
            VStack(spacing: 10) {
                infoRow(title: "应用", value: appName)
                Divider()
                    .overlay(GameTheme.cardStroke.opacity(0.4))
                infoRow(title: "版本", value: versionText)
            }
        }
    }

    private func infoRow(title: String, value: String) -> some View {
        HStack {
            Text(title)
                .font(.gameBold)
                .foregroundStyle(GameTheme.textPrimary)
            Spacer()
            Text(value)
                .font(.gameBody)
                .foregroundStyle(GameTheme.textSecondary)
        }
        .accessibilityElement(children: .combine)
    }

    private var resetDialog: Binding<GameDialogConfig?> {
        Binding(
            get: {
                guard showResetConfirm else { return nil }
                return GameDialogConfig(
                    title: "确认重置存档？",
                    message: "清空全部游戏进度、宠物名字与世代历史，音效 / BGM 开关保留",
                    primaryTitle: "重置",
                    primaryIsDestructive: true,
                    secondaryTitle: "取消",
                    onPrimary: {
                        _ = store.resetSave()
                        dismiss()
                    }
                )
            },
            set: { newValue in
                if newValue == nil { showResetConfirm = false }
            }
        )
    }
}

#Preview {
    SettingsView(store: .preview(), settingsStore: .preview(), audio: AudioController())
}
