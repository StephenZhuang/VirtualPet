import XCTest
@testable import VirtualPet

final class ShopDetailTests: XCTestCase {
    private let base = Date(timeIntervalSince1970: 1_800_000_000)

    private func makeStore() -> GameStore {
        var saved = GameState(createdAt: base, petName: "小龟")
        saved.lastUpdatedAt = base
        return GameStore(clock: TestClock(base), repository: InMemorySaveRepository(.loaded(saved)))
    }

    func testDetailTargetExposesCopyAndAssets() {
        let seed = ShopDetailTarget.consumable(ItemCatalog.foods[0])
        XCTAssertEqual(seed.id, "consumable-seaweed_seed")
        XCTAssertEqual(seed.name, "海草种子")
        XCTAssertEqual(seed.categoryName, "零食")
        XCTAssertEqual(seed.effectText, "饱食 +10")
        XCTAssertEqual(seed.detailText, "嫩绿的海草嫩芽，带着淡淡海风清香，最适合作为开胃小点心。")
        XCTAssertEqual(seed.price, 3)
        XCTAssertEqual(seed.assetName, "item_seaweed_seed")

        let chime = ShopDetailTarget.decoration(ItemCatalog.decorations[0])
        XCTAssertEqual(chime.id, "decoration-shell_wind_chime")
        XCTAssertEqual(chime.name, "贝壳风铃")
        XCTAssertEqual(chime.categoryName, "装饰品·挂饰")
        XCTAssertEqual(chime.effectText, "纯外观展示")
        XCTAssertEqual(chime.detailText, "一串小贝壳随风轻碰、叮咚作响，窗边立刻有了海边的气息。")
        XCTAssertEqual(chime.price, 30)
        XCTAssertEqual(chime.assetName, "item_shell_wind_chime")

        let hospital = ShopDetailTarget.hospital
        XCTAssertEqual(hospital.id, "hospital")
        XCTAssertEqual(hospital.name, "宠物医院")
        XCTAssertEqual(hospital.categoryName, "医院服务")
        XCTAssertEqual(hospital.effectText, ItemCatalog.hospitalDetail)
        XCTAssertEqual(hospital.detailText, ItemCatalog.hospitalDescription)
        XCTAssertEqual(hospital.price, 30)
        XCTAssertEqual(hospital.assetName, "item_hospital")
    }

    func testPurchaseConfirmDescribesCostAndOnlyChargesOnPrimary() {
        let store = makeStore()
        let config = ShopPurchaseConfirm.config(for: .consumable(ItemCatalog.foods[0]), store: store)
        XCTAssertEqual(config.title, "确认购买「海草种子」？")
        XCTAssertEqual(config.message, "花费 3 贝壳（当前 100 贝壳）\n饱食 +10")
        XCTAssertEqual(config.primaryTitle, "购买")
        XCTAssertEqual(config.secondaryTitle, "取消")
        XCTAssertEqual(store.state?.currency, 100)
        XCTAssertEqual(store.state?.inventory["seaweed_seed"] ?? 0, 0)

        config.onPrimary()
        XCTAssertEqual(store.state?.currency, 97)
        XCTAssertEqual(store.state?.inventory["seaweed_seed"], 1)
    }

    func testDecorationAndHospitalConfirmCopy() {
        let store = makeStore()
        let decorationConfig = ShopPurchaseConfirm.config(for: .decoration(ItemCatalog.decorations[0]), store: store)
        XCTAssertEqual(decorationConfig.title, "确认购买「贝壳风铃」？")
        XCTAssertEqual(decorationConfig.message, "花费 30 贝壳（当前 100 贝壳）\n纯外观展示")
        XCTAssertEqual(decorationConfig.primaryTitle, "购买")

        let hospitalConfig = ShopPurchaseConfirm.config(for: .hospital, store: store)
        XCTAssertEqual(hospitalConfig.title, "确认前往宠物医院？")
        XCTAssertEqual(hospitalConfig.message, "花费 30 贝壳（当前 100 贝壳）\n\(ItemCatalog.hospitalDetail)")
        XCTAssertEqual(hospitalConfig.primaryTitle, "确认")

        ShopPurchaseConfirm.performPurchase(.hospital, store: store)
        XCTAssertEqual(store.state?.currency, 100)
        ShopPurchaseConfirm.performPurchase(.decoration(ItemCatalog.decorations[0]), store: store)
        XCTAssertEqual(store.state?.currency, 70)
        XCTAssertEqual(store.state?.ownedDecorations, ["shell_wind_chime"])
    }
}
