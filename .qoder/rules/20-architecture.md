---
trigger: always_on
---

# 架构边界与数据原则

> 模块划分与 M1 实现细节见 `docs/architecture.md` 与 `docs/data-model.md`；本文件保留架构基线与边界原则。

## 技术形态（基线）

- SwiftUI App 生命周期：入口 `VirtualPet/VirtualPet/VirtualPetApp.swift`（`WindowGroup`）→ `RootView`；不使用 storyboard、UIKit AppDelegate、GameViewController
- 宠物舞台使用 SpriteKit 逐帧序列动画（需求规格 B10-C）：通过 `SpriteView` 把 `SKScene` 嵌入 SwiftUI；换图、关键帧 / 弹簧动画、状态界面等直接用 SwiftUI
- `SKScene` 只负责渲染状态与回传输入，养成逻辑、数值、时间推进一律留在纯 Swift 层，不写进场景或节点

## M1 模块划分（摘要）

- **Domain**（`Domain/`）：纯 Swift `nonisolated` 值类型与 `GameRules` 纯函数（状态模型、商品目录、时间与动作规则），只 import Foundation，禁止 SwiftUI / UIKit
- **Services**（`Services/`）：`GameClock`、`SaveRepository` 协议 + 实现（`SystemClock` / `JSONFileSaveRepository`），依赖注入便于测试替换
- **Store**（`Store/GameStore.swift`）：`@Observable` 唯一权威状态源，意图入口、可用性计算属性、时间推进、生命周期与落盘
- **UI**（`App/`、`Features/`、`Support/`）：SwiftUI 视图只读 `store`、经 `store` 方法改状态；`PetStageScene` 仅做 SpriteKit 渲染，不含养成逻辑
- 依赖方向：UI → Store → Domain / Services；Domain 不依赖任何外层

## 分层原则（基线）

- **领域逻辑**（养成状态、数值、规则、时间推进）：纯 Swift、值类型优先，禁止 import SwiftUI / UIKit，可脱离 UI 独立单测
- **UI 层**（SwiftUI 视图）：只负责展示与交互，不直接改写业务状态，经 ViewModel / Store 的意图入口驱动
- **服务层**（持久化、音频等系统能力）：协议抽象、依赖注入，便于测试注入 Mock
- 依赖方向单向：UI / 服务层 → 领域逻辑；领域逻辑不反向依赖任何外层

## 状态与数据流

- 权威状态单一来源，状态变更走单向流：用户行为 → 意图入口 → 领域逻辑变更 → 视图刷新
- 存储与系统能力：本地 JSON 存档 + 版本号、单机离线；不做账号 / 云同步 / 联网 / 通知（需求规格已确认）；新增其他系统能力仍须先经用户确认
- 数据模型（字段含义、存档结构）变更必须先更新 `docs/data-model.md`，经确认后再动代码
- 涉及持久化时：存档须带版本号，读档失败或损坏要有兜底，禁止静默丢档

## 资源边界

- App 内图片资源统一进 `Assets.xcassets`，命名与 `docs/art-assets.md` 对应；禁止硬编码 `art/`、`vibe_images/` 路径引用
- `art/` 与 `vibe_images/` 是素材库，不直接打包进 App

## 禁止事项

- 不在 SwiftUI `body` 里写复杂业务逻辑
- 不让视图层直接读写持久化 / 文件系统
- 不为"以后可能用到"预留抽象；三行相似代码好过过早抽象
- 不提前为多平台引入抽象层（当前仅 iOS）
