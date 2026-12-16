---
trigger: glob
globs: "*.swift"
---

# 编码规范（Swift / SwiftUI）

## 通用

- 代码标识符（变量、函数、类型、文件名）一律英文；文档与注释一律中文
- 命名清晰具体：`fetchPetState` 优于 `getData`
- 用 `// MARK: - 分区名` 组织代码；私有辅助函数放 `private extension`
- 禁止提交调试代码（`print` 调试、临时断点）与任何密钥、口令、token
- 不写无意义注释；只在"为什么"不明显时（隐藏约束、微妙不变量、特定 bug 的 workaround）才注释
- 禁止引入未在 00-project-overview 登记的第三方依赖

## Swift 并发

- 并发设置以工程为准：Swift 5 语言模式 + `SWIFT_DEFAULT_ACTOR_ISOLATION=MainActor` + `SWIFT_APPROACHABLE_CONCURRENCY=YES`（默认全模块 MainActor 隔离）
- 新代码不得引入并发告警；升级 Swift 6 语言模式须先经确认
- 不阻塞主线程：耗时计算与 IO 放后台（`Task.detached` / `actor`）；共享可变状态用 `actor`
- 需脱离 MainActor 的纯逻辑显式标 `nonisolated`；跨隔离域调用用 `await` 或 `MainActor.run`
- 生命周期：优先 `.task(id:)` 而非 `.onAppear`，异步任务可自动取消

## SwiftUI

- `body` 不超过 50 行，超出就拆成子视图 struct 或 private 计算属性
- 状态管理：`@State` 本地值类型；引用类型模型用 `@Observable`；依赖由 init 注入，少用全局单例
- 列表用 `LazyVStack` / `LazyHStack`，`id` 用稳定标识，避免 `\.self`
- 动画用 `.animation(_:value:)` 显式绑定状态；高频视觉更新用 `TimelineView` 而非 `Timer`
- 可点击的透明容器加 `.contentShape(Rectangle())` 保证命中
- 谨慎使用 `GeometryReader`（吃满空间、影响布局性能）
- 每个视图尽量提供 `#Preview`，并注入 Mock 数据
- 所有界面支持 iPhone 与 iPad 的竖屏与横屏（需求规格已确认），以手机竖屏为基准布局再适配横屏与 iPad；点击热区不小于 44pt，适配安全区
- SpriteKit 只经 `SpriteView` 引入（见 20-architecture）；不得新增 storyboard / GameViewController

## 编辑后验证（必须执行）

2026-12-16 实证可用（Xcode 27.3 / iOS 27.2 模拟器），在仓库根目录执行：

- **编译**：`xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'generic/platform=iOS Simulator' build`
- **单元测试**：`xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests`
- 禁止默认执行含 UI 测试的全量 `test`（会拉起模拟器自动操作、占用用户屏幕）；UI 测试仅在用户明确要求时运行
- 验证一律非交互后台运行；每次编辑核心文件后必须运行对应最小验证命令，失败先定位修复，再继续下一轮编辑
- 模拟器不可用或换机器时，以 `xcodebuild -showdestinations -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet` 实际输出为准
