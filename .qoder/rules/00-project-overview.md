---
trigger: always_on
---

# VirtualPet 项目概览

## 系统定位

VirtualPet 是移动端虚拟宠物养成 App（iOS 优先）。以乌龟为主角，规划有角色形象（chibi 基础形象、男孩、女孩）与日常动作（打招呼 / 进食 / 洗澡 / 玩耍 / 睡觉）等养成互动。

- 具体玩法、数值、交互与范围以需求规格为准（尚未建立，见「事实源约定」）
- 当前阶段：项目立项，仅美术素材（`art/`、`vibe_images/`），尚无代码

## 平台与技术栈约束

- 平台：仅移动端，iOS 优先；不预设 Android 等其他端，扩展平台须先更新本规则
- 技术栈：原生 iOS —— Swift + SwiftUI；不引入第三方跨平台框架（Flutter / React Native / Unity 等）
- 最低系统版本、Xcode / Swift 版本、工程名与 scheme 在脚手架初始化时确定并回填本节及 30-coding-standards
- 同类依赖禁止引入第二套；新增第三方依赖须先经用户确认并登记在此
- 已登记选型：（工程初始化后回填）

## 目录结构

- `art/`：正式美术素材（`concepts/` 角色形象、`actions/` 动作），规范见 40-art-assets
- `vibe_images/`：AI 生成源图存档（只读，不直接进 App）
- `docs/`：需求规格与设计文档；`docs/art-assets.md` 为美术素材清单
- `.qoder/rules/`：AI 协作规则正文

## 事实源约定

- 需求规格（唯一需求事实源）建于 `docs/superpowers/specs/YYYY-MM-DD-<主题>-design.md`（尚未创建，首次立项需求时建立）；需求变更必须先改 spec 并获用户确认（见 10-change-management）
- 素材归档与采用版本以 `docs/art-assets.md` 为准
- 架构与数据模型确定后写入 `docs/` 对应文档，并回填 20-architecture

## 团队事实

- 单人开发 + AI 助手辅助
- 本规则体系的受众：开发者本人与 AI 编程助手

## 接手任务的第一步

1. 读 `AGENTS.md` 与全部 `.qoder/rules/`
2. 确认工程是否存在：不存在则先与用户确认是否进入脚手架初始化；存在则确认实际 scheme / target / 最低系统版本，回填 30-coding-standards 的验证命令
3. 需求边界不清时，先在 `docs/` 澄清再动代码
