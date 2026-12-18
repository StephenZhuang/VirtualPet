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
    private let gridColumns = [GridItem(.adaptive(minimum: 150), spacing: 10)]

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
            Image(systemName: "fossil.shell.fill")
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
        ForEach([ConsumableCategory.snack, .food, .feast], id: \.self) { category in
            section(title: category.displayName, spacingTop: category == .snack ? 0 : 6) {
                ForEach(ItemCatalog.foods.filter { $0.category == category }) { item in
                    consumableCard(item, state: state)
                }
            }
        }
        section(title: ConsumableCategory.cleaner.displayName, spacingTop: 6) {
            ForEach(ItemCatalog.cleaners) { item in
                consumableCard(item, state: state)
            }
        }
        ForEach([ConsumableCategory.sportToy, .puzzleToy, .modelToy], id: \.self) { category in
            section(title: "玩具 · \(category.displayName)", spacingTop: 6) {
                ForEach(ItemCatalog.toys.filter { $0.category == category }) { item in
                    consumableCard(item, state: state)
                }
            }
        }
        ForEach([DecorationCategory.hanging, .standing, .ambient], id: \.self) { category in
            section(title: "装饰品 · \(category.displayName)", spacingTop: 6) {
                ForEach(ItemCatalog.decorations.filter { $0.category == category }) { item in
                    decorationCard(item, state: state)
                }
            }
        }
        section(title: ConsumableCategory.medicine.displayName, spacingTop: 6) {
            ForEach(ItemCatalog.medicines) { item in
                consumableCard(item, state: state)
            }
        }
        section(title: "医院服务", spacingTop: 6) {
            hospitalCard()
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
        LazyVGrid(columns: gridColumns, spacing: 10) {
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func consumableCard(_ item: ConsumableItem, state: GameState) -> some View {
        let count = state.inventory[item.id] ?? 0
        return shopCard(
            target: .consumable(item),
            allowsPurchase: true,
            badge: {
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
            badge: {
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
            badge: { EmptyView() },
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
            LazyVGrid(columns: gridColumns, spacing: 10) {
                ForEach(items) { item in
                    backpackCard(item, state: state)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func backpackCard(_ item: ConsumableItem, state: GameState) -> some View {
        let count = state.inventory[item.id] ?? 0
        return shopCard(
            target: .consumable(item),
            allowsPurchase: false,
            badge: {
                countText(count)
            },
            accessory: {
                if item.kind == .medicine {
                    Button {
                        _ = store.takeMedicine()
                    } label: {
                        Text("使用")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(GamePrimaryButtonStyle(tint: GameTheme.leaf, tintDeep: GameTheme.leafDeep, fontSize: 13))
                    .disabled(!store.canTakeMedicine)
                }
            }
        )
    }

    // MARK: - 共享组件

    private func shopCard<Badge: View, Accessory: View>(
        target: ShopDetailTarget,
        allowsPurchase: Bool,
        @ViewBuilder badge: @escaping () -> Badge,
        @ViewBuilder accessory: @escaping () -> Accessory
    ) -> some View {
        GameCard(padding: 10) {
            VStack(spacing: 8) {
                Button {
                    detailSelection = ShopDetailSelection(target: target, allowsPurchase: allowsPurchase)
                } label: {
                    cardInfo(target: target, badge: badge)
                }
                .buttonStyle(.plain)
                .accessibilityHint("查看商品详情")
                accessory()
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
        }
    }

    private func cardInfo<Badge: View>(
        target: ShopDetailTarget,
        @ViewBuilder badge: () -> Badge
    ) -> some View {
        VStack(spacing: 8) {
            cardArt(target)
                .overlay(alignment: .topTrailing) {
                    badge()
                        .padding(6)
                }
            VStack(spacing: 3) {
                Text(target.name)
                    .font(.game(15, weight: .bold))
                    .foregroundStyle(GameTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(target.effectText)
                    .font(.gameCaption)
                    .foregroundStyle(GameTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                    .frame(maxWidth: .infinity, minHeight: 32, alignment: .top)
            }
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
    }

    private func cardArt(_ target: ShopDetailTarget) -> some View {
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                Image(target.assetName)
                    .resizable()
                    .scaledToFit()
                    .padding(10)
            }
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(target.tint.opacity(0.18))
            )
            .accessibilityHidden(true)
    }

    private var ownedBadge: some View {
        cornerBadge("已拥有", tint: GameTheme.leafDeep)
    }

    private func countText(_ count: Int) -> some View {
        cornerBadge("×\(count)")
    }

    private func cornerBadge(_ text: String, tint: Color = GameTheme.textSecondary) -> some View {
        Text(text)
            .font(.game(12, weight: .bold))
            .foregroundStyle(tint)
            .monospacedDigit()
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(GameTheme.card.opacity(0.92), in: Capsule())
            .overlay(Capsule().strokeBorder(GameTheme.cardStroke.opacity(0.5), lineWidth: 1))
    }

    private func priceButton(_ price: Int, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 3) {
                Image(systemName: "fossil.shell.fill")
                    .font(.system(size: 11, weight: .bold))
                Text("\(price)")
                    .monospacedDigit()
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(GamePrimaryButtonStyle(fontSize: 13))
        .disabled(!enabled)
        .accessibilityLabel("\(price) 贝壳")
    }
}

#Preview {
    ShopView(store: .preview())
}
