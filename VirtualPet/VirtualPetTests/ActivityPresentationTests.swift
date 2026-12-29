import XCTest
import UIKit
@testable import VirtualPet

final class ActivityPresentationTests: XCTestCase {
    /// 规格 §4 / §5：21 个活动 id → 15 张地点场景 imageset
    private let expectedSceneByTheme: [String: String] = [
        "flyer": "scene_street",
        "waiter": "scene_restaurant",
        "librarian": "scene_library",
        "diving_guide": "scene_coral_reef",
        "marine_researcher": "scene_lab",
        "diving_coach": "scene_pool",
        "aquarium_star": "scene_aquarium",
        "deep_sea_captain": "scene_ship",
        "primary_school": "scene_classroom",
        "middle_school": "scene_classroom",
        "university": "scene_classroom",
        "reading": "scene_library",
        "swimming": "scene_pool",
        "music": "scene_music_room",
        "marine_studies": "scene_lab",
        "art_cultivation": "scene_art_room",
        "sports_science": "scene_gym",
        "shoal_walk": "scene_shoal",
        "coral_reef": "scene_coral_reef",
        "mangrove_hike": "scene_mangrove",
        "deep_sea_treasure": "scene_deep_sea"
    ]

    private func occupation(activity: ActivityState, id: String?) -> ActiveOccupation? {
        var state = GameState(createdAt: Date(timeIntervalSince1970: 0), petName: "测试")
        state.activity = activity
        state.activityID = id
        state.activityEndAt = Date(timeIntervalSince1970: 3600)
        return state.activeOccupation
    }

    func testJobsMapToAnimationThemeAndScene() {
        XCTAssertEqual(JobCatalog.jobs.count, 8)
        for job in JobCatalog.jobs {
            guard let presentation = occupation(activity: .working, id: job.id) else {
                XCTFail("岗位 \(job.id) 应产出展示信息")
                continue
            }
            XCTAssertEqual(presentation.animationTheme, job.id, "岗位 \(job.id) 的动画主题应为活动 id")
            XCTAssertEqual(presentation.sceneName, expectedSceneByTheme[job.id], "岗位 \(job.id) 的地点场景映射不符")
        }
    }

    func testCoursesMapToAnimationThemeAndScene() {
        XCTAssertEqual(CourseCatalog.courses.count, 9)
        for course in CourseCatalog.courses {
            guard let presentation = occupation(activity: .studying, id: course.id) else {
                XCTFail("课程 \(course.id) 应产出展示信息")
                continue
            }
            XCTAssertEqual(presentation.animationTheme, course.id, "课程 \(course.id) 的动画主题应为活动 id")
            XCTAssertEqual(presentation.sceneName, expectedSceneByTheme[course.id], "课程 \(course.id) 的地点场景映射不符")
        }
    }

    func testAdventuresMapToAnimationThemeAndScene() {
        XCTAssertEqual(AdventureCatalog.locations.count, 4)
        for location in AdventureCatalog.locations {
            guard let presentation = occupation(activity: .adventuring, id: location.id) else {
                XCTFail("冒险 \(location.id) 应产出展示信息")
                continue
            }
            XCTAssertEqual(presentation.animationTheme, location.id, "冒险 \(location.id) 的动画主题应为活动 id")
            XCTAssertEqual(presentation.sceneName, expectedSceneByTheme[location.id], "冒险 \(location.id) 的地点场景映射不符")
        }
    }

    func testTwentyOneActivitiesShareFifteenScenes() {
        let allIDs = JobCatalog.jobs.map(\.id) + CourseCatalog.courses.map(\.id) + AdventureCatalog.locations.map(\.id)
        XCTAssertEqual(allIDs.count, 21)
        XCTAssertEqual(Set(allIDs).count, 21)
        XCTAssertEqual(expectedSceneByTheme.count, 21)
        XCTAssertEqual(Set(expectedSceneByTheme.values).count, 15)
        for id in allIDs {
            XCTAssertNotNil(expectedSceneByTheme[id], "活动 \(id) 缺少场景映射")
        }
        XCTAssertNil(ActivityStageScenes.sceneName(for: "nope"))
    }

    /// 素材缺失只会静默回退待机 / 家园场景，映射里的 imageset 名打错在运行时不会被发现，这里直接核对是否真入库
    func testMappedFramesAndScenesExistInCatalog() {
        for theme in expectedSceneByTheme.keys.sorted() {
            for index in 1...4 {
                let frame = String(format: "turtle_%@_%02d", theme, index)
                XCTAssertNotNil(UIImage(named: frame), "忙碌动画帧未入库：\(frame)")
            }
            if let scene = ActivityStageScenes.sceneName(for: theme) {
                XCTAssertNotNil(UIImage(named: scene), "活动地点场景未入库：\(scene)")
            }
        }
    }

    func testIdleAndSleepingHaveNoOccupation() {
        XCTAssertNil(occupation(activity: .idle, id: "flyer"))
        XCTAssertNil(occupation(activity: .sleeping, id: "flyer"))
    }

    func testUnknownActivityIDHasNoOccupation() {
        XCTAssertNil(occupation(activity: .working, id: "nope"))
        XCTAssertNil(occupation(activity: .studying, id: "nope"))
        XCTAssertNil(occupation(activity: .adventuring, id: "nope"))
    }

    func testOccupationTracksBatchIndexTotalAndRemaining() {
        var state = GameState(createdAt: Date(timeIntervalSince1970: 0), petName: "测试")
        state.activity = .working
        state.activityID = "flyer"
        state.activityEndAt = Date(timeIntervalSince1970: 3600)

        let single = state.activeOccupation
        XCTAssertEqual(single?.index, 1)
        XCTAssertEqual(single?.totalCount, 1)
        XCTAssertEqual(single?.remainingCount, 0)

        state.activityTotalCount = 4
        state.activityRemainingCount = 2
        let mid = state.activeOccupation
        XCTAssertEqual(mid?.index, 2)
        XCTAssertEqual(mid?.totalCount, 4)
        XCTAssertEqual(mid?.remainingCount, 2)

        state.activityTotalCount = 2
        state.activityRemainingCount = 0
        let last = state.activeOccupation
        XCTAssertEqual(last?.index, 2)
        XCTAssertEqual(last?.totalCount, 2)
        XCTAssertEqual(last?.remainingCount, 0)

        state.activityTotalCount = 3
        state.activityRemainingCount = 9
        let clamped = state.activeOccupation
        XCTAssertEqual(clamped?.index, 1)
        XCTAssertEqual(clamped?.totalCount, 3)
        XCTAssertEqual(clamped?.remainingCount, 2)

        state.activityTotalCount = 0
        state.activityRemainingCount = 2
        let normalized = state.activeOccupation
        XCTAssertEqual(normalized?.index, 1)
        XCTAssertEqual(normalized?.totalCount, 1)
        XCTAssertEqual(normalized?.remainingCount, 0)
    }
}
