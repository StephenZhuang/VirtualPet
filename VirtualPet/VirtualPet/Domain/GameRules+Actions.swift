import Foundation

nonisolated enum GameRuleError: Error, Equatable {
    case invalidName
    case notIdle
    case conditionNotMet
    case itemMissing
    case insufficientShells
    case alreadyOwned
    case unknownItem
}

extension GameRules {
    static func validateName(_ raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    static func makeInitialState(name raw: String, now: Date) -> GameState? {
        guard let name = validateName(raw) else { return nil }
        return GameState(createdAt: now, petName: name)
    }

    static func canGreet(_ state: GameState) -> Bool {
        state.activity == .idle && state.stats.mood < 95
    }

    static func greet(_ state: inout GameState) -> GameRuleError? {
        guard canGreet(state) else { return .conditionNotMet }
        state.stats.mood = min(100, state.stats.mood + 5)
        state.growthXp += 2
        return nil
    }

    static func canFeed(_ state: GameState) -> Bool {
        state.activity == .idle && state.stats.satiety < 95
    }

    static func feed(_ state: inout GameState, itemID: String) -> GameRuleError? {
        guard canFeed(state) else { return .conditionNotMet }
        guard let item = ItemCatalog.consumable(id: itemID), item.kind == .food else { return .unknownItem }
        guard (state.inventory[itemID] ?? 0) > 0 else { return .itemMissing }
        consume(&state.inventory, id: itemID)
        state.stats.satiety = min(100, state.stats.satiety + item.satiety)
        state.stats.mood = min(100, state.stats.mood + item.mood)
        state.growthXp += 10
        return nil
    }

    static func canBath(_ state: GameState) -> Bool {
        state.activity == .idle && state.stats.cleanliness < 95
    }

    static func bath(_ state: inout GameState, itemID: String) -> GameRuleError? {
        guard canBath(state) else { return .conditionNotMet }
        guard let item = ItemCatalog.consumable(id: itemID), item.kind == .cleaner else { return .unknownItem }
        guard (state.inventory[itemID] ?? 0) > 0 else { return .itemMissing }
        consume(&state.inventory, id: itemID)
        state.stats.cleanliness = min(100, state.stats.cleanliness + item.cleanliness)
        state.stats.mood = min(100, state.stats.mood + item.mood)
        state.growthXp += 10
        return nil
    }

    static func canPlay(_ state: GameState) -> Bool {
        state.activity == .idle && state.stats.energy >= 15
    }

    static func play(_ state: inout GameState, itemID: String) -> GameRuleError? {
        guard canPlay(state) else { return .conditionNotMet }
        guard let item = ItemCatalog.consumable(id: itemID), item.kind == .toy else { return .unknownItem }
        guard (state.inventory[itemID] ?? 0) > 0 else { return .itemMissing }
        consume(&state.inventory, id: itemID)
        state.stats.mood = min(100, state.stats.mood + item.mood)
        state.stats.energy = max(0, state.stats.energy - 15)
        state.growthXp += 5
        return nil
    }

    static func canSleep(_ state: GameState) -> Bool {
        state.activity == .idle && state.stats.energy < 100
    }

    static func sleep(_ state: inout GameState) -> GameRuleError? {
        guard canSleep(state) else { return .conditionNotMet }
        state.activity = .sleeping
        return nil
    }

    static func canWake(_ state: GameState) -> Bool {
        state.activity == .sleeping
    }

    static func wake(_ state: inout GameState) -> GameRuleError? {
        guard canWake(state) else { return .conditionNotMet }
        state.activity = .idle
        state.growthXp += 3
        return nil
    }

    static func purchaseConsumable(_ state: inout GameState, itemID: String) -> GameRuleError? {
        guard let item = ItemCatalog.consumable(id: itemID) else { return .unknownItem }
        guard state.currency >= item.price else { return .insufficientShells }
        state.currency -= item.price
        state.inventory[item.id, default: 0] += 1
        return nil
    }

    static func purchaseDecoration(_ state: inout GameState, itemID: String) -> GameRuleError? {
        guard let item = ItemCatalog.decoration(id: itemID) else { return .unknownItem }
        guard !state.ownedDecorations.contains(itemID) else { return .alreadyOwned }
        guard state.currency >= item.price else { return .insufficientShells }
        state.currency -= item.price
        state.ownedDecorations.append(item.id)
        return nil
    }

    private static func consume(_ inventory: inout [String: Int], id: String) {
        let remaining = (inventory[id] ?? 0) - 1
        if remaining > 0 {
            inventory[id] = remaining
        } else {
            inventory[id] = nil
        }
    }
}
