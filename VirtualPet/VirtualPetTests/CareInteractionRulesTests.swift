import XCTest
@testable import VirtualPet

final class CareInteractionRulesTests: XCTestCase {
    func testFeedDragCompletesOnUpwardDragWithinHorizontalDrift() {
        XCTAssertTrue(CareInteractionRules.isFeedDragComplete(dx: 0, dy: -141))
        XCTAssertTrue(CareInteractionRules.isFeedDragComplete(dx: 119, dy: -140.1))
        XCTAssertTrue(CareInteractionRules.isFeedDragComplete(dx: -119, dy: -140.1))
    }

    func testFeedDragCancelsOnShortDragOrWideDrift() {
        XCTAssertFalse(CareInteractionRules.isFeedDragComplete(dx: 0, dy: -140))
        XCTAssertFalse(CareInteractionRules.isFeedDragComplete(dx: 0, dy: -60))
        XCTAssertFalse(CareInteractionRules.isFeedDragComplete(dx: 120, dy: -200))
        XCTAssertFalse(CareInteractionRules.isFeedDragComplete(dx: -120, dy: -200))
        XCTAssertFalse(CareInteractionRules.isFeedDragComplete(dx: 0, dy: 150))
    }

    func testPlayDragCompletesOnlyPastUpwardThreshold() {
        XCTAssertTrue(CareInteractionRules.isPlayDragComplete(dy: -100.1))
        XCTAssertFalse(CareInteractionRules.isPlayDragComplete(dy: -100))
        XCTAssertFalse(CareInteractionRules.isPlayDragComplete(dy: 50))
    }

    func testBathDistanceAccumulatesAndCompletesAtThreshold() {
        let first = CareInteractionRules.accumulatedBathDistance(current: 0, dx: 30, dy: 40)
        XCTAssertEqual(first, 50, accuracy: 0.0001)
        let second = CareInteractionRules.accumulatedBathDistance(current: first, dx: 0, dy: -30)
        XCTAssertEqual(second, 80, accuracy: 0.0001)
        XCTAssertFalse(CareInteractionRules.isBathComplete(distance: 219.999))
        XCTAssertTrue(CareInteractionRules.isBathComplete(distance: 220))
    }
}
