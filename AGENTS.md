# VirtualPet（移动端虚拟宠物）

移动端虚拟宠物养成 App（iOS 优先）：以乌龟为主角，围绕角色形象与日常动作（打招呼 / 进食 / 洗澡 / 玩耍 / 睡觉）做养成互动。当前处于立项阶段，仅含美术素材，代码与需求规格尚未建立。

- 技术栈：原生 iOS —— Swift + SwiftUI（工程初始化后回填最低系统版本与工程信息）
- 美术素材：`art/`（正式素材）、`vibe_images/`（AI 生成源图存档），清单见 `docs/art-assets.md`
- 详细背景见 `.qoder/rules/00-project-overview.md`；需求规格建于 `docs/superpowers/specs/`（待建）

## AI 协作规则索引

规则正文统一维护在 `.qoder/rules/`，按主题拆分：

| 文件 | 主题 |
|------|------|
| `.qoder/rules/00-project-overview.md` | 项目定位、平台与技术栈约束、事实源约定 |
| `.qoder/rules/10-change-management.md` | 文档先行的变更管理流程、提交与分支规范 |
| `.qoder/rules/20-architecture.md` | 分层边界、状态与数据原则 |
| `.qoder/rules/30-coding-standards.md` | Swift / SwiftUI 编码规范与编辑后验证 |
| `.qoder/rules/40-art-assets.md` | 美术素材命名、版本归档与入库规范 |
| `.qoder/rules/50-testing.md` | 测试策略与 iOS 平台验证 |

## 交流约定

- 始终用**中文**交流，技术术语可保留英文。
- 用户问方案时**只给方案、不直接实施**；明确说"改/做"后再动代码。
- 结论**实证验证**：先跑命令 / 编译 / 查数据，不臆测。
