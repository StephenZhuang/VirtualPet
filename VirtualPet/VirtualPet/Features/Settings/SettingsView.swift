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
        NavigationStack {
            Form {
                Section("音频") {
                    Toggle("音效", isOn: Binding(
                        get: { settingsStore.settings.soundEnabled },
                        set: { value in
                            settingsStore.setSoundEnabled(value)
                            audio.applySettings(settingsStore.settings)
                            if value { audio.play(.tap) }
                        }
                    ))
                    Toggle("BGM", isOn: Binding(
                        get: { settingsStore.settings.bgmEnabled },
                        set: { value in
                            settingsStore.setBGMEnabled(value)
                            audio.applySettings(settingsStore.settings)
                        }
                    ))
                }
                Section("存档") {
                    Button("重置存档", role: .destructive) {
                        showResetConfirm = true
                    }
                    .frame(minHeight: 44)
                }
                Section("关于") {
                    LabeledContent("应用", value: appName)
                    LabeledContent("版本", value: versionText)
                }
            }
            .navigationTitle("设置")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                        .frame(minWidth: 44, minHeight: 44)
                }
            }
            .alert("确认重置存档？", isPresented: $showResetConfirm) {
                Button("重置", role: .destructive) {
                    _ = store.resetSave()
                    dismiss()
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("清空全部游戏进度、宠物名字与世代历史，音效 / BGM 开关保留")
            }
        }
    }
}

#Preview {
    SettingsView(store: .preview(), settingsStore: .preview(), audio: AudioController())
}
