import Foundation

/// 轻交互（喂食 / 洗澡 / 玩耍）的手势阈值与判定，供视图与单元测试共用
nonisolated enum CareInteractionRules {
    static let feedMinUpwardDrag: Double = 140
    static let feedMaxHorizontalDrift: Double = 120
    static let bathRequiredDistance: Double = 220
    static let playMinUpwardDrag: Double = 100

    static func isFeedDragComplete(dx: Double, dy: Double) -> Bool {
        dy < -feedMinUpwardDrag && abs(dx) < feedMaxHorizontalDrift
    }

    static func accumulatedBathDistance(current: Double, dx: Double, dy: Double) -> Double {
        current + (dx * dx + dy * dy).squareRoot()
    }

    static func isBathComplete(distance: Double) -> Bool {
        distance >= bathRequiredDistance
    }

    static func isPlayDragComplete(dy: Double) -> Bool {
        dy < -playMinUpwardDrag
    }
}
