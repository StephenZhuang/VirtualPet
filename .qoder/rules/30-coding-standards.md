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

- Swift 6 严格并发开启，并发告警按错误处理（版本以工程初始化时确定为准）
- UI 更新必须在 MainActor：ViewModel 标注 `@MainActor`，跨线程用 `MainActor.run` / `Task { @MainActor in }`
- 共享可变状态用 `actor`；不碰 MainActor 的纯逻辑标 `nonisolated`
- 绝不阻塞主线程：重计算与 IO 放到后台
- 生命周期：优先 `.task(id:)` 而非 `.onAppear`，异步任务可自动取消

## SwiftUI

- `body` 不超过 50 行，超出就拆成子视图 struct 或 private 计算属性
- 状态管理：`@State` 本地值类型；引用类型模型用 `@Observable`；依赖由 init 注入，少用全局单例
- 列表用 `LazyVStack` / `LazyHStack`，`id` 用稳定标识，避免 `\.self`
- 动画用 `.animation(_:value:)` 显式绑定状态；高频视觉更新用 `TimelineView` 而非 `Timer`
- 可点击的透明容器加 `.contentShape(Rectangle())` 保证命中
- 谨慎使用 `GeometryReader`（吃满空间、影响布局性能）
- 每个视图尽量提供 `#Preview`，并注入 Mock 数据
- 以 iPhone 竖屏优先布局，点击热区不小于 44pt，适配安全区

## 编辑后验证（必须执行）

工程尚未初始化。脚手架建立后，在此回填经实证可用的最小验证命令，示例如下（scheme / destination 以实际工程为准）：

- **编译**：`xcodebuild -project VirtualPet.xcodeproj -scheme VirtualPet -destination 'generic/platform=iOS Simulator' build`
- **单元测试**：`xcodebuild -project VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=<可用模拟器>' test -only-testing:VirtualPetTests`
- 禁止默认执行含 UI 测试的全量 `test`（会拉起模拟器自动操作、占用用户屏幕）；UI 测试仅在用户明确要求时运行
- 验证一律非交互后台运行；每次编辑核心文件后必须运行对应最小验证命令，失败先定位修复，再继续下一轮编辑
