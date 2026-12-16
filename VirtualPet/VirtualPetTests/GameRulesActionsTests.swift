import XCTest
@testable import VirtualPet

final class GameRulesActionsTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func makeState() -> GameState {
        GameState(createdAt: now, petName: "小龟")
    }

    func testValidateNameAndMakeInitialState() {
        XCTAssertEqual(GameRules.validateName("  团团 \n"), "团团")
        XCTAssertNil(GameRules.validateName("   "))
        XCTAssertNil(GameRules.makeInitialState(name: " \n ", now: now))
        let state = GameRules.makeInitialState(name: " 团团 ", now: now)
        XCTAssertEqual(state?.petName, "团团")
        XCTAssertEqual(state?.currency, 100)
        XCTAssertEqual(state?.createdAt, now)
        XCTAssertEqual(state?.lastUpdatedAt, now)
        XCTAssertEqual(state?.stats, PetStats())
        XCTAssertEqual(state?.activity, .idle)
        XCTAssertEqual(state?.growthXp, 0)
    }

    func testGreetingConditionsAndEffects() {
        var state = makeState()
        state.stats.mood = 94
        XCTAssertTrue(GameRules.canGreet(state))
        XCTAssertNil(GameRules.greet(&state, at: now))
        XCTAssertEqual(state.stats.mood, 99)
        XCTAssertEqual(state.growthXp, 2)

        state.stats.mood = 95
        XCTAssertFalse(GameRules.canGreet(state))
        XCTAssertEqual(GameRules.greet(&state, at: now), .conditionNotMet)
        XCTAssertEqual(state.growthXp, 2)

        state.activity = .sleeping
        state.stats.mood = 50
        XCTAssertEqual(GameRules.greet(&state, at: now), .conditionNotMet)
    }

    func testFeedConsumesItemAndCapsStats() {
        var state = makeState()
        state.inventory["turtle_food"] = 1
        state.stats.satiety = 90
        state.stats.mood = 99
        XCTAssertTrue(GameRules.canFeed(state))
        XCTAssertNil(GameRules.feed(&state, itemID: "turtle_food", at: now))
        XCTAssertEqual(state.stats.satiety, 100)
        XCTAssertEqual(state.stats.mood, 100)
        XCTAssertEqual(state.growthXp, 10)
        XCTAssertNil(state.inventory["turtle_food"])

        XCTAssertEqual(GameRules.feed(&state, itemID: "turtle_food", at: now), .conditionNotMet)
        state.stats.satiety = 50
        XCTAssertEqual(GameRules.feed(&state, itemID: "turtle_food", at: now), .itemMissing)
        state.inventory["soap"] = 1
        XCTAssertEqual(GameRules.feed(&state, itemID: "soap", at: now), .unknownItem)
        state.stats.satiety = 95
        state.inventory["seaweed"] = 1
        XCTAssertEqual(GameRules.feed(&state, itemID: "seaweed", at: now), .conditionNotMet)
    }

    func testBathAndPlayConditionsAndEffects() {
        var state = makeState()
        state.inventory["bubble_bath"] = 1
        state.stats.cleanliness = 60
        state.stats.mood = 50
        XCTAssertNil(GameRules.bath(&state, itemID: "bubble_bath", at: now))
        XCTAssertEqual(state.stats.cleanliness, 100)
        XCTAssertEqual(state.stats.mood, 55)
        XCTAssertEqual(state.growthXp, 10)
        XCTAssertNil(state.inventory["bubble_bath"])
        state.stats.cleanliness = 95
        XCTAssertFalse(GameRules.canBath(state))

        state = makeState()
        state.inventory["ball"] = 1
        state.stats.energy = 14
        XCTAssertFalse(GameRules.canPlay(state))
        XCTAssertEqual(GameRules.play(&state, itemID: "ball", at: now), .conditionNotMet)
        state.stats.energy = 15
        state.stats.mood = 50
        XCTAssertNil(GameRules.play(&state, itemID: "ball", at: now))
        XCTAssertEqual(state.stats.energy, 0)
        XCTAssertEqual(state.stats.mood, 85)
        XCTAssertEqual(state.growthXp, 5)
        XCTAssertNil(state.inventory["ball"])
    }

    func testSleepAndWakeRules() {
        var state = makeState()
        XCTAssertTrue(GameRules.canSleep(state))
        XCTAssertNil(GameRules.sleep(&state, at: now))
        XCTAssertEqual(state.activity, .sleeping)
        XCTAssertEqual(state.growthXp, 0)
        XCTAssertFalse(GameRules.canGreet(state))
        XCTAssertEqual(GameRules.sleep(&state, at: now), .conditionNotMet)
        XCTAssertTrue(GameRules.canWake(state))
        XCTAssertNil(GameRules.wake(&state, at: now))
        XCTAssertEqual(state.activity, .idle)
        XCTAssertEqual(state.growthXp, 3)
        XCTAssertEqual(GameRules.wake(&state, at: now), .conditionNotMet)

        state.stats.energy = 100
        XCTAssertFalse(GameRules.canSleep(state))
        XCTAssertEqual(GameRules.sleep(&state, at: now), .conditionNotMet)
    }

    func testPurchaseConsumableAndDecoration() {
        var state = makeState()
        XCTAssertNil(GameRules.purchaseConsumable(&state, itemID: "seaweed_seed", at: now))
        XCTAssertEqual(state.currency, 97)
        XCTAssertEqual(state.inventory["seaweed_seed"], 1)
        XCTAssertNil(GameRules.purchaseConsumable(&state, itemID: "seaweed_seed", at: now))
        XCTAssertEqual(state.inventory["seaweed_seed"], 2)
        XCTAssertEqual(state.currency, 94)

        state.currency = 2
        XCTAssertEqual(GameRules.purchaseConsumable(&state, itemID: "seaweed_seed", at: now), .insufficientShells)
        XCTAssertEqual(state.currency, 2)
        XCTAssertEqual(GameRules.purchaseConsumable(&state, itemID: "unknown", at: now), .unknownItem)

        state.currency = 100
        XCTAssertNil(GameRules.purchaseDecoration(&state, itemID: "shell_wind_chime", at: now))
        XCTAssertEqual(state.currency, 70)
        XCTAssertEqual(state.ownedDecorations, ["shell_wind_chime"])
        XCTAssertEqual(GameRules.purchaseDecoration(&state, itemID: "shell_wind_chime", at: now), .alreadyOwned)
        XCTAssertEqual(state.currency, 70)
        XCTAssertEqual(state.ownedDecorations, ["shell_wind_chime"])
        XCTAssertEqual(GameRules.purchaseDecoration(&state, itemID: "unknown", at: now), .unknownItem)
        state.currency = 10
        XCTAssertEqual(GameRules.purchaseDecoration(&state, itemID: "starfish_painting", at: now), .insufficientShells)
        XCTAssertEqual(state.currency, 10)
    }
}
