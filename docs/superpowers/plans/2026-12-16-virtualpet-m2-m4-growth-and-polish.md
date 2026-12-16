# VirtualPet M2–M4 实现计划（成长经营 / 长线系统 / 打磨）

> 需求事实源：`docs/superpowers/specs/2026-12-16-virtualpet-game-design.md`
> 数据事实源：`docs/data-model.md`（M2/M3 字段、规则、目录已先行扩展）
> 架构事实源：`docs/architecture.md`（实现完成后回写）

## 目标

按需求规格完成 M2（成长经营）、M3（长线系统与家园）、M4（打磨：设置 / 音频 / 重置 / 细节）全部代码与资源接入，编译与单元测试通过，供用户统一人工验收（模拟器 / 真机、美术与音频观感）。

## 技术约束

- 纯原生 Swift + SwiftUI + SpriteKit，无第三方依赖（音频用 AVFoundation，系统框架）
- 分层：Domain（纯 Swift，只 import Foundation）← Store（@Observable 唯一状态源）← UI；Services 协议注入
- 存档 `schemaVersion = 1` 不变，新字段全部 decodeIfPresent 默认补齐
- 不 push、不建 PR；每个功能一个提交

## 验证命令

```bash
# 编译
xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'generic/platform=iOS Simulator' build
# 单元测试（不跑 UI 测试）
xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests
```

## 文件结构（新增 / 修改）

```
VirtualPet/VirtualPet/
  Domain/
    GameState.swift            [改] 新字段 + 编解码默认
    GameStateModels.swift      [新] PetAttributes / EducationLevel / DailyState / OnboardingState / GameCounters / GrowthStage / CodexState / MemoirEntry / LineageRecord
    ItemCatalog.swift          [改] ItemKind.medicine、感冒药、宠物医院服务常量
    JobCatalog.swift           [新]
    CourseCatalog.swift        [新]
    LeagueCatalog.swift        [新]
    AdventureCatalog.swift     [新] 含纪念品
    HomeCatalog.swift          [新]
    TaskCatalog.swift          [新] 日常任务 + 新手链步骤
    AchievementCatalog.swift   [新] 成就 + 称号 + CodexSection
    RandomSource.swift         [新] 协议 + SystemRandomSource + SeededRandomSource
    GameEvents.swift           [新] GameEvent / GameEventLog / toastText
    GameRules+Progress.swift   [新] evaluateProgress / refreshDaily / 成就称号图鉴 / 回忆录 / 生蛋
    GameRules+Time.swift       [改] 事件驱动分段、健康生病、家园加成、活动结算
    GameRules+Actions.swift    [改] 动作追加计数/图鉴/新手链/回忆录；吃药/医院/求助
    GameRules+Activities.swift [新] 打工 / 学习 / 联赛 / 冒险 / 家园 / 任务
  Services/
    SaveRepository.swift       [改] clear()
    SettingsRepository.swift   [新] GameSettings + UserDefaults 实现
  Store/
    GameStore.swift            [改] 新意图、toasts、事件、重置
    SettingsStore.swift        [新]
    AudioController.swift      [新] 实际位于 Features/Settings 或 Store，按实现定
  Features/
    RootView.swift             [改] 5 Tab + Toast 浮层 + 设置入口
    Pet/PetHomeView.swift      [改] 阶段/称号/家园/健康/状态气泡/活动倒计时/生病横幅
    Pet/StatsView.swift        [新] 四维条 + 健康
    Growth/GrowthView.swift    [新] 属性 + 打工/学习/赛事/冒险
    Tasks/TasksView.swift      [新] 日常任务 + 新手链
    Shop/ShopView.swift        [改] 药品 + 服务 + 背包药品使用
    Archive/ArchiveView.swift  [新] 图鉴/称号/成就/回忆录/世代 + 生蛋
    Archive/GenerationNamingView.swift [新]
    Settings/SettingsView.swift [新] 音效/BGM/重置/关于
    Pet/HomeUpgradeSheet.swift [新]
  Audio/                       [新] 12 个短音效 + 1 首 BGM（脚本合成）
  Assets.xcassets/             [改] home_lv2_leaves / home_lv3_shells / home_lv4_coral / home_lv5_palace
VirtualPet/VirtualPetTests/    [改/新] 更新 M1 测试签名，新增 M2/M3 规则与目录测试
art/scenes/                    [新] home_lv2_v1.png … home_lv5_v1.png
docs/art-assets.md             [改] 场景图 v2–v5 与音频清单
docs/architecture.md           [改] M2–M4 模块与数据流
AGENTS.md / .qoder/rules/00 / 20  [改] 状态与模块摘要回填
```

## 任务清单

### 阶段 0：文档先行
- [x] 更新 `docs/data-model.md`（M2–M3 字段、规则、目录、资源名）
- [x] 本计划文档

### 阶段 1：Domain 扩展（M2 + M3）
- [x] `GameStateModels.swift` + `GameState.swift` 新字段与解码默认
- [x] 目录：ItemCatalog（药品）、JobCatalog、CourseCatalog、LeagueCatalog、AdventureCatalog、HomeCatalog、TaskCatalog、AchievementCatalog（含称号、CodexSection）
- [x] `RandomSource`、`GameEvents`
- [x] `GameRules+Progress`（evaluateProgress / refreshDaily / 回忆录 / 建档 / 生蛋）
- [x] `GameRules+Time`（事件驱动分段、健康、家园加成、活动完成结算）
- [x] `GameRules+Actions`（M2 追加 + 吃药 / 医院 / 求助）
- [x] `GameRules+Activities`（打工 / 学习 / 联赛 / 冒险 / 家园 / 任务）
- [x] `SaveRepository.clear()`、`GameStore` 扩展（toasts、事件、新意图、resetSave）
- [x] 更新 M1 测试签名；新增 M2/M3 单元测试；编译 + 单测通过

### 阶段 2：M2 UI
- [x] RootView 5 Tab（宠物/成长/商店/任务/档案）+ Toast 浮层
- [x] PetHomeView：阶段/称号/成长条/家园徽章 + 家园升级面板、健康显示、低值气泡、生病横幅（吃药/医院/求助）、活动进行中倒计时、动作栏禁用态
- [x] StatsView：四维条（健康色分段）+ 健康心形 + 生病标记
- [x] GrowthView：属性卡 + 打工 8 / 学习 9 / 赛事 3 / 冒险 4，进行中活动置顶 + 倒计时
- [x] TasksView：日常 3 项 + 新手链 6 步 + 领取
- [x] ShopView：药品区、服务区（宠物医院）、背包药品使用

### 阶段 3：M3 UI + 素材
- [x] ArchiveView：图鉴（4 分区）/ 称号（装备/卸下）/ 成就 / 回忆录 / 世代（传承记录 + 生蛋入口）
- [x] 生蛋流程：确认（保留 / 重置说明）→ 新名字（必填、≠ 上一代）→ 破壳动画 → `breedNextGeneration`
- [x] 家园 Lv2–Lv5 场景图生成（ImageGen，去水印）→ `vibe_images/` 留原名 → `art/scenes/home_lv<n>_v1.png` → `Assets.xcassets` imageset → `docs/art-assets.md`
- [x] PetHomeView 舞台背景按 homeLevel 切图并回退 Lv1

### 阶段 4：M4 打磨
- [x] `SettingsRepository` / `SettingsStore`（音效、BGM 开关持久化）
- [x] 音频资源：脚本合成 12 个 `sfx_*.m4a` + `bgm_main.m4a` → 打包进 App → 登记 `docs/art-assets.md`
- [x] `AudioController`（AVAudioPlayer 播放，`.ambient` 会话，BGM 循环）
- [x] 设置页：开关、重置存档二次确认、关于
- [x] 事件 → toast / 音效映射；按钮/关键操作音效
- [x] 细节：preview、无障碍标签、iPad 自适应检查

### 阶段 5：收尾
- [x] 回写 `docs/architecture.md`、`.qoder/rules/20-architecture.md` 摘要、`AGENTS.md` / `00-project-overview.md` 阶段状态
- [x] 全量编译 + 单元测试；规格逐条对照自检；整理人工验收清单交给用户（`docs/acceptance-checklist.md`）
