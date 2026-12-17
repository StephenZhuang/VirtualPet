# 首页忙碌态专属动画与场景切换 实现计划

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 首页（宠物页）在打工中 / 学习中 / 冒险中时不再压暗 + 中央 HUD，改为舞台背景切活动地点场景（15 张按地点共用）+ 小龟循环播放该活动的专属 4 帧动画（21 套），活动名与倒计时保留在底部活动进度卡；素材缺失时回退待机循环 / 家园场景。

**Architecture:** 不动 `GameStore` / `GameRules` / 存档与数据模型。`ActivityPresentation.swift` 为 `ActiveOccupation` 补充 `animationTheme`（= 活动 id）与 `sceneName`（21 主题 → 15 场景纯函数映射）；`PetStageScene.swift` 的 `StageLoop` 增加 `busy(animationTheme:)` 循环；`PetHomeView.swift` 删除 `busyOverlay`，按 `state.activeOccupation` 切活动地点场景（`UIImage(named:)` 判定存在、缺失回退家园、约 0.3s 淡入）、隐藏装饰品、按 4 帧 imageset 是否齐备选择专属循环或回退待机。素材沿用现有 ImageGen → 去水印 → 抠图 → 切片管线，先样片后分批并经用户看图确认后归档入库。

**Tech Stack:** Swift + SwiftUI（iOS 27.0+，`SWIFT_DEFAULT_ACTOR_ISOLATION=MainActor`）、SpriteKit（`PetStageScene` 现有 4 帧循环机制）、XCTest、ImageGen + `tools/cutout_background.py` + 新增 `tools/slice_action_sheet.py`（PIL）。

**设计事实源：** `docs/superpowers/specs/2026-12-17-busy-activity-animations-design.md`（与主规格冲突处以它为准）。动手前先通读该设计文档 §3–§7。

---

## 开工前必读（上下文速查）

- 规则：`.qoder/rules/10-change-management.md`（文档先行、提交规范、不 push / 不建 PR）、`30-coding-standards.md`（编辑后必须编译 / 单测、body ≤ 50 行、`.animation(_:value:)`、`#Preview`）、`40-art-assets.md`（素材归档只读、用户看图确认门、新主题先登记再使用）、`50-testing.md`（断言从规格推导）
- 现有文件（将被改 / 被引用）：
  - `VirtualPet/VirtualPet/Support/ActivityPresentation.swift`：`ActiveOccupation`（`symbolName` / `title` / `endAt` / `duration`）与 `GameState.activeOccupation`（`working` → `JobCatalog.job(id:)`、`studying` → `CourseCatalog.course(id:)`、`adventuring` → `AdventureCatalog.location(id:)`；`idle` / `sleeping` 返回 `nil`）
  - `VirtualPet/VirtualPet/Features/Pet/PetStageScene.swift`：`StageLoop`（当前仅 `idle` / `sleep`，`playLoop` 中唯一一处 `switch target`）；`frameCounts` 以 `"turtle_idle"` 等前缀登记帧数，`frames(prefix:)` 用 `String(format: "%@_%02d", prefix, index)` 取名，`frameCounts[prefix] ?? 4` 默认 4 帧
  - `VirtualPet/VirtualPet/Features/Pet/PetStageView.swift`：`PetStageView(loop: StageLoop, action: StageAction?, stageScale: Double = 1)`，`.onChange(of: loop)` 调 `scene.setLoop(newLoop)`（本特性**不改**此文件）
  - `VirtualPet/VirtualPet/Features/Pet/PetHomeView.swift`：`stage(_:)`（背景 `Image(homeImageName(state))`、`PetStageView`、`decorationsOverlay`、`busyOverlay`、睡眠 Zzz / 空闲低值气泡、飘字、生病浮层）；`homeImageName(_:)`、`busyOverlay(_:)`、`loop(for:)`、`actionBar(_:)`（`state.activeOccupation` 时显示 `ActivityProgressView` 卡片，**保持不动**）；`import UIKit` 已在文件顶部
  - `VirtualPet/VirtualPet/Support/CountdownViews.swift`：`ActivityProgressView` 的 `#Preview` 构造了 `ActiveOccupation(symbolName:title:endAt:duration:)`，新增字段后需同步
  - `VirtualPet/VirtualPet/Domain/GameState.swift`：`GameState(createdAt:petName:)` 初始化器、`activity` / `activityID` / `activityEndAt` 字段
  - `VirtualPet/VirtualPet/Domain/{JobCatalog,CourseCatalog,AdventureCatalog}.swift`：`jobs`（8）/ `courses`（9）/ `locations`（4）均含 `id`（21 个 id 互不重复，与设计 §4 表格一致）
  - 参考素材：角色基准 `art/concepts/turtle_chibi_base_v2.png`；场景画风基准 `art/scenes/home_lv1_v1.png`；现有 6 套序列帧 `art/actions/turtle_{idle,hello,eat,bath,play,sleep}_v1_0{1..4}.png`（1024×1024 RGBA 透明底）
  - imageset 格式：`Assets.xcassets/<name>.imageset/<name>.png` + `Contents.json`（`images: [{filename: "<name>.png", idiom: "universal"}]`，`info: {author: "xcode", version: 1}`）
- 验证命令（仓库根目录执行；非交互，Bash `timeout: 600000`）：
  - 编译：`xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'generic/platform=iOS Simulator' build 2>&1 | tail -n 25`
  - 单测：`xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests 2>&1 | tail -n 40`
  - 单测基线：现有 **112** 项；Task 1 新增 6 项后应为 **118** 项（0 失败）
- 素材任务（Task 4–9）**必须由主控直接执行、不得派后台子代理**：需要调用 `ImageGen` 并把候选图展示给用户、经 `AskUserQuestion` 确认后才能归档；未经用户确认不得写入 `art/` 与 `Assets.xcassets/`
- 素材硬约束：`art/`、`vibe_images/` 已有文件禁止覆盖 / 改名 / 删除；「AI 生成」水印必须去除；素材规格 1024×1024（动画帧 RGBA 透明底、场景 PNG 无乌龟主体）
- 每个任务完成即提交一次 commit（Conventional Commits，中文描述，逐条对照实际改动）；**不 push、不建 PR**

---

## 素材生产模板（Task 5–9 共用）

**动画套图模板**（ImageGen：`size`: `1024x1024`，`images`: `["/Users/stephenzhuang/workspace/qoderWorkspace/VirtualPet/art/concepts/turtle_chibi_base_v2.png"]`）：

```
2×2 四宫格序列帧套图（2 行 2 列、四格等大无缝拼接、无边框无分隔线），同一只 Q 版 3D 黏土玩具质感的绿色小龟，完全参考第一张图的角色造型、圆润黏土材质、柔和暖光与奶油色调。按从左到右、从上到下顺序的四格分别表现：{四帧动作描述}。四格里小龟大小、站位、机位完全一致（每格居中，身高约占每格高度 75%–80%），仅动作与表情逐帧变化，第 4 格能自然接回第 1 格形成循环；每格背景为均匀一致的纯色暖奶油底（无阴影、无渐变、无地面）；画面中不要出现任何文字、字母、标志、水印。
```

**场景图模板**（ImageGen：`size`: `1024x1024`，`images`: `["/Users/stephenzhuang/workspace/qoderWorkspace/VirtualPet/art/scenes/home_lv1_v1.png"]`）：

```
方形场景插画，暖色 3D 黏土玩具质感，参考第一张图的圆润黏土建模、柔和暖光与奶油色调。{地点画面}。画面中央偏下（水平居中、垂直约 45% 处）留出一块空位供小龟站立表演，关键家具与装饰分布在四周不被遮挡；画面中不要出现乌龟、任何动物、人物、文字、字母、标志、水印；光线温暖柔和，景深自然。
```

**去水印模板**（`Read` 发现「AI 生成」水印时调用；ImageGen：`size`: `1024x1024`，`images`: `[<带水印图路径>]`）：

```
只移除画面右下角的水印文字，画面其它所有内容、构图、颜色、光照完全保持不变，不要添加任何新元素。
```

编辑后再 `Read` 复核；仍有残留或效果变差则整张重新生成。

**源图归档命名**：动画套图 `vibe_images/turtle_action_<主题>_sheet_<epoch毫秒>_<8位hex>.png`；场景 `vibe_images/scene_<地点>_<epoch毫秒>_<8位hex>.png`（`<地点>` 不含 `scene_` 前缀；如 `scene_street` 源图名为 `scene_street_<ts>_<hex>.png`）。命令：

```bash
TS=$(python3 -c 'import time,secrets; print(f"{int(time.time()*1000)}_{secrets.token_hex(4)}")')
cp "<ImageGen 返回的最终源图路径>" "vibe_images/turtle_action_flyer_sheet_${TS}.png"   # 或 scene_<地点>_${TS}.png
ls -1 vibe_images/turtle_action_flyer_sheet_*     # 记下实际文件名，后续登记到 docs/art-assets.md
```

**素材验收检查命令**（动画四帧，逐批对每个主题执行）：

```bash
python3 - <<'PY'
from PIL import Image
import glob, os
for d in sorted(glob.glob("/tmp/busy-assets/*/frames")):
    boxes = []
    for p in sorted(glob.glob(os.path.join(d, "*.png"))):
        im = Image.open(p)
        bbox = im.getchannel("A").getbbox()
        boxes.append(bbox)
        print(p, im.size, im.mode, bbox)
    if len(boxes) == 4:
        span = max(
            max(b[0] for b in boxes) - min(b[0] for b in boxes),
            max(b[1] for b in boxes) - min(b[1] for b in boxes),
            max(b[2] for b in boxes) - min(b[2] for b in boxes),
            max(b[3] for b in boxes) - min(b[3] for b in boxes),
        )
        print(os.path.dirname(d), "bbox 最大差", span)
PY
```

Expected: 每帧 `(1024, 1024) RGBA` 且 bbox 非空；同一主题四帧 bbox 最大差 ≤ 150（与现有 6 套实测 32–124px 相当）；`Read` 逐帧查看无奶油底残留、无被误抠的洞、无「AI 生成」水印、角色比例位置一致。

---

## 文件结构总览

| 文件 | 动作 | 职责 |
|------|------|------|
| `VirtualPet/VirtualPet/Support/ActivityPresentation.swift` | 改 | `ActiveOccupation` 增加 `animationTheme` / `sceneName`；新增 `ActivityStageScenes`（21 主题 → 15 场景纯函数映射） |
| `VirtualPet/VirtualPetTests/ActivityPresentationTests.swift` | 新增 | 21 个活动 → 动画主题 / 地点场景映射（8 岗位 + 9 课程 + 4 冒险）、21 主题归并 15 场景、空闲 / 睡眠 / 未知 id 无展示（6 个用例） |
| `VirtualPet/VirtualPet/Features/Pet/PetStageScene.swift` | 改 | `StageLoop` 增加 `case busy(animationTheme: String)`；`playLoop` 增加 `turtle_<主题>` 0.4s/帧分支 |
| `VirtualPet/VirtualPet/Features/Pet/PetHomeView.swift` | 改 | 删除 `busyOverlay`；舞台背景改 `stageImageName(state)`（忙碌切活动地点场景，缺失回退家园，0.3s 淡入 + 减弱动态效果直接切）；忙碌隐藏装饰品；`loop(for:)` 返回 `.busy`（4 帧 imageset 齐备）或回退 idle / sleep |
| `VirtualPet/VirtualPet/Support/CountdownViews.swift` | 改 | `#Preview` 适配 `ActiveOccupation` 新字段 |
| `tools/slice_action_sheet.py` | 新增 | 2×2 四帧套图切片并放大为 1024×1024 RGBA 序列帧 |
| `.qoder/rules/40-art-assets.md` | 改 | 登记 21 个忙碌循环主题 + 场景 `scene_<地点>` 命名（先登记再使用） |
| `docs/art-assets.md` | 改 | 新增「活动忙碌循环序列」「活动地点场景」两节表 + 分批回填状态 / 源图；最后更新「接入 App」imageset 总数 34 → 133 |
| `art/actions/turtle_<主题>_v1_01..04.png`（21 套 = 84 个） | 新增 | 活动忙碌循环序列正式素材 |
| `art/scenes/scene_<地点>_v1.png`（15 个） | 新增 | 活动地点场景正式素材 |
| `VirtualPet/VirtualPet/Assets.xcassets/turtle_<主题>_01..04.imageset`（84 个）+ `scene_<地点>.imageset`（15 个） | 新增 | 99 个新 imageset（34 → 133） |
| `vibe_images/turtle_action_<主题>_sheet_*.png`、`vibe_images/scene_<地点>_*.png` | 新增 | ImageGen 源图存档（只读） |
| `docs/architecture.md` | 改 | UI 文件职责、资源与工具数量、§4 渲染（循环 / 帧命名 / 舞台背景 / 叠加态 / 资源状态）、测试表与合计 112 → 118 |
| `docs/acceptance-checklist.md` | 改 | 自动验证数量 112 → 118；B 节新增忙碌舞台验收项 |
| `AGENTS.md`、`.qoder/rules/00-project-overview.md` | 改 | 当前阶段补充本特性与 118 项单测 |

**明确不改**：`GameStore.swift`、`GameRules*.swift`、`GameState.swift` 字段、`SaveRepository.swift`、`PetStageView.swift`、`RootView.swift`、`GrowthView.swift`、`docs/data-model.md`、主规格 `docs/superpowers/specs/2026-12-16-virtualpet-game-design.md` 与设计文档（设计确认时已同步）。

**依赖顺序：** Task 1（映射 + 单测）→ Task 2（StageLoop）→ Task 3（PetHomeView，依赖 Task 1/2 新 API）→ Task 4（登记命名）→ Task 5（样片 + 用户确认门）→ Task 6 → Task 7 → Task 8 → Task 9（每批均经用户看图确认）→ Task 10（文档回写 + 全量验证）。Task 5 之后可开 App 看到已入库活动的动画与场景，未入库活动按兜底回退。

---

### Task 1: 活动 → 动画主题与地点场景映射（TDD）

**Files:**
- Create: `VirtualPet/VirtualPetTests/ActivityPresentationTests.swift`
- Modify: `VirtualPet/VirtualPet/Support/ActivityPresentation.swift`
- Modify: `VirtualPet/VirtualPet/Support/CountdownViews.swift`（仅 `#Preview` 适配 `ActiveOccupation` 新字段）

- [x] **Step 1: 写失败测试 `ActivityPresentationTests.swift`**

```swift
import XCTest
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

    func testIdleAndSleepingHaveNoOccupation() {
        XCTAssertNil(occupation(activity: .idle, id: "flyer"))
        XCTAssertNil(occupation(activity: .sleeping, id: "flyer"))
    }

    func testUnknownActivityIDHasNoOccupation() {
        XCTAssertNil(occupation(activity: .working, id: "nope"))
        XCTAssertNil(occupation(activity: .studying, id: "nope"))
        XCTAssertNil(occupation(activity: .adventuring, id: "nope"))
    }
}
```

- [x] **Step 2: 运行测试确认失败（编译报错）**

Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests/ActivityPresentationTests 2>&1 | tail -n 30`

Expected: `** TEST FAILED **`，编译错误含 `value of type 'ActiveOccupation' has no member 'animationTheme'` 与 `cannot find 'ActivityStageScenes' in scope` 一类信息。

- [x] **Step 3: 实现映射（`ActivityPresentation.swift` 全量替换为以下内容）**

```swift
import Foundation

nonisolated struct ActiveOccupation: Equatable {
    let symbolName: String
    let title: String
    /// 专属循环动画主题（= 活动 id），对应 imageset 前缀 `turtle_<主题>_01..04`
    let animationTheme: String
    /// 活动地点场景 imageset 名（`scene_<地点>`）；素材缺失时由视图回退家园场景
    let sceneName: String?
    let endAt: Date
    let duration: TimeInterval
}

/// 活动主题（= 活动 id）→ 活动地点场景 imageset 名；21 个主题按地点归并共用 15 张场景
nonisolated enum ActivityStageScenes {
    static let sceneNameByTheme: [String: String] = [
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

    static func sceneName(for theme: String) -> String? {
        sceneNameByTheme[theme]
    }
}

extension GameState {
    /// 当前进行中的占用型活动（打工 / 学习 / 冒险）展示信息
    nonisolated var activeOccupation: ActiveOccupation? {
        guard let endAt = activityEndAt, let id = activityID else { return nil }
        switch activity {
        case .working:
            guard let job = JobCatalog.job(id: id) else { return nil }
            return ActiveOccupation(
                symbolName: job.symbolName, title: job.name,
                animationTheme: job.id, sceneName: ActivityStageScenes.sceneName(for: job.id),
                endAt: endAt, duration: job.duration
            )
        case .studying:
            guard let course = CourseCatalog.course(id: id) else { return nil }
            return ActiveOccupation(
                symbolName: course.symbolName, title: course.name,
                animationTheme: course.id, sceneName: ActivityStageScenes.sceneName(for: course.id),
                endAt: endAt, duration: course.duration
            )
        case .adventuring:
            guard let location = AdventureCatalog.location(id: id) else { return nil }
            return ActiveOccupation(
                symbolName: location.symbolName, title: location.name,
                animationTheme: location.id, sceneName: ActivityStageScenes.sceneName(for: location.id),
                endAt: endAt, duration: location.duration
            )
        case .idle, .sleeping:
            return nil
        }
    }
}
```

- [x] **Step 4: 同步 `CountdownViews.swift` 的 `#Preview`**

把 `CountdownViews.swift` 第 69–74 行的：

```swift
                ActivityProgressView(
                    occupation: ActiveOccupation(
                        symbolName: "doc.text.fill", title: "发传单",
                        endAt: Date().addingTimeInterval(900), duration: 1800
                    )
                )
```

替换为：

```swift
                ActivityProgressView(
                    occupation: ActiveOccupation(
                        symbolName: "doc.text.fill", title: "发传单",
                        animationTheme: "flyer", sceneName: "scene_street",
                        endAt: Date().addingTimeInterval(900), duration: 1800
                    )
                )
```

- [x] **Step 5: 运行新测试确认通过**

Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests/ActivityPresentationTests 2>&1 | tail -n 30`

Expected: `** TEST SUCCEEDED **`，`ActivityPresentationTests` 6 个用例全部通过。

- [x] **Step 6: 跑全量单测**

Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests 2>&1 | tail -n 40`

Expected: `** TEST SUCCEEDED **`，118 个单元测试 0 失败（原 112 + 新增 6）。

- [x] **Step 7: Commit**

```bash
git add VirtualPet/VirtualPet/Support/ActivityPresentation.swift VirtualPet/VirtualPet/Support/CountdownViews.swift VirtualPet/VirtualPetTests/ActivityPresentationTests.swift
git commit -m "feat: 活动展示补充动画主题与地点场景映射"
```

---

### Task 2: 舞台循环支持忙碌活动专属主题（`StageLoop.busy`）

**Files:**
- Modify: `VirtualPet/VirtualPet/Features/Pet/PetStageScene.swift`

- [x] **Step 1: 扩展 `StageLoop`**

把 `PetStageScene.swift` 顶部的枚举改为：

```swift
enum StageLoop: Equatable {
    case idle, sleep, busy(animationTheme: String)
}
```

- [x] **Step 2: 在 `playLoop(_:)` 增加 `busy` 分支**

把 `playLoop(_ target: StageLoop)` 中的 `switch target` 改为：

```swift
        switch target {
        case .idle:
            prefix = "turtle_idle"
            timePerFrame = 0.4
        case .sleep:
            prefix = "turtle_sleep"
            timePerFrame = 0.6
        case .busy(let animationTheme):
            prefix = "turtle_\(animationTheme)"
            timePerFrame = 0.4
        }
```

说明：`frames(prefix:)` 已有 `frameCounts[prefix] ?? 4` 默认 4 帧，新主题前缀无需登记到 `frameCounts`；`setLoop` / `playOnce` / `didMove` 逻辑不变（`.busy` 与 `.idle` / `.sleep` 同等参与 `==` 比较与循环恢复）。

- [x] **Step 3: 编译验证**

Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'generic/platform=iOS Simulator' build 2>&1 | tail -n 25`

Expected: `** BUILD SUCCEEDED **`（0 警告）。

- [x] **Step 4: 跑全量单测**

Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests 2>&1 | tail -n 40`

Expected: `** TEST SUCCEEDED **`，118 个单元测试 0 失败。

- [x] **Step 5: Commit**

```bash
git add VirtualPet/VirtualPet/Features/Pet/PetStageScene.swift
git commit -m "feat: 舞台循环支持忙碌活动专属动画主题"
```

---

### Task 3: 首页忙碌舞台表现改造（去 HUD、切场景、隐藏装饰品、专属循环）

**Files:**
- Modify: `VirtualPet/VirtualPet/Features/Pet/PetHomeView.swift`

- [x] **Step 1: 改写 `PetHomeView.stage(_:)`**

把 `stage(_ state: GameState)` 整个方法替换为（背景图加 `.id` + `.transition(.opacity)` + `.animation(...)`；装饰品忙碌隐藏；删除 `busyOverlay` 分支）：

```swift
    private func stage(_ state: GameState) -> some View {
        ZStack {
            Image(stageImageName(state))
                .resizable()
                .scaledToFill()
                .id(stageImageName(state))
                .transition(.opacity)
            PetStageView(loop: loop(for: state), action: stageAction, stageScale: state.stage.scale)
                .allowsHitTesting(false)
            if state.activeOccupation == nil {
                decorationsOverlay(state.ownedDecorations)
            }
            if state.activity == .sleeping {
                VStack {
                    HStack {
                        Spacer()
                        SleepingBadge()
                    }
                    Spacer()
                }
                .padding(14)
            } else if state.activity == .idle, !isLocked, !state.isSick, let bubble = lowStatBubble(state) {
                VStack {
                    HStack {
                        Spacer()
                        lowStatBubbleView(bubble)
                    }
                    Spacer()
                }
                .padding(16)
                .allowsHitTesting(false)
            }
            ZStack {
                ForEach(rewards) { reward in
                    FloatingRewardView(reward: reward)
                }
            }
            .allowsHitTesting(false)
        }
        .frame(maxWidth: .infinity)
        .aspectRatio(1, contentMode: .fit)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.3), value: stageImageName(state))
        .mask(sceneFadeMask)
        .mask(sceneFadeMaskHorizontal)
        .overlay(alignment: .top) {
            if state.isSick {
                sicknessBanner(state)
                    .padding(.top, 4)
            }
        }
    }
```

- [x] **Step 2: 新增 `stageImageName` / `hasAllFrames`，删除 `busyOverlay`，替换 `loop(for:)`**

把 `homeImageName(_:)` 与 `busyOverlay(_:)` 两个方法（原 `homeImageName` 之后紧跟 `busyOverlay` 整段）替换为：

```swift
    private func homeImageName(_ state: GameState) -> String {
        let name = state.home.imageName
        if state.homeLevel > 1 && UIImage(named: name) == nil {
            return HomeCatalog.home(level: 1).imageName
        }
        return name
    }

    /// 忙碌时切活动地点场景（素材缺失回退家园场景）；空闲 / 睡眠用家园场景
    private func stageImageName(_ state: GameState) -> String {
        if let sceneName = state.activeOccupation?.sceneName, UIImage(named: sceneName) != nil {
            return sceneName
        }
        return homeImageName(state)
    }

    /// 忙碌时播放活动专属循环：4 帧 imageset 须全部存在，任一缺失回退待机
    private func hasAllFrames(prefix: String) -> Bool {
        (1...4).allSatisfy { index in
            UIImage(named: String(format: "%@_%02d", prefix, index)) != nil
        }
    }
```

再把文件下方原有的：

```swift
    private func loop(for state: GameState) -> StageLoop {
        state.activity == .sleeping ? .sleep : .idle
    }
```

替换为：

```swift
    private func loop(for state: GameState) -> StageLoop {
        if let occupation = state.activeOccupation,
           hasAllFrames(prefix: "turtle_\(occupation.animationTheme)") {
            return .busy(animationTheme: occupation.animationTheme)
        }
        return state.activity == .sleeping ? .sleep : .idle
    }
```

核对：`busyOverlay` 不再被引用（整段删除）；`actionBar(_:)` 中 `ActivityProgressView` 卡片分支保持不变；`homeImageName` 仍被 `stageImageName` 调用。

- [x] **Step 3: 编译验证**

Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'generic/platform=iOS Simulator' build 2>&1 | tail -n 25`

Expected: `** BUILD SUCCEEDED **`（0 警告）。

- [x] **Step 4: 跑全量单测**

Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests 2>&1 | tail -n 40`

Expected: `** TEST SUCCEEDED **`，118 个单元测试 0 失败。

- [x] **Step 5: Commit**

```bash
git add VirtualPet/VirtualPet/Features/Pet/PetHomeView.swift
git commit -m "feat: 首页忙碌态改为专属循环动画与活动地点场景切换"
```

---

### Task 4: 登记忙碌动画主题与地点场景命名（规则 + 清单骨架）

**Files:**
- Modify: `.qoder/rules/40-art-assets.md`
- Modify: `docs/art-assets.md`

- [x] **Step 1: 更新 `.qoder/rules/40-art-assets.md` 命名规范**

在「家园场景图」与「领养场景图」条目之后新增一行：

```
- 活动地点场景图：`art/scenes/scene_<地点>_v<版本>.png`（例：`scene_street_v1.png`），App imageset `scene_<地点>`（例：`scene_street`），1024×1024 PNG 无宠物主体
```

把「序列帧主题与帧数登记」一行替换为：

```
- 序列帧主题与帧数登记：`idle`(4) / `hello`(4) / `eat`(4) / `bath`(4) / `play`(4) / `sleep`(4)；活动忙碌循环主题（= 活动 id，各 4 帧）：`flyer` / `waiter` / `librarian` / `diving_guide` / `marine_researcher` / `diving_coach` / `aquarium_star` / `deep_sea_captain` / `primary_school` / `middle_school` / `university` / `reading` / `swimming` / `music` / `marine_studies` / `art_cultivation` / `sports_science` / `shoal_walk` / `coral_reef` / `mangrove_hike` / `deep_sea_treasure`
```

把「主题用英文单词…场景名」一行替换为：

```
- 主题用英文单词：`chibi_base` / `chibi` / `boy` / `girl` / `idle` / `hello` / `eat` / `bath` / `play` / `sleep` / `egg`（3 状态）/ `appicon`（应用图标）/ 21 个活动忙碌循环主题（同上）；场景名：`home_lv<n>` / `adopt_nest` / `scene_<地点>`（15 个：`street` / `restaurant` / `library` / `lab` / `pool` / `aquarium` / `ship` / `classroom` / `music_room` / `art_room` / `gym` / `shoal` / `coral_reef` / `mangrove` / `deep_sea`）；新主题先登记再使用
```

- [x] **Step 2: 在 `docs/art-assets.md` 新增两节登记表（放在「领养场景与宠物蛋（2026-12-17）」之后、「应用图标（art/icons/）」之前）**

```markdown
## 活动忙碌循环序列（21 套 × 4 帧，2026-12-17）

每套 4 帧均为 1024×1024 RGBA 透明 PNG，由 2×2 生成套图经 `tools/cutout_background.py` 抠透明底 + `tools/slice_action_sheet.py` 切片放大生成，已去除「AI 生成」水印；帧命名 `turtle_<主题>_v1_<帧号>.png`，App imageset 名为 `turtle_<主题>_<帧号>`；主题名 = 活动 id。

| 主题 | 归档文件（art/actions/） | App imageset | 生成源图（vibe_images/） | 状态 |
|------|---------------------------|--------------|--------------------------|------|
| flyer | `turtle_flyer_v1_01.png` … `turtle_flyer_v1_04.png` | `turtle_flyer_01` … `turtle_flyer_04` | — | 待生成 |
| waiter | `turtle_waiter_v1_01.png` … `turtle_waiter_v1_04.png` | `turtle_waiter_01` … `turtle_waiter_04` | — | 待生成 |
| librarian | `turtle_librarian_v1_01.png` … `turtle_librarian_v1_04.png` | `turtle_librarian_01` … `turtle_librarian_04` | — | 待生成 |
| diving_guide | `turtle_diving_guide_v1_01.png` … `turtle_diving_guide_v1_04.png` | `turtle_diving_guide_01` … `turtle_diving_guide_04` | — | 待生成 |
| marine_researcher | `turtle_marine_researcher_v1_01.png` … `turtle_marine_researcher_v1_04.png` | `turtle_marine_researcher_01` … `turtle_marine_researcher_04` | — | 待生成 |
| diving_coach | `turtle_diving_coach_v1_01.png` … `turtle_diving_coach_v1_04.png` | `turtle_diving_coach_01` … `turtle_diving_coach_04` | — | 待生成 |
| aquarium_star | `turtle_aquarium_star_v1_01.png` … `turtle_aquarium_star_v1_04.png` | `turtle_aquarium_star_01` … `turtle_aquarium_star_04` | — | 待生成 |
| deep_sea_captain | `turtle_deep_sea_captain_v1_01.png` … `turtle_deep_sea_captain_v1_04.png` | `turtle_deep_sea_captain_01` … `turtle_deep_sea_captain_04` | — | 待生成 |
| primary_school | `turtle_primary_school_v1_01.png` … `turtle_primary_school_v1_04.png` | `turtle_primary_school_01` … `turtle_primary_school_04` | — | 待生成 |
| middle_school | `turtle_middle_school_v1_01.png` … `turtle_middle_school_v1_04.png` | `turtle_middle_school_01` … `turtle_middle_school_04` | — | 待生成 |
| university | `turtle_university_v1_01.png` … `turtle_university_v1_04.png` | `turtle_university_01` … `turtle_university_04` | — | 待生成 |
| reading | `turtle_reading_v1_01.png` … `turtle_reading_v1_04.png` | `turtle_reading_01` … `turtle_reading_04` | — | 待生成 |
| swimming | `turtle_swimming_v1_01.png` … `turtle_swimming_v1_04.png` | `turtle_swimming_01` … `turtle_swimming_04` | — | 待生成 |
| music | `turtle_music_v1_01.png` … `turtle_music_v1_04.png` | `turtle_music_01` … `turtle_music_04` | — | 待生成 |
| marine_studies | `turtle_marine_studies_v1_01.png` … `turtle_marine_studies_v1_04.png` | `turtle_marine_studies_01` … `turtle_marine_studies_04` | — | 待生成 |
| art_cultivation | `turtle_art_cultivation_v1_01.png` … `turtle_art_cultivation_v1_04.png` | `turtle_art_cultivation_01` … `turtle_art_cultivation_04` | — | 待生成 |
| sports_science | `turtle_sports_science_v1_01.png` … `turtle_sports_science_v1_04.png` | `turtle_sports_science_01` … `turtle_sports_science_04` | — | 待生成 |
| shoal_walk | `turtle_shoal_walk_v1_01.png` … `turtle_shoal_walk_v1_04.png` | `turtle_shoal_walk_01` … `turtle_shoal_walk_04` | — | 待生成 |
| coral_reef | `turtle_coral_reef_v1_01.png` … `turtle_coral_reef_v1_04.png` | `turtle_coral_reef_01` … `turtle_coral_reef_04` | — | 待生成 |
| mangrove_hike | `turtle_mangrove_hike_v1_01.png` … `turtle_mangrove_hike_v1_04.png` | `turtle_mangrove_hike_01` … `turtle_mangrove_hike_04` | — | 待生成 |
| deep_sea_treasure | `turtle_deep_sea_treasure_v1_01.png` … `turtle_deep_sea_treasure_v1_04.png` | `turtle_deep_sea_treasure_01` … `turtle_deep_sea_treasure_04` | — | 待生成 |

## 活动地点场景（15 张，2026-12-17）

1024×1024 PNG、无乌龟主体、暖色 3D 黏土画风；按地点归并共用（21 个活动 → 15 张场景）；归档 `art/scenes/scene_<地点>_v1.png`，App imageset `scene_<地点>`。

| 场景（imageset） | 归档文件（art/scenes/） | 内容 | 对应活动 | 生成源图（vibe_images/） | 状态 |
|------|------|------|------|------|------|
| `scene_street` | `scene_street_v1.png` | 暖阳街角 / 小广场，路灯、公告栏 | 发传单 | — | 待生成 |
| `scene_restaurant` | `scene_restaurant_v1.png` | 温馨小餐厅，餐桌、出餐台 | 餐厅服务员 | — | 待生成 |
| `scene_library` | `scene_library_v1.png` | 木书架阅览区 | 图书管理员、阅读课 | — | 待生成 |
| `scene_lab` | `scene_lab_v1.png` | 海洋研究实验室，实验台、烧瓶、显微镜 | 海洋研究员、海洋学进修 | — | 待生成 |
| `scene_pool` | `scene_pool_v1.png` | 室内泳池 / 训练池 | 游泳课、潜水教练 | — | 待生成 |
| `scene_aquarium` | `scene_aquarium_v1.png` | 海洋馆表演池，看台灯光 | 海洋馆明星 | — | 待生成 |
| `scene_ship` | `scene_ship_v1.png` | 深海考察船甲板，舵轮、海面 | 深海考察队长 | — | 待生成 |
| `scene_classroom` | `scene_classroom_v1.png` | 明亮教室，黑板、课桌椅 | 小学课程、中学课程、大学课程 | — | 待生成 |
| `scene_music_room` | `scene_music_room_v1.png` | 音符装饰、钢琴 / 谱架 | 音乐课 | — | 待生成 |
| `scene_art_room` | `scene_art_room_v1.png` | 画架、调色盘 | 艺术修养进修 | — | 待生成 |
| `scene_gym` | `scene_gym_v1.png` | 哑铃架、瑜伽垫 | 运动科学进修 | — | 待生成 |
| `scene_shoal` | `scene_shoal_v1.png` | 阳光浅滩、水波、小石子 | 浅滩漫步 | — | 待生成 |
| `scene_coral_reef` | `scene_coral_reef_v1.png` | 清澈海底珊瑚礁 | 珊瑚礁探索、潜水导游 | — | 待生成 |
| `scene_mangrove` | `scene_mangrove_v1.png` | 红树林栈道 / 林间 | 红树林远足 | — | 待生成 |
| `scene_deep_sea` | `scene_deep_sea_v1.png` | 深蓝海底、微光 | 深海寻宝 | — | 待生成 |
```

说明：「接入 App」一节的 imageset 总数与清单在 Task 9 全部素材入库后统一更新为 133。

- [x] **Step 3: Commit**

```bash
git add .qoder/rules/40-art-assets.md docs/art-assets.md
git commit -m "docs: 登记忙碌活动动画主题与地点场景命名"
```

---

### Task 5: 样片生成（发传单 `flyer` + 街角 `scene_street`）→ 用户确认 → 归档入库

> **执行方式：本任务必须由主控直接执行（不得派后台子代理）**：Step 7 需把候选图展示给用户并等待 `AskUserQuestion` 确认（规则：素材采用前须用户看图确认）。未确认前禁止写入 `art/` 与 `Assets.xcassets/`。

**Files:**
- Create: `tools/slice_action_sheet.py`
- Create: `vibe_images/turtle_action_flyer_sheet_<ts>_<hex>.png`、`vibe_images/scene_street_<ts>_<hex>.png`
- 中间产物：`/tmp/busy-assets/flyer/sheet_cutout.png`、`/tmp/busy-assets/flyer/frames/turtle_flyer_v1_0{1..4}.png`（确认前不进仓库）
- 确认后 Create：`art/actions/turtle_flyer_v1_0{1..4}.png`、`art/scenes/scene_street_v1.png`、`VirtualPet/VirtualPet/Assets.xcassets/{turtle_flyer_01..04,scene_street}.imageset/`
- Modify: `docs/art-assets.md`

- [x] **Step 1: 新建切片脚本 `tools/slice_action_sheet.py`**

```python
#!/usr/bin/env python3
"""把 2×2 四帧套图切片并放大为 1024×1024 RGBA 序列帧（PIL）。

用法：python3 tools/slice_action_sheet.py <已抠透明底的套图.png> <输出目录> <主题名>
输入：1024×1024 RGBA 透明底四宫格套图；输出：<输出目录>/turtle_<主题名>_v1_01.png … _04.png
顺序：左上 → 右上 → 左下 → 右下；每格 512×512 用 LANCZOS 放大到 1024×1024。
"""
import os
import sys

from PIL import Image

FRAME_SIZE = 1024


def main():
    if len(sys.argv) < 4:
        print(__doc__)
        sys.exit(1)
    src_path, out_dir, theme = sys.argv[1], sys.argv[2], sys.argv[3]
    sheet = Image.open(src_path).convert("RGBA")
    half_w, half_h = sheet.width // 2, sheet.height // 2
    boxes = [
        (0, 0, half_w, half_h),
        (half_w, 0, sheet.width, half_h),
        (0, half_h, half_w, sheet.height),
        (half_w, half_h, sheet.width, sheet.height),
    ]
    os.makedirs(out_dir, exist_ok=True)
    for index, box in enumerate(boxes, start=1):
        frame = sheet.crop(box).resize((FRAME_SIZE, FRAME_SIZE), Image.LANCZOS)
        frame.save(os.path.join(out_dir, f"turtle_{theme}_v1_{index:02d}.png"))
        print(f"turtle_{theme}_v1_{index:02d}.png", frame.size, frame.mode, frame.getchannel("A").getbbox())


if __name__ == "__main__":
    main()
```

- [x] **Step 2: 生成发传单 2×2 套图（ImageGen）**

调用 `ImageGen`（`name`: `turtle_busy_flyer_sheet`，`size`: `1024x1024`，`images`: `["/Users/stephenzhuang/workspace/qoderWorkspace/VirtualPet/art/concepts/turtle_chibi_base_v2.png"]`），`prompt` 为「素材生产模板 · 动画套图模板」原文，`{四帧动作描述}` 替换为：

```
第 1 格：小龟双爪举着一叠传单站立微笑；第 2 格：向前递出一张传单、身体微微前倾；第 3 格：直起身把另一只爪高举向旁侧挥手派发；第 4 格：传单在身侧轻轻飘动、手臂收回一半准备下一次递出
```

`Read` 查看：2×2 四格等大无缝、角色一致、纯色暖奶油底、无水印；若有「AI 生成」水印，按「去水印模板」再做一次 ImageGen 编辑并 `Read` 复核；仍有问题则调整描述重新生成。记下最终源图路径。

- [x] **Step 3: 生成街角场景（ImageGen）**

调用 `ImageGen`（`name`: `scene_street`，`size`: `1024x1024`，`images`: `["/Users/stephenzhuang/workspace/qoderWorkspace/VirtualPet/art/scenes/home_lv1_v1.png"]`），`prompt` 为「素材生产模板 · 场景图模板」原文，`{地点画面}` 替换为：

```
暖阳街角小广场：石板路面、一盏复古路灯、木质公告栏贴着几张空白传单、街边小花坛与遮阳棚一角
```

`Read` 查看：与 `home_lv1_v1.png` 画风一致、中央留出小龟位置、无乌龟 / 文字 / 水印；有水印按模板去除并复核。记下最终源图路径。

- [x] **Step 4: 最终源图存入 `vibe_images/`**

```bash
TS=$(python3 -c 'import time,secrets; print(f"{int(time.time()*1000)}_{secrets.token_hex(4)}")')
cp "<flyer 最终源图路径>" "vibe_images/turtle_action_flyer_sheet_${TS}.png"
TS2=$(python3 -c 'import time,secrets; print(f"{int(time.time()*1000)}_{secrets.token_hex(4)}")')
cp "<scene_street 最终源图路径>" "vibe_images/scene_street_${TS2}.png"
ls -1 vibe_images | grep -E 'turtle_action_flyer_sheet|scene_street_'
```

记下两个实际文件名（确认后写进 `docs/art-assets.md`）。

- [x] **Step 5: 套图抠图 + 切片 + 校验**

```bash
mkdir -p /tmp/busy-assets/flyer
python3 tools/cutout_background.py "vibe_images/<flyer 源图文件名>" /tmp/busy-assets/flyer/sheet_cutout.png
python3 tools/slice_action_sheet.py /tmp/busy-assets/flyer/sheet_cutout.png /tmp/busy-assets/flyer/frames flyer
python3 - <<'PY'
from PIL import Image
import glob, os
for p in sorted(glob.glob("/tmp/busy-assets/flyer/frames/*.png")):
    im = Image.open(p)
    print(p, im.size, im.mode, im.getchannel("A").getbbox())
for p in ("<scene_street 源图文件名>",):
    im = Image.open(os.path.join("vibe_images", p))
    print(p, im.size, im.mode)
PY
```

Expected: 四帧均 `(1024, 1024) RGBA` 且 alpha bbox 非空、四帧 bbox 最大差 ≤ 150；场景 `(1024, 1024)`。用 `Read` 逐张查看四帧与场景：透明底无奶油残留 / 无绿边洞、无水印、角色比例位置一致、场景中央留位合适。若抠图残留或破洞：调小 / 调大 `cutout_background.py` 第三个参数（容差，默认 48）重跑，或重新生成源图。

- [x] **Step 6: 用户看图确认（门禁）**

向用户展示候选：`/tmp/busy-assets/flyer/frames/turtle_flyer_v1_01.png` … `_04.png` 四帧与 `vibe_images/<scene_street 源图文件名>`（可直接用 `Read` 附图或列出路径），用 `AskUserQuestion` 请用户确认画风与规格（采用 / 重生成）。**只有用户确认后才能进入 Step 7；要求调整则回到 Step 2–5 重新生成。**

- [x] **Step 7: 归档、导入 imageset、更新清单、验证**

```bash
mkdir -p art/actions art/scenes
for n in 01 02 03 04; do
  cp "/tmp/busy-assets/flyer/frames/turtle_flyer_v1_${n}.png" "art/actions/turtle_flyer_v1_${n}.png"
done
cp "vibe_images/<scene_street 源图文件名>" art/scenes/scene_street_v1.png
sips -g pixelWidth -g pixelHeight -g hasAlpha art/actions/turtle_flyer_v1_0*.png art/scenes/scene_street_v1.png

cd VirtualPet/VirtualPet/Assets.xcassets
for n in 01 02 03 04; do
  name="turtle_flyer_${n}"
  mkdir -p "${name}.imageset"
  cp "../../../art/actions/turtle_flyer_v1_${n}.png" "${name}.imageset/${name}.png"
  cat > "${name}.imageset/Contents.json" <<EOF
{
  "images" : [
    {
      "filename" : "${name}.png",
      "idiom" : "universal"
    }
  ],
  "info" : {
    "author" : "xcode",
    "version" : 1
  }
}
EOF
done
name="scene_street"
mkdir -p "${name}.imageset"
cp "../../../art/scenes/scene_street_v1.png" "${name}.imageset/${name}.png"
cat > "${name}.imageset/Contents.json" <<EOF
{
  "images" : [
    {
      "filename" : "${name}.png",
      "idiom" : "universal"
    }
  ],
  "info" : {
    "author" : "xcode",
    "version" : 1
  }
}
EOF
cd -
ls VirtualPet/VirtualPet/Assets.xcassets | grep -E 'turtle_flyer_|scene_street'
```

Expected: 5 个文件均 1024×1024；`Assets.xcassets` 下出现 `turtle_flyer_01` … `turtle_flyer_04` 与 `scene_street` 5 个新 imageset。

在 `docs/art-assets.md` 把 `flyer` 一行与 `scene_street` 一行的「生成源图（vibe_images/）」填为实际源图文件名、状态改为 `已确认并入库（v1）`。

- [x] **Step 8: 编译验证并 Commit**

Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'generic/platform=iOS Simulator' build 2>&1 | tail -n 25`

Expected: `** BUILD SUCCEEDED **`。

```bash
git add tools/slice_action_sheet.py vibe_images art/actions art/scenes VirtualPet/VirtualPet/Assets.xcassets docs/art-assets.md
git commit -m "feat(assets): 新增发传单动画与街角场景样片"
```

---

### Task 6: 批次 A（打工 5 套动画 + 5 张地点场景）

> **执行方式：主控直接执行；先看图确认再归档（同 Task 5 门禁）。**

**Files:**
- 动画主题：`waiter`、`librarian`、`diving_guide`、`marine_researcher`、`diving_coach`（各 4 帧）
- 场景：`scene_restaurant`、`scene_library`、`scene_coral_reef`、`scene_lab`、`scene_pool`
- 确认后 Create：`art/actions/turtle_<主题>_v1_0{1..4}.png`、`art/scenes/scene_<地点>_v1.png`、对应 25 个 imageset
- Modify: `docs/art-assets.md`

- [x] **Step 1: 逐套生成 2×2 套图（ImageGen，动画套图模板，角色参考 `art/concepts/turtle_chibi_base_v2.png`，`size`: `1024x1024`）**

| ImageGen `name` | `{四帧动作描述}` |
|-----------------|------------------|
| `turtle_busy_waiter_sheet` | 第 1 格：小龟单手托着餐盘站立；第 2 格：托着餐盘向一侧小步迈出；第 3 格：微微转身面向旁侧、餐盘端平向前送出；第 4 格：收回脚步站回原位、餐盘重新举稳 |
| `turtle_busy_librarian_sheet` | 第 1 格：小龟双爪抱着一摞书；第 2 格：低头抽出一本书准备摆回；第 3 格：伸爪把书放进身侧的书架摆正；第 4 格：双爪合拢轻拍整理书本、准备抱下一摞 |
| `turtle_busy_diving_guide_sheet` | 第 1 格：小龟戴着浮潜面镜在水面划水前行；第 2 格：双爪划水带路；第 3 格：回头面向后方举起一只爪招手示意；第 4 格：转回前方继续划水、身边泛起小水花 |
| `turtle_busy_marine_researcher_sheet` | 第 1 格：小龟穿着白色小实验服、双爪捧着一只装有蓝色液体的烧瓶观察；第 2 格：轻轻晃动烧瓶细看；第 3 格：换爪举起放大镜凑近观察；第 4 格：放下放大镜在爪边的小本子上记一笔 |
| `turtle_busy_diving_coach_sheet` | 第 1 格：小龟戴着泳镜、脖子上挂着哨子、双爪叉腰示范站姿；第 2 格：举起一只爪做「OK」手势教学；第 3 格：双爪在胸前做划水示范动作；第 4 格：吹响哨子、举起一只爪示意开始 |

每张生成后 `Read` 检查：2×2 四格等大无缝、角色一致、纯色暖奶油底、无水印；有水印按「去水印模板」编辑并复核；不合格则调整描述重生成。记下每张最终源图路径。

- [x] **Step 2: 逐张生成 5 张地点场景（ImageGen，场景图模板，画风参考 `art/scenes/home_lv1_v1.png`，`size`: `1024x1024`）**

| ImageGen `name` | `{地点画面}` |
|-----------------|--------------|
| `scene_restaurant` | 温馨小餐厅：木质餐桌与椅子、前方出餐台摆着餐盘与杯子、暖黄吊灯、小窗透进暖阳 |
| `scene_library` | 木书架阅览区：后方与两侧是摆满彩色书本的木质书架、中央一张阅览长桌与木椅、桌上摊开着一本书、暖光台灯 |
| `scene_coral_reef` | 清澈海底珊瑚礁：彩色珊瑚丛、摇曳的海草、水中斜射的光束、细小气泡与小鱼点缀 |
| `scene_lab` | 海洋研究实验室：实验台上摆着烧瓶与试管架、一台显微镜、墙上挂着海洋主题图板、窗边有海洋小装饰 |
| `scene_pool` | 室内泳池训练池：清澈蓝色池水、池边瓷砖与扶手、泳道线、池边放着浮板与小哨子、高窗透进暖光 |

每张 `Read` 检查：与家园场景画风一致、中央留出小龟位置、无乌龟 / 文字 / 水印；有水印按模板去除并复核。记下最终源图路径。

- [x] **Step 3: 最终源图存入 `vibe_images/`**

```bash
TS=$(python3 -c 'import time,secrets; print(f"{int(time.time()*1000)}_{secrets.token_hex(4)}")')
cp "<waiter 最终源图路径>" "vibe_images/turtle_action_waiter_sheet_${TS}.png"
# 其余 librarian / diving_guide / marine_researcher / diving_coach 同理（各自重新生成 TS）
# 场景同理：cp "<scene_restaurant 最终源图路径>" "vibe_images/scene_restaurant_${TS}.png"（library / coral_reef / lab / pool 同理）
ls -1 vibe_images | grep -E 'turtle_action_(waiter|librarian|diving_guide|marine_researcher|diving_coach)_sheet_|scene_(restaurant|library|coral_reef|lab|pool)_'
```

记下 10 个实际源图文件名。

- [x] **Step 4: 抠图 + 切片 + 校验**

```bash
for theme in waiter librarian diving_guide marine_researcher diving_coach; do
  src=$(ls -t vibe_images/turtle_action_${theme}_sheet_*.png | head -n 1)
  mkdir -p "/tmp/busy-assets/${theme}"
  python3 tools/cutout_background.py "$src" "/tmp/busy-assets/${theme}/sheet_cutout.png"
  python3 tools/slice_action_sheet.py "/tmp/busy-assets/${theme}/sheet_cutout.png" "/tmp/busy-assets/${theme}/frames" "$theme"
done
python3 - <<'PY'
from PIL import Image
import glob, os
for d in sorted(glob.glob("/tmp/busy-assets/*/frames")):
    boxes = []
    for p in sorted(glob.glob(os.path.join(d, "*.png"))):
        im = Image.open(p)
        bbox = im.getchannel("A").getbbox()
        boxes.append(bbox)
        print(p, im.size, im.mode, bbox)
    if len(boxes) == 4:
        span = max(
            max(b[0] for b in boxes) - min(b[0] for b in boxes),
            max(b[1] for b in boxes) - min(b[1] for b in boxes),
            max(b[2] for b in boxes) - min(b[2] for b in boxes),
            max(b[3] for b in boxes) - min(b[3] for b in boxes),
        )
        print(theme, "bbox 最大差", span)
for f in sorted(os.listdir("vibe_images")):
    if f.startswith(("scene_restaurant_", "scene_library_", "scene_coral_reef_", "scene_lab_", "scene_pool_")):
        im = Image.open(os.path.join("vibe_images", f))
        print(f, im.size, im.mode)
PY
```

Expected: 5 套共 20 帧均 `(1024, 1024) RGBA`、alpha bbox 非空、每套四帧 bbox 最大差 ≤ 150；5 张场景 `(1024, 1024)`。`Read` 逐套查看四帧与 5 张场景（无奶油残留 / 无绿边洞 / 无水印；各活动画面与设计 §4 / §5 语义一致；共用场景中央留位一致）。不合格则重生成对应素材。

- [x] **Step 5: 用户看图确认（门禁）**

把 5 套四帧与 5 张场景展示给用户（`Read` 附图或路径），`AskUserQuestion` 确认采用 / 哪套重生成。**只有确认后才进入 Step 6。**

- [x] **Step 6: 归档、导入 25 个 imageset、更新清单**

```bash
for theme in waiter librarian diving_guide marine_researcher diving_coach; do
  for n in 01 02 03 04; do
    cp "/tmp/busy-assets/${theme}/frames/turtle_${theme}_v1_${n}.png" "art/actions/turtle_${theme}_v1_${n}.png"
  done
done
for place in restaurant library coral_reef lab pool; do
  src=$(ls -t "vibe_images/scene_${place}_"*.png | head -n 1)
  cp "$src" "art/scenes/scene_${place}_v1.png"
done

cd VirtualPet/VirtualPet/Assets.xcassets
for theme in waiter librarian diving_guide marine_researcher diving_coach; do
  for n in 01 02 03 04; do
    name="turtle_${theme}_${n}"
    mkdir -p "${name}.imageset"
    cp "../../../art/actions/turtle_${theme}_v1_${n}.png" "${name}.imageset/${name}.png"
    cat > "${name}.imageset/Contents.json" <<EOF
{
  "images" : [
    {
      "filename" : "${name}.png",
      "idiom" : "universal"
    }
  ],
  "info" : {
    "author" : "xcode",
    "version" : 1
  }
}
EOF
  done
done
for place in restaurant library coral_reef lab pool; do
  name="scene_${place}"
  mkdir -p "${name}.imageset"
  cp "../../../art/scenes/scene_${place}_v1.png" "${name}.imageset/${name}.png"
  cat > "${name}.imageset/Contents.json" <<EOF
{
  "images" : [
    {
      "filename" : "${name}.png",
      "idiom" : "universal"
    }
  ],
  "info" : {
    "author" : "xcode",
    "version" : 1
  }
}
EOF
done
cd -
```

在 `docs/art-assets.md` 把本批 5 个动画主题行与 5 个场景行的「生成源图（vibe_images/）」填为实际源图文件名、状态改为 `已确认并入库（v1）`。

- [x] **Step 7: 编译验证并 Commit**

Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'generic/platform=iOS Simulator' build 2>&1 | tail -n 25`

Expected: `** BUILD SUCCEEDED **`。

```bash
git add vibe_images art/actions art/scenes VirtualPet/VirtualPet/Assets.xcassets docs/art-assets.md
git commit -m "feat(assets): 新增打工五套忙碌动画与对应地点场景"
```

---

### Task 7: 批次 B（打工 2 套 + 学习 3 套动画 + 3 张地点场景）

> **执行方式：主控直接执行；先看图确认再归档。**

**Files:**
- 动画主题：`aquarium_star`、`deep_sea_captain`、`primary_school`、`middle_school`、`university`（各 4 帧）
- 场景：`scene_aquarium`、`scene_ship`、`scene_classroom`
- 确认后 Create：84 帧中的 20 帧、3 张场景、对应 23 个 imageset
- Modify: `docs/art-assets.md`

- [x] **Step 1: 逐套生成 2×2 套图（ImageGen，动画套图模板，角色参考 `art/concepts/turtle_chibi_base_v2.png`，`size`: `1024x1024`）**

| ImageGen `name` | `{四帧动作描述}` |
|-----------------|------------------|
| `turtle_busy_aquarium_star_sheet` | 第 1 格：小龟站在舞台灯光下张开双爪开场；第 2 格：原地转圈摆出表演姿势；第 3 格：面向观众高举一只爪挥手致意；第 4 格：双爪合拢鞠躬、周围有细小星光点缀 |
| `turtle_busy_deep_sea_captain_sheet` | 第 1 格：小龟戴着船长帽站立、一只爪扶着舵轮；第 2 格：双爪扶舵轮向一侧转动；第 3 格：松开舵轮举起望远镜眺望远方；第 4 格：放下望远镜转回舵轮旁站稳 |
| `turtle_busy_primary_school_sheet` | 第 1 格：小龟坐在小课桌前、面前摊开书本；第 2 格：高举一只爪积极回答问题；第 3 格：低头翻动书页；第 4 格：握着笔在书本上写字并抬头微笑 |
| `turtle_busy_middle_school_sheet` | 第 1 格：小龟坐在课桌前握着笔听讲；第 2 格：低头在本子上记笔记；第 3 格：抬起头认真听讲；第 4 格：再低头补写一行笔记 |
| `turtle_busy_university_sheet` | 第 1 格：小龟双爪抱着课本与笔记本站立听讲；第 2 格：翻开课本低头阅读；第 3 格：抱着书向前迈步边走边读；第 4 格：合上课本抬头看向前方 |

每张生成后 `Read` 检查（2×2 四格等大无缝、角色一致、纯色暖奶油底、无水印；有水印按模板去除并复核；不合格重生成）。记下最终源图路径。

- [x] **Step 2: 逐张生成 3 张地点场景（ImageGen，场景图模板，画风参考 `art/scenes/home_lv1_v1.png`，`size`: `1024x1024`）**

| ImageGen `name` | `{地点画面}` |
|-----------------|--------------|
| `scene_aquarium` | 海洋馆表演池：蓝色水池与看台座椅、顶部舞台灯光、池边装饰着海洋元素与小拱门 |
| `scene_ship` | 深海考察船甲板：木质甲板上立着舵轮、远处是起伏海面与天空、栏杆边挂着救生圈、甲板上放着航海箱 |
| `scene_classroom` | 明亮教室：绿色黑板、整齐的木质课桌椅、讲台、窗外暖阳、墙上贴着彩色图示 |

每张 `Read` 检查（画风一致、中央留位、无乌龟 / 文字 / 水印）。记下最终源图路径。

- [x] **Step 3: 最终源图存入 `vibe_images/`**

```bash
TS=$(python3 -c 'import time,secrets; print(f"{int(time.time()*1000)}_{secrets.token_hex(4)}")')
cp "<aquarium_star 最终源图路径>" "vibe_images/turtle_action_aquarium_star_sheet_${TS}.png"
# deep_sea_captain / primary_school / middle_school / university 同理（各自重新生成 TS）
# 场景：cp "<scene_aquarium 最终源图路径>" "vibe_images/scene_aquarium_${TS}.png"（ship / classroom 同理）
ls -1 vibe_images | grep -E 'turtle_action_(aquarium_star|deep_sea_captain|primary_school|middle_school|university)_sheet_|scene_(aquarium|ship|classroom)_'
```

记下 8 个实际源图文件名。

- [x] **Step 4: 抠图 + 切片 + 校验**

```bash
for theme in aquarium_star deep_sea_captain primary_school middle_school university; do
  src=$(ls -t vibe_images/turtle_action_${theme}_sheet_*.png | head -n 1)
  mkdir -p "/tmp/busy-assets/${theme}"
  python3 tools/cutout_background.py "$src" "/tmp/busy-assets/${theme}/sheet_cutout.png"
  python3 tools/slice_action_sheet.py "/tmp/busy-assets/${theme}/sheet_cutout.png" "/tmp/busy-assets/${theme}/frames" "$theme"
done
python3 - <<'PY'
from PIL import Image
import glob, os
for theme in ("aquarium_star", "deep_sea_captain", "primary_school", "middle_school", "university"):
    boxes = []
    for p in sorted(glob.glob(f"/tmp/busy-assets/{theme}/frames/*.png")):
        im = Image.open(p)
        bbox = im.getchannel("A").getbbox()
        boxes.append(bbox)
        print(p, im.size, im.mode, bbox)
    if len(boxes) == 4:
        span = max(
            max(b[0] for b in boxes) - min(b[0] for b in boxes),
            max(b[1] for b in boxes) - min(b[1] for b in boxes),
            max(b[2] for b in boxes) - min(b[2] for b in boxes),
            max(b[3] for b in boxes) - min(b[3] for b in boxes),
        )
        print(theme, "bbox 最大差", span)
for f in sorted(os.listdir("vibe_images")):
    if f.startswith(("scene_aquarium_", "scene_ship_", "scene_classroom_")):
        im = Image.open(os.path.join("vibe_images", f))
        print(f, im.size, im.mode)
PY
```

Expected: 5 套共 20 帧均 `(1024, 1024) RGBA`、alpha bbox 非空、每套四帧 bbox 最大差 ≤ 150；3 张场景 `(1024, 1024)`。`Read` 逐套查看四帧与 3 张场景。不合格则重生成对应素材。

- [x] **Step 5: 用户看图确认（门禁）**

展示 5 套四帧与 3 张场景，`AskUserQuestion` 确认采用 / 重生成。**只有确认后才进入 Step 6。**

- [x] **Step 6: 归档、导入 23 个 imageset、更新清单**

```bash
for theme in aquarium_star deep_sea_captain primary_school middle_school university; do
  for n in 01 02 03 04; do
    cp "/tmp/busy-assets/${theme}/frames/turtle_${theme}_v1_${n}.png" "art/actions/turtle_${theme}_v1_${n}.png"
  done
done
for place in aquarium ship classroom; do
  src=$(ls -t "vibe_images/scene_${place}_"*.png | head -n 1)
  cp "$src" "art/scenes/scene_${place}_v1.png"
done

cd VirtualPet/VirtualPet/Assets.xcassets
for theme in aquarium_star deep_sea_captain primary_school middle_school university; do
  for n in 01 02 03 04; do
    name="turtle_${theme}_${n}"
    mkdir -p "${name}.imageset"
    cp "../../../art/actions/turtle_${theme}_v1_${n}.png" "${name}.imageset/${name}.png"
    cat > "${name}.imageset/Contents.json" <<EOF
{
  "images" : [
    {
      "filename" : "${name}.png",
      "idiom" : "universal"
    }
  ],
  "info" : {
    "author" : "xcode",
    "version" : 1
  }
}
EOF
  done
done
for place in aquarium ship classroom; do
  name="scene_${place}"
  mkdir -p "${name}.imageset"
  cp "../../../art/scenes/scene_${place}_v1.png" "${name}.imageset/${name}.png"
  cat > "${name}.imageset/Contents.json" <<EOF
{
  "images" : [
    {
      "filename" : "${name}.png",
      "idiom" : "universal"
    }
  ],
  "info" : {
    "author" : "xcode",
    "version" : 1
  }
}
EOF
done
cd -
```

在 `docs/art-assets.md` 把本批 5 个动画主题行与 3 个场景行的「生成源图（vibe_images/）」填为实际源图文件名、状态改为 `已确认并入库（v1）`。

- [x] **Step 7: 编译验证并 Commit**

Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'generic/platform=iOS Simulator' build 2>&1 | tail -n 25`

Expected: `** BUILD SUCCEEDED **`。

```bash
git add vibe_images art/actions art/scenes VirtualPet/VirtualPet/Assets.xcassets docs/art-assets.md
git commit -m "feat(assets): 新增海洋馆明星与考察队长动画及三张地点场景"
```

---

### Task 8: 批次 C（学习 5 套动画 + 2 张地点场景）

> **执行方式：主控直接执行；先看图确认再归档。**

**Files:**
- 动画主题：`reading`、`swimming`、`music`、`marine_studies`、`art_cultivation`（各 4 帧）
- 场景：`scene_music_room`、`scene_art_room`
- 确认后 Create：20 帧、2 张场景、对应 22 个 imageset
- Modify: `docs/art-assets.md`

- [x] **Step 1: 逐套生成 2×2 套图（ImageGen，动画套图模板，角色参考 `art/concepts/turtle_chibi_base_v2.png`，`size`: `1024x1024`）**

| ImageGen `name` | `{四帧动作描述}` |
|-----------------|------------------|
| `turtle_busy_reading_sheet` | 第 1 格：小龟双爪捧着一本打开的书；第 2 格：低头看着书页；第 3 格：抬起一只爪翻过一页；第 4 格：重新捧稳书本继续阅读 |
| `turtle_busy_swimming_sheet` | 第 1 格：小龟在水面伸展双爪向前划水；第 2 格：双爪向后拨水、身体略前倾；第 3 格：抬头换气微笑；第 4 格：重新伸展双爪继续划水、身边有小波纹 |
| `turtle_busy_music_sheet` | 第 1 格：小龟闭眼跟着节拍轻轻摇摆；第 2 格：向左摇着身子哼唱；第 3 格：向右摇着身子张口唱；第 4 格：回到中间拍手、头侧飘出小音符 |
| `turtle_busy_marine_studies_sheet` | 第 1 格：小龟站在显微镜前观察；第 2 格：一只眼凑近目镜细看；第 3 格：伸爪调整显微镜旋钮；第 4 格：抬头在标本旁的小本子上记录 |
| `turtle_busy_art_cultivation_sheet` | 第 1 格：小龟握着一支画笔站在画板前；第 2 格：举笔在画板上画下一笔；第 3 格：歪头端详画面；第 4 格：换一种颜色继续落笔涂抹 |

每张生成后 `Read` 检查（2×2 四格等大无缝、角色一致、纯色暖奶油底、无水印；有水印按模板去除并复核；不合格重生成）。记下最终源图路径。

- [x] **Step 2: 逐张生成 2 张地点场景（ImageGen，场景图模板，画风参考 `art/scenes/home_lv1_v1.png`，`size`: `1024x1024`）**

| ImageGen `name` | `{地点画面}` |
|-----------------|--------------|
| `scene_music_room` | 音乐教室：一台立式钢琴与谱架、墙上音符装饰与五线谱挂图、柔软地毯、暖光台灯 |
| `scene_art_room` | 美术教室：几个画架与画板、调色盘与颜料瓶、洗画笔的水桶、墙上挂着未完成的画作 |

每张 `Read` 检查（画风一致、中央留位、无乌龟 / 文字 / 水印）。记下最终源图路径。

- [x] **Step 3: 最终源图存入 `vibe_images/`**

```bash
TS=$(python3 -c 'import time,secrets; print(f"{int(time.time()*1000)}_{secrets.token_hex(4)}")')
cp "<reading 最终源图路径>" "vibe_images/turtle_action_reading_sheet_${TS}.png"
# swimming / music / marine_studies / art_cultivation 同理（各自重新生成 TS）
# 场景：cp "<scene_music_room 最终源图路径>" "vibe_images/scene_music_room_${TS}.png"（scene_art_room 同理）
ls -1 vibe_images | grep -E 'turtle_action_(reading|swimming|music|marine_studies|art_cultivation)_sheet_|scene_(music_room|art_room)_'
```

记下 7 个实际源图文件名。

- [x] **Step 4: 抠图 + 切片 + 校验**

```bash
for theme in reading swimming music marine_studies art_cultivation; do
  src=$(ls -t vibe_images/turtle_action_${theme}_sheet_*.png | head -n 1)
  mkdir -p "/tmp/busy-assets/${theme}"
  python3 tools/cutout_background.py "$src" "/tmp/busy-assets/${theme}/sheet_cutout.png"
  python3 tools/slice_action_sheet.py "/tmp/busy-assets/${theme}/sheet_cutout.png" "/tmp/busy-assets/${theme}/frames" "$theme"
done
python3 - <<'PY'
from PIL import Image
import glob, os
for theme in ("reading", "swimming", "music", "marine_studies", "art_cultivation"):
    boxes = []
    for p in sorted(glob.glob(f"/tmp/busy-assets/{theme}/frames/*.png")):
        im = Image.open(p)
        bbox = im.getchannel("A").getbbox()
        boxes.append(bbox)
        print(p, im.size, im.mode, bbox)
    if len(boxes) == 4:
        span = max(
            max(b[0] for b in boxes) - min(b[0] for b in boxes),
            max(b[1] for b in boxes) - min(b[1] for b in boxes),
            max(b[2] for b in boxes) - min(b[2] for b in boxes),
            max(b[3] for b in boxes) - min(b[3] for b in boxes),
        )
        print(theme, "bbox 最大差", span)
for f in sorted(os.listdir("vibe_images")):
    if f.startswith(("scene_music_room_", "scene_art_room_")):
        im = Image.open(os.path.join("vibe_images", f))
        print(f, im.size, im.mode)
PY
```

Expected: 5 套共 20 帧均 `(1024, 1024) RGBA`、alpha bbox 非空、每套四帧 bbox 最大差 ≤ 150；2 张场景 `(1024, 1024)`。`Read` 逐套查看四帧与 2 张场景。不合格则重生成对应素材。

- [x] **Step 5: 用户看图确认（门禁）**

展示 5 套四帧与 2 张场景，`AskUserQuestion` 确认采用 / 重生成。**只有确认后才进入 Step 6。**

- [x] **Step 6: 归档、导入 22 个 imageset、更新清单**

```bash
for theme in reading swimming music marine_studies art_cultivation; do
  for n in 01 02 03 04; do
    cp "/tmp/busy-assets/${theme}/frames/turtle_${theme}_v1_${n}.png" "art/actions/turtle_${theme}_v1_${n}.png"
  done
done
for place in music_room art_room; do
  src=$(ls -t "vibe_images/scene_${place}_"*.png | head -n 1)
  cp "$src" "art/scenes/scene_${place}_v1.png"
done

cd VirtualPet/VirtualPet/Assets.xcassets
for theme in reading swimming music marine_studies art_cultivation; do
  for n in 01 02 03 04; do
    name="turtle_${theme}_${n}"
    mkdir -p "${name}.imageset"
    cp "../../../art/actions/turtle_${theme}_v1_${n}.png" "${name}.imageset/${name}.png"
    cat > "${name}.imageset/Contents.json" <<EOF
{
  "images" : [
    {
      "filename" : "${name}.png",
      "idiom" : "universal"
    }
  ],
  "info" : {
    "author" : "xcode",
    "version" : 1
  }
}
EOF
  done
done
for place in music_room art_room; do
  name="scene_${place}"
  mkdir -p "${name}.imageset"
  cp "../../../art/scenes/scene_${place}_v1.png" "${name}.imageset/${name}.png"
  cat > "${name}.imageset/Contents.json" <<EOF
{
  "images" : [
    {
      "filename" : "${name}.png",
      "idiom" : "universal"
    }
  ],
  "info" : {
    "author" : "xcode",
    "version" : 1
  }
}
EOF
done
cd -
```

在 `docs/art-assets.md` 把本批 5 个动画主题行与 2 个场景行的「生成源图（vibe_images/）」填为实际源图文件名、状态改为 `已确认并入库（v1）`。

- [x] **Step 7: 编译验证并 Commit**

Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'generic/platform=iOS Simulator' build 2>&1 | tail -n 25`

Expected: `** BUILD SUCCEEDED **`。

```bash
git add vibe_images art/actions art/scenes VirtualPet/VirtualPet/Assets.xcassets docs/art-assets.md
git commit -m "feat(assets): 新增学习五套忙碌动画与音乐美术教室场景"
```

---

### Task 9: 批次 D（学习 1 套 + 冒险 4 套动画 + 4 张地点场景）与清单收口

> **执行方式：主控直接执行；先看图确认再归档。**

**Files:**
- 动画主题：`sports_science`、`shoal_walk`、`coral_reef`、`mangrove_hike`、`deep_sea_treasure`（各 4 帧）
- 场景：`scene_gym`、`scene_shoal`、`scene_mangrove`、`scene_deep_sea`
- 确认后 Create：20 帧、4 张场景、对应 24 个 imageset
- Modify: `docs/art-assets.md`

- [x] **Step 1: 逐套生成 2×2 套图（ImageGen，动画套图模板，角色参考 `art/concepts/turtle_chibi_base_v2.png`，`size`: `1024x1024`）**

| ImageGen `name` | `{四帧动作描述}` |
|-----------------|------------------|
| `turtle_busy_sports_science_sheet` | 第 1 格：小龟双爪举起一只哑铃；第 2 格：把哑铃向上举高做弯举；第 3 格：放下哑铃向两侧做拉伸；第 4 格：伸展后收回双爪站直 |
| `turtle_busy_shoal_walk_sheet` | 第 1 格：小龟在浅水滩抬起一只脚迈步；第 2 格：踩下一脚溅起小水花；第 3 格：抬起另一只脚向前迈步；第 4 格：踩下溅起小水花并微笑 |
| `turtle_busy_coral_reef_sheet` | 第 1 格：小龟戴着泳镜在珊瑚礁间划水前行；第 2 格：侧身绕过珊瑚细看；第 3 格：伸爪轻触珊瑚旁的贝壳；第 4 格：继续向前游动、身后冒出细小气泡 |
| `turtle_busy_mangrove_hike_sheet` | 第 1 格：小龟背着小背包、双爪拿着地图站立；第 2 格：低头看地图辨认方向；第 3 格：抬头伸爪指向前方；第 4 格：收好地图向前迈步出发 |
| `turtle_busy_deep_sea_treasure_sheet` | 第 1 格：小龟在深蓝海底向下潜游；第 2 格：靠近一个微微发光的宝箱；第 3 格：双爪捧起一枚发光的贝壳端详；第 4 格：抱着宝物抬头向上游 |

每张生成后 `Read` 检查（2×2 四格等大无缝、角色一致、纯色暖奶油底、无水印；有水印按模板去除并复核；不合格重生成）。记下最终源图路径。

- [x] **Step 2: 逐张生成 4 张地点场景（ImageGen，场景图模板，画风参考 `art/scenes/home_lv1_v1.png`，`size`: `1024x1024`）**

| ImageGen `name` | `{地点画面}` |
|-----------------|--------------|
| `scene_gym` | 训练健身房：哑铃架、瑜伽垫与健身球、地垫、镜面墙、小窗透进暖阳 |
| `scene_shoal` | 阳光浅滩：浅浅的清澈海水与水波、浅色沙石与水边小石子、岸边几株小草、暖阳洒在水面 |
| `scene_mangrove` | 红树林栈道：木质栈道穿过红树林、盘错的树根与绿叶、水面倒影、林间透下暖光 |
| `scene_deep_sea` | 深蓝海底：深蓝色海水与微弱光柱、海底沙地与礁石轮廓、微微发光的贝壳点缀 |

每张 `Read` 检查（画风一致、中央留位、无乌龟 / 文字 / 水印）。记下最终源图路径。

- [x] **Step 3: 最终源图存入 `vibe_images/`**

```bash
TS=$(python3 -c 'import time,secrets; print(f"{int(time.time()*1000)}_{secrets.token_hex(4)}")')
cp "<sports_science 最终源图路径>" "vibe_images/turtle_action_sports_science_sheet_${TS}.png"
# shoal_walk / coral_reef / mangrove_hike / deep_sea_treasure 同理（各自重新生成 TS）
# 场景：cp "<scene_gym 最终源图路径>" "vibe_images/scene_gym_${TS}.png"（shoal / mangrove / deep_sea 同理）
ls -1 vibe_images | grep -E 'turtle_action_(sports_science|shoal_walk|coral_reef|mangrove_hike|deep_sea_treasure)_sheet_|scene_(gym|shoal|mangrove|deep_sea)_'
```

记下 9 个实际源图文件名。

- [x] **Step 4: 抠图 + 切片 + 校验**

```bash
for theme in sports_science shoal_walk coral_reef mangrove_hike deep_sea_treasure; do
  src=$(ls -t vibe_images/turtle_action_${theme}_sheet_*.png | head -n 1)
  mkdir -p "/tmp/busy-assets/${theme}"
  python3 tools/cutout_background.py "$src" "/tmp/busy-assets/${theme}/sheet_cutout.png"
  python3 tools/slice_action_sheet.py "/tmp/busy-assets/${theme}/sheet_cutout.png" "/tmp/busy-assets/${theme}/frames" "$theme"
done
python3 - <<'PY'
from PIL import Image
import glob, os
for theme in ("sports_science", "shoal_walk", "coral_reef", "mangrove_hike", "deep_sea_treasure"):
    boxes = []
    for p in sorted(glob.glob(f"/tmp/busy-assets/{theme}/frames/*.png")):
        im = Image.open(p)
        bbox = im.getchannel("A").getbbox()
        boxes.append(bbox)
        print(p, im.size, im.mode, bbox)
    if len(boxes) == 4:
        span = max(
            max(b[0] for b in boxes) - min(b[0] for b in boxes),
            max(b[1] for b in boxes) - min(b[1] for b in boxes),
            max(b[2] for b in boxes) - min(b[2] for b in boxes),
            max(b[3] for b in boxes) - min(b[3] for b in boxes),
        )
        print(theme, "bbox 最大差", span)
for f in sorted(os.listdir("vibe_images")):
    if f.startswith(("scene_gym_", "scene_shoal_", "scene_mangrove_", "scene_deep_sea_")):
        im = Image.open(os.path.join("vibe_images", f))
        print(f, im.size, im.mode)
PY
```

Expected: 5 套共 20 帧均 `(1024, 1024) RGBA`、alpha bbox 非空、每套四帧 bbox 最大差 ≤ 150；4 张场景 `(1024, 1024)`。`Read` 逐套查看四帧与 4 张场景。不合格则重生成对应素材。

- [x] **Step 5: 用户看图确认（门禁）**

展示 5 套四帧与 4 张场景，`AskUserQuestion` 确认采用 / 重生成。**只有确认后才进入 Step 6。**

- [x] **Step 6: 归档、导入 24 个 imageset、更新清单**

```bash
for theme in sports_science shoal_walk coral_reef mangrove_hike deep_sea_treasure; do
  for n in 01 02 03 04; do
    cp "/tmp/busy-assets/${theme}/frames/turtle_${theme}_v1_${n}.png" "art/actions/turtle_${theme}_v1_${n}.png"
  done
done
for place in gym shoal mangrove deep_sea; do
  src=$(ls -t "vibe_images/scene_${place}_"*.png | head -n 1)
  cp "$src" "art/scenes/scene_${place}_v1.png"
done

cd VirtualPet/VirtualPet/Assets.xcassets
for theme in sports_science shoal_walk coral_reef mangrove_hike deep_sea_treasure; do
  for n in 01 02 03 04; do
    name="turtle_${theme}_${n}"
    mkdir -p "${name}.imageset"
    cp "../../../art/actions/turtle_${theme}_v1_${n}.png" "${name}.imageset/${name}.png"
    cat > "${name}.imageset/Contents.json" <<EOF
{
  "images" : [
    {
      "filename" : "${name}.png",
      "idiom" : "universal"
    }
  ],
  "info" : {
    "author" : "xcode",
    "version" : 1
  }
}
EOF
  done
done
for place in gym shoal mangrove deep_sea; do
  name="scene_${place}"
  mkdir -p "${name}.imageset"
  cp "../../../art/scenes/scene_${place}_v1.png" "${name}.imageset/${name}.png"
  cat > "${name}.imageset/Contents.json" <<EOF
{
  "images" : [
    {
      "filename" : "${name}.png",
      "idiom" : "universal"
    }
  ],
  "info" : {
    "author" : "xcode",
    "version" : 1
  }
}
EOF
done
cd -
```

在 `docs/art-assets.md`：
1. 把本批 5 个动画主题行与 4 个场景行的「生成源图（vibe_images/）」填为实际源图文件名、状态改为 `已确认并入库（v1）`。
2. 把「接入 App」整段替换为：

```markdown
已导入 `Assets.xcassets`，共 133 个 imageset：24 个基础动作序列帧 imageset（`turtle_{idle,hello,eat,bath,play,sleep}_{01..04}`）、84 个活动忙碌循环序列帧 imageset（21 主题 × 4 帧 `turtle_<主题>_{01..04}`）、5 个家园场景 imageset（`home_lv1_cardboard`、`home_lv2_leaves`、`home_lv3_shells`、`home_lv4_coral`、`home_lv5_palace`）、15 个活动地点场景 imageset（`scene_street` / `scene_restaurant` / `scene_library` / `scene_lab` / `scene_pool` / `scene_aquarium` / `scene_ship` / `scene_classroom` / `scene_music_room` / `scene_art_room` / `scene_gym` / `scene_shoal` / `scene_coral_reef` / `scene_mangrove` / `scene_deep_sea`）、1 个领养场景 imageset（`adopt_nest`）、3 个宠物蛋三态 imageset（`turtle_egg_01` … `turtle_egg_03`）与 1 个启动屏居中图 imageset（`launch_mascot`）；另有 `AppIcon.appiconset`（应用图标 `turtle_appicon_v1.png`，深色 / 着色外观槽位暂留空由系统自动处理）与 `launch_background` colorset（启动屏背景色）。App 采用版本：基础序列帧 v1、忙碌循环序列帧 v1（待人工验收）、Lv1 场景图 v1、活动地点场景 v1（待人工验收）、领养场景 v1、宠物蛋三态 v2（待人工验收）；Lv2–Lv5 场景图 v1（待人工验收）；应用图标 v1（待人工验收）；启动屏素材 v1（待人工验收）。
```

- [x] **Step 7: 核对全部素材与 imageset 数量、编译验证并 Commit**

```bash
ls art/actions/turtle_*_v1_0*.png | wc -l                        # 期望 108（6 基础 + 21 活动，各 4 帧）
ls art/scenes/scene_*_v1.png | wc -l                              # 期望 15
ls -d VirtualPet/VirtualPet/Assets.xcassets/turtle_*_0[1-4].imageset | wc -l   # 期望 111（24 基础 + 84 忙碌 + 3 宠物蛋三态）
ls -d VirtualPet/VirtualPet/Assets.xcassets/scene_*.imageset | wc -l      # 期望 15
ls -d VirtualPet/VirtualPet/Assets.xcassets/*.imageset | wc -l    # 期望 133（34 原有 + 99 新增）
```

Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'generic/platform=iOS Simulator' build 2>&1 | tail -n 25`

Expected: `** BUILD SUCCEEDED **`。

```bash
git add vibe_images art/actions art/scenes VirtualPet/VirtualPet/Assets.xcassets docs/art-assets.md
git commit -m "feat(assets): 新增运动科学及冒险四套动画与四张地点场景"
```

---

### Task 10: 文档回写、规格收敛核对与全量验证

**Files:**
- Modify: `docs/architecture.md`
- Modify: `docs/acceptance-checklist.md`
- Modify: `AGENTS.md`
- Modify: `.qoder/rules/00-project-overview.md`

- [x] **Step 1: 更新 `docs/architecture.md`（UI 文件职责表）**

1. `Features/Pet/PetHomeView.swift` 行：把「满宽正方形舞台（家园场景背景按 `homeLevel` 切图、缺失回退 Lv1，四边渐隐遮罩；`PetStageView` + 装饰品覆盖层；活动中压暗 + 卡片倒计时；睡眠 Zzz 徽标；空闲低值气泡；顶部生病浮层条内嵌吃药 / 去医院 / 求助按钮；飘字 `FloatingRewardView`）」替换为「满宽正方形舞台（家园场景背景按 `homeLevel` 切图、缺失回退 Lv1；忙碌时背景切活动地点场景 `scene_<地点>`、缺失回退家园，约 0.3s 淡入且减弱动态效果直接切换；四边渐隐遮罩；`PetStageView` + 装饰品覆盖层（忙碌时隐藏）；无压暗 / 中央 HUD，忙碌信息由底部活动进度卡承担；睡眠 Zzz 徽标；空闲低值气泡；顶部生病浮层条内嵌吃药 / 去医院 / 求助按钮；飘字 `FloatingRewardView`）」。
2. `Features/Pet/PetStageScene.swift` 行：`StageLoop`（`idle` / `sleep`）改为 `StageLoop`（`idle` / `sleep` / `busy(animationTheme:)`）。
3. `Support/ActivityPresentation.swift` 行：替换为「`ActiveOccupation`（符号、名称、动画主题 = 活动 id、地点场景名、结束时刻、时长）与 `GameState.activeOccupation`：把 `working` / `studying` / `adventuring` 映射为展示信息；`ActivityStageScenes` 为 21 个活动主题 → 15 张地点场景 imageset 的纯函数映射表」。

- [x] **Step 2: 更新 `docs/architecture.md`（资源与测试）**

1. `Assets.xcassets/` 行替换为：「133 个 imageset：24 个基础动作序列帧（`turtle_{idle,hello,eat,bath,play,sleep}_{01..04}`）+ 84 个忙碌活动循环序列帧（`turtle_<主题>_{01..04}`，21 主题）+ 5 个家园场景（`home_lv1_cardboard`、`home_lv2_leaves`、`home_lv3_shells`、`home_lv4_coral`、`home_lv5_palace`）+ 15 个活动地点场景（`scene_<地点>`）+ 1 个领养场景（`adopt_nest`）+ 3 个宠物蛋三态（`turtle_egg_01` … `turtle_egg_03`）+ 1 个启动屏居中图（`launch_mascot`）、`AccentColor`、`AppIcon`、`launch_background`（启动屏背景色）」。
2. 测试表 `TestSupport.swift` 行之前新增一行：
   `| \`VirtualPet/VirtualPetTests/ActivityPresentationTests.swift\` | 21 个活动 → 动画主题（= 活动 id）与地点场景映射（8 岗位 / 9 课程 / 4 冒险）、21 主题归并 15 场景、空闲 / 睡眠 / 未知 id 无展示 | 6 |`
3. 「单元测试合计 **112** 个（2026-12-16 实测：0 失败，0 跳过）。」改为「单元测试合计 **118** 个（2026-12-17 实测：0 失败，0 跳过）。」
4. 「预期：`** BUILD SUCCEEDED **`（0 警告）且 `** TEST SUCCEEDED **`（112 个单元测试，0 失败）。」中的 112 改为 118。
5. 偏差表「测试数量」行改为：`| 测试数量 | M1 预估 34 个 | 现共 118 个单元测试（M1 49 个 + M2 / M3 / M4 新增 63 个 + 忙碌动画映射 6 个），全部通过 |`。

- [x] **Step 3: 更新 `docs/architecture.md`（§4 渲染）**

1. 循环 bullet 第一行改为：
   `  - \`idle\` → 前缀 \`turtle_idle\`，每帧 0.4s；\`sleep\` → 前缀 \`turtle_sleep\`，每帧 0.6s；\`busy(animationTheme:)\` → 前缀 \`turtle_<主题>\`（主题 = 活动 id），每帧 0.4s。`
2. 帧纹理命名行改为：
   `- 帧纹理命名：\`String(format: "%@_%02d", prefix, index)\`，\`index\` 为 1...4（6 套基础前缀 + 21 套活动主题各 4 帧，共 108 个 imageset；\`frameCounts\` 未登记的新前缀默认 4 帧）。`
3. 舞台背景行替换为：
   `- 舞台背景由 \`PetHomeView\` 用 SwiftUI \`Image(stageImageName(state))\` 提供：忙碌（\`state.activeOccupation != nil\`）且对应活动地点场景 imageset（\`scene_<地点>\`）存在时用活动地点场景，否则回退家园场景；家园场景按 \`homeLevel\` 取 \`HomeCatalog.home(level:).imageName\`（\`home_lv1_cardboard\` … \`home_lv5_palace\`），\`homeLevel > 1\` 且对应 imageset 缺失时回退 \`home_lv1_cardboard\`；\`Image.resizable().scaledToFill()\` 填充裁切。背景以 \`.id(stageImageName(state))\` + \`.transition(.opacity)\` + \`.animation(reduceMotion ? nil : .easeInOut(duration: 0.3), value: stageImageName(state))\` 实现约 0.3s 淡入切换（减弱动态效果时直接切换）。忙碌循环：\`state.activeOccupation\` 非空且 \`turtle_<主题>_01..04\` 四个 imageset 全部存在（\`UIImage(named:)\`）时传 \`.busy(animationTheme:)\`，任一缺失回退 \`.idle\`；空闲 \`.idle\`、睡眠 \`.sleep\`。舞台为满宽正方形（\`.aspectRatio(1, contentMode: .fit)\`），经纵向 + 横向两层渐隐渐变 \`.mask\` 让场景图四边融入页面背景（不再圆角硬切）。装饰品覆盖层用 \`ItemCatalog.ownedDecorations(in:)\` + SF Symbols（挂饰 / 氛围在上方、摆件在下方），忙碌时隐藏，不参与点击（\`.allowsHitTesting(false)\`）。`
4. 舞台叠加态行：把「活动中显示半透明压暗 + 卡片内活动符号 / 名称 / `CountdownText`；」改为「忙碌时不显示压暗与中央 HUD（活动名 / 倒计时 / 进度由底部动作栏 `ActivityProgressView` 承担）；」。
5. 当前资源状态行替换为：
   `- **当前资源状态**：24 个基础序列帧 + 84 个忙碌循环序列帧 + 5 个家园场景 + 15 个活动地点场景 + 1 个领养场景 + 3 个宠物蛋三态 + 1 个启动屏居中图 imageset（共 133 个，已导入 \`Assets.xcassets\`）；归档与采用版本见 \`docs/art-assets.md\`（忙碌动画与活动地点场景为 2026-12-17 新增，待用户人工验收；Lv2–Lv5 场景图、领养场景与蛋三态待用户人工验收）。`

- [x] **Step 4: 更新 `docs/acceptance-checklist.md`**

1. 第 3 行「编译通过 + 112 项单元测试通过」改为「编译通过 + 118 项单元测试通过」。
2. B 节原条目「`- [ ] 活动中（打工 / 学习 / 冒险 / 联赛 / 睡觉）：动作栏置顶显示进行中与倒计时，其余动作禁用 / 压暗`」之后插入：

```markdown
- [ ] 忙碌舞台（已入库素材的活动）：无全屏压暗、无中央 HUD；背景切对应活动地点场景图（约 0.3s 淡入），小龟循环播放该活动专属 4 帧动画（约 0.4s/帧）；底部活动进度卡显示活动名 + 倒计时 + 进度条
- [ ] 忙碌时家园装饰品隐藏；生病横幅 / 飘字照常显示在舞台最上层
- [ ] 活动完成或离线结算结束后：舞台恢复家园场景（按当前家园等级）与待机循环
- [ ] 开启「减弱动态效果」：场景切换直接切换（无淡入），专属循环动画与待机 / 睡觉循环一样保持播放
- [ ] 未入库素材兜底：未入库的活动动画 → 维持待机循环；未入库 / 不存在的场景 → 维持家园场景，不空白不报错
- [ ] 21 种活动 → 21 套动画、15 张地点场景映射正确（抽查：发传单 → 街角；小学 / 中学 / 大学 → 教室共用；阅读课 / 图书管理员 → 阅览区共用；潜水教练 / 游泳课 → 泳池共用；海洋研究员 / 海洋学进修 → 实验室共用；珊瑚礁探索 / 潜水导游 → 珊瑚礁共用）
- [ ] 生病中继续活动：场景与动画不被中断，生病横幅保持在舞台顶部
- [ ] 新素材观感确认：21 套动画帧间比例与位置一致、无「AI 生成」水印、首尾衔接自然；15 张场景与家园场景画风一致、无乌龟主体、中央留出小龟位置
```

- [x] **Step 5: 更新 `AGENTS.md` 与 `.qoder/rules/00-project-overview.md`**

1. `AGENTS.md` 第 3 行：把「开局领养分幕式开场（相遇 → 取名 → 破壳 → 初见）已实现（2026-12-17）。」替换为「开局领养分幕式开场（相遇 → 取名 → 破壳 → 初见）已实现（2026-12-17）；首页忙碌态专属循环动画与活动地点场景切换（21 套动画 + 15 张场景）已实现（2026-12-17），待随人工验收一并确认。」。
2. `.qoder/rules/00-project-overview.md` 第 12 行：把「编译通过、112 项单元测试通过」改为「编译通过、118 项单元测试通过」；把「开局领养分幕式开场（四幕：相遇 → 取名 → 破壳 → 初见，2026-12-17）已实现，待随人工验收一并确认；」替换为「开局领养分幕式开场（四幕：相遇 → 取名 → 破壳 → 初见，2026-12-17）已实现，待随人工验收一并确认；首页忙碌态专属循环动画与活动地点场景切换（21 套动画 + 15 张场景，2026-12-17）已实现，待随人工验收一并确认；」。

- [x] **Step 6: 全量构建 + 单测 + 规格逐条核对**

Run:
```bash
xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'generic/platform=iOS Simulator' build 2>&1 | tail -n 25
xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests 2>&1 | tail -n 40
```

Expected: `** BUILD SUCCEEDED **`（0 警告）且 `** TEST SUCCEEDED **`（118 个单元测试，0 失败）。

对照设计文档 §7 逐条核对并记录：
- 忙碌时无压暗、无中央 HUD；背景切活动地点场景；乌龟循环专属动画；底部进度卡保留 → `PetHomeView.stage` / `actionBar` 代码核对（Task 3）
- 活动结束（含离线结算）恢复家园场景与待机 → `loop(for:)` / `stageImageName` 由 `state.activeOccupation` 推导，无新增持久化字段
- 21 活动 → 21 主题、15 场景映射 → `ActivityPresentationTests` 6 项（Task 1）
- 素材缺失回退待机 / 家园 → `hasAllFrames(prefix:)` 全 4 帧判定、`stageImageName` `UIImage(named:)` 判定（Task 3）
- 素材无水印 / 帧间一致 / 画风一致 → Task 5–9 每批用户看图确认
- 构建与单测全绿 → 本步实测输出
- 真机 / 模拟器观感由用户按 `docs/acceptance-checklist.md` B 节人工验收（AI 不得声称已人工验证）

- [x] **Step 7: Commit**

```bash
git add docs/architecture.md docs/acceptance-checklist.md AGENTS.md .qoder/rules/00-project-overview.md
git commit -m "docs: 回写首页忙碌动画与场景切换实现与验收说明"
```

---

## 风险与注意事项（执行时留意）

- **Task 1 的编译耦合**：`ActiveOccupation` 是普通 struct 且被 `CountdownViews.swift` 的 `#Preview` 构造（全仓库仅 `ActivityPresentation.swift` 与本 Preview 两处构造点）；因此 Task 1 Step 4 同步改 Preview，Task 1 Step 6 的全量单测即应全绿，Task 3 只改 `PetHomeView.swift`。
- **SwiftUI 场景切换动画**：`.id(stageImageName(state))` + `.transition(.opacity)` 与 `.animation(reduceMotion ? nil : .easeInOut(duration: 0.3), value: stageImageName(state))` 必须挂在同一个 ZStack 层级内（见 Task 3 代码）；共用同一场景的两个活动切换时图片名不变 → 不触发淡入、只切动画（预期行为）。
- **`UIImage(named:)` 素材存在性判定**：`scene_*` / `turtle_<主题>_01..04` 均走 `Assets.xcassets` 查找，未入库返回 `nil` → 回退；分批入库期间未入库活动自然回退，不阻塞功能。不要用 `Image("...")` 直接判断。
- **素材门禁**：Task 5–9 每一批都必须先 `Read` 候选并让用户 `AskUserQuestion` 确认后才写入 `art/` 与 `Assets.xcassets/`；若用户要求调整，回到 `ImageGen` 重新生成对应素材后再确认；禁止把未确认素材入库，禁止覆盖 / 改名 / 删除 `art/`、`vibe_images/` 已有文件。
- **抠图残留 / 破洞**：`cutout_background.py` 要求套图背景为均匀纯色暖奶油底（与现有 6 套一致）；若边缘残留或前景被误抠，先调容差（第三个参数，默认 48）重跑，不行则重新生成套图（提示词强调纯色底、无阴影无地面）。
- **套图一致性**：四格必须同机位同比例；bbox 最大差 > 150 或角色造型跳变时重生成该套。场景图共用同一地点的多个活动（教室 / 阅览区 / 泳池 / 实验室 / 珊瑚礁）只生成一张，保证切换一致。
- **Slice 放大顺序**：`cutout_background.py` 作用于 1024×1024 整张套图 → `slice_action_sheet.py` 裁 512×512 四格并 LANCZOS 放大到 1024×1024（与 `docs/art-assets.md` 现有描述「切片、去背景并放大生成」等效，保持与现有 6 套观感一致）。
- **Simulator / 真机 UI 验证**：AI 只做编译与单测、以及素材候选的 `Read` 自检；页面观感、减弱动态效果、横竖屏 / iPad 由用户按验收清单人工确认。
- **不越界**：不改 `GameStore` / `GameRules` / 存档 / 数据模型 / `PetStageView` / `RootView` / `GrowthView`；不新增音频；不 push、不建 PR。
