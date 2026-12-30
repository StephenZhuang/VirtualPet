import Foundation

nonisolated enum GameRuleError: Error, Equatable {
    case invalidName
    case notIdle
    case conditionNotMet
    case itemMissing
    case insufficientShells
    case alreadyOwned
    case unknownItem
    case notSick
    case requirementNotMet
    case insufficientEnergy
    case alreadyCompleted
    case attributeMaxed
    case maxLevel
    case alreadyClaimed
    case taskNotComplete
    case titleLocked
    case nameDuplicate
    case alreadyStudiedToday
    case invalidCount
    case nothingToCancel
    case queueFull
    case queueBlocked
    case notBusy
    case reservationNotFound
}

// MARK: - 起名与建档

nonisolated extension GameRules {
    static func validateName(_ raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    static func makeInitialState(name raw: String, now: Date, calendar: Calendar = .current) -> GameState? {
        guard let name = validateName(raw) else { return nil }
        return GameState(createdAt: now, petName: name, calendar: calendar)
    }
}

// MARK: - 照料动作

nonisolated extension GameRules {
    static func canGreet(_ state: GameState) -> Bool {
        state.activity == .idle && state.stats.mood < 95
    }

    static func greet(
        _ state: inout GameState,
        at now: Date,
        calendar: Calendar = .current,
        log: GameEventLog? = nil
    ) -> GameRuleError? {
        guard canGreet(state) else { return .conditionNotMet }
        state.stats.mood = min(100, state.stats.mood + 5)
        state.growthXp += 2
        evaluateProgress(&state, at: now, calendar: calendar, log: log)
        return nil
    }

    static func canFeed(_ state: GameState) -> Bool {
        state.activity == .idle && state.stats.satiety < 95
    }

    static func feed(
        _ state: inout GameState,
        itemID: String,
        at now: Date,
        calendar: Calendar = .current,
        log: GameEventLog? = nil
    ) -> GameRuleError? {
        guard canFeed(state) else { return .conditionNotMet }
        guard let item = ItemCatalog.consumable(id: itemID), item.kind == .food else { return .unknownItem }
        guard (state.inventory[itemID] ?? 0) > 0 else { return .itemMissing }
        consume(&state.inventory, id: itemID)
        state.stats.satiety = min(100, state.stats.satiety + item.satiety)
        state.stats.mood = min(100, state.stats.mood + item.mood)
        let growth = careGrowthAmount(10, at: now, calendar: calendar)
        state.growthXp += growth
        state.counters.feed += 1
        addCodexEntry(&state.codex.foods, id: item.id)
        incrementDailyProgress(&state, taskID: "feed_twice", by: 1, at: now, calendar: calendar)
        incrementCommissionProgress(&state, action: .feed, by: 1, at: now, calendar: calendar)
        completeOnboardingStepIfNeeded(&state, from: 0, condition: state.onboarding.boughtFood, to: 1)
        if state.counters.feed == 1 {
            recordMemoir(&state, id: "first_feed", at: now)
        }
        evaluateProgress(&state, at: now, calendar: calendar, log: log)
        return nil
    }

    static func canBath(_ state: GameState) -> Bool {
        state.activity == .idle && state.stats.cleanliness < 95
    }

    static func bath(
        _ state: inout GameState,
        itemID: String,
        at now: Date,
        calendar: Calendar = .current,
        log: GameEventLog? = nil
    ) -> GameRuleError? {
        guard canBath(state) else { return .conditionNotMet }
        guard let item = ItemCatalog.consumable(id: itemID), item.kind == .cleaner else { return .unknownItem }
        guard (state.inventory[itemID] ?? 0) > 0 else { return .itemMissing }
        consume(&state.inventory, id: itemID)
        state.stats.cleanliness = min(100, state.stats.cleanliness + item.cleanliness)
        state.stats.mood = min(100, state.stats.mood + item.mood)
        let growth = careGrowthAmount(10, at: now, calendar: calendar)
        state.growthXp += growth
        state.counters.bath += 1
        incrementCommissionProgress(&state, action: .bath, by: 1, at: now, calendar: calendar)
        completeOnboardingStepIfNeeded(&state, from: 1, condition: state.onboarding.boughtCleaner, to: 2)
        if state.counters.bath == 1 {
            recordMemoir(&state, id: "first_bath", at: now)
        }
        evaluateProgress(&state, at: now, calendar: calendar, log: log)
        return nil
    }

    static func canPlay(_ state: GameState) -> Bool {
        state.activity == .idle && !isSick(state) && state.stats.energy >= 15
    }

    static func play(
        _ state: inout GameState,
        itemID: String,
        at now: Date,
        calendar: Calendar = .current,
        log: GameEventLog? = nil
    ) -> GameRuleError? {
        guard canPlay(state) else { return .conditionNotMet }
        guard let item = ItemCatalog.consumable(id: itemID), item.kind == .toy else { return .unknownItem }
        guard (state.inventory[itemID] ?? 0) > 0 else { return .itemMissing }
        consume(&state.inventory, id: itemID)
        state.stats.mood = min(100, state.stats.mood + item.mood)
        state.stats.energy = max(0, state.stats.energy - 15)
        let growth = careGrowthAmount(5, at: now, calendar: calendar)
        state.growthXp += growth
        state.counters.play += 1
        incrementCommissionProgress(&state, action: .play, by: 1, at: now, calendar: calendar)
        completeOnboardingStepIfNeeded(&state, from: 2, condition: state.onboarding.boughtToy, to: 3)
        if state.counters.play == 1 {
            recordMemoir(&state, id: "first_play", at: now)
        }
        evaluateProgress(&state, at: now, calendar: calendar, log: log)
        return nil
    }

    static func canSleep(_ state: GameState) -> Bool {
        state.activity == .idle && state.stats.energy < 100
    }

    static func sleep(
        _ state: inout GameState,
        at now: Date,
        calendar: Calendar = .current,
        log: GameEventLog? = nil
    ) -> GameRuleError? {
        guard canSleep(state) else { return .conditionNotMet }
        state.activity = .sleeping
        state.counters.sleep += 1
        if state.counters.sleep == 1 {
            recordMemoir(&state, id: "first_sleep", at: now)
        }
        evaluateProgress(&state, at: now, calendar: calendar, log: log)
        return nil
    }

    static func canWake(_ state: GameState) -> Bool {
        state.activity == .sleeping
    }

    static func wake(
        _ state: inout GameState,
        at now: Date,
        calendar: Calendar = .current,
        log: GameEventLog? = nil
    ) -> GameRuleError? {
        guard canWake(state) else { return .conditionNotMet }
        state.activity = .idle
        state.growthXp += 3
        evaluateProgress(&state, at: now, calendar: calendar, log: log)
        return nil
    }

    private static func careGrowthAmount(_ base: Int, at now: Date, calendar: Calendar) -> Int {
        TodayTide.tide(for: now, calendar: calendar) == .careGrowth ? base * 2 : base
    }
}

// MARK: - 购买与医疗

nonisolated extension GameRules {
    static func purchaseConsumable(
        _ state: inout GameState,
        itemID: String,
        at now: Date,
        calendar: Calendar = .current
    ) -> GameRuleError? {
        guard let item = ItemCatalog.consumable(id: itemID) else { return .unknownItem }
        guard state.currency >= item.price else { return .insufficientShells }
        state.currency -= item.price
        state.inventory[item.id, default: 0] += 1
        switch item.kind {
        case .food: state.onboarding.boughtFood = true
        case .cleaner: state.onboarding.boughtCleaner = true
        case .toy: state.onboarding.boughtToy = true
        case .medicine: break
        }
        return nil
    }

    static func purchaseDecoration(
        _ state: inout GameState,
        itemID: String,
        at now: Date,
        calendar: Calendar = .current
    ) -> GameRuleError? {
        guard let item = ItemCatalog.decoration(id: itemID) else { return .unknownItem }
        guard !state.ownedDecorations.contains(itemID) else { return .alreadyOwned }
        guard state.currency >= item.price else { return .insufficientShells }
        state.currency -= item.price
        state.ownedDecorations.append(item.id)
        return nil
    }

    static func canTakeMedicine(_ state: GameState) -> Bool {
        state.activity == .idle && isSick(state)
            && (state.inventory[ItemCatalog.coldMedicineID] ?? 0) > 0
    }

    static func takeMedicine(
        _ state: inout GameState,
        at now: Date,
        calendar: Calendar = .current,
        log: GameEventLog? = nil
    ) -> GameRuleError? {
        guard isSick(state) else { return .notSick }
        guard state.activity == .idle else { return .conditionNotMet }
        guard (state.inventory[ItemCatalog.coldMedicineID] ?? 0) > 0 else { return .itemMissing }
        consume(&state.inventory, id: ItemCatalog.coldMedicineID)
        state.stats.health = ItemCatalog.medicineHealth
        evaluateProgress(&state, at: now, calendar: calendar, log: log)
        return nil
    }

    static func canHospital(_ state: GameState) -> Bool {
        state.activity == .idle && isSick(state) && state.currency >= ItemCatalog.hospitalFee
    }

    static func goHospital(
        _ state: inout GameState,
        at now: Date,
        calendar: Calendar = .current,
        log: GameEventLog? = nil
    ) -> GameRuleError? {
        guard isSick(state) else { return .notSick }
        guard state.activity == .idle else { return .conditionNotMet }
        guard state.currency >= ItemCatalog.hospitalFee else { return .insufficientShells }
        state.currency -= ItemCatalog.hospitalFee
        state.stats.health = ItemCatalog.hospitalHealth
        evaluateProgress(&state, at: now, calendar: calendar, log: log)
        return nil
    }

    static func canRequestAid(_ state: GameState) -> Bool {
        state.activity == .idle && isSick(state)
            && state.currency < ItemCatalog.aidCurrencyThreshold && !state.sicknessAidUsed
    }

    static func requestAid(
        _ state: inout GameState,
        at now: Date,
        calendar: Calendar = .current,
        log: GameEventLog? = nil
    ) -> GameRuleError? {
        guard isSick(state) else { return .notSick }
        guard state.activity == .idle else { return .conditionNotMet }
        guard state.currency < ItemCatalog.aidCurrencyThreshold, !state.sicknessAidUsed else {
            return .conditionNotMet
        }
        state.sicknessAidUsed = true
        state.stats.health = ItemCatalog.aidHealth
        // 健康 > 30 会归一化重置 sicknessAidUsed；每次生病仅可求助一次
        evaluateProgress(&state, at: now, calendar: calendar, log: log)
        return nil
    }

    static func consume(_ inventory: inout [String: Int], id: String) {
        let remaining = (inventory[id] ?? 0) - 1
        if remaining > 0 {
            inventory[id] = remaining
        } else {
            inventory[id] = nil
        }
    }
}
