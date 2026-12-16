import SwiftUI

struct HomeUpgradeSheet: View {
    let store: GameStore
    @State private var showConfirm = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if let state = store.state {
                    content(state)
                } else {
                    Color.clear
                }
            }
            .navigationTitle("家园")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .alert("确认升级家园？", isPresented: $showConfirm) {
            Button("升级") {
                _ = store.upgradeHome()
            }
            Button("取消", role: .cancel) {}
        } message: {
            if let next = store.state.flatMap({ HomeCatalog.next(after: $0.homeLevel) }) {
                Text("花费 \(next.upgradeCost) 贝壳升级为\(next.name)")
            }
        }
    }

    @ViewBuilder
    private func content(_ state: GameState) -> some View {
        let current = state.home
        let next = HomeCatalog.next(after: state.homeLevel)
        List {
            Section("当前等级") {
                VStack(alignment: .leading, spacing: 4) {
                    Label("\(current.name) Lv.\(current.level)", systemImage: current.symbolName)
                        .font(.headline)
                    Text(current.effectText)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            if let next {
                Section("下一级") {
                    VStack(alignment: .leading, spacing: 4) {
                        Label("\(next.name) Lv.\(next.level)", systemImage: next.symbolName)
                            .font(.headline)
                        Text(next.effectText)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        HStack {
                            Text("费用 \(next.upgradeCost) 贝壳")
                                .font(.subheadline.weight(.semibold))
                            Spacer()
                            Button("升级") { showConfirm = true }
                                .buttonStyle(.borderedProminent)
                                .disabled(!store.canUpgradeHome)
                        }
                        .padding(.top, 4)
                    }
                }
            } else {
                Section("下一级") {
                    Text("已达最高等级")
                        .foregroundStyle(.secondary)
                }
            }
            Section {
                LabeledContent("贝壳余额", value: "\(state.currency)")
            }
        }
    }
}

#Preview {
    HomeUpgradeSheet(store: .preview())
}
