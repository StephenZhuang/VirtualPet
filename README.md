# 丸子龟（VirtualPet）

移动端虚拟宠物养成 App（iOS 优先）：以乌龟为主角，围绕角色形象与日常动作（打招呼 / 进食 / 洗澡 / 玩耍 / 睡觉）做养成互动，另有成长经营、商店、任务、档案、家园与生蛋传承等系统。

- 平台：仅 iOS（iPhone + iPad，最低 iOS 27.0）
- 技术栈：原生 Swift + SwiftUI（App 生命周期）；宠物舞台逐帧序列动画经 `SpriteView` 嵌入 SpriteKit；音频经 AVFoundation（`AudioController`）；无第三方依赖
- 工程：`VirtualPet/VirtualPet.xcodeproj`，scheme `VirtualPet`（target：`VirtualPet` / `VirtualPetTests` / `VirtualPetUITests`），Bundle ID `com.onsoft.VirtualPet`

## 构建与测试

在仓库根目录执行（需要 Xcode 27+ 与 iOS 模拟器运行时）：

```bash
# 编译（iOS 模拟器）
xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'generic/platform=iOS Simulator' build

# 单元测试
xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests
```

UI 测试默认不运行，仅在明确要求时编写与运行（见 `.qoder/rules/50-testing.md`）。

## 目录结构

| 路径 | 内容 |
|------|------|
| `VirtualPet/VirtualPet/` | App 源码（`App/`、`Domain/`、`Services/`、`Store/`、`Features/`、`Support/`、`Audio/`、`Fonts/`、`Assets.xcassets/`） |
| `VirtualPet/VirtualPetTests/` | 单元测试（144 项） |
| `VirtualPet/VirtualPetUITests/` | UI 测试占位（按约定不运行） |
| `art/` | 正式美术素材（角色形象 / 动作序列帧 / 场景 / 商品）；`vibe_images/` 为 AI 源图存档（不直接进 App） |
| `tools/` | 素材处理脚本（音频合成、抠图、套图切片） |
| `docs/` | 需求规格、架构、数据模型、素材清单、验收清单、隐私政策 |
| `.qoder/rules/` | 项目协作规则（AI 助手与开发者共用） |

## 文档入口

- [AGENTS.md](AGENTS.md)：项目概况与协作规则索引（AI 助手入口）
- 需求规格（唯一需求事实源）：`docs/superpowers/specs/2026-12-16-virtualpet-game-design.md`
- 架构：`docs/architecture.md`；数据模型：`docs/data-model.md`；素材清单：`docs/art-assets.md`
- 人工验收清单：`docs/acceptance-checklist.md`；隐私政策：`docs/privacy-policy.md`
