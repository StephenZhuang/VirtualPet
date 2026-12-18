import SwiftUI

enum ShopDetailTarget: Identifiable, Equatable {
    case consumable(ConsumableItem)
    case decoration(DecorationItem)
    case hospital

    var id: String {
        switch self {
        case .consumable(let item): return "consumable-\(item.id)"
        case .decoration(let item): return "decoration-\(item.id)"
        case .hospital: return "hospital"
        }
    }

    var name: String {
        switch self {
        case .consumable(let item): return item.name
        case .decoration(let item): return item.name
        case .hospital: return ItemCatalog.hospitalName
        }
    }

    var categoryName: String {
        switch self {
        case .consumable(let item): return item.categoryName
        case .decoration(let item): return "装饰品·\(item.categoryName)"
        case .hospital: return "医院服务"
        }
    }

    var effectText: String {
        switch self {
        case .consumable(let item): return item.effectText
        case .decoration: return "纯外观展示"
        case .hospital: return ItemCatalog.hospitalDetail
        }
    }

    var detailText: String {
        switch self {
        case .consumable(let item): return item.detail
        case .decoration(let item): return item.detail
        case .hospital: return ItemCatalog.hospitalDescription
        }
    }

    var price: Int {
        switch self {
        case .consumable(let item): return item.price
        case .decoration(let item): return item.price
        case .hospital: return ItemCatalog.hospitalFee
        }
    }

    var assetName: String {
        switch self {
        case .consumable(let item): return item.assetName
        case .decoration(let item): return item.assetName
        case .hospital: return ItemCatalog.hospitalAssetName
        }
    }

    var tint: Color {
        switch self {
        case .consumable(let item): return item.tint
        case .decoration(let item): return item.tint
        case .hospital: return GameTheme.danger
        }
    }
}

struct ShopDetailSelection: Identifiable {
    let target: ShopDetailTarget
    let allowsPurchase: Bool

    var id: String { "\(target.id)-\(allowsPurchase)" }
}

enum ShopPurchaseConfirm {
    static func config(for target: ShopDetailTarget, store: GameStore) -> GameDialogConfig {
        let currency = store.state?.currency ?? 0
        let title: String
        let primaryTitle: String
        switch target {
        case .hospital:
            title = "确认前往宠物医院？"
            primaryTitle = "确认"
        case .consumable, .decoration:
            title = "确认购买「\(target.name)」？"
            primaryTitle = "购买"
        }
        return GameDialogConfig(
            title: title,
            message: "花费 \(target.price) 贝壳（当前 \(currency) 贝壳）\n\(target.effectText)",
            primaryTitle: primaryTitle,
            secondaryTitle: "取消",
            onPrimary: { performPurchase(target, store: store) }
        )
    }

    static func canPurchase(_ target: ShopDetailTarget, store: GameStore) -> Bool {
        guard let state = store.state else { return false }
        switch target {
        case .consumable(let item):
            return state.currency >= item.price
        case .decoration(let item):
            return state.currency >= item.price && !state.ownedDecorations.contains(item.id)
        case .hospital:
            return store.canHospital
        }
    }

    static func performPurchase(_ target: ShopDetailTarget, store: GameStore) {
        switch target {
        case .consumable(let item):
            _ = store.buyConsumable(itemID: item.id)
        case .decoration(let item):
            _ = store.buyDecoration(itemID: item.id)
        case .hospital:
            _ = store.goHospital()
        }
    }
}

struct ShopDetailSheet: View {
    let target: ShopDetailTarget
    let store: GameStore
    let allowsPurchase: Bool
    @Environment(\.dismiss) private var dismiss
    @State private var showConfirm = false

    private var currency: Int { store.state?.currency ?? 0 }
    private var inventoryCount: Int {
        guard case .consumable(let item) = target else { return 0 }
        return store.state?.inventory[item.id] ?? 0
    }
    private var ownedDecoration: Bool {
        guard case .decoration(let item) = target else { return false }
        return store.state?.ownedDecorations.contains(item.id) ?? false
    }
    private var canPurchase: Bool {
        ShopPurchaseConfirm.canPurchase(target, store: store)
    }
    private var primaryButtonTitle: String {
        switch target {
        case .hospital: return "前往就医"
        case .consumable, .decoration: return "购买"
        }
    }

    var body: some View {
        ZStack {
            GameBackground()
            VStack(spacing: 0) {
                header
                ScrollView {
                    VStack(spacing: 12) {
                        artCard
                        infoCard
                        actionArea
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 4)
                    .padding(.bottom, 24)
                    .frame(maxWidth: 560)
                    .frame(maxWidth: .infinity)
                }
                .scrollIndicators(.hidden)
            }
        }
        .presentationDetents([.medium, .large])
        .gameDialog(confirmDialog)
        .onChange(of: canPurchase) { _, canBuy in
            if !canBuy { showConfirm = false }
        }
    }

    private var header: some View {
        HStack {
            Text("商品详情")
                .font(.game(20, weight: .heavy))
                .foregroundStyle(GameTheme.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            Button("关闭") { dismiss() }
                .buttonStyle(GameSecondaryButtonStyle(fontSize: 13))
        }
        .padding(.horizontal, 20)
        .padding(.top, 16)
        .padding(.bottom, 8)
    }

    private var artCard: some View {
        GameCard(padding: 16) {
            VStack(spacing: 10) {
                GameItemArt(assetName: target.assetName, tint: target.tint, size: 150)
                Text(target.name)
                    .font(.game(20, weight: .heavy))
                    .foregroundStyle(GameTheme.textPrimary)
                Text(target.categoryName)
                    .font(.gameCaptionBold)
                    .foregroundStyle(GameTheme.textSecondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(GameTheme.track.opacity(0.7), in: Capsule())
            }
            .frame(maxWidth: .infinity)
        }
    }

    private var infoCard: some View {
        GameCard(padding: 14) {
            VStack(alignment: .leading, spacing: 8) {
                Text("效果")
                    .font(.gameCaptionBold)
                    .foregroundStyle(GameTheme.textSecondary)
                Text(target.effectText)
                    .font(.gameBold)
                    .foregroundStyle(GameTheme.textPrimary)
                Divider()
                    .overlay(GameTheme.cardStroke.opacity(0.5))
                Text(target.detailText)
                    .font(.gameBody)
                    .foregroundStyle(GameTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder
    private var actionArea: some View {
        if !allowsPurchase {
            infoCapsule("库存 ×\(inventoryCount)")
        } else if ownedDecoration {
            infoCapsule("已拥有", tint: GameTheme.leafDeep, background: GameTheme.leaf.opacity(0.18))
        } else {
            HStack(spacing: 10) {
                priceBadge
                Spacer(minLength: 8)
                Button(primaryButtonTitle) {
                    showConfirm = true
                }
                .buttonStyle(GamePrimaryButtonStyle())
                .disabled(!canPurchase)
            }
        }
    }

    private var priceBadge: some View {
        HStack(spacing: 4) {
            Image(systemName: "fossil.shell.fill")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(GameTheme.goldDeep)
            Text("\(target.price)")
                .font(.game(17, weight: .heavy))
                .foregroundStyle(GameTheme.textPrimary)
                .monospacedDigit()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(GameTheme.card, in: Capsule())
        .overlay(Capsule().strokeBorder(GameTheme.cardStroke.opacity(0.6), lineWidth: 1.5))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("价格 \(target.price) 贝壳")
    }

    private func infoCapsule(
        _ text: String,
        tint: Color = GameTheme.textSecondary,
        background: Color = GameTheme.track.opacity(0.7)
    ) -> some View {
        Text(text)
            .font(.game(14, weight: .bold))
            .foregroundStyle(tint)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity)
            .background(background, in: Capsule())
    }

    private var confirmDialog: Binding<GameDialogConfig?> {
        Binding(
            get: {
                guard showConfirm, allowsPurchase, canPurchase else { return nil }
                return ShopPurchaseConfirm.config(for: target, store: store)
            },
            set: { newValue in
                if newValue == nil { showConfirm = false }
            }
        )
    }
}

#Preview {
    ShopDetailSheet(
        target: .consumable(ItemCatalog.foods[0]),
        store: .preview(),
        allowsPurchase: true
    )
}
