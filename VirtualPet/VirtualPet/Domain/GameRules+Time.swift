import Foundation

nonisolated enum GameRules {}

nonisolated extension GameRules {
    static let maxOfflineInterval: TimeInterval = 7 * 24 * 60 * 60
    static let maxActivityDuration: TimeInterval = 1800
    static let offlineAutoSleepIdleThreshold: TimeInterval = 3600
    static let sickThreshold = 30.0

    private static let offlineFloor = 10.0
    private static let lowStatThreshold = 20.0
    private static let sleepEnergyRecoveryPerHour = 20.0
    private static let wakeGrowthXp = 3
    private static let boundaryEpsilon = 1e-9

    static let jobStarBonusPerStar = 0.05
    static let workShellsTideMultiplier = 1.3
    static let workGrowthTideMultiplier = 1.5
    static let adventureShellsTideMultiplier = 1.5
    static let tuitionTideMultiplier = 0.75
    static let homeLv4GrowthMultiplier = 1.2
    static let homeLv5ShellsMultiplier = 1.15

    static func offlineInterval(from start: Date, to end: Date) -> TimeInterval {
        min(max(0, end.timeIntervalSince(start)), maxOfflineInterval)
    }

    /// 时间推进：事件驱动分段积分（睡眠回满、活动结束、健康 / 低值阈值、离线自动入睡等事件点切分）
    static func advance(
        _ state: inout GameState,
        by seconds: TimeInterval,
        floor: Double,
        startingAt start: Date,
        calendar: Calendar = .current,
        random: RandomSource = SystemRandomSource(),
        log: GameEventLog? = nil,
        autoSleepIdleThreshold: TimeInterval? = nil
    ) {
        guard seconds > 0 else { return }
        var remaining = seconds
        var elapsed: TimeInterval = 0
        var idleElapsed: TimeInterval = 0
        var autoSleeping = false
        var iterations = 0
        while remaining > 0.000001 && iterations < 100_000 {
            iterations += 1
            let currentTime = start.addingTimeInterval(elapsed)
            switch state.activity {
            case .sleeping:
                if state.stats.energy >= 100 - 0.000001 {
                    state.stats.energy = 100
                    if !autoSleeping {
                        wakeFromSleep(&state)
                        idleElapsed = 0
                        continue
                    }
                }
                let consumed = advanceSleepStep(
                    &state.stats, maxHours: remaining / 3600, floor: floor, homeLevel: state.homeLevel
                )
                let consumedSeconds = min(consumed * 3600, remaining)
                remaining -= consumedSeconds
                elapsed += consumedSeconds
                if state.stats.energy >= 100 - 0.000001 {
                    state.stats.energy = 100
                    if !autoSleeping {
                        wakeFromSleep(&state)
                        idleElapsed = 0
                    }
                }
            case .working, .studying, .adventuring:
                guard let endAt = state.activityEndAt else {
                    state.activity = .idle
                    state.activityID = nil
                    state.activityEndAt = nil
                    state.activityTotalCount = 0
                    state.activityRemainingCount = 0
                    state.activityQueue = []
                    idleElapsed = 0
                    continue
                }
                let toEnd = endAt.timeIntervalSince(currentTime)
                if toEnd <= 0.000001 {
                    completeActivity(&state, at: endAt, calendar: calendar, random: random, log: log)
                    idleElapsed = 0
                    continue
                }
                let stepHours = min(remaining, toEnd) / 3600
                let consumed = advanceAwakeStep(
                    &state.stats, maxHours: stepHours, floor: floor, homeLevel: state.homeLevel
                )
                let consumedSeconds = min(consumed * 3600, remaining)
                remaining -= consumedSeconds
                elapsed += consumedSeconds
                if toEnd - consumedSeconds <= 0.000001 {
                    completeActivity(&state, at: endAt, calendar: calendar, random: random, log: log)
                    idleElapsed = 0
                }
            case .idle:
                var idleLimit = remaining
                if let threshold = autoSleepIdleThreshold {
                    idleLimit = min(idleLimit, max(0, threshold - idleElapsed))
                }
                let consumed = advanceAwakeStep(
                    &state.stats, maxHours: idleLimit / 3600, floor: floor, homeLevel: state.homeLevel
                )
                let consumedSeconds = min(consumed * 3600, remaining)
                remaining -= consumedSeconds
                elapsed += consumedSeconds
                idleElapsed += consumedSeconds
                if let threshold = autoSleepIdleThreshold,
                   idleElapsed >= threshold - boundaryEpsilon,
                   remaining > 0.000001 {
                    state.activity = .sleeping
                    state.counters.sleep += 1
                    if state.counters.sleep == 1 {
                        recordMemoir(&state, id: "first_sleep", at: start.addingTimeInterval(elapsed))
                    }
                    autoSleeping = true
                }
            }
        }
        evaluateProgress(&state, at: start.addingTimeInterval(seconds), calendar: calendar, log: log)
    }

    static func settleOffline(
        _ state: inout GameState,
        at now: Date,
        calendar: Calendar = .current,
        random: RandomSource = SystemRandomSource(),
        log: GameEventLog? = nil
    ) {
        if state.activity.isOccupied, let endAt = state.activityEndAt,
           endAt > now.addingTimeInterval(maxActivityDuration) {
            state.activityEndAt = now.addingTimeInterval(maxActivityDuration)
        }
        guard now >= state.lastUpdatedAt else {
            state.lastUpdatedAt = now
            evaluateProgress(&state, at: now, calendar: calendar, log: log)
            return
        }
        let elapsed = offlineInterval(from: state.lastUpdatedAt, to: now)
        let start = state.lastUpdatedAt
        advance(
            &state,
            by: elapsed,
            floor: offlineFloor,
            startingAt: start,
            calendar: calendar,
            random: random,
            log: log,
            autoSleepIdleThreshold: offlineAutoSleepIdleThreshold
        )
        if state.activity == .sleeping && state.stats.energy >= 100 - 0.000001 {
            state.stats.energy = 100
            wakeFromSleep(&state)
        }
        state.lastUpdatedAt = now
        evaluateProgress(&state, at: now, calendar: calendar, log: log)
    }

    // MARK: - 清醒区间积分

    private static func advanceAwakeStep(
        _ stats: inout PetStats,
        maxHours: Double,
        floor: Double,
        homeLevel: Int
    ) -> Double {
        guard maxHours > 0 else { return 0 }
        let decayScale = homeLevel >= 3 ? 0.9 : 1.0
        let satiety = snapped(stats.satiety, near: [lowStatThreshold, floor])
        let cleanliness = snapped(stats.cleanliness, near: [lowStatThreshold, floor])
        let mood = snapped(stats.mood, near: [floor])
        let energy = snapped(stats.energy, near: [floor])
        let health = snapped(stats.health, near: [sickThreshold, 100, floor])

        let satietyRate = 4.0 * decayScale
        let cleanlinessRate = 3.0 * decayScale
        let energyRate = 4.0 * decayScale
        let lowSatiety = satiety <= lowStatThreshold + boundaryEpsilon
        let lowCleanliness = cleanliness <= lowStatThreshold + boundaryEpsilon
        let moodRate = (3.0 + (lowSatiety ? 2.0 : 0) + (lowCleanliness ? 2.0 : 0)) * decayScale
        let healthGood = satiety > lowStatThreshold + boundaryEpsilon
            && cleanliness > lowStatThreshold + boundaryEpsilon
        let recovering = health > sickThreshold - boundaryEpsilon
        let healthRate: Double
        if healthGood {
            healthRate = recovering ? 2.0 : 1.0
        } else {
            healthRate = -4.0
        }

        var step = maxHours
        if satiety > lowStatThreshold + boundaryEpsilon {
            step = min(step, (satiety - lowStatThreshold) / satietyRate)
        } else if satiety > floor + boundaryEpsilon {
            step = min(step, (satiety - floor) / satietyRate)
        }
        if cleanliness > lowStatThreshold + boundaryEpsilon {
            step = min(step, (cleanliness - lowStatThreshold) / cleanlinessRate)
        } else if cleanliness > floor + boundaryEpsilon {
            step = min(step, (cleanliness - floor) / cleanlinessRate)
        }
        if energy > floor + boundaryEpsilon {
            step = min(step, (energy - floor) / energyRate)
        }
        if mood > floor + boundaryEpsilon {
            step = min(step, (mood - floor) / moodRate)
        }
        if healthGood {
            if recovering {
                if health < 100 - boundaryEpsilon {
                    step = min(step, (100 - health) / healthRate)
                }
            } else if health > floor + boundaryEpsilon {
                step = min(step, (sickThreshold - health) / healthRate)
            }
        } else if health > floor + boundaryEpsilon {
            step = min(step, (health - floor) / -healthRate)
        }
        guard step > 0 else {
            stats.satiety = satiety
            stats.cleanliness = cleanliness
            stats.mood = mood
            stats.energy = energy
            stats.health = health
            return maxHours
        }

        stats.satiety = snapped(
            decayed(satiety, rate: satietyRate, hours: step, floor: floor), near: [lowStatThreshold, floor]
        )
        stats.cleanliness = snapped(
            decayed(cleanliness, rate: cleanlinessRate, hours: step, floor: floor), near: [lowStatThreshold, floor]
        )
        stats.energy = snapped(decayed(energy, rate: energyRate, hours: step, floor: floor), near: [floor])
        stats.mood = snapped(decayed(mood, rate: moodRate, hours: step, floor: floor), near: [floor])
        if healthRate > 0 {
            let target = recovering ? 100.0 : sickThreshold
            stats.health = snapped(min(target, health + healthRate * step), near: [sickThreshold, 100])
        } else {
            stats.health = snapped(
                decayed(health, rate: -healthRate, hours: step, floor: floor), near: [sickThreshold, floor]
            )
        }
        return step
    }

    // MARK: - 睡眠区间积分

    private static func advanceSleepStep(
        _ stats: inout PetStats,
        maxHours: Double,
        floor: Double,
        homeLevel: Int
    ) -> Double {
        guard maxHours > 0 else { return 0 }
        let decayScale = homeLevel >= 3 ? 0.9 : 1.0
        let recoveryScale = homeLevel >= 2 ? 1.1 : 1.0
        let satiety = snapped(stats.satiety, near: [lowStatThreshold, floor])
        let cleanliness = snapped(stats.cleanliness, near: [lowStatThreshold, floor])
        let energy = snapped(stats.energy, near: [100])
        let health = snapped(stats.health, near: [sickThreshold, 100, floor])

        let healthGood = satiety > lowStatThreshold + boundaryEpsilon
            && cleanliness > lowStatThreshold + boundaryEpsilon
        let sickSegment: Bool
        if health > sickThreshold + boundaryEpsilon {
            sickSegment = false
        } else if health < sickThreshold - boundaryEpsilon {
            sickSegment = true
        } else {
            // 恰好 30：达标恢复中视为即将脱离生病，否则视为已生病
            sickSegment = !healthGood
        }
        let energyRate = (sickSegment ? sleepEnergyRecoveryPerHour * 0.5 : sleepEnergyRecoveryPerHour) * recoveryScale
        let satietyRate = 2.0 * decayScale
        let cleanlinessRate = 1.5 * decayScale
        let recovering = healthGood && health > sickThreshold - boundaryEpsilon
        let healthRate: Double
        if healthGood {
            healthRate = recovering ? 2.0 : 1.0
        } else {
            healthRate = -4.0
        }

        var step = maxHours
        if energy < 100 - boundaryEpsilon {
            step = min(step, (100 - energy) / energyRate)
        }
        if satiety > lowStatThreshold + boundaryEpsilon {
            step = min(step, (satiety - lowStatThreshold) / satietyRate)
        } else if satiety > floor + boundaryEpsilon {
            step = min(step, (satiety - floor) / satietyRate)
        }
        if cleanliness > lowStatThreshold + boundaryEpsilon {
            step = min(step, (cleanliness - lowStatThreshold) / cleanlinessRate)
        } else if cleanliness > floor + boundaryEpsilon {
            step = min(step, (cleanliness - floor) / cleanlinessRate)
        }
        if healthGood {
            if recovering {
                if health < 100 - boundaryEpsilon {
                    step = min(step, (100 - health) / healthRate)
                }
            } else if health > floor + boundaryEpsilon {
                step = min(step, (sickThreshold - health) / healthRate)
            }
        } else {
            if health > floor + boundaryEpsilon {
                step = min(step, (health - floor) / 4.0)
            }
            // 健康从 > 30 跌破 30：生病状态切换导致睡眠精力恢复减半，需要在此切分
            if health > sickThreshold + boundaryEpsilon {
                step = min(step, (health - sickThreshold) / 4.0)
            }
        }
        guard step > 0 else {
            stats.satiety = satiety
            stats.cleanliness = cleanliness
            stats.energy = energy
            stats.health = health
            return maxHours
        }

        stats.satiety = snapped(
            decayed(satiety, rate: satietyRate, hours: step, floor: floor), near: [lowStatThreshold, floor]
        )
        stats.cleanliness = snapped(
            decayed(cleanliness, rate: cleanlinessRate, hours: step, floor: floor), near: [lowStatThreshold, floor]
        )
        stats.energy = snapped(min(100, energy + energyRate * step), near: [100])
        if healthRate > 0 {
            let target = recovering ? 100.0 : sickThreshold
            stats.health = snapped(min(target, health + healthRate * step), near: [sickThreshold, 100])
        } else {
            stats.health = snapped(
                decayed(health, rate: 4.0, hours: step, floor: floor), near: [sickThreshold, floor]
            )
        }
        return step
    }

    // MARK: - 活动完成结算

    static let batchSimulationLimit = 100

    static func maxBatchCount(
        stats: PetStats,
        homeLevel: Int,
        costEnergy: Double,
        costSatiety: Double,
        costCleanliness: Double,
        costMood: Double,
        canStartNext: (PetStats) -> Bool
    ) -> Int {
        var simulated = stats
        var count = 0
        while count < batchSimulationLimit {
            guard canStartNext(simulated) else { break }
            advanceAwakeUnit(&simulated, homeLevel: homeLevel)
            applyCosts(
                &simulated,
                energy: costEnergy, satiety: costSatiety,
                cleanliness: costCleanliness, mood: costMood
            )
            count += 1
        }
        return count
    }

    private static func advanceAwakeUnit(_ stats: inout PetStats, homeLevel: Int) {
        var remaining = maxActivityDuration
        var iterations = 0
        while remaining > 0.000001 && iterations < 1000 {
            iterations += 1
            let consumed = advanceAwakeStep(
                &stats, maxHours: remaining / 3600, floor: 0, homeLevel: homeLevel
            )
            let consumedSeconds = min(consumed * 3600, remaining)
            if consumedSeconds <= 0 { break }
            remaining -= consumedSeconds
        }
    }

    private static func completeActivity(
        _ state: inout GameState,
        at now: Date,
        calendar: Calendar,
        random: RandomSource,
        log: GameEventLog?
    ) {
        let activityID = state.activityID
        switch state.activity {
        case .working:
            if let activityID, let job = JobCatalog.job(id: activityID) {
                completeJob(&state, job: job, at: now, calendar: calendar, log: log)
            }
        case .studying:
            if let activityID, let course = CourseCatalog.course(id: activityID) {
                completeCourse(&state, course: course, at: now, calendar: calendar, log: log)
            }
        case .adventuring:
            if let activityID, let location = AdventureCatalog.location(id: activityID) {
                completeAdventure(
                    &state, location: location, at: now, calendar: calendar, random: random, log: log
                )
            }
        case .idle, .sleeping:
            break
        }
        if canContinueBatch(state, at: now, calendar: calendar) {
            state.activityRemainingCount -= 1
            state.activityEndAt = now.addingTimeInterval(maxActivityDuration)
            evaluateProgress(&state, at: now, calendar: calendar, log: log)
        } else {
            state.activity = .idle
            state.activityID = nil
            state.activityEndAt = nil
            state.activityTotalCount = 0
            state.activityRemainingCount = 0
            evaluateProgress(&state, at: now, calendar: calendar, log: log)
            startNextQueuedActivity(&state, at: now, calendar: calendar, log: log)
        }
    }

    private static func canContinueBatch(_ state: GameState, at now: Date, calendar: Calendar) -> Bool {
        guard state.activityRemainingCount > 0, !isSick(state), let id = state.activityID else { return false }
        switch state.activity {
        case .working:
            guard let job = JobCatalog.job(id: id) else { return false }
            return job.requirementMet(by: state) && state.stats.energy >= job.costEnergy
        case .studying:
            guard let course = CourseCatalog.course(id: id) else { return false }
            if course.repeatable {
                return !hasStudiedRepeatableToday(state, courseID: id, at: now, calendar: calendar)
            }
            return !courseAlreadyCompleted(course, state: state)
        case .adventuring:
            guard let location = AdventureCatalog.location(id: id) else { return false }
            return location.requirementMet(by: state) && state.stats.energy >= location.costEnergy
        case .idle, .sleeping:
            return false
        }
    }

    private static func completeJob(
        _ state: inout GameState,
        job: JobDefinition,
        at now: Date,
        calendar: Calendar,
        log: GameEventLog?
    ) {
        refreshDailyIfNeeded(&state, at: now, calendar: calendar)
        let tide = TodayTide.tide(for: now, calendar: calendar)
        let previousCount = state.jobCounts[job.id] ?? 0
        let stars = jobStars(count: previousCount)
        var shells = stars > 0
            ? scaled(job.rewardShells, by: 1 + jobStarBonusPerStar * Double(stars))
            : job.rewardShells
        if tide == .workShells { shells = scaled(shells, by: workShellsTideMultiplier) }
        if state.homeLevel >= 5 { shells = scaled(shells, by: homeLv5ShellsMultiplier) }
        var growth = job.rewardGrowth
        if tide == .workGrowth { growth = scaled(growth, by: workGrowthTideMultiplier) }
        if state.homeLevel >= 4 { growth = scaled(growth, by: homeLv4GrowthMultiplier) }
        applyCosts(
            &state.stats,
            energy: job.costEnergy, satiety: job.costSatiety,
            cleanliness: job.costCleanliness, mood: job.costMood
        )
        state.currency += shells
        state.growthXp += growth
        state.counters.work += 1
        state.jobCounts[job.id] = previousCount + 1
        addCodexEntry(&state.codex.jobs, id: job.id)
        incrementDailyProgress(&state, taskID: "work_once", by: 1, at: now, calendar: calendar)
        incrementCommissionProgress(&state, action: .work, by: 1, at: now, calendar: calendar)
        incrementWeeklyProgress(&state, action: .work, by: 1, at: now, calendar: calendar)
        completeOnboardingStepIfNeeded(&state, from: 3, condition: job.id == "flyer", to: 4)
        completeOnboardingStepIfNeeded(&state, from: 5, condition: job.id == "waiter", to: 6)
        if state.counters.work == 1 {
            recordMemoir(&state, id: "first_work", at: now)
        }
        log?.record(.jobCompleted(jobID: job.id, shells: shells, growth: growth))
    }

    private static func completeCourse(
        _ state: inout GameState,
        course: CourseDefinition,
        at now: Date,
        calendar: Calendar,
        log: GameEventLog?
    ) {
        let tide = TodayTide.tide(for: now, calendar: calendar)
        let growth = state.homeLevel >= 4 ? scaled(course.growth, by: homeLv4GrowthMultiplier) : course.growth
        state.growthXp += growth
        state.counters.study += 1
        incrementDailyProgress(&state, taskID: "study_once", by: 1, at: now, calendar: calendar)
        incrementCommissionProgress(&state, action: .study, by: 1, at: now, calendar: calendar)
        incrementWeeklyProgress(&state, action: .study, by: 1, at: now, calendar: calendar)
        if course.repeatable {
            let attributeFactor = tide.repeatableAttribute == course.capAttribute ? 2 : 1
            state.attributes.intelligence = min(
                100, state.attributes.intelligence + course.intelligenceGain * attributeFactor
            )
            state.attributes.physique = min(
                100, state.attributes.physique + course.physiqueGain * attributeFactor
            )
            state.attributes.charm = min(
                100, state.attributes.charm + course.charmGain * attributeFactor
            )
        } else {
            let done = completedLessons(for: course, state: state)
            if done + 1 < course.lessonCount {
                state.courseLessonProgress[course.id] = done + 1
            } else {
                state.courseLessonProgress.removeValue(forKey: course.id)
                state.attributes.intelligence = min(100, state.attributes.intelligence + course.intelligenceGain)
                state.attributes.physique = min(100, state.attributes.physique + course.physiqueGain)
                state.attributes.charm = min(100, state.attributes.charm + course.charmGain)
                if let award = course.educationAward, award > state.education {
                    state.education = award
                }
                if !state.completedCourses.contains(course.id) {
                    state.completedCourses.append(course.id)
                }
                recordMemoir(&state, id: "course_\(course.id)", at: now)
                completeOnboardingStepIfNeeded(&state, from: 4, condition: course.id == "primary_school", to: 5)
            }
        }
        log?.record(.courseCompleted(courseID: course.id, growth: growth))
    }

    private static func completeAdventure(
        _ state: inout GameState,
        location: AdventureLocation,
        at now: Date,
        calendar: Calendar,
        random: RandomSource,
        log: GameEventLog?
    ) {
        let baseShells = random.nextInt(in: location.shellRange)
        let tide = TodayTide.tide(for: now, calendar: calendar)
        var shells = baseShells
        if tide == .adventureShells { shells = scaled(shells, by: adventureShellsTideMultiplier) }
        if state.homeLevel >= 5 { shells = scaled(shells, by: homeLv5ShellsMultiplier) }
        let growth = state.homeLevel >= 4
            ? scaled(location.rewardGrowth, by: homeLv4GrowthMultiplier)
            : location.rewardGrowth
        var dropID = ""
        if !location.dropIDs.isEmpty {
            let due = (state.adventureDropProgress[location.id] ?? 0) + 1
            if due >= location.dropInterval {
                let index = random.nextInt(in: 0...(location.dropIDs.count - 1))
                dropID = location.dropIDs[index]
                state.adventureDropProgress.removeValue(forKey: location.id)
            } else {
                state.adventureDropProgress[location.id] = due
            }
        }
        applyCosts(
            &state.stats,
            energy: location.costEnergy, satiety: location.costSatiety,
            cleanliness: location.costCleanliness, mood: location.costMood
        )
        state.currency += shells
        state.growthXp += growth
        state.counters.adventure += 1
        incrementCommissionProgress(&state, action: .adventure, by: 1, at: now, calendar: calendar)
        incrementWeeklyProgress(&state, action: .adventure, by: 1, at: now, calendar: calendar)
        addCodexEntry(&state.codex.locations, id: location.id)
        if !dropID.isEmpty {
            if AdventureCatalog.isSouvenir(dropID) {
                addCodexEntry(&state.codex.souvenirs, id: dropID)
            } else if ItemCatalog.consumable(id: dropID) != nil {
                state.inventory[dropID, default: 0] += 1
            }
        }
        if state.counters.adventure == 1 {
            recordMemoir(&state, id: "first_adventure", at: now)
        }
        log?.record(
            .adventureCompleted(locationID: location.id, shells: shells, growth: growth, dropID: dropID)
        )
    }

    // MARK: - 工具

    private static func applyCosts(
        _ stats: inout PetStats,
        energy: Double,
        satiety: Double,
        cleanliness: Double,
        mood: Double
    ) {
        stats.energy = max(0, stats.energy - energy)
        stats.satiety = max(0, stats.satiety - satiety)
        stats.cleanliness = max(0, stats.cleanliness - cleanliness)
        stats.mood = max(0, stats.mood - mood)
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
