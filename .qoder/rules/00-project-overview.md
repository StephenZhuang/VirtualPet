---
trigger: always_on
---

# 丸子龟（VirtualPet）项目概览

## 系统定位

丸子龟是移动端虚拟宠物养成 App（iOS 优先）。以乌龟为主角，规划有角色形象（chibi 基础形象、男孩、女孩）与日常动作（打招呼 / 进食 / 洗澡 / 玩耍 / 睡觉）等养成互动。

- 具体玩法、数值、交互与范围以需求规格 `docs/superpowers/specs/2026-12-16-virtualpet-game-design.md` 为准（见「事实源约定」）
- 当前阶段：M1–M4 代码实现、美术素材与音频素材接入完成，编译通过、254 项单元测试通过；模拟器 / 真机人工验收基本完成（用户 2026-12-18 反馈；数值试玩校准仍由用户按试玩结果决定是否调数值）；开局领养分幕式开场（四幕：相遇 → 取名 → 破壳 → 初见，2026-12-17）、首页忙碌态专属循环动画与活动地点场景切换（21 套动画 + 15 张场景，2026-12-17）、商店商品美术（23 张）与商品详情弹层 / 购买二次确认（2026-12-17）、离线空闲超 1 小时自动入睡（2026-12-18）、代码评审 6 项修复（生蛋需空闲、失败意图进度事件、清档失败提示、商品分类稳定枚举、tick 落盘节流、音频会话配置重试，2026-12-18）、新手链提前完成补记归一化（修复提前完成小学课程阻塞新手链，并可自愈已卡住存档，2026-12-21）、日常任务可领取时底部「任务」Tab 红点提醒（2026-12-21，待人工验收）、节奏校准与轻量玩法（属性门槛前置、复读课每日限次、学费与家园费用重定、岗位熟练度星级、今日潮汐、每日委托、周常目标，2026-12-21，待人工验收）、照料轻交互重做与道具专属演出动画（舞台内轻交互层、所选道具美术与道具名胶囊、玩耍上滑引导、触觉反馈、11 套道具专属 4 帧序列（6 种食物 + 5 种新玩具，皮球沿用 `turtle_play`），2026-12-21，待人工验收）、短时长活动单元（全部打工 / 学习 / 冒险单元 30 分钟、学历与进修短课链、冒险按累计次数必掉、岗位熟练度每 10 次升 1 星、周常与成就计数重定、旧档兼容，2026-12-28，待人工验收）、活动次数选择与取消剩余（打工 / 学习 / 冒险可选执行次数并连续执行、次数上限按当前状态模拟 / 课链剩余节数确定、批次逐单元结算与自动续接、宠物页与成长页取消排队剩余次数二次确认，2026-12-29，待人工验收）、活动预约执行队列（占用型活动进行中可预约最多 3 项打工 / 学习 / 冒险、轮到它时确定性投影校验与次数上限、自动开始与失败清空队列、成长页预约按钮 / 队列行 / 取消二次确认、离线自动执行，2026-12-30，待人工验收）均已实现；TestFlight 发布：仅 TestFlight 分发、不上架 App Store（用户 2026-12-18 确认）；App 记录已建（App ID 6848489327），构建 1.0 (1) 已上传并提交 Beta 版审核（2026-12-17），构建 1.0 (2) 已上传（2026-12-18，含验收后改动），构建 1.0 (3) 已上传（2026-12-21，含代码评审修复与 12-21 全部改动），构建 1.0 (4) 已上传（2026-12-28，含短时长活动单元改动），构建 1.0 (5) 已上传（2026-12-29，含活动次数选择与取消剩余改动），构建 1.0 (6) 已上传（2026-12-30，含活动预约执行队列改动；待 App Store Connect 提交 Beta 版审核），外部测试公开链接 https://testflight.apple.com/join/tUMvXqAy（审核通过后可加入）

## 平台与技术栈约束

- 平台：仅移动端，iOS 优先；不预设 Android 等其他端，扩展平台须先更新本规则
- 技术栈：原生 iOS —— Swift + SwiftUI（SwiftUI App 生命周期，入口 `VirtualPetApp.swift`）；不使用 storyboard / UIKit AppDelegate / GameViewController
- SpriteKit：宠物舞台逐帧序列动画通过 `SpriteView` 把 `SKScene` 嵌入 SwiftUI；换图、状态界面等仍用 SwiftUI，养成逻辑与渲染无关（见 20-architecture）
- AVFoundation：`AudioController` 用 `AVAudioPlayer` 播放短音效与循环 BGM（`.ambient` + `.mixWithOthers`），音频文件放 `VirtualPet/VirtualPet/Audio/`
- 不引入第三方跨平台框架（Flutter / React Native / Unity 等）
- 同类依赖禁止引入第二套；新增第三方依赖须先经用户确认并登记在此
- 已登记选型：无第三方依赖；系统框架 SwiftUI / SpriteKit / AVFoundation；测试框架 XCTest

## 工程信息（脚手架实际配置）

- 中文名 / App 显示名：**丸子龟**（`INFOPLIST_KEY_CFBundleDisplayName`）；工程、scheme、Bundle ID、存档目录等技术标识保留 `VirtualPet`
- 工程：`VirtualPet/VirtualPet.xcodeproj`（Xcode 27 新格式 `project.xcproj`，文件夹按目录自动纳入 target）
- scheme：`VirtualPet`；targets：`VirtualPet`（app）、`VirtualPetTests`（单元测试）、`VirtualPetUITests`（UI 测试）
- Bundle ID：`com.onsoft.VirtualPet`；Development Team：`L9VJC84TY6`（Automatic 签名）
- 最低系统版本：iOS 27.0（iPad 同名版本 iPadOS 27.0，与 iPhone 共用同一部署目标）；Device Family：iPhone + iPad（1,2）
- Swift 语言模式 5.0；`SWIFT_APPROACHABLE_CONCURRENCY=YES`、`SWIFT_DEFAULT_ACTOR_ISOLATION=MainActor`
- app 源码目录：`VirtualPet/VirtualPet/`（含 `App/`、`Domain/`、`Services/`、`Store/`、`Features/`、`Support/`、`Audio/`，入口 `VirtualPetApp.swift`）

## 目录结构

- `VirtualPet/`：Xcode 工程（app 源码在 `VirtualPet/VirtualPet/`）
- `art/`：正式美术素材（`concepts/` 角色形象、`actions/` 动作、`scenes/` 家园场景），规范见 40-art-assets
- `vibe_images/`：AI 生成源图存档（只读，不直接进 App）
- `tools/`：素材处理脚本（`generate_audio.py` 合成音效与 BGM；`cutout_background.py` 纯色底抠透明；`slice_action_sheet.py` 把 2×2 四格套图裁成 4 张独立帧并放大）
- `docs/`：需求规格、架构与数据模型文档（`docs/architecture.md`、`docs/data-model.md`）；`docs/art-assets.md` 为美术与音频素材清单
- `.qoder/rules/`：AI 协作规则正文

## 事实源约定

- 需求规格（唯一需求事实源）：`docs/superpowers/specs/2026-12-16-virtualpet-game-design.md`；需求变更必须先改 spec 并获用户确认（见 10-change-management）
- 素材归档与采用版本以 `docs/art-assets.md` 为准
- 架构与数据模型见 `docs/architecture.md`、`docs/data-model.md`，并回填 20-architecture

## 团队事实

- 单人开发 + AI 助手辅助
- 本规则体系的受众：开发者本人与 AI 编程助手

## 接手任务的第一步

1. 读 `AGENTS.md` 与全部 `.qoder/rules/`
2. 动手前先按 30-coding-standards 的最小验证命令确认工程可编译
3. 需求边界不清时，先在 `docs/` 澄清再动代码
