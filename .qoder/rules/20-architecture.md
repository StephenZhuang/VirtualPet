---
trigger: always_on
---

# 架构边界与数据原则

> 当前仅有 SwiftUI 脚手架，架构尚未定稿。以下为基线原则，模块划分与具体方案在设计文档确定后回填本文件。

## 技术形态（基线）

- SwiftUI App 生命周期：入口 `VirtualPet/VirtualPet/VirtualPetApp.swift`（`WindowGroup`）→ `ContentView`；不使用 storyboard、UIKit AppDelegate、GameViewController
- 宠物舞台默认用 SwiftUI 视图（`Image` + SwiftUI 动画）；只在出现逐帧序列动画、粒子、物理等需求时，才引入 SpriteKit —— 通过 `SpriteView` 把 `SKScene` 嵌入 SwiftUI（iOS 15+）
- 引入 SpriteKit 后：`SKScene` 只负责渲染状态与回传输入，养成逻辑、数值、时间推进一律留在纯 Swift 层，不写进场景或节点

## 分层原则（基线）

- **领域逻辑**（养成状态、数值、规则、时间推进）：纯 Swift、值类型优先，禁止 import SwiftUI / UIKit，可脱离 UI 独立单测
- **UI 层**（SwiftUI 视图）：只负责展示与交互，不直接改写业务状态，经 ViewModel / Store 的意图入口驱动
- **服务层**（持久化、通知、音频等系统能力）：协议抽象、依赖注入，便于测试注入 Mock
- 依赖方向单向：UI / 服务层 → 领域逻辑；领域逻辑不反向依赖任何外层

## 状态与数据流

- 权威状态单一来源，状态变更走单向流：用户行为 → 意图入口 → 领域逻辑变更 → 视图刷新
- 数据存储方案、是否引入账号 / 云同步 / 联网能力以需求规格为准；未经确认禁止自行引入联网、账号或第三方 SDK
- 数据模型（字段含义、存档结构）变更必须先更新 `docs/` 下的数据结构文档（首次建模时建立），经确认后再动代码
- 涉及持久化时：存档须带版本号，读档失败或损坏要有兜底，禁止静默丢档

## 资源边界

- App 内图片资源统一进 `Assets.xcassets`，命名与 `docs/art-assets.md` 对应；禁止硬编码 `art/`、`vibe_images/` 路径引用
- `art/` 与 `vibe_images/` 是素材库，不直接打包进 App

## 禁止事项

- 不在 SwiftUI `body` 里写复杂业务逻辑
- 不让视图层直接读写持久化 / 文件系统
- 不为"以后可能用到"预留抽象；三行相似代码好过过早抽象
- 不提前为多平台引入抽象层（当前仅 iOS）
