import XCTest
@testable import VirtualPet

final class CareInteractionRulesTests: XCTestCase {
    func testFeedDropCompletesWithinTargetRadiusAroundMouth() {
        XCTAssertTrue(CareInteractionRules.isFeedDropComplete(distanceFromTarget: 0, stageSide: 374))
        XCTAssertTrue(CareInteractionRules.isFeedDropComplete(distanceFromTarget: 48.6, stageSide: 374))
        XCTAssertFalse(CareInteractionRules.isFeedDropComplete(distanceFromTarget: 48.7, stageSide: 374))
        XCTAssertFalse(CareInteractionRules.isFeedDropComplete(distanceFromTarget: 100, stageSide: 374))
        XCTAssertEqual(CareInteractionRules.feedTargetRadiusRatio, 0.13)
    }

    func testFeedTargetRadiusScalesWithStageSide() {
        XCTAssertTrue(CareInteractionRules.isFeedDropComplete(distanceFromTarget: 64.9, stageSide: 500))
        XCTAssertFalse(CareInteractionRules.isFeedDropComplete(distanceFromTarget: 65.1, stageSide: 500))
        XCTAssertFalse(CareInteractionRules.isFeedDropComplete(distanceFromTarget: 65, stageSide: 374))
    }

    func testPlayDragCompletesOnlyPastUpwardRatioThreshold() {
        XCTAssertTrue(CareInteractionRules.isPlayDragComplete(dy: -101, stageSide: 374))
        XCTAssertFalse(CareInteractionRules.isPlayDragComplete(dy: -100, stageSide: 374))
        XCTAssertFalse(CareInteractionRules.isPlayDragComplete(dy: 50, stageSide: 374))
        XCTAssertTrue(CareInteractionRules.isPlayDragComplete(dy: -136, stageSide: 500))
        XCTAssertFalse(CareInteractionRules.isPlayDragComplete(dy: -134, stageSide: 500))
        XCTAssertEqual(CareInteractionRules.playDragThresholdRatio, 0.27)
    }

    func testBathDistanceAccumulatesAndCompletesAtRatioThreshold() {
        let required = CareInteractionRules.bathRequiredDistance(stageSide: 374)
        XCTAssertEqual(required, 216.92, accuracy: 0.0001)
        let first = CareInteractionRules.accumulatedBathDistance(current: 0, dx: 30, dy: 40)
        XCTAssertEqual(first, 50, accuracy: 0.0001)
        let second = CareInteractionRules.accumulatedBathDistance(current: first, dx: 0, dy: -30)
        XCTAssertEqual(second, 80, accuracy: 0.0001)
        XCTAssertFalse(CareInteractionRules.isBathComplete(distance: required - 0.01, stageSide: 374))
        XCTAssertTrue(CareInteractionRules.isBathComplete(distance: required, stageSide: 374))
    }

    func testPoppedBubbleCountFollowsSixthSteps() {
        XCTAssertEqual(CareInteractionRules.bathBubbleCount, 6)
        XCTAssertEqual(CareInteractionRules.poppedBubbleCount(progress: 0), 0)
        XCTAssertEqual(CareInteractionRules.poppedBubbleCount(progress: 0.1), 0)
        XCTAssertEqual(CareInteractionRules.poppedBubbleCount(progress: 1.0 / 6.0), 1)
        XCTAssertEqual(CareInteractionRules.poppedBubbleCount(progress: 0.5), 3)
        XCTAssertEqual(CareInteractionRules.poppedBubbleCount(progress: 5.0 / 6.0), 5)
        XCTAssertEqual(CareInteractionRules.poppedBubbleCount(progress: 1), 6)
        XCTAssertEqual(CareInteractionRules.poppedBubbleCount(progress: 1.2), 6)
        XCTAssertEqual(CareInteractionRules.poppedBubbleCount(progress: -0.2), 0)
        XCTAssertEqual(CareInteractionRules.poppedBubbleCount(progress: 1.0 / 3.0, total: 3), 1)
    }
}
