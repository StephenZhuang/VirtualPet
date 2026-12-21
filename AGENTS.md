# 丸子龟（VirtualPet，移动端虚拟宠物）

移动端虚拟宠物养成 App（iOS 优先）：以乌龟为主角，围绕角色形象与日常动作（打招呼 / 进食 / 洗澡 / 玩耍 / 睡觉）做养成互动。需求规格已评审通过（唯一需求事实源），M1–M4 代码实现、美术素材与音频素材接入完成，并通过编译与 190 项单元测试；模拟器 / 真机人工验收基本完成（用户 2026-12-18 反馈），验收遗留事项已处理（健康阈值规格措辞校准、商店分区顺序、阶段 / 等级反馈动画、轻交互单测、存档失败提示、文档与 README 补齐、分支清理），代码评审 6 项修复已处理（生蛋需空闲、失败意图进度事件、清档失败提示、商品分类稳定枚举、tick 落盘节流、音频会话配置重试，2026-12-18）。开局领养分幕式开场（相遇 → 取名 → 破壳 → 初见，2026-12-17）；首页忙碌态专属循环动画与活动地点场景切换（21 套动画 + 15 张场景，2026-12-17）；商店商品美术（23 张）、商品详情弹层与购买二次确认（2026-12-17）；离线空闲超 1 小时自动入睡规则（2026-12-18）；新手链提前完成补记归一化（修复提前完成小学课程阻塞新手链，并可自愈已卡住存档，2026-12-21）；日常任务可领取时底部「任务」Tab 红点提醒（2026-12-21，待人工验收）、节奏校准与轻量玩法（属性门槛前置、复读课每日限次、学费与家园费用重定、岗位熟练度星级、今日潮汐、每日委托、周常目标，2026-12-21，待人工验收）、照料轻交互重做与道具专属演出动画（舞台内轻交互层、所选道具美术与道具名胶囊、玩耍上滑引导、触觉反馈、11 套道具专属 4 帧序列（6 种食物 + 5 种新玩具，皮球沿用 `turtle_play`），2026-12-21，待人工验收）。TestFlight 发布：App 记录已建（App ID 6848489327），仅 TestFlight 分发、不上架 App Store（用户 2026-12-18 确认）；构建 1.0 (1) 已上传并提交 Beta 版审核（2026-12-17），构建 1.0 (2) 已上传（2026-12-18，含验收后改动），构建 1.0 (3) 已上传（2026-12-21，含代码评审修复与 12-21 全部改动；待 App Store Connect 提交 Beta 版审核），外部测试公开链接 https://testflight.apple.com/join/tUMvXqAy（审核通过后可加入）。

- 中文名：**丸子龟**（App 显示名 `CFBundleDisplayName`）；工程、scheme、Bundle ID 等技术标识仍为 `VirtualPet`

- 技术栈：原生 iOS —— Swift + SwiftUI；宠物舞台逐帧动画经 `SpriteView` 嵌入 SpriteKit；音频经 AVFoundation（`AudioController`）播放
- 工程：`VirtualPet/VirtualPet.xcodeproj`（scheme `VirtualPet`，最低 iOS 27.0，Xcode 27.3）
- 美术与音频素材：`art/`（正式素材）、`vibe_images/`（AI 生成源图存档）、`VirtualPet/VirtualPet/Audio/`（音效与 BGM），清单见 `docs/art-assets.md`
- 详细背景见 `.qoder/rules/00-project-overview.md`；需求规格见 `docs/superpowers/specs/2026-12-16-virtualpet-game-design.md`；架构与数据模型见 `docs/architecture.md`、`docs/data-model.md`

## AI 协作规则索引

规则正文统一维护在 `.qoder/rules/`，按主题拆分：

| 文件 | 主题 |
|------|------|
| `.qoder/rules/00-project-overview.md` | 项目定位、平台与技术栈约束、工程信息、事实源约定 |
| `.qoder/rules/10-change-management.md` | 文档先行的变更管理流程、提交与分支规范 |
| `.qoder/rules/20-architecture.md` | 技术形态、分层边界、状态与数据原则 |
| `.qoder/rules/30-coding-standards.md` | Swift / SwiftUI 编码规范与编辑后验证 |
| `.qoder/rules/40-art-assets.md` | 美术素材命名、版本归档与入库规范 |
| `.qoder/rules/50-testing.md` | 测试策略与 iOS 平台验证 |

## 交流约定

- 始终用**中文**交流，技术术语可保留英文。
- 用户问方案时**只给方案、不直接实施**；明确说"改/做"后再动代码。
- 结论**实证验证**：先跑命令 / 编译 / 查数据，不臆测。
