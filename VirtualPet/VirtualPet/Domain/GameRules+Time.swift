import Foundation

nonisolated enum GameRules {}

extension GameRules {
    static let maxOfflineInterval: TimeInterval = 7 * 24 * 60 * 60

    private static let offlineFloor = 10.0
    private static let lowStatThreshold = 20.0
    private static let sleepEnergyRecoveryPerHour = 20.0
    private static let wakeGrowthXp = 3
    private static let boundaryEpsilon = 1e-9

    static func offlineInterval(from start: Date, to end: Date) -> TimeInterval {
        min(max(0, end.timeIntervalSince(start)), maxOfflineInterval)
    }

    static func advance(_ state: inout GameState, by seconds: TimeInterval, floor: Double) {
        guard seconds > 0 else { return }
        var remaining = seconds
        var iterations = 0
        while remaining > 0.000001 && iterations < 10_000 {
            iterations += 1
            if state.activity == .sleeping {
                if state.stats.energy >= 100 {
                    wakeFromSleep(&state)
                    continue
                }
                let hoursToFull = (100 - state.stats.energy) / sleepEnergyRecoveryPerHour
                let stepSeconds = min(remaining, hoursToFull * 3600)
                let hours = stepSeconds / 3600
                state.stats.satiety = decayed(state.stats.satiety, rate: 2, hours: hours, floor: floor)
                state.stats.cleanliness = decayed(state.stats.cleanliness, rate: 1.5, hours: hours, floor: floor)
                state.stats.energy = min(100, state.stats.energy + sleepEnergyRecoveryPerHour * hours)
                remaining -= stepSeconds
                if state.stats.energy >= 99.999999 {
                    state.stats.energy = 100
                    wakeFromSleep(&state)
                }
                continue
            }
            // M1 仅推进 idle / sleeping；working / studying / adventuring 的结算属于后续里程碑
            guard state.activity == .idle else { return }
            let consumed = advanceIdleStep(&state.stats, maxHours: remaining / 3600, floor: floor)
            guard consumed > 0 else { return }
            remaining -= consumed * 3600
        }
    }

    static func settleOffline(_ state: inout GameState, at now: Date) {
        guard now >= state.lastUpdatedAt else {
            state.lastUpdatedAt = now
            return
        }
        let elapsed = offlineInterval(from: state.lastUpdatedAt, to: now)
        advance(&state, by: elapsed, floor: offlineFloor)
        state.lastUpdatedAt = now
    }

    private static func advanceIdleStep(_ stats: inout PetStats, maxHours: Double, floor: Double) -> Double {
        // 浮点累积误差会让属性停在阈值附近（如 20.000000000000014），先吸附到边界再计算步长，
        // 避免算出约 1e-15 的极小步长导致后续时间段被整体跳过
        let satiety = snapped(stats.satiety, near: [lowStatThreshold, floor])
        let cleanliness = snapped(stats.cleanliness, near: [lowStatThreshold, floor])
        let mood = snapped(stats.mood, near: [floor])
        let energy = snapped(stats.energy, near: [floor])
        let moodRate = 3.0 + (satiety <= lowStatThreshold ? 2.0 : 0) + (cleanliness <= lowStatThreshold ? 2.0 : 0)
        var step = maxHours
        if satiety > lowStatThreshold + boundaryEpsilon { step = min(step, (satiety - lowStatThreshold) / 4) }
        if cleanliness > lowStatThreshold + boundaryEpsilon { step = min(step, (cleanliness - lowStatThreshold) / 3) }
        if satiety > floor + boundaryEpsilon { step = min(step, (satiety - floor) / 4) }
        if cleanliness > floor + boundaryEpsilon { step = min(step, (cleanliness - floor) / 3) }
        if energy > floor + boundaryEpsilon { step = min(step, (energy - floor) / 4) }
        if mood > floor + boundaryEpsilon { step = min(step, (mood - floor) / moodRate) }
        guard step > 0 else { return maxHours }
        stats.satiety = snapped(decayed(satiety, rate: 4, hours: step, floor: floor), near: [lowStatThreshold, floor])
        stats.cleanliness = snapped(decayed(cleanliness, rate: 3, hours: step, floor: floor), near: [lowStatThreshold, floor])
        stats.energy = snapped(decayed(energy, rate: 4, hours: step, floor: floor), near: [floor])
        stats.mood = snapped(decayed(mood, rate: moodRate, hours: step, floor: floor), near: [floor])
        return step
    }

    private static func snapped(_ value: Double, near boundaries: [Double]) -> Double {
        for boundary in boundaries {
            if abs(value - boundary) <= boundaryEpsilon {
                return boundary
            }
        }
        return value
    }

    private static func decayed(_ value: Double, rate: Double, hours: Double, floor: Double) -> Double {
        // 保底只阻止继续下降，不得把已低于 floor 的值抬升
        let lowerBound = min(value, floor)
        return max(lowerBound, value - rate * hours)
    }

    private static func wakeFromSleep(_ state: inout GameState) {
        state.activity = .idle
        state.growthXp += wakeGrowthXp
    }
}
