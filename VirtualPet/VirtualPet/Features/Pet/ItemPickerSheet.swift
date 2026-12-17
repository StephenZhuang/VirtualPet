import SwiftUI

enum ItemPickerKind: String, Identifiable {
    case food, cleaner, toy

    var id: String { rawValue }

    var interactionKind: CareInteractionKind {
        switch self {
        case .food: return .feed
        case .cleaner: return .bath
        case .toy: return .play
        }
    }

    var itemKind: ItemKind {
        switch self {
        case .food: return .food
        case .cleaner: return .cleaner
        case .toy: return .toy
        }
    }

    var title: String {
        switch self {
        case .food: return "喂食"
        case .cleaner: return "洗澡"
        case .toy: return "玩耍"
        }
    }
}

struct ItemPickerSheet: View {
    let kind: ItemPickerKind
    let store: GameStore
    let onSelect: (String) -> Void
    let onGoShop: () -> Void
    @Environment(\.dismiss) private var dismiss

    private var items: [ConsumableItem] {
        ItemCatalog.allConsumables.filter { item in
            item.kind == kind.itemKind && (store.state?.inventory[item.id] ?? 0) > 0
        }
    }

    var body: some View {
        ZStack {
            GameBackground()
            VStack(spacing: 0) {
                header
                if items.isEmpty {
                    emptyState
                } else {
                    ScrollView {
                        LazyVStack(spacing: 10) {
                            ForEach(items) { item in
                                itemCard(item)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 4)
                        .padding(.bottom, 24)
                    }
                    .scrollIndicators(.hidden)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private var header: some View {
        HStack {
            Text(kind.title)
                .font(.game(20, weight: .heavy))
                .foregroundStyle(GameTheme.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            Button("取消") { dismiss() }
                .buttonStyle(GameSecondaryButtonStyle(fontSize: 13))
        }
        .padding(.horizontal, 20)
        .padding(.top, 16)
        .padding(.bottom, 8)
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Spacer()
            Button("去商店") {
                dismiss()
                onGoShop()
            }
            .buttonStyle(GamePrimaryButtonStyle())
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func itemCard(_ item: ConsumableItem) -> some View {
        let count = store.state?.inventory[item.id] ?? 0
        return Button {
            onSelect(item.id)
        } label: {
            GameCard(padding: 12) {
                HStack(spacing: 10) {
                    GameItemArt(assetName: item.assetName, tint: item.tint, size: 44)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.name)
                            .font(.game(15, weight: .bold))
                            .foregroundStyle(GameTheme.textPrimary)
                        Text(item.effectText)
                            .font(.gameCaption)
                            .foregroundStyle(GameTheme.textSecondary)
                    }
                    Spacer(minLength: 4)
                    Text("×\(count)")
                        .font(.game(14, weight: .heavy))
                        .foregroundStyle(GameTheme.textSecondary)
                        .monospacedDigit()
                }
            }
        }
        .buttonStyle(GamePressStyle(scale: 0.97))
        .accessibilityLabel("\(item.name)，\(item.effectText)，库存 \(count)")
    }
}

#Preview {
    ItemPickerSheet(
        kind: .food,
        store: .preview(),
        onSelect: { _ in },
        onGoShop: {}
    )
}
