import SwiftUI

struct ShopView: View {
    let store: GameStore
    @State private var segment = 0

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("", selection: $segment) {
                    Text("商店").tag(0)
                    Text("背包").tag(1)
                }
                .pickerStyle(.segmented)
                .padding()

                if segment == 0 {
                    shopList
                } else {
                    backpackList
                }
            }
            .navigationTitle("商店")
        }
    }

    private var shopList: some View {
        List {
            foodSections
            Section("清洁用品") {
                ForEach(ItemCatalog.cleaners) { item in
                    consumableRow(item)
                }
            }
            Section("药品") {
                ForEach(ItemCatalog.medicines) { item in
                    consumableRow(item)
                }
            }
            Section("医院服务") {
                hospitalRow
            }
            toySections
            decorationSections
        }
    }

    private var hospitalRow: some View {
        HStack {
            VStack(alignment: .leading) {
                Text(ItemCatalog.hospitalName)
                Text(ItemCatalog.hospitalDetail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button("\(ItemCatalog.hospitalFee) 贝壳") {
                _ = store.goHospital()
            }
            .buttonStyle(.bordered)
            .disabled(!store.canHospital)
        }
    }

    private var foodSections: some View {
        ForEach(["零食", "食物", "大餐"], id: \.self) { category in
            Section(category) {
                ForEach(ItemCatalog.foods.filter { $0.categoryName == category }) { item in
                    consumableRow(item)
                }
            }
        }
    }

    private var toySections: some View {
        ForEach(["运动玩具", "益智玩具", "模型玩具"], id: \.self) { category in
            Section("玩具 · \(category)") {
                ForEach(ItemCatalog.toys.filter { $0.categoryName == category }) { item in
                    consumableRow(item)
                }
            }
        }
    }

    private var decorationSections: some View {
        ForEach(["挂饰", "摆件", "氛围"], id: \.self) { category in
            Section("装饰品 · \(category)") {
                ForEach(ItemCatalog.decorations.filter { $0.categoryName == category }) { item in
                    decorationRow(item)
                }
            }
        }
    }

    private var backpackItems: [ConsumableItem] {
        let inventory = store.state?.inventory ?? [:]
        return ItemCatalog.allConsumables.filter { (inventory[$0.id] ?? 0) > 0 }
    }

    private var backpackList: some View {
        List {
            if backpackItems.isEmpty {
                Text("暂无道具")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(backpackItems) { item in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(item.name)
                            Text(item.effectText)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        if item.kind == .medicine {
                            Button("使用") {
                                _ = store.takeMedicine()
                            }
                            .buttonStyle(.bordered)
                            .disabled(!store.canTakeMedicine)
                        }
                        Text("×\(store.state?.inventory[item.id] ?? 0)")
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private func consumableRow(_ item: ConsumableItem) -> some View {
        let count = store.state?.inventory[item.id] ?? 0
        let currency = store.state?.currency ?? 0
        return HStack {
            VStack(alignment: .leading) {
                Text(item.name)
                Text(item.effectText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if count > 0 {
                Text("×\(count)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Button("\(item.price) 贝壳") {
                _ = store.buyConsumable(itemID: item.id)
            }
            .buttonStyle(.bordered)
            .disabled(currency < item.price)
        }
    }

    private func decorationRow(_ item: DecorationItem) -> some View {
        let owned = store.state?.ownedDecorations.contains(item.id) ?? false
        let currency = store.state?.currency ?? 0
        return HStack {
            VStack(alignment: .leading) {
                Text(item.name)
                Text("纯外观展示")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if owned {
                Text("已拥有")
                    .foregroundStyle(.secondary)
            } else {
                Button("\(item.price) 贝壳") {
                    _ = store.buyDecoration(itemID: item.id)
                }
                .buttonStyle(.bordered)
                .disabled(currency < item.price)
            }
        }
    }
}

#Preview {
    ShopView(store: .preview())
}
