# 照料轻交互重做与道具专属演出动画设计

- 日期：2026-12-21
- 状态：已与用户确认设计（2026-12-21），待实现
- 关系：本设计细化并修订需求规格 `docs/superpowers/specs/2026-12-16-virtualpet-game-design.md` 的 4.6、10、12、13 节中轻交互与照料演出相关条目（实现完成后同步回写主规格）；与主规格冲突处以本设计为准
- 范围：喂食 / 洗澡 / 玩耍三项轻交互的界面与操作重做（嵌入舞台、所选道具美术、引导与进度反馈、触觉反馈、道具名标签）、11 套道具专属动作序列素材（6 套进食 + 5 套玩耍；皮球沿用现有玩耍动画）与对应演出映射；不改存档 / 数值 / 规则

---

## 1. 目标与范围

**现状问题**

- 互动区域不合理：`CareInteractionOverlay` 是整屏暗色遮罩，元素按屏幕中心固定偏移摆放，与舞台上乌龟位置无关；交互时乌龟被压暗且元素漂在屏幕中间，iPad / 横屏下对不上
- 互动图标不用所选道具：交互层只接收 `kind`，喂食固定绿叶 SF Symbol、玩耍固定橙色圆点、洗澡硬编码白泡泡
- 玩具玩法无引导：判定是上滑 100pt，但画面上只有一个小圆点，没有方向、目标或手势提示
- 演出与所选道具无关：`turtle_eat` 4 帧固定抱草莓啃，`turtle_play` 4 帧固定玩皮球

**目标**

- 轻交互在舞台内、围绕乌龟进行，一眼看懂怎么操作
- 交互元素使用当前所选道具美术
- 喂什么食物播什么食物的吃动画；玩什么玩具播什么玩具的玩耍动画
- 成功时有触觉反馈与连贯过渡

**范围内**

- 轻交互层移入宠物舞台；喂食 / 洗澡 / 玩耍三项的交互元素、目标、手势判定、引导提示、进度反馈与成功过渡
- 互动元素改用商品美术图（`item_<id>`）与道具名小标签
- 新增 11 套道具专属 4 帧序列动画（44 帧）与演出映射 / 缺失兜底
- 触觉反馈
- 相关测试与文档同步

**范围外（本次不做）**

- 不改存档结构、`GameState`、数值规则、道具消耗与库存、商品价格
- 不改道具选择面板 `ItemPickerSheet` 的流程
- 不改洗澡演出动画（`turtle_bath` 对 3 种清洁用品通用）
- 不新增音频、不新增第三方依赖

---

## 2. 舞台内轻交互层

### 2.1 呈现位置

- `CareInteractionOverlay` 由整屏遮罩改为挂在宠物舞台方形区域（`PetHomeView.stage(_:)`）内的轻交互层；去掉全屏黑罩与顶层 `.overlay` 挂载
- 层叠顺序：轻交互层挂在舞台渐隐遮罩（`sceneFadeMask` / `sceneFadeMaskHorizontal`）之后（以 `.overlay` 加在被遮罩的舞台视图上），元素不被渐隐冲淡；仍限定在舞台方形区域内
- 轻交互期间：舞台与乌龟完整可见（不压暗）；顶部 HUD / 四维条保持可见；动作栏仍由 `isLocked`（`interaction != nil`）禁用；生病提示条与低值气泡一样在 `isLocked` 期间隐藏（结束后恢复，避免与道具名标签 / 取消按钮重叠；生病时空闲态仍可喂食 / 洗澡，故该组合可达）
- 取消按钮：舞台右上角，沿用「取消」`GameSecondaryButtonStyle(fontSize: 13)`，热区 ≥ 44pt；取消只关闭轻交互层，不调 store、不消耗道具、不加数值（与现状一致）；手势成功判定通过、进入成功过渡后取消按钮禁用，避免「已触发成功反馈但未结算」
- 布局坐标系：以舞台正方形边长 `S` 为基准；所有归一化坐标**原点为左上角、y 轴自顶向下**（与 SwiftUI 坐标一致）；宠物锚点与 `PetStageScene` 一致：宠物方格边长 `p = 0.55 × S × stageScale`，中心位于 `(0.5S, 0.68S)`；交互元素位置按 `S`、`p` 的比例换算，随成长阶段缩放与 iPad / 横屏自适应；下文 pt 数仅供参考，一律以比例常量为准
- 道具名小标签：舞台左上角胶囊显示当前所选道具名称（如「海草」），样式沿用 HUD 胶囊（card 底 + cardStroke 描边、`.game(11, weight: .bold)`）

### 2.2 喂食

- 元素：
  - 所选食物美术图（透明底 `item_<id>`，边长约 `0.20S`）位于舞台底部中央 `(0.5S, 0.86S)`
  - 目标圈位于乌龟嘴边（宠物方格归一化坐标，原点左上、y 自顶向下，约 `(0.40, 0.37)`，随 `p` 换算），圆环半径 `0.13S`（约 97pt 直径 @ 374pt 舞台）：虚线圆环 + 半透明高亮 + 脉动
  - 短标签「拖到嘴边」
- 手势：按住食物图拖动（食物跟手，热区 ≥ 44pt）；食物中心距嘴边目标点 ≤ `0.13S` 时目标圈高亮放大；松手满足命中判定即成功，否则食物弹回起点
- 成功过渡：食物向嘴边收拢（约 0.15 秒）→ 调 `onSuccess` 结算并播放该食物专属进食动画
- 判定（纯函数）：`isFeedDropComplete(distanceFromTarget:stageSide:)`；阈值 `feedTargetRadiusRatio = 0.13`

### 2.3 洗澡

- 元素：
  - 6 颗泡泡分布在乌龟头部与身体周围（以宠物方格中心区域为基准，随 `p` 换算）
  - 所选清洁用品美术图（透明底 `item_<id>`，边长约 `0.17S`）置于舞台底部中央作为当前工具（不参与拖动）
  - 短标签「滑动擦泡泡」
- 手势：在舞台任意位置按住滑动（`contentShape` 覆盖整舞台）；累计滑动距离按 `accumulatedBathDistance` 累加，累计需要距离为 `0.58S`（约 217pt @ 374pt 舞台）
- 进度：`progress = min(1, 累计距离 / (0.58S))`；6 颗泡泡按进度依次擦破消失（第 i 颗在 `progress ≥ i/6` 时消失，消失为放大淡出）；最后 1 颗擦破即成功
- 成功：调 `onSuccess` 结算并播放 `turtle_bath`（不变）
- 判定（纯函数）：`bathRequiredDistance(stageSide:)`、`isBathComplete(distance:stageSide:)`、`poppedBubbleCount(progress:total:)`（0 → 0，1/6 → 1，5/6 → 5，1 → 6）

### 2.4 玩耍

- 元素：
  - 所选玩具美术图（透明底 `item_<id>`，边长约 `0.20S`）位于舞台底部中央 `(0.5S, 0.86S)`
  - 目标标记位于乌龟头顶上方 `(0.5S, 0.32S)`：虚线圆形标记（半径约 `0.10S`）
  - 从玩具指向目标标记的向上虚线轨迹 + 上滑手势提示动画（手形 / 箭头向上循环，reduceMotion 时静态）
  - 短标签「上滑抛出」
- 手势：按住玩具拖动（跟手，可略随手指旋转）；上滑位移超过阈值（`−dy > 0.27S`，约 101pt @ 374pt 舞台）后松手即成功，未达阈值松手则玩具弹回起点
- 成功过渡：玩具沿弧线飞向目标标记（约 0.25 秒）并缩小淡出 → 调 `onSuccess` 结算并播放该玩具专属玩耍动画
- 判定（纯函数）：`playDragThresholdRatio = 0.27`、`isPlayDragComplete(dy:stageSide:)`

### 2.5 通用反馈

- 触觉反馈：轻交互成功判定通过瞬间触发一次系统轻触感（`.sensoryFeedback(.impact(weight: .light), trigger:)`）
- 减弱动态效果（`accessibilityReduceMotion`）：关闭脉动、循环手势提示与吸入 / 飞行过渡（改为直接切换或淡出）；静态箭头与短标签保留
- 无障碍：食物 / 玩具元素提供 `accessibilityLabel`（如「海草，拖到小龟嘴边喂食」「皮球，上滑抛出」）；取消按钮热区 ≥ 44pt
- 无失败判定、无惩罚：未达阈值一律弹回；成功即由 `PetHomeView.complete(_:)` 调 store 扣道具、结算并落盘（时机不变）
- `CareInteractionRules` 只接收舞台边长与手势数据，不依赖 UI 框架，可单测

---

## 3. 互动元素使用所选道具

- 轻交互层接收完整 `CareInteractionRequest`（`kind` + `itemID`），经 `ItemCatalog.consumable(id:)` 读取道具名称、商品美术与色调；拖拽 / 展示元素直接显示透明底商品美术图 `item_<id>`，不再使用固定 SF Symbol
- 喂食：食材图；洗澡：清洁用品图（配合乌龟身上泡泡）；玩耍：玩具图
- 道具名小标签显示 `item.name`

---

## 4. 道具专属演出动画

### 4.1 映射规则

| 道具 | 动作 | 动画前缀（App imageset = 前缀 + `_01..04`） | 素材 |
|------|------|-----------------------------------------------|------|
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

- `StageAction` 改为携带 itemID：`.eat(itemID:)` / `.play(itemID:)`（`.hello` / `.bath` 不变）；演出时长 4 帧 × 0.3 秒 = 1.2 秒（与现状一致）
- 映射与缺失兜底（纯函数，可单测）：`StageAction.animationPrefix(hasFrames:)` 接收可注入的 `hasFrames: (String) -> Bool` 判定（检查该前缀 4 帧 imageset 是否齐全）；主前缀齐全时返回主前缀（`.eat` → `turtle_eat_<itemID>`；`.play` → `ball` 用 `turtle_play`，其余 `turtle_play_<itemID>`），否则回退旧 `turtle_eat` / `turtle_play`；`.hello` / `.bath` 返回固定前缀不参与兜底。资源存在性检查只由 `PetHomeView` 传入（沿用现有 `hasAllFrames`），SpriteKit 层不感知资源存在性，避免两层重复实现
- 旧素材：`turtle_eat_v1_*`（草莓）与 `turtle_play_v1_*`（皮球）保留归档；`turtle_play_v1` 仍作为皮球专属演出；`turtle_eat_v1` 仅作缺失兜底，不再用于正常喂食

### 4.2 素材生成与入库

- 新增 11 套主题（各 4 帧，共 44 帧，1024×1024 RGBA 透明底）：`eat_seaweed_seed`、`eat_small_shrimp`、`eat_seaweed`、`eat_turtle_food`、`eat_fruit_platter`、`eat_seafood_feast`、`play_frisbee`、`play_blocks`、`play_puzzle`、`play_rc_sailboat`、`play_rc_submarine`
- 生成方式：以现有 `turtle_eat` / `turtle_play` 2×2 套图为基准，用 ImageGen 编辑替换道具（保持角色形象、画风、机位、四格布局一致；无「AI 生成」水印）；每套源图存 `vibe_images/`
- 处理与归档：`tools/cutout_background.py` 抠透明底 → `tools/slice_action_sheet.py` 切片放大 → 归档 `art/actions/turtle_<主题>_v1_01..04.png` → 导入 `Assets.xcassets`（imageset `turtle_<主题>_01..04`）→ 更新 `docs/art-assets.md` 与 `.qoder/rules/40-art-assets.md` 主题登记
- 采用前向用户展示预览确认；入库后按 `待人工验收` 标记，由用户真机 / 模拟器验收

---

## 5. 涉及文件与测试

- Domain：`CareInteractionRules.swift`（按舞台比例的阈值、目标命中、泡泡进度纯函数；替换旧固定像素阈值函数）
- Features/Pet：`CareInteractionOverlay.swift`（重做为舞台内轻交互层）、`PetHomeView.swift`（舞台内挂载与入参、传 `hasAllFrames` 做演出映射、隐藏生病提示条、触觉）、`PetStageScene.swift`（`StageAction` 携带 itemID、`animationPrefix(hasFrames:)` 映射与兜底）
- 测试：`CareInteractionRulesTests.swift` 更新为新阈值 / 命中 / 泡泡进度用例；新增 `StageAction` 前缀映射与兜底用例（`hasFrames` 注入 false 模拟素材缺失）
- 文档：主规格 4.6 / 10 / 12 / 13 与变更记录、`docs/architecture.md`、`docs/art-assets.md`、`.qoder/rules/40-art-assets.md`、`docs/acceptance-checklist.md`、`AGENTS.md`、`.qoder/rules/00-project-overview.md`
- 不改：`GameRules*`、`GameState*`、`GameStore`（意图签名不变）、`ItemPickerSheet`、`ItemCatalog`（读取既有字段）、音频

---

## 6. 验收标准

1. 进入喂食 / 洗澡 / 玩耍轻交互时，交互元素在舞台内围绕乌龟呈现，不压暗全屏，取消按钮在舞台右上角；iPad 与横屏下元素仍贴合乌龟
2. 三项轻交互的拖拽 / 展示元素为所选道具的商品美术图，左上角显示道具名标签
3. 玩具轻交互有向上轨迹、目标标记、手势提示与「上滑抛出」短标签；上滑过阈值松手后玩具飞向目标并完成；喂食命中嘴边目标圈成功；洗澡滑动 6 颗泡泡依次擦破后成功；未达阈值均回弹，取消不消耗
4. 喂食完成后播放所选食物专属进食动画；玩耍完成后播放所选玩具专属玩耍动画（皮球沿用现有动画）；缺失素材时回退通用动画不空白
5. 轻交互成功时触发一次轻触感；开启减弱动态效果时提示动画与过渡静止 / 简化
6. 单测覆盖新的 `CareInteractionRules` 纯函数与 `StageAction` 映射；全量单测通过；模拟器编译通过
