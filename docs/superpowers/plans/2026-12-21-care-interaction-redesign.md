# 照料轻交互重做与道具专属演出动画 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 把喂食 / 洗澡 / 玩耍轻交互从整屏暗色遮罩重做为嵌在宠物舞台内、围绕乌龟呈现的轻交互层（使用所选道具商品美术图 + 道具名胶囊 + 玩耍上滑引导 + 触觉反馈），并新增 11 套道具专属 4 帧演出序列（44 帧），使喂什么食物播什么吃动画、玩什么玩具播什么玩耍动画（素材缺失回退通用序列）。

**Architecture:** 纯逻辑留在 `Domain/CareInteractionRules.swift`（按舞台边长比例的阈值、命中、泡泡进度）与 `StageAction.animationPrefix(hasFrames:)`（前缀映射 + 可注入的资源存在性检查）；`CareInteractionOverlay` 改为挂在 `PetHomeView.stage(_:)` 渐隐遮罩之后的舞台内 `.overlay`，子视图 `FeedStageInteractionView` / `BathStageInteractionView` / `PlayStageInteractionView` 各自处理手势、进度与成功过渡；`PetHomeView` 传 `hasAllFrames` 解析演出前缀，`.sensoryFeedback` 在成功判定瞬间触发轻触感。素材走「ImageGen 编辑基准 2×2 套图 → 用户看图确认 → 抠透明底 → 切片 → 归档 `art/actions/` → 导入 `Assets.xcassets` → 登记 `docs/art-assets.md`」管线。

**Tech Stack:** Swift 5 / SwiftUI / SpriteKit / XCTest（iOS 27.0+，无第三方依赖）；Python 3 + PIL（`tools/cutout_background.py`、`tools/slice_action_sheet.py`）；ImageGen 素材编辑。

---

## 背景与事实源

- 设计文档（已与用户确认）：`docs/superpowers/specs/2026-12-21-care-interaction-redesign-design.md`
- 需求主规格（唯一需求事实源）：`docs/superpowers/specs/2026-12-16-virtualpet-game-design.md`（Task 1 先行回写 §4.6 / §8.3 / §10 / §12 / §13）
- 架构：`docs/architecture.md`；素材：`.qoder/rules/40-art-assets.md`、`docs/art-assets.md`；验收：`docs/acceptance-checklist.md`
- 项目规则：`.qoder/rules/10-change-management.md`（文档先行、Conventional Commits、不 push）、`30-coding-standards.md`、`40-art-assets.md`、`50-testing.md`

## 全局约束

- 每个任务完成即提交一次 commit（Conventional Commits，中文描述，逐条对照实际改动）；**不 push、不建 PR**
- 编译验证：`xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'generic/platform=iOS Simulator' build 2>&1 | tail -n 25`
- 单测验证（后台运行，约 1–2 分钟；仅单元测试，不跑 UI 测试）：`xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests 2>&1 | tail -n 40`
- 不改存档结构、`GameState`、数值规则、`ItemCatalog`、`ItemPickerSheet`、音频；`GameStore` 意图签名不变
- **素材任务（Task 5–7）由主控直接执行**（含 ImageGen 调用与 AskUserQuestion 看图确认门禁），不派给子代理；用户未确认前不得写入 `art/` 与 `Assets.xcassets/`
- `vibe_images/` / `art/` 已有文件只读，不移动、不改名、不覆盖；新文件按命名规范另存
- Edit 工具回显中文若出现异常字符，先 `sed -n '<行号>p' <文件>` 核对实际内容，不要重做编辑

---

## 素材生产模板（Task 5–7 共用）

**道具替换套图模板**（ImageGen：`size`: `1024x1024`，`images`: [基准 2×2 套图路径]）：

基准套图（只读，`vibe_images/` 下已归档）：
- 进食基准：`vibe_images/turtle_action_eat_sheet_1797419571542_506bb2c3.png`（小龟双爪抱草莓吃的 2×2 四格）
- 玩耍基准：`vibe_images/turtle_action_play_sheet_1797419625011_38c41126.png`（小龟玩皮球的 2×2 四格）

```
参考第一张 2×2 四宫格序列帧套图，完全保持相同的 2 行 2 列等大无缝布局（无边框无分隔线）、同一只 Q 版 3D 黏土玩具质感的绿色小龟角色造型、画风、机位、每格大小与站位（每格居中、身高约占每格高度 75%–80%）、柔和暖光与纯色暖奶油底。只把原来的道具替换为：{道具描述}，四格动作相应改为：{四帧动作描述}。四格背景必须保持完全一致的平坦纯色暖奶油底（无脚底阴影、无渐变、无地面）；画面中不要出现任何文字、字母、标志、水印。
```

**去水印模板**（`Read` 发现「AI 生成」水印时调用；ImageGen：`size`: `1024x1024`，`images`: [<带水印图路径>]）：

```
只移除画面右下角的水印文字，画面其它所有内容、构图、颜色、光照完全保持不变，不要添加任何新元素。
```

编辑后 `Read` 复核；仍有残留或效果变差则整张重新生成。

**抠图管线注意事项**（`docs/art-assets.md` 管线实测经验）：
- 抠图容差默认 48：`python3 tools/cutout_background.py <源图> <输出> [容差]`；若浅色高光道具（白盘子、浅色帆等）被抠穿，先用 ImageGen 编辑把道具提亮偏白，再用容差 24：`python3 tools/cutout_background.py <源图> <输出> 24`
- 若套图有脚底阴影 / 背景不匀（顶部两角色差明显），先做一次「去脚底阴影、统一为平坦纯色暖奶油底」的 ImageGen 编辑再抠图
- 透明底上若有被角色围住的奶油底口袋（双臂与身体之间等）：只按连通域清除（以 padded bbox 内首个候选像素为种子，连通域外溢 bbox > 6px 就跳过），**禁止按颜色全局删**（会抠掉眼白 / 脚趾）
- 切片顺序固定：整张套图先抠图 → `python3 tools/slice_action_sheet.py <已抠透明底套图> <输出目录> <主题名>` → 输出 `turtle_<主题>_v1_01..04.png`（1024×1024 RGBA）
- 四帧 alpha bbox 最大差 > 150 不一定是问题（姿势差异），以深浅底合成预览确认角色比例与位置一致为准

**源图归档命名**（`vibe_images/` 只增不减，弃用候选也提交）：

```bash
TS=$(python3 -c 'import time,secrets; print(f"{int(time.time()*1000)}_{secrets.token_hex(4)}")')
cp "<ImageGen 返回的最终源图路径>" "vibe_images/turtle_action_<主题>_sheet_${TS}.png"
ls -1 vibe_images/turtle_action_<主题>_sheet_*
```

记下实际文件名（确认后登记进 `docs/art-assets.md`）。

**11 个新主题与描述**（主题 = `eat_<食物id>` / `play_<玩具id>`，imageset 前缀 `turtle_<主题>`）：

| 主题 | 动作 | 道具描述（{道具描述}） | 四帧动作描述（{四帧动作描述}） |
|------|------|------------------------|--------------------------------|
| `eat_seaweed_seed` | 进食 | 一小把圆润饱满的深绿色海草种子（颗粒状，表面有光泽） | 第 1 格：小龟双爪捧着一小把深绿海草种子举在胸前、好奇地看着；第 2 格：低头凑近、张嘴啄食爪心里的种子；第 3 格：开心咀嚼、眯眼笑，腮帮鼓起；第 4 格：爪心还剩几粒种子、满足地微晃准备再吃 |
| `eat_small_shrimp` | 进食 | 一只粉橙色弯弯的小虾米（带小尾巴与触须） | 第 1 格：小龟双爪捏着一只粉橙小虾米举在眼前、眼睛发亮；第 2 格：把虾米凑到嘴边张嘴咬住；第 3 格：嚼着虾米、眯眼露出满足笑容；第 4 格：举着剩下半只虾米原地小晃、准备吃光 |
| `eat_seaweed` | 进食 | 一簇新鲜翠绿的条状海草叶（几片柔软弯曲的绿叶，带小水珠） | 第 1 格：小龟双爪捧着一簇翠绿海草举在胸前、眼睛发亮看着它；第 2 格：低头把海草凑到嘴边张嘴咬下一口；第 3 格：鼓着腮帮开心咀嚼海草、眯眼笑；第 4 格：爪里还握着半簇海草、满足地微微晃动准备再吃一口 |
| `eat_turtle_food` | 进食 | 几粒棕色圆粒龟粮（小颗粒堆在爪心） | 第 1 格：小龟双爪捧着一把棕色圆粒龟粮、低头看着爪心；第 2 格：凑到嘴边一口吃进几粒；第 3 格：鼓着腮帮大力咀嚼、眯眼笑；第 4 格：爪心还剩几粒龟粮、满足地舔舔嘴准备吃完 |
| `eat_fruit_platter` | 进食 | 一只浅色小圆盘，盛着切块水果（草莓块、蓝莓、苹果片，色彩缤纷） | 第 1 格：小龟双爪端着一小盘缤纷水果拼盘、眼睛发亮；第 2 格：腾出一只爪捏起一块水果送进嘴里；第 3 格：开心咀嚼水果、眯眼笑；第 4 格：端着剩下的水果拼盘满足地微晃、准备再拿一块 |
| `eat_seafood_feast` | 进食 | 一只浅色小盘盛着丰盛海鲜（小鱼、虾、贝肉，点缀热气） | 第 1 格：小龟双爪端着一盘丰盛海鲜大餐、兴奋地睁大眼睛；第 2 格：低头张嘴咬一大口海鲜；第 3 格：鼓着腮帮大口咀嚼、眯眼笑；第 4 格：双爪捧着微微晃动的盘子、满足地舔舔嘴准备继续吃 |
| `play_frisbee` | 玩耍 | 一只橙红色飞盘（扁平圆形，带浅色边缘） | 第 1 格：小龟双爪握着一只橙红色飞盘准备抛出；第 2 格：身体前倾、把飞盘向前甩出；第 3 格：抬头看着飞盘飞回、双爪张开准备接住；第 4 格：双爪稳稳接住飞盘、开心笑起来准备再抛 |
| `play_blocks` | 玩耍 | 几块彩色木质积木（红、黄、蓝、绿小方块） | 第 1 格：小龟双爪各拿着一块彩色积木蹲坐着；第 2 格：认真地把积木一块块往上叠高；第 3 格：叠好的小积木塔轻轻晃动、小龟拍爪欢呼；第 4 格：扶着积木塔开心地笑、准备再搭一座 |
| `play_puzzle` | 玩耍 | 一块蓝黄色拼图块（带凸起和凹槽的拼图片） | 第 1 格：小龟双爪拿着一块蓝黄色拼图块仔细端详；第 2 格：低头把拼图块对准缺口拼接；第 3 格：拼图块严丝合缝拼好、小龟眼睛发亮；第 4 格：双爪轻拍拼好的拼图、开心笑起来准备下一块 |
| `play_rc_sailboat` | 玩耍 | 一艘红白相间的小帆船（带白色三角帆与木质船身） | 第 1 格：小龟双爪扶着一艘红白小帆船把它放进前方；第 2 格：推着小帆船向前滑行、身体前倾；第 3 格：看着帆船前行、举爪开心挥手；第 4 格：把帆船拉回身边、笑着准备再推一次 |
| `play_rc_submarine` | 玩耍 | 一艘黄色小潜水艇（圆润艇身带舷窗与小螺旋桨） | 第 1 格：小龟双爪捧着一艘黄色小潜水艇、眼睛发亮；第 2 格：把小潜水艇放到前方缓缓推出；第 3 格：看着潜水艇左右轻轻转动、拍爪欢呼；第 4 格：把潜水艇收回来、笑着准备再玩一次 |

---

### Task 1: 文档先行（主规格 / 架构 / 素材规则登记）

**Files:**
- Modify: `docs/superpowers/specs/2026-12-16-virtualpet-game-design.md`（§4.6 轻交互细节、§8.3 第 2 条、§10 基础序列 / 新增道具专属演出序列 / 其他、§12 变更记录、§13 第 5 条与新增第 15 条）
- Modify: `docs/architecture.md`（§2.6、§3 表 Domain / UI 相关行、§4 渲染）
- Modify: `.qoder/rules/40-art-assets.md`（主题登记）

- [ ] **Step 1: 主规格 §4.6 轻交互细节替换**

把 `docs/superpowers/specs/2026-12-16-virtualpet-game-design.md` 中以下整段（从 `**轻交互细节（B7-B` 到 `（跳转商店 Tab）` 一行）替换为：

```markdown
**轻交互细节（B7-B，喂食 / 洗澡 / 玩耍三项都做；2026-12-21 重做，详见 `docs/superpowers/specs/2026-12-21-care-interaction-redesign-design.md`）**
- 呈现：轻交互层嵌在宠物舞台方形区域内（舞台渐隐遮罩之后），按舞台边长比例围绕乌龟定位，不压暗舞台与全屏；取消按钮在舞台右上角；舞台左上角显示所选道具名胶囊；轻交互期间动作栏锁定，生病提示条与低值气泡隐藏
- 交互元素使用当前所选道具：食物 / 清洁用品 / 玩具元素为透明底商品美术图 `item_<id>`，不再使用固定系统符号；道具名在左上角小标签显示
- 喂食：按住食物拖到乌龟嘴边目标圈（虚线圆环 + 半透明高亮 + 脉动），松手时食物中心距目标点 ≤ 0.13 × 舞台边长即成功，否则弹回起点；短标签「拖到嘴边」
- 洗澡：6 颗泡泡分布在乌龟头部与身体周围，所选清洁用品图置于舞台底部中央作为工具；在舞台任意位置按住滑动擦泡泡，累计滑动距离达 0.58 × 舞台边长即成功（泡泡按进度依次擦破：第 i 颗在进度 ≥ i/6 时消失）；短标签「滑动擦泡泡」
- 玩耍：按住舞台底部中央的玩具上滑（−dy > 0.27 × 舞台边长）松手即成功，玩具沿弧线飞向乌龟头顶上方的目标标记后结算，否则弹回；有虚线目标标记、向上虚线轨迹、上滑手势提示与短标签「上滑抛出」
- 成功判定通过瞬间触发一次轻触感；减弱动态效果时关闭脉动、循环手势提示与吸入 / 飞行过渡（静态箭头与短标签保留）
- 每次轻交互约 2–3 秒，单手可完成、无失败判定；阈值与泡泡进度按舞台边长比例换算（可测纯函数），适配各设备与成长阶段缩放
- 流程：点动作 → 选择道具（如需要）→ 进入轻交互（约 2–3 秒，含手势成功后的对应道具动作序列演出）→ 手势成功完成即扣道具、加数值与成长值、写入存档 → 演出结束回到待机
- 取消 / 中途退出不消耗道具、不结算；手势成功判定通过、进入成功过渡后取消按钮禁用
- 演出 / 轻交互期间动作栏锁定，防连点
- 条件不满足（如饱食 ≥ 95）时对应按钮置灰禁用
- 喂食 / 洗澡 / 玩耍点击后弹出道具选择面板，列出对应库存道具（名称、效果、余量）；库存为空时面板显示「去商店」按钮（跳转商店 Tab）
```

- [ ] **Step 2: 主规格 §8.3 第 2 条替换**

原文：

```markdown
2. **照料动作（带道具 + 轻交互）**：点动作 → 道具选择面板 → 选道具 → 轻交互（拖动喂食 / 滑动擦泡泡 / 上滑抛球，整体约 2–3 秒含动作序列）→ 手势成功 → 扣库存、加数值与成长值、写入存档 → 演出结束（动作栏锁定）→ 浮动反馈 → 回待机；取消不消耗
```

替换为：

```markdown
2. **照料动作（带道具 + 轻交互）**：点动作 → 道具选择面板 → 选道具 → 舞台内轻交互（拖食物到嘴边 / 滑动擦泡泡 / 上滑抛出玩具，整体约 2–3 秒含动作序列）→ 手势成功 → 扣库存、加数值与成长值、写入存档 → 播放所选道具专属演出动画 → 演出结束（动作栏锁定）→ 浮动反馈 → 回待机；取消不消耗
```

- [ ] **Step 3: 主规格 §10 基础逐帧序列表两行 + 新增道具专属演出序列小节 + 「其他」轻交互元素条目**

表格行替换：

原文 `| 进食 | 单次 | 喂食轻交互完成后播放 |` 替换为 `| 进食 | 单次 | 喂食轻交互完成后播放所选食物专属序列；缺失回退通用 `turtle_eat`（原草莓序列，不再用于正常喂食） |`

原文 `| 玩耍 | 单次 | 玩耍轻交互完成后播放 |` 替换为 `| 玩耍 | 单次 | 玩耍轻交互完成后播放所选玩具专属序列（皮球沿用 `turtle_play`）；缺失回退 `turtle_play` |`

在 `**家园场景图（5 张）**` 标题之前插入新小节：

```markdown
**道具专属演出序列（11 套，每套 4 帧，2026-12-21 新增）**

- 喂食完成播放所选食物的专属进食序列；玩耍完成播放所选玩具的专属玩耍序列（皮球沿用现有 `turtle_play`）；`turtle_eat` 仅作缺失兜底，不再用于正常喂食
- 每套 4 帧 1024×1024 RGBA 透明底；以现有 `turtle_eat` / `turtle_play` 2×2 套图为基准用 ImageGen 编辑替换道具（保持角色造型、画风、机位与四格布局一致，去水印）→ 抠透明底 → 切片放大 → 归档 `art/actions/turtle_<主题>_v1_01..04.png` → 导入 `Assets.xcassets`（imageset `turtle_<主题>_01..04`，前缀 + `_01..04`）→ 登记 `docs/art-assets.md`；采用前经用户看图确认
- 映射与兜底：4 帧专属 imageset 齐全时使用专属前缀，否则回退 `turtle_eat` / `turtle_play`，不空白不报错；演出时长 4 帧 × 0.3 秒 = 1.2 秒

| 道具 | 动作 | 动画前缀（imageset = 前缀 + `_01..04`） | 素材 |
|------|------|------------------------------------------|------|
| 海草种子 `seaweed_seed` | 进食 | `turtle_eat_seaweed_seed` | 新增 |
| 小虾米 `small_shrimp` | 进食 | `turtle_eat_small_shrimp` | 新增 |
| 海草 `seaweed` | 进食 | `turtle_eat_seaweed` | 新增 |
| 龟粮 `turtle_food` | 进食 | `turtle_eat_turtle_food` | 新增 |
| 水果拼盘 `fruit_platter` | 进食 | `turtle_eat_fruit_platter` | 新增 |
| 海鲜大餐 `seafood_feast` | 进食 | `turtle_eat_seafood_feast` | 新增 |
| 皮球 `ball` | 玩耍 | `turtle_play`（沿用现有 v1） | 现有 |
| 飞盘 `frisbee` | 玩耍 | `turtle_play_frisbee` | 新增 |
| 积木 `blocks` | 玩耍 | `turtle_play_blocks` | 新增 |
| 拼图 `puzzle` | 玩耍 | `turtle_play_puzzle` | 新增 |
| 遥控帆船 `rc_sailboat` | 玩耍 | `turtle_play_rc_sailboat` | 新增 |
| 遥控潜水艇 `rc_submarine` | 玩耍 | `turtle_play_rc_submarine` | 新增 |

```

「其他」清单中原文：

```markdown
- 轻交互操作元素（食品、泡泡、球）：可用系统符号或轻量图形呈现，不强制新增专用插画
```

替换为：

```markdown
- 轻交互操作元素（2026-12-21 起）：食物 / 清洁用品 / 玩具使用所选道具的商品美术图（透明底 `item_<id>`）；泡泡、目标圈、轨迹与手势提示由 SwiftUI 程序绘制，不新增专用插画
```

- [ ] **Step 4: 主规格 §12 变更记录 + §13 验收标准**

§12 在 `- 2026-12-21 变更：节奏校准与轻量玩法——…` 这一行之后追加一行：

```markdown
- 2026-12-21 变更：照料轻交互重做与道具专属演出动画——喂食 / 洗澡 / 玩耍轻交互改为舞台内轻交互层（不再整屏暗色遮罩，按舞台边长比例围绕乌龟定位，交互元素改用所选道具商品美术图并显示道具名胶囊，玩耍增加目标标记 / 虚线轨迹 / 上滑手势提示与「上滑抛出」短标签，成功判定瞬间触觉反馈，减弱动态效果降级；取消按钮移至舞台右上角、成功过渡中禁用；轻交互期间隐藏生病提示条，见 4.6、8.3）；喂食 / 玩耍演出改为所选道具专属 4 帧序列（6 种食物 + 5 种新玩具，皮球沿用 `turtle_play`；缺失回退通用 `turtle_eat` / `turtle_play`，见 10）；不改存档、数值与规则（规格 `docs/superpowers/specs/2026-12-21-care-interaction-redesign-design.md`）
```

§13 第 5 条原文替换为：

```markdown
5. **表现与素材**：6 套基础逐帧序列 + 21 套活动忙碌循环序列 + 11 套道具专属演出序列（每套 4 帧、无「AI 生成」水印）在 SpriteKit 舞台按规则播放（喂食 / 玩耍按所选道具映射专属前缀，缺帧回退通用 `turtle_eat` / `turtle_play` 不空白）；5 张家园场景图按等级切换、15 张活动地点场景图按进行中活动切换；领养场景图与宠物蛋三态素材、四幕式开场与破壳演出（含破壳音效）符合 4.1 / 10；B7 三项轻交互可完成且可取消，符合 4.6 / 15；音频与设置开关符合第 9 节
```

§13 在第 14 条之后追加第 15 条：

```markdown
15. **照料轻交互重做与道具专属演出（2026-12-21）**：喂食 / 洗澡 / 玩耍轻交互在舞台内围绕乌龟呈现（不压暗全屏，取消在舞台右上角，iPad / 横屏贴合乌龟），交互元素为所选道具的商品美术图并显示道具名胶囊；玩耍有目标标记、向上轨迹、手势提示与「上滑抛出」短标签；未达阈值回弹、取消不消耗、成功判定后取消禁用；成功瞬间触发一次轻触感，减弱动态效果时提示动画与过渡静止 / 简化；喂食完成播放所选食物专属进食序列，玩耍完成播放所选玩具专属玩耍序列（皮球沿用 `turtle_play`），缺失回退通用序列不空白（见 `docs/superpowers/specs/2026-12-21-care-interaction-redesign-design.md`）
```

- [ ] **Step 5: `docs/architecture.md` 描述同步**

（a）§2.6 `PetHomeView` 条目：在 `rewards: [FloatingReward]`（…）之后、`；\`verticalSizeClass == .compact\` 时内容列改为可滚动` 之前补 `、\`interactionSuccessTrigger\`（轻交互成功判定触觉计数，\`.sensoryFeedback(.impact(weight: .light), trigger:)\`）`。

（b）§2.6 `CareInteractionOverlay` 条目整条替换为：

```markdown
- `CareInteractionOverlay`（2026-12-21 重做为舞台内轻交互层，挂在 `stage(_:)` 渐隐遮罩之后的 `.overlay`，接收完整 `CareInteractionRequest` + `stageScale`）：喂食拖动食物到嘴边目标圈 / 洗澡滑动擦泡泡 / 玩耍上滑抛出；交互元素为所选道具商品美术图 `item_<id>` 与道具名胶囊，按舞台边长比例围绕乌龟定位（宠物方格 `p = 0.55 × S × stageScale`、中心 `(0.5S, 0.68S)`，坐标原点左上、y 向下）；成功判定通过瞬间 `onSuccessGesture` 触发轻触感并禁用取消；成功（`onSuccess`）时由 `PetHomeView.complete(_:)` 调用 `store.feed/bath/play`；取消（`onCancel`）只关闭轻交互层，不调用 store、不消耗道具、不加数值。
```

（c）§3 表 `Domain/CareInteractionRules.swift` 行替换为：

```markdown
| `Domain/CareInteractionRules.swift` | 轻交互按舞台边长比例的阈值与判定：喂食命中（距嘴边目标点 ≤ 0.13 × 舞台边长）、洗澡（需累计滑动 0.58 × 舞台边长、`accumulatedBathDistance`、泡泡进度 `poppedBubbleCount` 按 i/6 擦破）、玩耍（上滑 −dy > 0.27 × 舞台边长），供 `CareInteractionOverlay` 与单测共用 |
```

（d）§3 表 `Features/Pet/PetHomeView.swift` 行：将 `、道具面板与轻交互调度、演出锁定；` 替换为 `、道具面板、舞台内轻交互调度（成功判定触觉 \`sensoryFeedback\`、轻交互期间隐藏生病浮层条、\`complete(_:)\` 按所选道具触发 \`.eat(itemID:)\` / \`.play(itemID:)\`、传 \`hasAllFrames\` 做演出前缀映射）、演出锁定；`。

（e）§3 表 `Features/Pet/PetStageScene.swift` 行：将 `` `StageAction`（`hello` / `eat` / `bath` / `play`） `` 替换为 `` `StageAction`（`hello` / `eat(itemID:)` / `bath` / `play(itemID:)`，`animationPrefix(hasFrames:)` 映射专属前缀与缺失兜底） ``；将 `帧动画播放（\`actionToken\` 守卫、4 帧 / 套）` 替换为 `帧动画播放（\`actionToken\` 守卫、4 帧 / 套；\`playOnce(_:prefix:completion:)\` 由调用方传入已解析前缀）`。

（f）§3 表 `Features/Pet/PetStageView.swift` 行末尾追加 `；\`actionPrefix\`（\`(StageAction) -> String\`，默认全视为齐全，\`PetHomeView\` 传入 \`hasAllFrames\` 判定）`。

（g）§3 表 `Features/Pet/CareInteractionOverlay.swift` 行整行替换为：

```markdown
| `Features/Pet/CareInteractionOverlay.swift` | 舞台内轻交互层（`CareInteractionRequest` + `stageScale`）：喂食（拖食物到嘴边目标圈，短标签「拖到嘴边」）、洗澡（滑动擦 6 颗泡泡，短标签「滑动擦泡泡」）、玩耍（上滑抛玩具，目标标记 + 虚线轨迹 + 手势提示 + 短标签「上滑抛出」）；道具名胶囊与取消按钮（`GameSecondaryButtonStyle`）；元素用商品美术图 `item_<id>`；进度与成功判定统一走 `CareInteractionRules`；仅回调 `onSuccessGesture` / `onSuccess` / `onCancel` |
```

（h）§4 渲染「单次动作（`StageAction`）」条目替换为：

```markdown
- 单次动作（`StageAction`）：`hello` / `bath` 固定前缀 `turtle_hello` / `turtle_bath`（不参与兜底）；`eat(itemID:)` → `turtle_eat_<itemID>`、`play(itemID:)` → `turtle_play`（`ball`）或 `turtle_play_<itemID>`，专属 4 帧 imageset 不齐全（`hasFrames` 注入，由 `PetHomeView.hasAllFrames` 提供）时回退 `turtle_eat` / `turtle_play`；每帧时长 `hello` 0.35s，其余 0.30s。SpriteKit 场景不感知资源存在性，`playOnce(_:prefix:completion:)` 接收调用方解析好的前缀。
```

（i）§4 帧纹理命名条目：将 `（6 套基础前缀 + 21 套活动主题各 4 帧，共 108 个 imageset；` 替换为 `（6 套基础前缀 + 21 套活动主题 + 11 套道具专属前缀各 4 帧，共 152 个 imageset；`。

（j）§4「舞台叠加态」条目：将 `生病时舞台顶部浮层条显示生病胶囊与吃药 / 去医院 / 求助按钮；` 替换为 `生病且非轻交互时舞台顶部浮层条显示生病胶囊与吃药 / 去医院 / 求助按钮（轻交互期间隐藏）；`，并在该条目末尾（`减弱动态效果时只淡出）` 之后）补 `；轻交互（\`interaction != nil\`）时舞台之上叠加 \`CareInteractionOverlay\`（挂在两层渐隐遮罩与生病浮层条之后，元素不被渐隐冲淡）`。

- [ ] **Step 6: `.qoder/rules/40-art-assets.md` 主题登记**

「序列帧主题与帧数登记」条目末尾（`/ \`deep_sea_treasure\`` 之后）追加：

```markdown
；道具专属演出主题（各 4 帧，2026-12-21 登记）：`eat_seaweed_seed` / `eat_small_shrimp` / `eat_seaweed` / `eat_turtle_food` / `eat_fruit_platter` / `eat_seafood_feast` / `play_frisbee` / `play_blocks` / `play_puzzle` / `play_rc_sailboat` / `play_rc_submarine`（App imageset `turtle_<主题>_01..04`；皮球不新增主题，沿用 `turtle_play`）
```

「主题用英文单词」条目中 `21 个活动忙碌循环主题（同上）` 之后追加 ` / 11 个道具专属演出主题（同上）`。

- [ ] **Step 7: Commit**

```bash
git add docs/superpowers/specs/2026-12-16-virtualpet-game-design.md docs/architecture.md .qoder/rules/40-art-assets.md
git commit -m "docs: 主规格与架构先行回写照料轻交互重做与道具专属演出"
```

---

### Task 2: `CareInteractionRules` 按舞台边长比例重做

**Files:**
- Modify: `VirtualPet/VirtualPet/Domain/CareInteractionRules.swift`（整文件替换）
- Modify: `VirtualPet/VirtualPetTests/CareInteractionRulesTests.swift`（整文件替换）

- [ ] **Step 1: 重写测试（失败红灯）**

把 `VirtualPet/VirtualPetTests/CareInteractionRulesTests.swift` 整体替换为：

```swift
import XCTest
@testable import VirtualPet

final class CareInteractionRulesTests: XCTestCase {
    func testFeedDropCompletesWithinTargetRadiusAroundMouth() {
        XCTAssertTrue(CareInteractionRules.isFeedDropComplete(distanceFromTarget: 0, stageSide: 374))
        XCTAssertTrue(CareInteractionRules.isFeedDropComplete(distanceFromTarget: 48.6, stageSide: 374))
        XCTAssertFalse(CareInteractionRules.isFeedDropComplete(distanceFromTarget: 48.7, stageSide: 374))
        XCTAssertFalse(CareInteractionRules.isFeedDropComplete(distanceFromTarget: 100, stageSide: 374))
        XCTAssertEqual(CareInteractionRules.feedTargetRadiusRatio, 0.13)
    }

    func testFeedTargetRadiusScalesWithStageSide() {
        XCTAssertTrue(CareInteractionRules.isFeedDropComplete(distanceFromTarget: 64.9, stageSide: 500))
        XCTAssertFalse(CareInteractionRules.isFeedDropComplete(distanceFromTarget: 65.1, stageSide: 500))
        XCTAssertFalse(CareInteractionRules.isFeedDropComplete(distanceFromTarget: 65, stageSide: 374))
    }

    func testPlayDragCompletesOnlyPastUpwardRatioThreshold() {
        XCTAssertTrue(CareInteractionRules.isPlayDragComplete(dy: -101, stageSide: 374))
        XCTAssertFalse(CareInteractionRules.isPlayDragComplete(dy: -100, stageSide: 374))
        XCTAssertFalse(CareInteractionRules.isPlayDragComplete(dy: 50, stageSide: 374))
        XCTAssertTrue(CareInteractionRules.isPlayDragComplete(dy: -136, stageSide: 500))
        XCTAssertFalse(CareInteractionRules.isPlayDragComplete(dy: -134, stageSide: 500))
        XCTAssertEqual(CareInteractionRules.playDragThresholdRatio, 0.27)
    }

    func testBathDistanceAccumulatesAndCompletesAtRatioThreshold() {
        let required = CareInteractionRules.bathRequiredDistance(stageSide: 374)
        XCTAssertEqual(required, 216.92, accuracy: 0.0001)
        let first = CareInteractionRules.accumulatedBathDistance(current: 0, dx: 30, dy: 40)
        XCTAssertEqual(first, 50, accuracy: 0.0001)
        let second = CareInteractionRules.accumulatedBathDistance(current: first, dx: 0, dy: -30)
        XCTAssertEqual(second, 80, accuracy: 0.0001)
        XCTAssertFalse(CareInteractionRules.isBathComplete(distance: required - 0.01, stageSide: 374))
        XCTAssertTrue(CareInteractionRules.isBathComplete(distance: required, stageSide: 374))
    }

    func testPoppedBubbleCountFollowsSixthSteps() {
        XCTAssertEqual(CareInteractionRules.bathBubbleCount, 6)
        XCTAssertEqual(CareInteractionRules.poppedBubbleCount(progress: 0), 0)
        XCTAssertEqual(CareInteractionRules.poppedBubbleCount(progress: 0.1), 0)
        XCTAssertEqual(CareInteractionRules.poppedBubbleCount(progress: 1.0 / 6.0), 1)
        XCTAssertEqual(CareInteractionRules.poppedBubbleCount(progress: 0.5), 3)
        XCTAssertEqual(CareInteractionRules.poppedBubbleCount(progress: 5.0 / 6.0), 5)
        XCTAssertEqual(CareInteractionRules.poppedBubbleCount(progress: 1), 6)
        XCTAssertEqual(CareInteractionRules.poppedBubbleCount(progress: 1.2), 6)
        XCTAssertEqual(CareInteractionRules.poppedBubbleCount(progress: -0.2), 0)
        XCTAssertEqual(CareInteractionRules.poppedBubbleCount(progress: 1.0 / 3.0, total: 3), 1)
    }
}
```

- [ ] **Step 2: 运行测试确认失败**

Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests/CareInteractionRulesTests 2>&1 | tail -n 30`

Expected: 编译失败（`isFeedDropComplete(distanceFromTarget:stageSide:)`、`poppedBubbleCount`、`bathRequiredDistance(stageSide:)` 等新 API 尚不存在）。

- [ ] **Step 3: 重写 `CareInteractionRules.swift`**

整文件替换为：

```swift
import Foundation

/// 轻交互（喂食 / 洗澡 / 玩耍）按舞台边长比例的阈值、命中与进度判定，供舞台内轻交互层与单元测试共用
nonisolated enum CareInteractionRules {
    static let feedTargetRadiusRatio: Double = 0.13
    static let bathRequiredDistanceRatio: Double = 0.58
    static let playDragThresholdRatio: Double = 0.27
    static let bathBubbleCount = 6

    static func isFeedDropComplete(distanceFromTarget: Double, stageSide: Double) -> Bool {
        distanceFromTarget <= feedTargetRadiusRatio * stageSide
    }

    static func bathRequiredDistance(stageSide: Double) -> Double {
        bathRequiredDistanceRatio * stageSide
    }

    static func accumulatedBathDistance(current: Double, dx: Double, dy: Double) -> Double {
        current + (dx * dx + dy * dy).squareRoot()
    }

    static func isBathComplete(distance: Double, stageSide: Double) -> Bool {
        distance >= bathRequiredDistance(stageSide: stageSide)
    }

    static func poppedBubbleCount(progress: Double, total: Int = bathBubbleCount) -> Int {
        guard total > 0 else { return 0 }
        let clamped = min(max(progress, 0), 1)
        return (1...total).filter { index in clamped >= Double(index) / Double(total) }.count
    }

    static func isPlayDragComplete(dy: Double, stageSide: Double) -> Bool {
        dy < -playDragThresholdRatio * stageSide
    }
}
```

- [ ] **Step 4: 运行单测确认通过**

Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests/CareInteractionRulesTests 2>&1 | tail -n 30`

Expected: `** TEST SUCCEEDED **`（5 个用例通过）。注意此时 `CareInteractionOverlay.swift` 仍在调用旧 API，会编译失败——本任务需与 Step 5 一起验证；如果 `-only-testing` 因整模块编译失败，先继续 Step 5 的临时兼容：**不保留兼容层**，改为直接进入 Task 4 编译？——实际执行顺序说明：

> 由于旧 `CareInteractionOverlay.swift` 引用旧 API，Task 2 与 Task 4 的 `CareInteractionOverlay.swift` 重写存在编译耦合。执行顺序固定为：**Task 2 → Task 3 → Task 4 三个任务的代码改动全部完成后统一编译 / 跑全量单测再分别提交**（每任务改动落盘后 `git add` 只暂存该任务文件，分三次提交；编译红灯介于 Task 2 与 Task 4 之间属预期）。Task 2 的 `-only-testing` 红灯验证在 Step 2 已作为 TDD 红灯完成。
> 若执行者希望边做边编译，可先做 Task 2、再 Task 3、再 Task 4，最后统一 build + test，再按三个 commit 提交（`git add <本任务文件>` 三次）。

- [ ] **Step 5: （与 Task 3 / Task 4 一起验证后）Commit**

```bash
git add VirtualPet/VirtualPet/Domain/CareInteractionRules.swift VirtualPet/VirtualPetTests/CareInteractionRulesTests.swift
git commit -m "refactor: 轻交互规则改为按舞台边长比例判定并覆盖泡泡进度"
```

---

### Task 3: `StageAction` 携带 itemID 与前缀映射 / 缺帧兜底

**Files:**
- Modify: `VirtualPet/VirtualPet/Features/Pet/PetStageScene.swift`（`StageAction` 枚举、`playOnce` 签名）
- Modify: `VirtualPet/VirtualPet/Features/Pet/PetStageView.swift`（`actionPrefix` 属性与调用）
- Modify: `VirtualPet/VirtualPet/Features/Pet/PetHomeView.swift`（`PetStageView` 调用传 `actionPrefix`；`complete(_:)` 的 `nextAction`）
- Create: `VirtualPet/VirtualPetTests/StageActionTests.swift`

- [ ] **Step 1: 写失败测试**

新建 `VirtualPet/VirtualPetTests/StageActionTests.swift`：

```swift
import XCTest
@testable import VirtualPet

final class StageActionTests: XCTestCase {
    func testEatUsesItemSpecificPrefixWhenFramesExist() {
        var checked: [String] = []
        let prefix = StageAction.eat(itemID: "seaweed").animationPrefix { candidate in
            checked.append(candidate)
            return true
        }
        XCTAssertEqual(prefix, "turtle_eat_seaweed")
        XCTAssertEqual(checked, ["turtle_eat_seaweed"])
    }

    func testPlayUsesItemSpecificPrefixExceptBall() {
        XCTAssertEqual(
            StageAction.play(itemID: "ball").animationPrefix(hasFrames: { _ in true }),
            "turtle_play"
        )
        var checked: [String] = []
        let prefix = StageAction.play(itemID: "frisbee").animationPrefix { candidate in
            checked.append(candidate)
            return true
        }
        XCTAssertEqual(prefix, "turtle_play_frisbee")
        XCTAssertEqual(checked, ["turtle_play_frisbee"])
    }

    func testEatAndPlayFallBackToGenericPrefixWhenFramesMissing() {
        XCTAssertEqual(
            StageAction.eat(itemID: "seaweed").animationPrefix(hasFrames: { _ in false }),
            "turtle_eat"
        )
        XCTAssertEqual(
            StageAction.play(itemID: "puzzle").animationPrefix(hasFrames: { _ in false }),
            "turtle_play"
        )
        XCTAssertEqual(
            StageAction.play(itemID: "ball").animationPrefix(hasFrames: { _ in false }),
            "turtle_play"
        )
        XCTAssertEqual(StageAction.eatFallbackPrefix, "turtle_eat")
        XCTAssertEqual(StageAction.playFallbackPrefix, "turtle_play")
    }

    func testHelloAndBathUseFixedPrefixWithoutFrameChecks() {
        var checked: [String] = []
        XCTAssertEqual(
            StageAction.hello.animationPrefix { candidate in
                checked.append(candidate)
                return false
            },
            "turtle_hello"
        )
        XCTAssertEqual(
            StageAction.bath.animationPrefix { candidate in
                checked.append(candidate)
                return false
            },
            "turtle_bath"
        )
        XCTAssertTrue(checked.isEmpty)
    }

    func testAllFoodsAndToysMapToExpectedPrimaryPrefixes() {
        XCTAssertEqual(ItemCatalog.foods.count, 6)
        XCTAssertEqual(ItemCatalog.toys.count, 6)
        for item in ItemCatalog.foods {
            XCTAssertEqual(
                StageAction.eat(itemID: item.id).animationPrefix(hasFrames: { _ in true }),
                "turtle_eat_\(item.id)"
            )
        }
        for item in ItemCatalog.toys {
            let expected = item.id == "ball" ? "turtle_play" : "turtle_play_\(item.id)"
            XCTAssertEqual(
                StageAction.play(itemID: item.id).animationPrefix(hasFrames: { _ in true }),
                expected
            )
        }
    }

    func testTimePerFrame() {
        XCTAssertEqual(StageAction.hello.timePerFrame, 0.35, accuracy: 0.0001)
        XCTAssertEqual(StageAction.eat(itemID: "seaweed").timePerFrame, 0.30, accuracy: 0.0001)
        XCTAssertEqual(StageAction.bath.timePerFrame, 0.30, accuracy: 0.0001)
        XCTAssertEqual(StageAction.play(itemID: "ball").timePerFrame, 0.30, accuracy: 0.0001)
    }
}
```

- [ ] **Step 2: 实现 `StageAction` 新形态（`PetStageScene.swift`）**

把 `StageAction` 枚举（文件顶部 `enum StageAction: Equatable { ... }`）整体替换为：

```swift
enum StageAction: Equatable {
    case hello
    case eat(itemID: String)
    case bath
    case play(itemID: String)

    static let eatFallbackPrefix = "turtle_eat"
    static let playFallbackPrefix = "turtle_play"

    /// 主前缀 4 帧 imageset 齐全时用专属序列，否则回退通用 `turtle_eat` / `turtle_play`；`hello` / `bath` 固定不查资源
    func animationPrefix(hasFrames: (String) -> Bool) -> String {
        switch self {
        case .hello:
            return "turtle_hello"
        case .bath:
            return "turtle_bath"
        case .eat(let itemID):
            let primary = "turtle_eat_\(itemID)"
            return hasFrames(primary) ? primary : Self.eatFallbackPrefix
        case .play(let itemID):
            let primary = itemID == "ball" ? Self.playFallbackPrefix : "turtle_play_\(itemID)"
            return hasFrames(primary) ? primary : Self.playFallbackPrefix
        }
    }

    var timePerFrame: TimeInterval {
        switch self {
        case .hello: return 0.35
        default: return 0.30
        }
    }
}
```

同文件把 `playOnce` 替换为（prefix 由调用方传入，场景不感知资源存在性）：

```swift
    func playOnce(_ action: StageAction, prefix: String, completion: (() -> Void)? = nil) {
        actionToken = UUID()
        let token = actionToken
        petNode.removeAction(forKey: "loop")
        petNode.removeAction(forKey: "action")
        let animate = SKAction.animate(
            with: frames(prefix: prefix),
            timePerFrame: action.timePerFrame,
            resize: false,
            restore: true
        )
        let finish = SKAction.run { [weak self] in
            guard let self, self.actionToken == token else { return }
            self.playLoop(self.loop)
            completion?()
        }
        petNode.run(.sequence([animate, finish]), withKey: "action")
    }
```

- [ ] **Step 3: `PetStageView` 增加 `actionPrefix`（必须是最后一个属性，保持 `HatchPerformanceView` 既有调用可用）**

在 `PetStageView.swift` 的属性区（`var bounceTrigger: Int = 0` 之后）加：

```swift
    var actionPrefix: (StageAction) -> String = { $0.animationPrefix(hasFrames: { _ in true }) }
```

并把 `.onChange(of: action)` 改为：

```swift
                .onChange(of: action) { _, newAction in
                    if let newAction {
                        scene.playOnce(newAction, prefix: actionPrefix(newAction))
                    }
                }
```

- [ ] **Step 4: `PetHomeView` 接入前缀解析与 `.eat(itemID:)` / `.play(itemID:)`**

（a）`stage(_:)` 中 `PetStageView(...)` 一行替换为：

```swift
            PetStageView(
                loop: loop(for: state),
                action: stageAction,
                stageScale: state.stage.scale,
                bounceTrigger: stageBounceTrigger,
                actionPrefix: { $0.animationPrefix(hasFrames: hasAllFrames) }
            )
                .allowsHitTesting(false)
```

（b）`complete(_:)` 中 `switch request.kind` 的 `nextAction` 赋值改为：

```swift
        case .feed:
            succeeded = store.feed(itemID: request.itemID)
            nextAction = .eat(itemID: request.itemID)
        case .bath:
            succeeded = store.bath(itemID: request.itemID)
            nextAction = .bath
        case .play:
            succeeded = store.play(itemID: request.itemID)
            nextAction = .play(itemID: request.itemID)
```

- [ ] **Step 5: Commit（与 Task 2 / Task 4 的验证顺序见 Task 2 Step 4 说明）**

```bash
git add VirtualPet/VirtualPet/Features/Pet/PetStageScene.swift VirtualPet/VirtualPet/Features/Pet/PetStageView.swift VirtualPet/VirtualPet/Features/Pet/PetHomeView.swift VirtualPet/VirtualPetTests/StageActionTests.swift
git commit -m "feat: 道具专属演出前缀映射与缺帧回退"
```

---

### Task 4: `CareInteractionOverlay` 重做为舞台内轻交互层 + `PetHomeView` 挂载

**Files:**
- Modify: `VirtualPet/VirtualPet/Features/Pet/CareInteractionOverlay.swift`（整文件重写）
- Modify: `VirtualPet/VirtualPet/Features/Pet/PetHomeView.swift`（移除顶层 overlay、新增 `interactionSuccessTrigger` 与 `.sensoryFeedback`、舞台内挂载 overlay、生病条条件）

- [ ] **Step 1: 重写 `CareInteractionOverlay.swift`**

整文件替换为：

```swift
import SwiftUI

enum CareInteractionKind: Equatable {
    case feed, bath, play
}

struct CareInteractionRequest: Identifiable, Equatable {
    let id = UUID()
    let kind: CareInteractionKind
    let itemID: String
}

/// 舞台内轻交互层：挂在舞台方形区域（渐隐遮罩之后）的 `.overlay`，围绕乌龟定位，元素使用所选道具美术
struct CareInteractionOverlay: View {
    let request: CareInteractionRequest
    let stageScale: Double
    let onSuccessGesture: () -> Void
    let onSuccess: () -> Void
    let onCancel: () -> Void

    @State private var isCompleting = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var item: ConsumableItem? {
        ItemCatalog.consumable(id: request.itemID)
    }

    private var itemName: String {
        item?.name ?? request.itemID
    }

    private var itemAssetName: String {
        item?.assetName ?? "item_\(request.itemID)"
    }

    private var itemTint: Color {
        item?.tint ?? GameTheme.primary
    }

    var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height)
            ZStack {
                interactionView(side: side)
                topBar
                    .padding(.horizontal, 10)
                    .padding(.top, 4)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
        }
    }

    @ViewBuilder
    private func interactionView(side: CGFloat) -> some View {
        let petSide = side * 0.55 * stageScale
        switch request.kind {
        case .feed:
            FeedStageInteractionView(
                assetName: itemAssetName,
                tint: itemTint,
                accessibilityText: "\(itemName)，拖到小龟嘴边喂食",
                side: side,
                petSide: petSide,
                reduceMotion: reduceMotion,
                onBeginCompletion: beginCompletion,
                onSuccess: onSuccess
            )
        case .bath:
            BathStageInteractionView(
                assetName: itemAssetName,
                side: side,
                petSide: petSide,
                reduceMotion: reduceMotion,
                onBeginCompletion: beginCompletion,
                onSuccess: onSuccess
            )
        case .play:
            PlayStageInteractionView(
                assetName: itemAssetName,
                tint: itemTint,
                accessibilityText: "\(itemName)，上滑抛出",
                side: side,
                reduceMotion: reduceMotion,
                onBeginCompletion: beginCompletion,
                onSuccess: onSuccess
            )
        }
    }

    private var topBar: some View {
        HStack(alignment: .center) {
            StageHintLabel(text: itemName)
            Spacer(minLength: 4)
            Button("取消") { onCancel() }
                .buttonStyle(GameSecondaryButtonStyle(fontSize: 13))
                .disabled(isCompleting)
                .accessibilityLabel("取消")
        }
    }

    private func beginCompletion() {
        isCompleting = true
        onSuccessGesture()
    }
}

/// 舞台内短胶囊标签（道具名 / 操作提示），沿用 HUD 胶囊外观
private struct StageHintLabel: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.game(11, weight: .bold))
            .foregroundStyle(GameTheme.textPrimary)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(
                Capsule()
                    .fill(GameTheme.card)
                    .shadow(color: GameTheme.cardShadow, radius: 0, x: 0, y: 2)
            )
            .overlay(Capsule().strokeBorder(GameTheme.cardStroke.opacity(0.6), lineWidth: 1.5))
            .accessibilityHidden(true)
    }
}

// MARK: - 喂食

private struct FeedStageInteractionView: View {
    let assetName: String
    let tint: Color
    let accessibilityText: String
    let side: CGFloat
    let petSide: CGFloat
    let reduceMotion: Bool
    let onBeginCompletion: () -> Void
    let onSuccess: () -> Void

    @State private var dragOffset: CGSize = .zero
    @State private var isCompleting = false
    @State private var isPulsing = false

    private var foodSide: CGFloat { side * 0.20 }
    private var targetRadius: CGFloat { side * CGFloat(CareInteractionRules.feedTargetRadiusRatio) }
    private var foodStart: CGPoint { CGPoint(x: side * 0.5, y: side * 0.86) }
    private var mouthTarget: CGPoint {
        let origin = CGPoint(x: side * 0.5 - petSide / 2, y: side * 0.68 - petSide / 2)
        return CGPoint(x: origin.x + petSide * 0.40, y: origin.y + petSide * 0.37)
    }

    private var isOverTarget: Bool {
        let center = CGPoint(
            x: foodStart.x + dragOffset.width,
            y: foodStart.y + dragOffset.height
        )
        return hitsTarget(center: center)
    }

    var body: some View {
        ZStack {
            targetRing
            StageHintLabel(text: "拖到嘴边")
                .position(x: mouthTarget.x, y: mouthTarget.y - targetRadius - 18)
            foodView
        }
        .frame(width: side, height: side)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) {
                isPulsing = true
            }
        }
    }

    private var targetRing: some View {
        ZStack {
            Circle()
                .fill(isOverTarget ? tint.opacity(0.40) : Color.white.opacity(0.16))
            Circle()
                .strokeBorder(
                    Color.white.opacity(isOverTarget ? 1 : 0.85),
                    style: StrokeStyle(lineWidth: isOverTarget ? 3 : 2, dash: [7, 6])
                )
        }
        .frame(width: targetRadius * 2, height: targetRadius * 2)
        .scaleEffect(isOverTarget ? 1.15 : (isPulsing ? 1.05 : 1))
        .animation(reduceMotion ? nil : .spring(duration: 0.2, bounce: 0.3), value: isOverTarget)
        .position(x: mouthTarget.x, y: mouthTarget.y)
        .accessibilityHidden(true)
    }

    private var foodView: some View {
        Image(assetName)
            .resizable()
            .scaledToFit()
            .frame(width: foodSide, height: foodSide)
            .frame(width: max(44, foodSide), height: max(44, foodSide))
            .contentShape(Rectangle())
            .scaleEffect(isCompleting ? 0.7 : (isOverTarget ? 1.08 : 1))
            .shadow(color: GameTheme.cardShadow, radius: 3, x: 0, y: 2)
            .accessibilityLabel(accessibilityText)
            .position(x: foodStart.x, y: foodStart.y)
            .offset(dragOffset)
            .gesture(foodDrag)
    }

    private var foodDrag: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                guard !isCompleting else { return }
                dragOffset = value.translation
            }
            .onEnded { value in
                guard !isCompleting else { return }
                let center = CGPoint(
                    x: foodStart.x + value.translation.width,
                    y: foodStart.y + value.translation.height
                )
                if hitsTarget(center: center) {
                    complete()
                } else {
                    withAnimation(reduceMotion ? nil : .spring(duration: 0.3, bounce: 0.35)) {
                        dragOffset = .zero
                    }
                }
            }
    }

    private func hitsTarget(center: CGPoint) -> Bool {
        let dx = Double(center.x - mouthTarget.x)
        let dy = Double(center.y - mouthTarget.y)
        let distance = (dx * dx + dy * dy).squareRoot()
        return CareInteractionRules.isFeedDropComplete(distanceFromTarget: distance, stageSide: Double(side))
    }

    private func complete() {
        onBeginCompletion()
        guard !reduceMotion else {
            onSuccess()
            return
        }
        let gather = CGSize(width: mouthTarget.x - foodStart.x, height: mouthTarget.y - foodStart.y)
        withAnimation(.easeIn(duration: 0.15)) {
            isCompleting = true
            dragOffset = gather
        }
        Task {
            try? await Task.sleep(for: .seconds(0.15))
            onSuccess()
        }
    }
}

// MARK: - 洗澡

private struct BathStageInteractionView: View {
    let assetName: String
    let side: CGFloat
    let petSide: CGFloat
    let reduceMotion: Bool
    let onBeginCompletion: () -> Void
    let onSuccess: () -> Void

    @State private var distance: Double = 0
    @State private var lastTranslation: CGSize = .zero
    @State private var isCompleting = false

    private static let bubbleOffsets: [CGPoint] = [
        CGPoint(x: -0.30, y: -0.26),
        CGPoint(x: 0.24, y: -0.30),
        CGPoint(x: -0.36, y: -0.04),
        CGPoint(x: 0.34, y: -0.02),
        CGPoint(x: -0.16, y: 0.18),
        CGPoint(x: 0.18, y: 0.16)
    ]

    private var cleanerSide: CGFloat { side * 0.17 }
    private var bubbleSide: CGFloat { petSide * 0.13 }
    private var bubbleCenter: CGPoint { CGPoint(x: side * 0.5, y: side * 0.68) }
    private var progress: Double {
        let required = CareInteractionRules.bathRequiredDistance(stageSide: Double(side))
        guard required > 0 else { return 1 }
        return min(1, distance / required)
    }
    private var poppedCount: Int {
        CareInteractionRules.poppedBubbleCount(progress: progress)
    }

    var body: some View {
        ZStack {
            ForEach(Array(Self.bubbleOffsets.enumerated()), id: \.offset) { index, offset in
                bubbleView(index: index, offset: offset)
            }
            Image(assetName)
                .resizable()
                .scaledToFit()
                .frame(width: cleanerSide, height: cleanerSide)
                .shadow(color: GameTheme.cardShadow, radius: 3, x: 0, y: 2)
                .position(x: side * 0.5, y: side * 0.90)
                .accessibilityHidden(true)
            StageHintLabel(text: "滑动擦泡泡")
                .position(x: side * 0.5, y: side * 0.34)
            Color.clear
                .contentShape(Rectangle())
                .gesture(swipeGesture)
        }
        .frame(width: side, height: side)
    }

    private func bubbleView(index: Int, offset: CGPoint) -> some View {
        let popped = index < poppedCount
        let center = CGPoint(
            x: bubbleCenter.x + offset.x * petSide,
            y: bubbleCenter.y + offset.y * petSide
        )
        return ZStack {
            Circle().fill(Color.white.opacity(0.30))
            Circle().strokeBorder(Color.white.opacity(0.9), lineWidth: 2)
            Circle()
                .fill(Color.white.opacity(0.85))
                .frame(width: bubbleSide * 0.22, height: bubbleSide * 0.22)
                .offset(x: -bubbleSide * 0.18, y: -bubbleSide * 0.18)
        }
        .frame(width: bubbleSide, height: bubbleSide)
        .scaleEffect(popped ? 1.6 : 1)
        .opacity(popped ? 0 : 1)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: popped)
        .position(x: center.x, y: center.y)
        .accessibilityHidden(true)
    }

    private var swipeGesture: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                guard !isCompleting else { return }
                let dx = Double(value.translation.width - lastTranslation.width)
                let dy = Double(value.translation.height - lastTranslation.height)
                distance = CareInteractionRules.accumulatedBathDistance(current: distance, dx: dx, dy: dy)
                lastTranslation = value.translation
                if CareInteractionRules.isBathComplete(distance: distance, stageSide: Double(side)) {
                    complete()
                }
            }
            .onEnded { _ in
                lastTranslation = .zero
            }
    }

    private func complete() {
        isCompleting = true
        onBeginCompletion()
        guard !reduceMotion else {
            onSuccess()
            return
        }
        Task {
            try? await Task.sleep(for: .milliseconds(180))
            onSuccess()
        }
    }
}

// MARK: - 玩耍

private struct PlayStageInteractionView: View {
    let assetName: String
    let tint: Color
    let accessibilityText: String
    let side: CGFloat
    let reduceMotion: Bool
    let onBeginCompletion: () -> Void
    let onSuccess: () -> Void

    @State private var dragOffset: CGSize = .zero
    @State private var isCompleting = false
    @State private var flightStart: CGPoint?
    @State private var flightProgress: CGFloat = 0

    private var toySide: CGFloat { side * 0.20 }
    private var toyStart: CGPoint { CGPoint(x: side * 0.5, y: side * 0.86) }
    private var targetCenter: CGPoint { CGPoint(x: side * 0.5, y: side * 0.32) }
    private var targetRadius: CGFloat { side * 0.10 }

    private var toyScale: CGFloat {
        flightStart == nil ? (isCompleting ? 0.9 : 1) : 1 - 0.5 * flightProgress
    }

    private var toyOpacity: Double {
        flightStart == nil ? 1 : Double(1 - flightProgress)
    }

    private var toyOffset: CGSize {
        guard let flightStart else { return dragOffset }
        let point = arcPoint(from: flightStart, to: targetCenter, progress: flightProgress)
        return CGSize(width: point.x - toyStart.x, height: point.y - toyStart.y)
    }

    private var toyRotationDegrees: Double {
        guard !reduceMotion, flightStart == nil, side > 0 else { return 0 }
        let ratio = Double(dragOffset.width / side)
        return max(-12, min(12, ratio * 60))
    }

    var body: some View {
        ZStack {
            trajectoryLine
            PlaySwipeHint(
                start: CGPoint(x: toyStart.x, y: toyStart.y - toySide / 2 - 14),
                end: CGPoint(x: targetCenter.x, y: targetCenter.y + targetRadius + 8),
                reduceMotion: reduceMotion
            )
            targetMarker
            StageHintLabel(text: "上滑抛出")
                .position(x: targetCenter.x, y: targetCenter.y + targetRadius + 30)
            toyView
        }
        .frame(width: side, height: side)
    }

    private var trajectoryLine: some View {
        Path { path in
            path.move(to: CGPoint(x: toyStart.x, y: toyStart.y - toySide / 2 - 8))
            path.addLine(to: CGPoint(x: targetCenter.x, y: targetCenter.y + targetRadius + 8))
        }
        .stroke(Color.white.opacity(0.85), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, dash: [8, 7]))
        .accessibilityHidden(true)
    }

    private var targetMarker: some View {
        ZStack {
            Circle().fill(tint.opacity(0.20))
            Circle().strokeBorder(Color.white.opacity(0.9), style: StrokeStyle(lineWidth: 2, dash: [6, 5]))
            Image(systemName: "star.fill")
                .font(.system(size: targetRadius * 0.55, weight: .bold))
                .foregroundStyle(tint)
        }
        .frame(width: targetRadius * 2, height: targetRadius * 2)
        .position(x: targetCenter.x, y: targetCenter.y)
        .accessibilityHidden(true)
    }

    private var toyView: some View {
        Image(assetName)
            .resizable()
            .scaledToFit()
            .frame(width: toySide, height: toySide)
            .frame(width: max(44, toySide), height: max(44, toySide))
            .contentShape(Rectangle())
            .rotationEffect(.degrees(toyRotationDegrees))
            .scaleEffect(toyScale)
            .opacity(toyOpacity)
            .shadow(color: GameTheme.cardShadow, radius: 3, x: 0, y: 2)
            .accessibilityLabel(accessibilityText)
            .position(x: toyStart.x, y: toyStart.y)
            .offset(toyOffset)
            .gesture(toyDrag)
    }

    private var toyDrag: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                guard !isCompleting else { return }
                dragOffset = value.translation
            }
            .onEnded { value in
                guard !isCompleting else { return }
                if CareInteractionRules.isPlayDragComplete(
                    dy: Double(value.translation.height),
                    stageSide: Double(side)
                ) {
                    complete(from: value.translation)
                } else {
                    withAnimation(reduceMotion ? nil : .spring(duration: 0.3, bounce: 0.35)) {
                        dragOffset = .zero
                    }
                }
            }
    }

    private func complete(from translation: CGSize) {
        onBeginCompletion()
        guard !reduceMotion else {
            onSuccess()
            return
        }
        let start = CGPoint(x: toyStart.x + translation.width, y: toyStart.y + translation.height)
        isCompleting = true
        flightStart = start
        withAnimation(.easeInOut(duration: 0.25)) {
            flightProgress = 1
        }
        Task {
            try? await Task.sleep(for: .seconds(0.25))
            onSuccess()
        }
    }

    private func arcPoint(from start: CGPoint, to end: CGPoint, progress: CGFloat) -> CGPoint {
        let control = CGPoint(x: (start.x + end.x) / 2 + side * 0.14, y: min(start.y, end.y) - side * 0.08)
        let t = progress
        let u = 1 - t
        return CGPoint(
            x: u * u * start.x + 2 * u * t * control.x + t * t * end.x,
            y: u * u * start.y + 2 * u * t * control.y + t * t * end.y
        )
    }
}

/// 上滑手势提示：箭头沿玩具到目标的轨迹循环上移淡出（减弱动态效果时静止居中）
private struct PlaySwipeHint: View {
    let start: CGPoint
    let end: CGPoint
    let reduceMotion: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion)) { context in
            let phase = reduceMotion
                ? 0.5
                : context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 0.9) / 0.9
            Image(systemName: "arrow.up")
                .font(.system(size: 24, weight: .heavy))
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.28), radius: 1.5, y: 1)
                .opacity(0.95 - 0.65 * phase)
                .position(x: start.x + (end.x - start.x) * CGFloat(phase), y: start.y + (end.y - start.y) * CGFloat(phase))
        }
        .accessibilityHidden(true)
    }
}

#Preview {
    ZStack {
        GameBackground()
        CareInteractionOverlay(
            request: CareInteractionRequest(kind: .play, itemID: "frisbee"),
            stageScale: 1,
            onSuccessGesture: {},
            onSuccess: {},
            onCancel: {}
        )
        .aspectRatio(1, contentMode: .fit)
    }
}
```

- [ ] **Step 2: `PetHomeView` 顶层移除整屏覆盖层、加触觉状态与 modifier**

（a）在 `@State private var stageBounceTrigger = 0` 附近加一行：

```swift
    @State private var interactionSuccessTrigger = 0
```

（b）删除 `body` 中整段顶层 overlay（原来的）：

```swift
        .overlay {
            if let interaction {
                CareInteractionOverlay(
                    kind: interaction.kind,
                    onSuccess: { complete(interaction) },
                    onCancel: { self.interaction = nil }
                )
            }
        }
```

（c）在 `body` 的 `.onChange(of: store.state?.growthXp) { ... }` 之后追加：

```swift
        .sensoryFeedback(.impact(weight: .light), trigger: interactionSuccessTrigger)
```

- [ ] **Step 3: `PetHomeView.stage(_:)` 生病条条件与舞台内 overlay 挂载**

把 `stage(_:)` 尾部（渐隐遮罩之后的）改掉：

原文：

```swift
        .mask(sceneFadeMask)
        .mask(sceneFadeMaskHorizontal)
        .overlay(alignment: .top) {
            if state.isSick {
                sicknessBanner(state)
                    .padding(.top, 4)
            }
        }
    }
```

替换为：

```swift
        .mask(sceneFadeMask)
        .mask(sceneFadeMaskHorizontal)
        .overlay(alignment: .top) {
            if state.isSick, !isLocked {
                sicknessBanner(state)
                    .padding(.top, 4)
            }
        }
        .overlay {
            if let interaction {
                CareInteractionOverlay(
                    request: interaction,
                    stageScale: state.stage.scale,
                    onSuccessGesture: { interactionSuccessTrigger += 1 },
                    onSuccess: { complete(interaction) },
                    onCancel: { self.interaction = nil }
                )
            }
        }
    }
```

（低值气泡的条件原本已含 `!isLocked`、`SleepingBadge` 仅在睡眠中显示，不需要改。）

- [ ] **Step 4: 编译 + 全量单测验证（Task 2 / 3 / 4 一起）**

Run:
```bash
xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'generic/platform=iOS Simulator' build 2>&1 | tail -n 25
```
Expected: `** BUILD SUCCEEDED **`（0 警告；若有 `Task` 异步告警 / `Sendable` 告警须修掉）。

Run（后台，等完成通知）:
```bash
xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests 2>&1 | tail -n 40
```
Expected: `** TEST SUCCEEDED **`，共 189 个用例（原 182 − 旧 `CareInteractionRulesTests` 4 + 新 5 + `StageActionTests` 6）。

- [ ] **Step 5: Commit**

```bash
git add VirtualPet/VirtualPet/Features/Pet/CareInteractionOverlay.swift VirtualPet/VirtualPet/Features/Pet/PetHomeView.swift
git commit -m "feat: 照料轻交互改为舞台内层并接入道具美术与触觉反馈"
```

---

### Task 5: 素材样片 1 套（`eat_seaweed`）完整管线 + 用户确认门禁

> **执行方式：主控直接执行（ImageGen + AskUserQuestion 门禁）；不得由子代理执行。Task 6、7 同。**

**Files:**
- Create: `vibe_images/turtle_action_eat_seaweed_sheet_<ts>.png`（源图）
- 确认后 Create: `art/actions/turtle_eat_seaweed_v1_0{1..4}.png`、`VirtualPet/VirtualPet/Assets.xcassets/turtle_eat_seaweed_0{1..4}.imageset/`
- Modify: `docs/art-assets.md`（新增「道具专属演出序列」小节并登记 `eat_seaweed` 行）

- [ ] **Step 1: ImageGen 生成 `eat_seaweed` 2×2 套图**

调用 `ImageGen`（`name`: `turtle_eat_seaweed_sheet`，`size`: `1024x1024`，`images`: `["/Users/stephenzhuang/workspace/qoderWorkspace/VirtualPet/vibe_images/turtle_action_eat_sheet_1797419571542_506bb2c3.png"]`），`prompt` 为「道具替换套图模板」原文，`{道具描述}` 与 `{四帧动作描述}` 取上文「11 个新主题与描述」表中 `eat_seaweed` 行。

`Read` 查看：2×2 四格等大无缝、同一小龟角色、仅道具与动作变化、纯色暖奶油底、无水印；有「AI 生成」水印则按「去水印模板」编辑并 `Read` 复核；背景不匀 / 有脚底阴影则再做一次「去阴影 + 统一平坦纯色暖奶油底」编辑；仍不合格则调整描述重生成。记下最终源图路径。

- [ ] **Step 2: 源图存入 `vibe_images/`**

```bash
TS=$(python3 -c 'import time,secrets; print(f"{int(time.time()*1000)}_{secrets.token_hex(4)}")')
cp "<eat_seaweed 最终源图路径>" "vibe_images/turtle_action_eat_seaweed_sheet_${TS}.png"
ls -1 vibe_images/turtle_action_eat_seaweed_sheet_*
```

记下实际文件名。

- [ ] **Step 3: 抠图 + 切片 + 校验**

```bash
mkdir -p /tmp/care-assets/eat_seaweed
python3 tools/cutout_background.py "vibe_images/<eat_seaweed 源图文件名>" /tmp/care-assets/eat_seaweed/sheet_cutout.png
python3 tools/slice_action_sheet.py /tmp/care-assets/eat_seaweed/sheet_cutout.png /tmp/care-assets/eat_seaweed/frames eat_seaweed
python3 - <<'PY'
from PIL import Image
import glob
for p in sorted(glob.glob("/tmp/care-assets/eat_seaweed/frames/*.png")):
    im = Image.open(p)
    print(p, im.size, im.mode, im.getchannel("A").getbbox())
PY
```

Expected: 四帧均 `(1024, 1024) RGBA` 且 alpha bbox 非空。用 `Read` 逐张查看四帧：透明底无奶油残留 / 无绿边洞、无水印、角色比例位置一致、海草完整。若浅色 / 高光部位被抠穿或残留，按「抠图管线注意事项」调整（提白 + 容差 24 / 去阴影编辑重跑）。

- [ ] **Step 4: 用户看图确认（门禁）**

把候选四帧 `/tmp/care-assets/eat_seaweed/frames/turtle_eat_seaweed_v1_01.png` … `_04.png` 用 `Read` 展示给用户，使用 `AskUserQuestion` 请用户确认（选项：采用 / 需调整）。**只有用户确认后才能进入 Step 5；要求调整则回到 Step 1–3 重新生成。**

- [ ] **Step 5: 归档、导入 imageset、更新清单**

```bash
mkdir -p art/actions
for n in 01 02 03 04; do
  cp "/tmp/care-assets/eat_seaweed/frames/turtle_eat_seaweed_v1_${n}.png" "art/actions/turtle_eat_seaweed_v1_${n}.png"
done
sips -g pixelWidth -g pixelHeight -g hasAlpha art/actions/turtle_eat_seaweed_v1_0*.png

cd VirtualPet/VirtualPet/Assets.xcassets
for n in 01 02 03 04; do
  name="turtle_eat_seaweed_${n}"
  mkdir -p "${name}.imageset"
  cp "../../../art/actions/turtle_eat_seaweed_v1_${n}.png" "${name}.imageset/${name}.png"
  cat > "${name}.imageset/Contents.json" <<EOF
{
  "images" : [
    {
      "filename" : "${name}.png",
      "idiom" : "universal"
    }
  ],
  "info" : {
    "author" : "xcode",
    "version" : 1
  }
}
EOF
done
cd -
ls VirtualPet/VirtualPet/Assets.xcassets | grep 'turtle_eat_seaweed_'
```

Expected: 4 个文件均 1024×1024；`Assets.xcassets` 出现 `turtle_eat_seaweed_01` … `_04` 4 个新 imageset。

在 `docs/art-assets.md` 的 M1 动作序列表之后、`## 家园场景图` 之前插入小节（若 Task 6/7 已建小节则沿用其表并加行）：

```markdown
## 道具专属演出序列（4 帧/套，2026-12-21 新增）

每套 4 帧均为 1024×1024 RGBA 透明 PNG，以现有 `turtle_eat` / `turtle_play` 2×2 套图为基准用 ImageGen 编辑替换道具（保持角色造型、画风、机位与四格布局），经 `tools/cutout_background.py` 抠透明底 + `tools/slice_action_sheet.py` 切片放大生成，已去除「AI 生成」水印；帧命名 `turtle_<主题>_v1_<帧号>.png`，App imageset 名为 `turtle_<主题>_<帧号>`。喂食 / 玩耍完成播放所选道具专属序列（皮球沿用 `turtle_play`；`turtle_eat` 仅作缺失兜底）。

| 主题 | 归档文件（art/actions/） | App imageset | 生成源图（vibe_images/） | 状态 |
|------|---------------------------|--------------|--------------------------|------|
| eat_seaweed | `turtle_eat_seaweed_v1_01.png` … `turtle_eat_seaweed_v1_04.png` | `turtle_eat_seaweed_01` … `turtle_eat_seaweed_04` | `<实际源图文件名>` | 已确认并入库（v1，待人工验收） |
```

- [ ] **Step 6: Commit**

```bash
git add vibe_images/turtle_action_eat_seaweed_sheet_*.png art/actions/turtle_eat_seaweed_v1_0*.png VirtualPet/VirtualPet/Assets.xcassets/turtle_eat_seaweed_0*.imageset docs/art-assets.md
git commit -m "feat(assets): 新增海草进食专属动画样片（eat_seaweed）"
```

---

### Task 6: 其余 5 套进食专属素材（批 A）

> **执行方式：主控直接执行；先看图确认（同 Task 5 Step 4 门禁）再归档。**

**Files:**
- Create: `vibe_images/turtle_action_<主题>_sheet_<ts>.png`（5 张源图）
- 确认后 Create: `art/actions/turtle_<主题>_v1_0{1..4}.png`、`VirtualPet/VirtualPet/Assets.xcassets/turtle_<主题>_0{1..4}.imageset/`（主题：`eat_seaweed_seed`、`eat_small_shrimp`、`eat_turtle_food`、`eat_fruit_platter`、`eat_seafood_feast`）
- Modify: `docs/art-assets.md`（登记 5 行）

- [ ] **Step 1: 逐套生成 2×2 套图（ImageGen）**

统一参数：`size`: `1024x1024`，`images`: `["/Users/stephenzhuang/workspace/qoderWorkspace/VirtualPet/vibe_images/turtle_action_eat_sheet_1797419571542_506bb2c3.png"]`，`prompt` 用「道具替换套图模板」，`{道具描述}` / `{四帧动作描述}` 取「11 个新主题与描述」表对应行。`name` 依次为 `turtle_eat_seaweed_seed_sheet`、`turtle_eat_small_shrimp_sheet`、`turtle_eat_turtle_food_sheet`、`turtle_eat_fruit_platter_sheet`、`turtle_eat_seafood_feast_sheet`。

每张生成后 `Read` 检查：2×2 四格等大无缝、同一角色、道具替换准确、纯色暖奶油底、无水印；有水印 / 阴影 / 背景不匀按模板编辑并复核；不合格调整描述重生成。记下每张最终源图路径。

- [ ] **Step 2: 源图存入 `vibe_images/`**

```bash
# 每张各跑一遍，TS 独立生成
TS=$(python3 -c 'import time,secrets; print(f"{int(time.time()*1000)}_{secrets.token_hex(4)}")')
cp "<主题 最终源图路径>" "vibe_images/turtle_action_<主题>_sheet_${TS}.png"
ls -1 vibe_images | grep -E 'turtle_action_(eat_seaweed_seed|eat_small_shrimp|eat_turtle_food|eat_fruit_platter|eat_seafood_feast)_sheet_'
```

记下 5 个实际源图文件名。

- [ ] **Step 3: 抠图 + 切片 + 校验**

```bash
for theme in eat_seaweed_seed eat_small_shrimp eat_turtle_food eat_fruit_platter eat_seafood_feast; do
  src=$(ls -t vibe_images/turtle_action_${theme}_sheet_*.png | head -n 1)
  mkdir -p "/tmp/care-assets/${theme}"
  python3 tools/cutout_background.py "$src" "/tmp/care-assets/${theme}/sheet_cutout.png"
  python3 tools/slice_action_sheet.py "/tmp/care-assets/${theme}/sheet_cutout.png" "/tmp/care-assets/${theme}/frames" "$theme"
done
python3 - <<'PY'
from PIL import Image
import glob
for d in sorted(glob.glob("/tmp/care-assets/eat_*/frames")):
    for p in sorted(glob.glob(d + "/*.png")):
        im = Image.open(p)
        print(p, im.size, im.mode, im.getchannel("A").getbbox())
PY
```

Expected: 20 帧均 `(1024, 1024) RGBA`、alpha bbox 非空。用 `Read` 逐帧查看透明底残留 / 破洞（浅色盘子、浅色道具注意抠穿），异常按「抠图管线注意事项」处理（提白 + 容差 24 / 去阴影编辑重跑 / 连通域清口袋）。

- [ ] **Step 4: 用户看图确认（门禁）**

把 5 套共 20 帧候选（`/tmp/care-assets/<主题>/frames/turtle_<主题>_v1_01..04.png`）用 `Read` 展示给用户，`AskUserQuestion` 请用户确认（采用 / 需调整）。未确认不得写入 `art/`；需调整的主题回到 Step 1–3 重做。

- [ ] **Step 5: 归档、导入 imageset、登记清单**

```bash
for theme in eat_seaweed_seed eat_small_shrimp eat_turtle_food eat_fruit_platter eat_seafood_feast; do
  for n in 01 02 03 04; do
    cp "/tmp/care-assets/${theme}/frames/turtle_${theme}_v1_${n}.png" "art/actions/turtle_${theme}_v1_${n}.png"
  done
done
sips -g pixelWidth -g pixelHeight -g hasAlpha art/actions/turtle_eat_seaweed_seed_v1_0*.png >/dev/null && echo ok

cd VirtualPet/VirtualPet/Assets.xcassets
for theme in eat_seaweed_seed eat_small_shrimp eat_turtle_food eat_fruit_platter eat_seafood_feast; do
  for n in 01 02 03 04; do
    name="turtle_${theme}_${n}"
    mkdir -p "${name}.imageset"
    cp "../../../art/actions/turtle_${theme}_v1_${n}.png" "${name}.imageset/${name}.png"
    cat > "${name}.imageset/Contents.json" <<EOF
{
  "images" : [
    {
      "filename" : "${name}.png",
      "idiom" : "universal"
    }
  ],
  "info" : {
    "author" : "xcode",
    "version" : 1
  }
}
EOF
  done
done
cd -
ls VirtualPet/VirtualPet/Assets.xcassets | grep -cE '^turtle_eat_(seaweed_seed|small_shrimp|turtle_food|fruit_platter|seafood_feast)_0[1-4]\.imageset$'
```

Expected: 输出 `20`。

在 `docs/art-assets.md`「道具专属演出序列」表中按上方命名补 5 行（`<实际源图文件名>` 填各自真实文件名，状态 `已确认并入库（v1，待人工验收）`）。

- [ ] **Step 6: 编译验证并 Commit**

Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'generic/platform=iOS Simulator' build 2>&1 | tail -n 25`
Expected: `** BUILD SUCCEEDED **`。

```bash
git add vibe_images/turtle_action_eat_*_sheet_*.png art/actions/turtle_eat_*_v1_0*.png VirtualPet/VirtualPet/Assets.xcassets/turtle_eat_*.imageset docs/art-assets.md
git commit -m "feat(assets): 新增 5 套食物专属进食动画（批 A）"
```

---

### Task 7: 5 套玩耍专属素材（批 B）

> **执行方式：主控直接执行；先看图确认（同 Task 5 Step 4 门禁）再归档。**

**Files:**
- Create: `vibe_images/turtle_action_<主题>_sheet_<ts>.png`（5 张源图）
- 确认后 Create: `art/actions/turtle_<主题>_v1_0{1..4}.png`、`VirtualPet/VirtualPet/Assets.xcassets/turtle_<主题>_0{1..4}.imageset/`（主题：`play_frisbee`、`play_blocks`、`play_puzzle`、`play_rc_sailboat`、`play_rc_submarine`）
- Modify: `docs/art-assets.md`（登记 5 行）

- [ ] **Step 1: 逐套生成 2×2 套图（ImageGen）**

统一参数：`size`: `1024x1024`，`images`: `["/Users/stephenzhuang/workspace/qoderWorkspace/VirtualPet/vibe_images/turtle_action_play_sheet_1797419625011_38c41126.png"]`（玩耍基准套图），`prompt` 用「道具替换套图模板」，`{道具描述}` / `{四帧动作描述}` 取「11 个新主题与描述」表对应行。`name` 依次为 `turtle_play_frisbee_sheet`、`turtle_play_blocks_sheet`、`turtle_play_puzzle_sheet`、`turtle_play_rc_sailboat_sheet`、`turtle_play_rc_submarine_sheet`。

每张生成后 `Read` 检查：2×2 四格等大无缝、同一角色、道具替换准确（原皮球完全移除）、纯色暖奶油底、无水印；有水印 / 阴影 / 背景不匀按模板编辑并复核；不合格调整描述重生成。记下每张最终源图路径。

- [ ] **Step 2: 源图存入 `vibe_images/`**

```bash
# 每张各跑一遍，TS 独立生成
TS=$(python3 -c 'import time,secrets; print(f"{int(time.time()*1000)}_{secrets.token_hex(4)}")')
cp "<主题 最终源图路径>" "vibe_images/turtle_action_<主题>_sheet_${TS}.png"
ls -1 vibe_images | grep -E 'turtle_action_(play_frisbee|play_blocks|play_puzzle|play_rc_sailboat|play_rc_submarine)_sheet_'
```

记下 5 个实际源图文件名。

- [ ] **Step 3: 抠图 + 切片 + 校验**

```bash
for theme in play_frisbee play_blocks play_puzzle play_rc_sailboat play_rc_submarine; do
  src=$(ls -t vibe_images/turtle_action_${theme}_sheet_*.png | head -n 1)
  mkdir -p "/tmp/care-assets/${theme}"
  python3 tools/cutout_background.py "$src" "/tmp/care-assets/${theme}/sheet_cutout.png"
  python3 tools/slice_action_sheet.py "/tmp/care-assets/${theme}/sheet_cutout.png" "/tmp/care-assets/${theme}/frames" "$theme"
done
python3 - <<'PY'
from PIL import Image
import glob
for d in sorted(glob.glob("/tmp/care-assets/play_*/frames")):
    for p in sorted(glob.glob(d + "/*.png")):
        im = Image.open(p)
        print(p, im.size, im.mode, im.getchannel("A").getbbox())
PY
```

Expected: 20 帧均 `(1024, 1024) RGBA`、alpha bbox 非空。用 `Read` 逐帧查看透明底残留 / 破洞，异常按「抠图管线注意事项」处理。

- [ ] **Step 4: 用户看图确认（门禁）**

把 5 套共 20 帧候选（`/tmp/care-assets/<主题>/frames/turtle_<主题>_v1_01..04.png`）用 `Read` 展示给用户，`AskUserQuestion` 请用户确认（采用 / 需调整）。未确认不得写入 `art/`；需调整的主题回到 Step 1–3 重做。

- [ ] **Step 5: 归档、导入 imageset、登记清单**

```bash
for theme in play_frisbee play_blocks play_puzzle play_rc_sailboat play_rc_submarine; do
  for n in 01 02 03 04; do
    cp "/tmp/care-assets/${theme}/frames/turtle_${theme}_v1_${n}.png" "art/actions/turtle_${theme}_v1_${n}.png"
  done
done
sips -g pixelWidth -g pixelHeight -g hasAlpha art/actions/turtle_play_frisbee_v1_0*.png >/dev/null && echo ok

cd VirtualPet/VirtualPet/Assets.xcassets
for theme in play_frisbee play_blocks play_puzzle play_rc_sailboat play_rc_submarine; do
  for n in 01 02 03 04; do
    name="turtle_${theme}_${n}"
    mkdir -p "${name}.imageset"
    cp "../../../art/actions/turtle_${theme}_v1_${n}.png" "${name}.imageset/${name}.png"
    cat > "${name}.imageset/Contents.json" <<EOF
{
  "images" : [
    {
      "filename" : "${name}.png",
      "idiom" : "universal"
    }
  ],
  "info" : {
    "author" : "xcode",
    "version" : 1
  }
}
EOF
  done
done
cd -
ls VirtualPet/VirtualPet/Assets.xcassets | grep -cE '^turtle_play_(frisbee|blocks|puzzle|rc_sailboat|rc_submarine)_0[1-4]\.imageset$'
```

Expected: 输出 `20`。

在 `docs/art-assets.md`「道具专属演出序列」表中补 5 行（主题按上列顺序，`<实际源图文件名>` 填真实文件名，状态 `已确认并入库（v1，待人工验收）`）。

- [ ] **Step 6: 编译验证并 Commit**

Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'generic/platform=iOS Simulator' build 2>&1 | tail -n 25`
Expected: `** BUILD SUCCEEDED **`。

```bash
git add vibe_images/turtle_action_play_*_sheet_*.png art/actions/turtle_play_*_v1_0*.png VirtualPet/VirtualPet/Assets.xcassets/turtle_play_*.imageset docs/art-assets.md
git commit -m "feat(assets): 新增 5 套玩具专属玩耍动画（批 B）"
```

---

### Task 8: 素材入库核对测试 + 清单合计更新

**Files:**
- Modify: `VirtualPet/VirtualPetTests/StageActionTests.swift`（新增第 7 个用例 + `import UIKit`）
- Modify: `docs/art-assets.md`（合计行 156 → 200、新增 44 个 imageset 说明）

- [ ] **Step 1: 新增入库核对测试**

`StageActionTests.swift` 顶部加 `import UIKit`（放在 `import XCTest` 之后），并在类内追加：

```swift
    /// 专属前缀名打错在运行时只会静默回退通用序列，这里直接核对 11 套 × 4 帧是否真入库
    func testAllItemSpecificAnimationFramesAreBundled() {
        for item in ItemCatalog.foods {
            for index in 1...4 {
                let frame = String(format: "turtle_eat_%@_%02d", item.id, index)
                XCTAssertNotNil(UIImage(named: frame), "进食专属动画帧未入库：\(frame)")
            }
        }
        for item in ItemCatalog.toys where item.id != "ball" {
            for index in 1...4 {
                let frame = String(format: "turtle_play_%@_%02d", item.id, index)
                XCTAssertNotNil(UIImage(named: frame), "玩耍专属动画帧未入库：\(frame)")
            }
        }
        for index in 1...4 {
            XCTAssertNotNil(UIImage(named: String(format: "turtle_eat_%02d", index)), "进食兜底帧未入库")
            XCTAssertNotNil(UIImage(named: String(format: "turtle_play_%02d", index)), "玩耍兜底 / 皮球帧未入库")
        }
    }
```

- [ ] **Step 2: 运行单测验证（应为 190 个全绿）**

Run（后台）: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests 2>&1 | tail -n 40`
Expected: `** TEST SUCCEEDED **`，共 190 个用例（189 + 入库核对 1），0 失败。

- [ ] **Step 3: `docs/art-assets.md` 合计行更新**

把文末合计段落（`已导入 `Assets.xcassets`，共 156 个 imageset：…` 一整段）替换为：

```markdown
已导入 `Assets.xcassets`，共 200 个 imageset：24 个基础动作序列帧 imageset（`turtle_{idle,hello,eat,bath,play,sleep}_{01..04}`）、84 个忙碌活动专属序列帧 imageset（21 个活动主题 `turtle_<主题>_{01..04}`）、44 个道具专属演出序列帧 imageset（11 个道具主题 `turtle_{eat,play}_<主题>_{01..04}`，见「道具专属演出序列」表）、5 个家园场景 imageset（`home_lv1_cardboard`、`home_lv2_leaves`、`home_lv3_shells`、`home_lv4_coral`、`home_lv5_palace`）、15 个活动地点场景 imageset（`scene_street` 等，见上表）、1 个领养场景 imageset（`adopt_nest`）、3 个宠物蛋三态 imageset（`turtle_egg_01` … `turtle_egg_03`）、23 个商品美术 imageset（`item_<商品id>`，16 消耗品 + 6 装饰品 + `item_hospital`）与 1 个启动屏居中图 imageset（`launch_mascot`）；另有 `AppIcon.appiconset`（应用图标 `turtle_appicon_v1.png`，深色 / 着色外观槽位暂留空由系统自动处理）与 `launch_background` colorset（启动屏背景色）。App 采用版本：序列帧 v1（含 21 套忙碌活动动画、11 套道具专属演出动画（待人工验收））、Lv1 场景图 v1、领养场景 v1、宠物蛋三态 v2（待人工验收）；Lv2–Lv5 场景图 v1（待人工验收）；15 张活动地点场景 v1（待人工验收）；应用图标 v1（待人工验收）；启动屏素材 v1（待人工验收）；商品美术 23 张 v1（待人工验收）。
```

- [ ] **Step 4: Commit**

```bash
git add VirtualPet/VirtualPetTests/StageActionTests.swift docs/art-assets.md
git commit -m "test: 核对 11 套道具专属演出帧入库并更新素材清单合计"
```

---

### Task 9: 全量验证与收尾文档同步

**Files:**
- Modify: `docs/architecture.md`（§3 资源行 156→200、§3 测试表与合计 182→190、§4 当前资源状态、§6 偏差表）
- Modify: `docs/acceptance-checklist.md`（新增 L 节，待人工验收）
- Modify: `AGENTS.md`、`.qoder/rules/00-project-overview.md`（状态与测试数同步）

- [ ] **Step 1: `docs/architecture.md` 计数与偏差表同步**

（a）§3 表 `Assets.xcassets/` 行：`156 个 imageset：24 个基础动作序列帧（\`turtle_{idle,hello,eat,bath,play,sleep}_{01..04}\`）+ 84 个忙碌活动循环序列帧（\`turtle_<主题>_{01..04}\`，21 主题）+` 替换为 `200 个 imageset：24 个基础动作序列帧（\`turtle_{idle,hello,eat,bath,play,sleep}_{01..04}\`）+ 84 个忙碌活动循环序列帧（\`turtle_<主题>_{01..04}\`，21 主题）+ 44 个道具专属演出序列帧（\`turtle_<主题>_{01..04}\`，11 主题：\`eat_<食物id>\` 6 套 + \`play_<玩具id>\` 5 套）+`。

（b）§3 测试表 `CareInteractionRulesTests.swift` 行替换为：

```markdown
| `VirtualPet/VirtualPetTests/CareInteractionRulesTests.swift` | 喂食嘴边命中与按舞台边长缩放、玩耍上滑比例阈值、洗澡累计距离与完成阈值、泡泡进度 6 等分 | 5 |
```

并在其下紧接新增一行：

```markdown
| `VirtualPet/VirtualPetTests/StageActionTests.swift` | 进食 / 玩耍道具专属前缀映射（皮球沿用 `turtle_play`）、缺帧回退通用前缀、`hello` / `bath` 固定前缀不查资源、全目录食物玩具映射、每帧时长、11 套 44 帧与兜底帧已入库 | 7 |
```

（c）`单元测试合计 **182** 个（2026-12-21 实测：0 失败，0 跳过）。` 改为 `单元测试合计 **190** 个（2026-12-21 实测：0 失败，0 跳过）。`；`（182 个单元测试，0 失败）` 改为 `（190 个单元测试，0 失败）`。

（d）§4「当前资源状态」条目：`24 个基础序列帧 + 84 个忙碌循环序列帧 +` 改为 `24 个基础序列帧 + 84 个忙碌循环序列帧 + 44 个道具专属演出序列帧 +`；`（共 156 个，已导入 \`Assets.xcassets\`）` 改为 `（共 200 个，已导入 \`Assets.xcassets\`）`；末尾 `（忙碌动画与活动地点场景为 2026-12-17 新增；` 改为 `（忙碌动画与活动地点场景为 2026-12-17 新增；11 套道具专属演出序列为 2026-12-21 新增，采用前经用户看图确认，待人工验收；`。

（e）§6 偏差表「测试数量」行：`+ 收尾评审补强 10 个 − 已删除模板占位 2 个），全部通过` 改为 `+ 收尾评审补强 10 个 + 照料轻交互重做与道具专属演出 8 个 − 已删除模板占位 2 个），全部通过`；并在表尾追加一行：

```markdown
| 照料轻交互重做与道具专属演出 | 原整屏暗色遮罩轻交互（固定 SF Symbol / 圆点、上滑无引导）+ 通用 4 帧吃草莓 / 玩皮球演出 | 2026-12-21 按设计重做：`CareInteractionOverlay` 改为挂在 `stage(_:)` 渐隐遮罩之后的舞台内轻交互层，元素按舞台边长比例围绕乌龟定位并改用商品美术图 `item_<id>` + 道具名胶囊，玩耍加目标标记 / 轨迹 / 手势提示 / 「上滑抛出」，成功判定瞬间轻触感（`.sensoryFeedback(.impact(weight: .light))`），减弱动态效果降级，取消移到舞台右上角且成功过渡中禁用，轻交互期间隐藏生病浮层条；`CareInteractionRules` 改为比例阈值 + 泡泡进度；`StageAction` 携带 itemID 并经 `animationPrefix(hasFrames:)` 映射专属前缀、缺帧回退 `turtle_eat` / `turtle_play`；新增 11 套 × 4 帧素材（44 帧，用户看图确认后入库，待人工验收）；不改存档 / 数值 / 规则 |
```

- [ ] **Step 2: `docs/acceptance-checklist.md` 新增 L 节**

在文件末尾追加：

```markdown

## L. 照料轻交互重做与道具专属演出动画（2026-12-21，待人工验收）

> 设计见 `docs/superpowers/specs/2026-12-21-care-interaction-redesign-design.md`；已通过编译与 190 项单元测试；以下 UI / 动画 / 触觉项目由用户模拟器 / 真机人工验收（AI 不宣称已验证）。

- [ ] 进入喂食 / 洗澡 / 玩耍轻交互时交互元素在舞台方形区域内围绕乌龟呈现，舞台与乌龟完整可见不压暗，顶部 HUD / 四维条可见，取消按钮在舞台右上角
- [ ] iPad 与横屏下轻交互元素仍贴合乌龟位置（按舞台边长比例换算）
- [ ] 喂食：食物为所选食物商品美术图，跟手拖动到嘴边目标圈（虚线圆环 + 高亮 + 脉动），松开命中即食物收拢到嘴边后完成；未命中弹回；左上角显示道具名胶囊与「拖到嘴边」短标签
- [ ] 洗澡：所选清洁用品图在舞台底部中央，滑动擦 6 颗泡泡按进度依次破裂消失，滑动约 0.58 × 舞台边长后完成；左上角道具名胶囊与「滑动擦泡泡」短标签
- [ ] 玩耍：玩具为所选玩具商品美术图，头顶有虚线目标标记、向上轨迹与循环上滑箭头提示及「上滑抛出」短标签；按住上滑超过阈值松手后玩具沿弧线飞向目标标记并完成；未达阈值弹回
- [ ] 手势成功判定通过瞬间触发一次轻触感；进入成功过渡后取消按钮禁用；中途取消不扣道具、状态不变
- [ ] 开启「减弱动态效果」：无脉动 / 循环箭头 / 吸入与飞行过渡，静态箭头与短标签保留
- [ ] 轻交互期间动作栏锁定、生病提示条与低值气泡隐藏，结束后恢复
- [ ] 喂食完成播放所选食物专属进食动画（6 种食物各不相同）；玩耍完成播放所选玩具专属玩耍动画（皮球沿用原动画，其余 5 种各不同）；缺失素材回退通用动画不空白
- [ ] 11 套道具专属动画画风与既有素材一致、无「AI 生成」水印
```

- [ ] **Step 3: `AGENTS.md` / `.qoder/rules/00-project-overview.md` 状态同步**

两处都是把 `182 项单元测试` / `182 项单测` 改为 `190 项单元测试`（按实际输出记数），并在描述 2026-12-21 已实现功能处（`节奏校准与轻量玩法（…，2026-12-21，待人工验收）`）之后追加 `、照料轻交互重做与道具专属演出动画（舞台内轻交互层、所选道具美术与道具名胶囊、玩耍上滑引导、触觉反馈、11 套道具专属 4 帧序列（6 种食物 + 5 种新玩具，皮球沿用 `turtle_play`），2026-12-21，待人工验收）`。

（同步 `memory` 中项目笔记如有需要可不管，非仓库文件。）

- [ ] **Step 4: 最终验证并 Commit**

Run:
```bash
xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'generic/platform=iOS Simulator' build 2>&1 | tail -n 25
xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests 2>&1 | tail -n 40
```
Expected: `** BUILD SUCCEEDED **` 且 `** TEST SUCCEEDED **`（190 个单元测试，0 失败）。

```bash
git add docs/architecture.md docs/acceptance-checklist.md AGENTS.md .qoder/rules/00-project-overview.md
git commit -m "docs: 同步照料轻交互重做架构、测试计数与验收清单"
```

- [ ] **Step 5: 收尾自检**

```bash
git status --short
git log --oneline -8
```
Expected: 工作区干净；本计划产生 8 个提交（Task 1 / 2 / 3 / 4 / 5 / 6 / 7 / 8 / 9 中的 Task 2–4 为三个独立提交，共 9 个提交）：`docs: 主规格与架构先行回写…`、`refactor: 轻交互规则…`、`feat: 道具专属演出前缀映射…`、`feat: 照料轻交互改为舞台内层…`、3 个素材提交、入库测试提交、收尾文档提交。对照设计文档 §6 六条验收标准逐条核对并回报用户（人工验收项按 L 节留给用户）。
