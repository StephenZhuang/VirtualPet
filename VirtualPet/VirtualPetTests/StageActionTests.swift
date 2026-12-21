import XCTest
import UIKit
@testable import VirtualPet

final class StageActionTests: XCTestCase {
    func testEatUsesItemSpecificPrefixWhenFramesExist() {
        var checked: [String] = []
        let prefix = StageAction.eat(itemID: "seaweed").animationPrefix { candidate in
            checked.append(candidate)
            return true
        }
        XCTAssertEqual(prefix, "turtle_eat_seaweed")
        XCTAssertEqual(checked, ["turtle_eat_seaweed"])
    }

    func testPlayUsesItemSpecificPrefixExceptBall() {
        XCTAssertEqual(
            StageAction.play(itemID: "ball").animationPrefix(hasFrames: { _ in true }),
            "turtle_play"
        )
        var checked: [String] = []
        let prefix = StageAction.play(itemID: "frisbee").animationPrefix { candidate in
            checked.append(candidate)
            return true
        }
        XCTAssertEqual(prefix, "turtle_play_frisbee")
        XCTAssertEqual(checked, ["turtle_play_frisbee"])
    }

    func testEatAndPlayFallBackToGenericPrefixWhenFramesMissing() {
        XCTAssertEqual(
            StageAction.eat(itemID: "seaweed").animationPrefix(hasFrames: { _ in false }),
            "turtle_eat"
        )
        XCTAssertEqual(
            StageAction.play(itemID: "puzzle").animationPrefix(hasFrames: { _ in false }),
            "turtle_play"
        )
        XCTAssertEqual(
            StageAction.play(itemID: "ball").animationPrefix(hasFrames: { _ in false }),
            "turtle_play"
        )
        XCTAssertEqual(StageAction.eatFallbackPrefix, "turtle_eat")
        XCTAssertEqual(StageAction.playFallbackPrefix, "turtle_play")
    }

    func testHelloAndBathUseFixedPrefixWithoutFrameChecks() {
        var checked: [String] = []
        XCTAssertEqual(
            StageAction.hello.animationPrefix { candidate in
                checked.append(candidate)
                return false
            },
            "turtle_hello"
        )
        XCTAssertEqual(
            StageAction.bath.animationPrefix { candidate in
                checked.append(candidate)
                return false
            },
            "turtle_bath"
        )
        XCTAssertTrue(checked.isEmpty)
    }

    func testAllFoodsAndToysMapToExpectedPrimaryPrefixes() {
        XCTAssertEqual(ItemCatalog.foods.count, 6)
        XCTAssertEqual(ItemCatalog.toys.count, 6)
        for item in ItemCatalog.foods {
            XCTAssertEqual(
                StageAction.eat(itemID: item.id).animationPrefix(hasFrames: { _ in true }),
                "turtle_eat_\(item.id)"
            )
        }
        for item in ItemCatalog.toys {
            let expected = item.id == "ball" ? "turtle_play" : "turtle_play_\(item.id)"
            XCTAssertEqual(
                StageAction.play(itemID: item.id).animationPrefix(hasFrames: { _ in true }),
                expected
            )
        }
    }

    func testTimePerFrame() {
        XCTAssertEqual(StageAction.hello.timePerFrame, 0.35, accuracy: 0.0001)
        XCTAssertEqual(StageAction.eat(itemID: "seaweed").timePerFrame, 0.30, accuracy: 0.0001)
        XCTAssertEqual(StageAction.bath.timePerFrame, 0.30, accuracy: 0.0001)
        XCTAssertEqual(StageAction.play(itemID: "ball").timePerFrame, 0.30, accuracy: 0.0001)
    }

    /// 专属前缀名打错在运行时只会静默回退通用序列，这里直接核对 11 套 × 4 帧是否真入库
    func testAllItemSpecificAnimationFramesAreBundled() {
        for item in ItemCatalog.foods {
            for index in 1...4 {
                let frame = String(format: "turtle_eat_%@_%02d", item.id, index)
                XCTAssertNotNil(UIImage(named: frame), "进食专属动画帧未入库：\(frame)")
            }
        }
        for item in ItemCatalog.toys where item.id != "ball" {
            for index in 1...4 {
                let frame = String(format: "turtle_play_%@_%02d", item.id, index)
                XCTAssertNotNil(UIImage(named: frame), "玩耍专属动画帧未入库：\(frame)")
            }
        }
        for index in 1...4 {
            XCTAssertNotNil(UIImage(named: String(format: "turtle_eat_%02d", index)), "进食兜底帧未入库")
            XCTAssertNotNil(UIImage(named: String(format: "turtle_play_%02d", index)), "玩耍兜底 / 皮球帧未入库")
        }
    }
}
