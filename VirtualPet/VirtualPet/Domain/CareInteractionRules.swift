import Foundation

/// 轻交互（喂食 / 洗澡 / 玩耍）按舞台边长比例的阈值、命中与进度判定，供舞台内轻交互层与单元测试共用
nonisolated enum CareInteractionRules {
    static let feedTargetRadiusRatio: Double = 0.13
    static let bathRequiredDistanceRatio: Double = 0.58
    static let playDragThresholdRatio: Double = 0.27
    static let bathBubbleCount = 6

    static func isFeedDropComplete(distanceFromTarget: Double, stageSide: Double) -> Bool {
        distanceFromTarget <= feedTargetRadiusRatio * stageSide
    }

    static func bathRequiredDistance(stageSide: Double) -> Double {
        bathRequiredDistanceRatio * stageSide
    }

    static func accumulatedBathDistance(current: Double, dx: Double, dy: Double) -> Double {
        current + (dx * dx + dy * dy).squareRoot()
    }

    static func isBathComplete(distance: Double, stageSide: Double) -> Bool {
        distance >= bathRequiredDistance(stageSide: stageSide)
    }

    static func poppedBubbleCount(progress: Double, total: Int = bathBubbleCount) -> Int {
        guard total > 0 else { return 0 }
        let clamped = min(max(progress, 0), 1)
        return (1...total).filter { index in clamped >= Double(index) / Double(total) }.count
    }

    static func isPlayDragComplete(dy: Double, stageSide: Double) -> Bool {
        dy < -playDragThresholdRatio * stageSide
    }
}
