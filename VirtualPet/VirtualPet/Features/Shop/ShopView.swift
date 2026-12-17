import SwiftUI

struct ShopView: View {
    let store: GameStore
    @State private var segment = 0
    @State private var detailSelection: ShopDetailSelection?
    @State private var pendingPurchase: ShopDetailTarget?

    private let segments = [
        GameSegment(id: 0, title: "商店"),
        GameSegment(id: 1, title: "背包")
    ]

    var body: some View {
        ZStack {
            GameBackground()
            if let state = store.state {
                content(state)
            }
        }
        .sheet(item: $detailSelection) { selection in
            ShopDetailSheet(target: selection.target, store: store, allowsPurchase: selection.allowsPurchase)
        }
        .gameDialog(purchaseDialog)
        .onChange(of: pendingPurchaseAvailable) { _, available in
            if !available { pendingPurchase = nil }
        }
    }

    private var purchaseDialog: Binding<GameDialogConfig?> {
        Binding(
            get: {
                guard let target = pendingPurchase,
                      ShopPurchaseConfirm.canPurchase(target, store: store) else { return nil }
                return ShopPurchaseConfirm.config(for: target, store: store)
            },
            set: { newValue in
                if newValue == nil { pendingPurchase = nil }
            }
        )
    }

    private var pendingPurchaseAvailable: Bool {
        pendingPurchase.map { ShopPurchaseConfirm.canPurchase($0, store: store) } ?? true
    }

    private func content(_ state: GameState) -> some View {
        VStack(spacing: 0) {
            GamePageHeader(title: "商店") {
                currencyBadge(state)
            }
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 10) {
                    GameSegmentedBar(segments: segments, selected: $segment)
                    if segment == 0 {
                        shopCards(state)
                    } else {
                        backpackCards(state)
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

    private func currencyBadge(_ state: GameState) -> some View {
        HStack(spacing: 4) {
            Image(systemName: "shell.fill")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(GameTheme.goldDeep)
            Text("\(state.currency)")
                .font(.game(15, weight: .heavy))
                .foregroundStyle(GameTheme.textPrimary)
                .monospacedDigit()
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(GameTheme.card, in: Capsule())
        .overlay(Capsule().strokeBorder(GameTheme.cardStroke.opacity(0.6), lineWidth: 1.5))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("贝壳 \(state.currency)")
    }

    // MARK: - 商店

    @ViewBuilder
    private func shopCards(_ state: GameState) -> some View {
        ForEach(["零食", "食物", "大餐"], id: \.self) { category in
            section(title: category, spacingTop: category == "零食" ? 0 : 6) {
                ForEach(ItemCatalog.foods.filter { $0.categoryName == category }) { item in
                    consumableCard(item, state: state)
                }
            }
        }
        section(title: "清洁用品", spacingTop: 6) {
            ForEach(ItemCatalog.cleaners) { item in
                consumableCard(item, state: state)
            }
        }
        section(title: "药品", spacingTop: 6) {
            ForEach(ItemCatalog.medicines) { item in
                consumableCard(item, state: state)
            }
        }
        section(title: "医院服务", spacingTop: 6) {
            hospitalCard()
        }
        ForEach(["运动玩具", "益智玩具", "模型玩具"], id: \.self) { category in
            section(title: "玩具 · \(category)", spacingTop: 6) {
                ForEach(ItemCatalog.toys.filter { $0.categoryName == category }) { item in
                    consumableCard(item, state: state)
                }
            }
        }
        ForEach(["挂饰", "摆件", "氛围"], id: \.self) { category in
            section(title: "装饰品 · \(category)", spacingTop: 6) {
                ForEach(ItemCatalog.decorations.filter { $0.categoryName == category }) { item in
                    decorationCard(item, state: state)
                }
            }
        }
    }

    @ViewBuilder
    private func section<Content: View>(
        title: String,
        spacingTop: CGFloat,
        @ViewBuilder content: () -> Content
    ) -> some View {
        GameSectionTitle(title: title)
            .padding(.top, spacingTop)
        content()
    }

    private func consumableCard(_ item: ConsumableItem, state: GameState) -> some View {
        let count = state.inventory[item.id] ?? 0
        return shopCard(
            target: .consumable(item),
            allowsPurchase: true,
            infoTrailing: {
                if count > 0 {
                    countText(count)
                }
            },
            accessory: {
                priceButton(item.price, enabled: state.currency >= item.price) {
                    pendingPurchase = .consumable(item)
                }
            }
        )
    }

    private func decorationCard(_ item: DecorationItem, state: GameState) -> some View {
        let owned = state.ownedDecorations.contains(item.id)
        return shopCard(
            target: .decoration(item),
            allowsPurchase: true,
            infoTrailing: {
                if owned { ownedBadge }
            },
            accessory: {
                if !owned {
                    priceButton(item.price, enabled: state.currency >= item.price) {
                        pendingPurchase = .decoration(item)
                    }
                }
            }
        )
    }

    private func hospitalCard() -> some View {
        shopCard(
            target: .hospital,
            allowsPurchase: true,
            infoTrailing: {},
            accessory: {
                priceButton(ItemCatalog.hospitalFee, enabled: store.canHospital) {
                    pendingPurchase = .hospital
                }
            }
        )
    }

    // MARK: - 背包

    private func backpackItems(_ state: GameState) -> [ConsumableItem] {
        ItemCatalog.allConsumables.filter { (state.inventory[$0.id] ?? 0) > 0 }
    }

    @ViewBuilder
    private func backpackCards(_ state: GameState) -> some View {
        let items = backpackItems(state)
        if items.isEmpty {
            GameCard(padding: 20) {
                Text("暂无道具")
                    .font(.gameBody)
                    .foregroundStyle(GameTheme.textSecondary)
                    .frame(maxWidth: .infinity)
            }
        } else {
            ForEach(items) { item in
                backpackCard(item, state: state)
            }
        }
    }

    private func backpackCard(_ item: ConsumableItem, state: GameState) -> some View {
        let count = state.inventory[item.id] ?? 0
        return shopCard(
            target: .consumable(item),
            allowsPurchase: false,
            infoTrailing: {
                countText(count)
            },
            accessory: {
                if item.kind == .medicine {
                    Button("使用") {
                        _ = store.takeMedicine()
                    }
                    .buttonStyle(GamePrimaryButtonStyle(tint: GameTheme.leaf, tintDeep: GameTheme.leafDeep, fontSize: 13))
                    .disabled(!store.canTakeMedicine)
                }
            }
        )
    }

    // MARK: - 共享组件

    private func shopCard<InfoTrailing: View, Accessory: View>(
        target: ShopDetailTarget,
        allowsPurchase: Bool,
        @ViewBuilder infoTrailing: @escaping () -> InfoTrailing,
        @ViewBuilder accessory: @escaping () -> Accessory
    ) -> some View {
        GameCard(padding: 12) {
            HStack(spacing: 10) {
                Button {
                    detailSelection = ShopDetailSelection(target: target, allowsPurchase: allowsPurchase)
                } label: {
                    HStack(spacing: 10) {
                        GameItemArt(assetName: target.assetName, tint: target.tint, size: 46)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(target.name)
                                .font(.game(15, weight: .bold))
                                .foregroundStyle(GameTheme.textPrimary)
                            Text(target.effectText)
                                .font(.gameCaption)
                                .foregroundStyle(GameTheme.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        infoTrailing()
                        Spacer(minLength: 4)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("查看商品详情")
                accessory()
            }
        }
    }

    private var ownedBadge: some View {
        Text("已拥有")
            .font(.game(12, weight: .bold))
            .foregroundStyle(GameTheme.leafDeep)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(GameTheme.leaf.opacity(0.18), in: Capsule())
    }

    private func countText(_ count: Int) -> some View {
        Text("×\(count)")
            .font(.game(12, weight: .bold))
            .foregroundStyle(GameTheme.textSecondary)
            .monospacedDigit()
    }

    private func priceButton(_ price: Int, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 3) {
                Image(systemName: "shell.fill")
                    .font(.system(size: 11, weight: .bold))
                Text("\(price)")
                    .monospacedDigit()
            }
        }
        .buttonStyle(GamePrimaryButtonStyle(fontSize: 13))
        .disabled(!enabled)
        .accessibilityLabel("\(price) 贝壳")
    }
}

#Preview {
    ShopView(store: .preview())
}
