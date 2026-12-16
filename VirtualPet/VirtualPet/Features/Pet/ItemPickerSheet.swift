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
        NavigationStack {
            Group {
                if items.isEmpty {
                    VStack(spacing: 16) {
                        Button("去商店") {
                            dismiss()
                            onGoShop()
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    List(items) { item in
                        Button {
                            onSelect(item.id)
                        } label: {
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(item.name)
                                    Text(item.effectText)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text("×\(store.state?.inventory[item.id] ?? 0)")
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .navigationTitle(kind.title)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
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
