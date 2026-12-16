# VirtualPet 数据模型与规则实现事实源（M1）

- 状态：M1 实现事实源（以实际代码为准）
- 适用范围：存档结构 `schemaVersion = 1`，对应代码 `VirtualPet/VirtualPet/Domain/`（`GameState.swift`、`ItemCatalog.swift`、`GameRules+Time.swift`、`GameRules+Actions.swift`）、`Services/SaveRepository.swift`、`Store/GameStore.swift`
- 与需求规格的关系：需求（玩法、数值基线、验收标准）的唯一事实源是 `docs/superpowers/specs/2026-12-16-virtualpet-game-design.md`；本文件记录**当前代码的实际实现**（字段、默认值、解码兜底、规则数值、目录表）。字段或结构变更须先更新本文件（M2/M3 扩展时同步扩展），再改代码
- 架构与分层见 `docs/architecture.md`

---

## 1. `GameState` JSON 字段表

`GameState`、`PetStats`、`ActivityState` 定义于 `Domain/GameState.swift`，均为 `nonisolated` 值类型并实现 `Codable, Equatable`。

| 字段 | 类型 | 默认值（新建档） | 解码行为（`init(from:)`） |
|------|------|------------------|---------------------------|
| `schemaVersion` | `Int` | `1` | `decodeIfPresent ?? 1`；读档时先由 `VersionProbe` 单独探测，`> 1` 返回 `.unsupportedVersion` 并只读阻塞（见第 2 节） |
| `createdAt` | `Date` | 建档时刻 `now` | 缺失回退 `Date()`；也是 `lastUpdatedAt` 缺失时的回退值 |
| `lastUpdatedAt` | `Date` | 等于 `createdAt` | 缺失回退 `createdAt`；语义为**上次结算时间**（离线结算与在线推进的起点） |
| `petName` | `String` | 领养必填（去首尾空白后非空） | 缺失回退 `"小龟"`（兼容旧档 / 缺字段）；领养写入走 `GameRules.validateName` 与 `makeInitialState`，去首尾空白后为空则拒绝建档 |
| `stats.satiety` | `Double` | `80` | 逐字段 `decodeIfPresent ?? 80`，解码钳制到 `0...100` |
| `stats.cleanliness` | `Double` | `80` | 逐字段 `decodeIfPresent ?? 80`，解码钳制到 `0...100` |
| `stats.mood` | `Double` | `80` | 逐字段 `decodeIfPresent ?? 80`，解码钳制到 `0...100` |
| `stats.energy` | `Double` | `80` | 逐字段 `decodeIfPresent ?? 80`，解码钳制到 `0...100` |
| `stats.health` | `Double` | `100` | 逐字段 `decodeIfPresent ?? 100`，解码钳制到 `0...100`；M1 无健康结算规则，仅存储 |
| `activity` | `ActivityState`（`String` 枚举） | `.idle` | 缺失回退 `.idle`；合法值 `idle` / `sleeping` / `working` / `studying` / `adventuring`。M1 仅 `idle` / `sleeping` 参与时间推进；其余 3 个为预留枚举值，其时间结算属于后续里程碑（`advance` 遇到它们直接返回、不推进数值） |
| `activityID` | `String?` | `nil` | 缺失为 `nil`；M1 未使用 |
| `activityEndAt` | `Date?` | `nil` | 缺失为 `nil`；M1 未使用 |
| `currency` | `Int` | `100` | 缺失回退 `100`；解码 `max(0, …)`（负数钳制为 0） |
| `inventory` | `[String: Int]` | `[:]` | 缺失回退 `[:]`；解码丢弃 `value <= 0` 的条目；**不校验也不丢弃未知 itemID**（原样保留） |
| `ownedDecorations` | `[String]` | `[]` | 缺失回退 `[]`；**解码按原样保留，不去重**；重复预防在购买路径（`purchaseDecoration` 用 `contains` 检查）；未知 ID 保留在存档中，但 UI 经 `ItemCatalog.ownedDecorations(in:)` 查目录时被忽略 |
| `growthXp` | `Int` | `0` | 缺失回退 `0`；解码 `max(0, …)` |

补充说明：

- `stats` 整体缺失时回退默认 `PetStats()`（80 / 80 / 80 / 80 / 100）；`PetStats` 内部按字段单独兜底与钳制。
- 编解码使用 `JSONEncoder` / `JSONDecoder` **默认策略**（未自定义 `dateEncodingStrategy` / `dateDecodingStrategy`，`Date` 以默认数值时间表示）。
- 解码失败（如类型不匹配、非法枚举值、非法 JSON）会抛错，由存档层按「损坏」处理（见第 2 节），不会把缺字段的旧档判为损坏。
- 初始建档值即 `GameState(createdAt:petName:)`：贝壳 100、背包空、四维 80/80/80/80、健康 100、活动空闲、成长值 0、无装饰品；领养时 `petName` 已去除首尾空白。

---

## 2. 存档规则（`SaveRepository` / `GameStore`）

### 2.1 `SaveLoadResult`

定义于 `Services/SaveRepository.swift`：

| case | 含义 |
|------|------|
| `.empty` | 存档文件不存在 |
| `.loaded(GameState)` | 成功解码存档 |
| `.corrupted(backupURL: URL?)` | 读档或解析失败；`backupURL` 为损坏文件移走后的备份路径，移动失败时为 `nil` |
| `.unsupportedVersion(Int)` | 探测到 `schemaVersion > currentVersion`（当前 `currentVersion = 1`），携带读到的版本号 |

### 2.2 `JSONFileSaveRepository`

- 默认路径：`Application Support/VirtualPet/save.json`（`FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!` + `VirtualPet/` + `save.json`）；`fileURL` 与 `FileManager` 可注入用于测试。
- **`save(_:)`**：先 `createDirectory(at: 父目录, withIntermediateDirectories: true)` 创建目录，再 `JSONEncoder().encode(state)`，最后 `data.write(to: fileURL, options: .atomic)` 原子写入（不留下半截文件）。
- **`load()`** 顺序：
  1. 文件不存在 → `.empty`。
  2. 读取文件数据；用 `VersionProbe`（仅含可选 `schemaVersion`）先做版本探测：
     - `schemaVersion > 1` → `.unsupportedVersion(version)`，**不修改、不覆盖原文件**（只读阻塞）；该检查先于完整 `GameState` 解码，因此高版本 + 非法正文仍返回 `.unsupportedVersion`。
     - `schemaVersion` 缺失或为 `null` 时按低版本处理，继续解码 `GameState`（解码时回退为 `1`）。
     - `schemaVersion` 字段类型非法（导致 `VersionProbe` 解码抛错）→ 进入损坏处理。
  3. 解码 `GameState` 成功 → `.loaded(state)`。
  4. 上述任一步（读文件 / 探测 / 解码）抛错 → 损坏处理：把原文件移动到**同目录** `save.corrupt-<毫秒时间戳>.json`（时间戳为 `Int(Date().timeIntervalSince1970 * 1000)`），返回 `.corrupted(backupURL:)`；若移动本身失败，返回 `.corrupted(backupURL: nil)`，原文件保留不删除（不静默丢档）。

### 2.3 `GameStore` 读档与落盘

- `loadInitial()`（初始化时执行）：
  - `.empty` → `state = nil`（进入领养流程，不落盘）。
  - `.loaded` → 先 `GameRules.settleOffline(&loaded, at: clock.now)` 做离线结算与时钟回退处理，再写入 `state` 并立即 `persist()`。
  - `.corrupted` → `state = nil`，`notice = "存档损坏，已重新开始"`（忽略 `backupURL` 值；`RootView` 弹窗提示后进入领养流程）。
  - `.unsupportedVersion` → `state = nil`、`isBlocked = true`、`notice = "存档版本过高，无法读取"`（`RootView` 显示阻塞文案，不进入领养）。
- `persist()`：`guard let state, !isBlocked else { return }`，然后 `try? repository.save(state)`。
  - `isBlocked` 时禁止任何落盘（`completeOnboarding` 也被 `isBlocked` 拦截），不覆盖高版本原文件。
  - **已知限制（如实记录）**：写入错误当前被 `try?` 吞掉，无用户提示与重试；`persist()` 每次调用都会重写整个 `save.json`。

---

## 3. 时间规则（`GameRules+Time.swift`）

常量：`maxOfflineInterval = 7 * 24 * 60 * 60 = 604800` 秒；离线保底 `offlineFloor = 10.0`；低值阈值 `lowStatThreshold = 20.0`；睡眠精力恢复 `20.0 / 小时`；醒来成长值 `3`；边界吸附精度 `boundaryEpsilon = 1e-9`。

### 3.1 清醒空闲衰减（`activity == .idle`）

| 维度 | 速率（每小时） | 说明 |
|------|----------------|------|
| 饱食 `satiety` | −4 | 分段步进，越过阈值 20 与 floor 边界时切换 / 收敛 |
| 清洁 `cleanliness` | −3 | 同上 |
| 精力 `energy` | −4 | |
| 心情 `mood` | −3 基础 | 附加：`satiety <= 20` 时额外 −2 / 小时；`cleanliness <= 20` 时额外 −2 / 小时；两项可叠加（最高 −7 / 小时） |
| 健康 `health` | 不变 | M1 不结算健康 |

- 低值判定为 **`<= 20`**（对吸附后的值判定；2026-12-16 已按实现将规格 4.3 统一为 `≤ 20`）；阈值跨越被分段精确处理：`advanceIdleStep` 先吸附边界值（见下），再取「到达阈值 / floor 边界或剩余时长」的最小步长推进，循环直至时间耗尽。
- **边界吸附**：计算前与写回后，把饱食 / 清洁在 `[20, floor]` 附近、心情 / 精力在 `[floor]` 附近、误差 ≤ `1e-9` 的值吸附到边界，避免浮点累积误差（如 `20.000000000000014`）导致后续时段被跳过或阈值误判。
- 保底语义（`decayed`）：`lowerBound = min(value, floor)`，结果 `max(lowerBound, value - rate * hours)`——保底**只阻止继续下降，绝不抬高已低于 floor 的值**。
  - 在线推进（`tick` / `mutate`）传入 `floor = 0`，衰减最低到 `0`；数值上限 100 由读档钳制、动作封顶与睡眠精力封顶保证。
  - 离线结算传入 `floor = 10`。
- 数值在分段内不越过 0/100；`advance` 主循环条件 `remaining > 0.000001` 且最多 10,000 次迭代；`seconds <= 0` 直接返回。
- 非 `idle` 且非 `sleeping` 的活动（`working` / `studying` / `adventuring`）：`advance` 直接返回，不推进数值（预留，属后续里程碑）。

### 3.2 睡眠（`activity == .sleeping`）

- 进入：空闲且精力 < 100 时调用 `sleep`；醒来：精力回满 100 自动醒，或手动 `wake`。
- 睡眠中每小时：
  - 精力 **+20**（封顶 100）；
  - 饱食 **−2**（受当前 `floor` 约束）；
  - 清洁 **−1.5**（受当前 `floor` 约束）；
  - 心情**不衰减**（不结算心情，附加衰减不生效）；
  - 健康不变。
- 分段：以「精力回满所需时长」为步长（`hoursToFull = (100 - energy) / 20`），到点吸附为 100 并自动唤醒；若时间未到则按剩余时长结算后继续睡眠。精力 ≥ 100 进入时立即自动唤醒。
- 唤醒（自动或手动）：`activity = .idle`，`growthXp += 3`；离线结算中自动醒后的剩余时长按清醒空闲规则继续结算。
- 离线睡眠的饱食 / 清洁同样走 `decayed`：floor 10 只阻止继续下降，若睡眠开始前已低于 10 不会被抬高。

### 3.3 离线结算与时钟回退

- `offlineInterval(from:to:)`：`min(max(0, end - start), 604800)`——负区间归 0，单次封顶 7 天。
- `settleOffline(_:at:)`：
  - `now < state.lastUpdatedAt`（时钟回退）→ 不结算衰减，仅 `lastUpdatedAt = now`；
  - 否则 `elapsed = offlineInterval(from: lastUpdatedAt, to: now)`，`advance(&state, by: elapsed, floor: 10)`，然后 `lastUpdatedAt = now`。
- 调用时机：`GameStore.loadInitial()`（读档成功）与 `handleForeground()`（`.active`）。

### 3.4 在线推进与 `mutate` 时间补齐（`GameStore`）

| 入口 | 行为 |
|------|------|
| `tick()`（`RootView` 每 1 秒 `.task` 调用） | `guard isForeground, var current = state else { return }`；`delta = now - lastUpdatedAt`：`delta < 0` → `lastUpdatedAt = now` 并 `state` 写回 + `persist()`（不衰减）；`delta == 0` → 直接返回（不落盘）；`delta > 0` → `advance(&current, by: delta, floor: 0)`，`lastUpdatedAt = now`，`persist()` |
| `mutate(_:)`（所有意图入口共用） | `guard var current = state else { return false }`；`delta > 0` → 先 `advance(by: delta, floor: 0)` 并把 `lastUpdatedAt = now`；`delta < 0` → 仅把 `lastUpdatedAt = now`（不衰减）；随后执行意图闭包，写回 `state` 并 `persist()`，返回 `error == nil`。**无论意图成功与否都会落盘**（时间为先补齐的部分；意图失败时除时间补齐外不改其他字段，也不向 UI 返回错误详情） |
| `handleForeground()` | `isForeground = true`；有存档时 `settleOffline(at: now)` + `persist()` |
| `handleBackground()` | `isForeground = false`；`persist()` |

- `isForeground` 默认为 `true`；`tick()` 在 `isForeground == false` 时不会推进行为，防止回到前台后 tick 先于 `scenePhase == .active` 的回调执行，用在线规则（floor 0）绕过离线保底（floor 10）。

---

## 4. 动作与购买规则（`GameRules+Actions.swift`）

### 4.1 起名与建档

- `validateName(_:)`：去除首尾空白与换行；为空返回 `nil`，否则返回 trim 后的名字。
- `makeInitialState(name:now:)`：名字非法返回 `nil`；否则返回 `GameState(createdAt: now, petName: trimmedName)`。

### 4.2 动作表

所有动作要求 `activity == .idle`（`wake` 除外）；条件不满足或校验失败返回 `GameRuleError`，状态不变（`mutate` 仍会落盘已补齐的时间）。

| 动作 | Store 方法 | GameRules 方法 | 可用条件 | 校验顺序 / 效果 | 成长值 |
|------|-----------|----------------|----------|------------------|--------|
| 打招呼 | `greet()` | `canGreet` / `greet` | `idle && mood < 95` | 不满足 → `.conditionNotMet`；`mood = min(100, mood + 5)` | +2 |
| 喂食 | `feed(itemID:)` | `canFeed` / `feed` | `idle && satiety < 95` | 1) 条件不满足 → `.conditionNotMet`；2) 商品不存在或 `kind != .food` → `.unknownItem`；3) `inventory[itemID] <= 0` → `.itemMissing`；4) 扣 1 个；`satiety = min(100, +item.satiety)`，`mood = min(100, +item.mood)` | +10 |
| 洗澡 | `bath(itemID:)` | `canBath` / `bath` | `idle && cleanliness < 95` | 1) `.conditionNotMet`；2) 不存在或 `kind != .cleaner` → `.unknownItem`；3) `.itemMissing`；4) 扣 1 个；`cleanliness = min(100, +item.cleanliness)`，`mood = min(100, +item.mood)` | +10 |
| 玩耍 | `play(itemID:)` | `canPlay` / `play` | `idle && energy >= 15` | 1) `.conditionNotMet`；2) 不存在或 `kind != .toy` → `.unknownItem`；3) `.itemMissing`；4) 扣 1 个；`mood = min(100, +item.mood)`，`energy = max(0, energy - 15)` | +5 |
| 睡觉 | `sleep()` | `canSleep` / `sleep` | `idle && energy < 100` | 不满足 → `.conditionNotMet`；`activity = .sleeping`（不立即加成长值） | 醒来 +3 |
| 唤醒 | `wake()` | `canWake` / `wake` | `activity == .sleeping` | 不满足 → `.conditionNotMet`；`activity = .idle` | +3 |

道具消耗（`consume`）：`remaining = count - 1`；`remaining > 0` 写回数量，否则移除该 key（背包不保留 0 值条目）。

### 4.3 购买

| 动作 | Store 方法 | GameRules 方法 | 校验顺序与效果 |
|------|-----------|----------------|----------------|
| 购买消耗品 | `buyConsumable(itemID:)` | `purchaseConsumable` | 1) 商品不在 `ItemCatalog.allConsumables` → `.unknownItem`；2) `currency < price` → `.insufficientShells`；3) `currency -= price`，`inventory[itemID] += 1` |
| 购买装饰品 | `buyDecoration(itemID:)` | `purchaseDecoration` | 顺序固定：1) 不在 `ItemCatalog.decorations` → `.unknownItem`；2) `ownedDecorations.contains(itemID)` → `.alreadyOwned`；3) `currency < price` → `.insufficientShells`；4) `currency -= price`，`ownedDecorations.append(itemID)`。永久拥有、纯外观、不入背包、不可重复购买、不可消耗 |

### 4.4 `GameRuleError`

`invalidName`、`notIdle`、`conditionNotMet`、`itemMissing`、`insufficientShells`、`alreadyOwned`、`unknownItem`。

- 说明：当前规则实现中未返回 `invalidName` 与 `notIdle`（取名校验用 `Optional` 表达；非空闲动作通过 `canX` 条件返回 `.conditionNotMet`）；两者为已声明的保留 case，后续里程碑如需要可直接使用。

---

## 5. 商品目录（`ItemCatalog.swift`）

`ConsumableItem` 字段：`id`、`name`、`price`、`kind`（`food` / `cleaner` / `toy`）、`categoryName`、`satiety`、`cleanliness`、`mood`。
`DecorationItem` 字段：`id`、`name`、`price`、`categoryName`、`symbolName`。
辅助：`allConsumables`（foods + cleaners + toys）、`consumable(id:)`、`decoration(id:)`、`ownedDecorations(in:)`（按目录顺序返回已拥有的装饰品，自动忽略未知 ID 与重复值）。

`effectText`：仅拼接非零效果，用「、」连接，格式为 `饱食 +N` / `清洁 +N` / `心情 +N`（N 取 `Int(...)`）。装饰品在 UI 中固定显示「纯外观展示」。

### 5.1 食品（6 种，喂食消耗 1 个）

| id | 名称 | 价格 | 分类 | 饱食 | 心情 |
|----|------|------|------|------|------|
| `seaweed_seed` | 海草种子 | 3 | 零食 | +10 | — |
| `small_shrimp` | 小虾米 | 4 | 零食 | +15 | +1 |
| `seaweed` | 海草 | 8 | 食物 | +30 | — |
| `turtle_food` | 龟粮 | 12 | 食物 | +40 | +3 |
| `fruit_platter` | 水果拼盘 | 25 | 大餐 | +50 | +8 |
| `seafood_feast` | 海鲜大餐 | 60 | 大餐 | +80 | +15 |

### 5.2 清洁用品（3 种，洗澡消耗 1 个）

| id | 名称 | 价格 | 分类 | 清洁 | 心情 |
|----|------|------|------|------|------|
| `soap` | 普通香皂 | 6 | 清洁用品 | +30 | — |
| `bubble_bath` | 泡泡浴液 | 15 | 清洁用品 | +50 | +5 |
| `spa_package` | SPA 套餐 | 40 | 清洁用品 | +100 | +10 |

### 5.3 玩具（6 种，玩耍消耗 1 个且精力 −15）

| id | 名称 | 价格 | 分类 | 心情 |
|----|------|------|------|------|
| `ball` | 皮球 | 10 | 运动玩具 | +35 |
| `frisbee` | 飞盘 | 16 | 运动玩具 | +45 |
| `blocks` | 积木 | 20 | 益智玩具 | +50 |
| `puzzle` | 拼图 | 28 | 益智玩具 | +60 |
| `rc_sailboat` | 遥控帆船 | 40 | 模型玩具 | +70 |
| `rc_submarine` | 遥控潜水艇 | 55 | 模型玩具 | +85 |

### 5.4 装饰品（6 种，永久拥有、纯外观、无数值加成、不入背包、不可重复购买）

| id | 名称 | 价格 | 分类 | SF Symbol |
|----|------|------|------|-----------|
| `shell_wind_chime` | 贝壳风铃 | 30 | 挂饰 | `bell.fill` |
| `starfish_painting` | 海星挂画 | 50 | 挂饰 | `star.fill` |
| `seaweed_pot` | 海草盆栽 | 40 | 摆件 | `leaf.fill` |
| `coral_ornament` | 珊瑚摆件 | 80 | 摆件 | `crown.fill` |
| `warm_night_light` | 暖光小夜灯 | 60 | 氛围 | `lightbulb.fill` |
| `starlight_projector` | 星空投影灯 | 100 | 氛围 | `sparkles` |

---

## 6. 代码引用的图片资源名与 M1 资源状态

代码按以下 imageset 名引用（已导入 `Assets.xcassets`）：

- 序列帧（6 套 × 4 帧 = 24 个 imageset）：`turtle_idle_01..04`、`turtle_hello_01..04`、`turtle_eat_01..04`、`turtle_bath_01..04`、`turtle_play_01..04`、`turtle_sleep_01..04`；帧命名规则 `%@_%02d`（前缀 + 两位帧号，固定 4 帧/套）。
- 家园场景图（1 个 imageset）：`home_lv1_cardboard`（宠物页舞台背景，`Image("home_lv1_cardboard")`）。

### M1 当前资源状态

- **Task 0 素材已完成归档与导入（2026-12-16）**：24 帧动作序列（`art/actions/turtle_<主题>_v1_<帧号>.png`）与 Lv1 场景图（`art/scenes/home_lv1_v1.png`）已入库，并在 `Assets.xcassets` 导入对应的 25 个 imageset。
- `docs/art-assets.md` 已登记这些素材、生成源图与 App 采用版本（序列帧 v1、Lv1 场景图 v1）；清单为素材的单一事实源。

---

## 7. 后续里程碑字段（M1 模型中不存在，不提前预留）

以下字段属于 M2 / M3 需求，**当前 `GameState` 解码结构中均不存在**，M2/M3 实现时再扩展模型、迁移策略与本文件：

- M2：`attributes`（`intelligence` / `physique` / `charm`）、`education`、`daily`（`date` / `taskProgress` / `taskClaimed`）、`onboarding.step`、`sicknessAidUsed`、`achievements`、`counters`
- M3：`generation`、`lineage`、`homeLevel`、`codex`、`unlockedTitles`、`equippedTitle`、`memoir`
- M4：设置（音效 / BGM 开关）本地持久化（按规格独立于存档）

---

## 8. M1 已知限制与延后项

- **未实现系统**：健康 / 生病 / 治疗与求助、成长阶段与等级（成长值仅累加与存储，不推导阶段 / 等级，界面不显示）、打工、学习与属性 / 学历、冒险、联赛、日常任务 / 新手任务链 / 成就、图鉴 / 称号 / 回忆录、家园升级（Lv2–Lv5 与加成，宠物页固定显示「纸箱小窝 Lv.1」）、音效 / BGM、设置页（含重置存档）、生蛋传承 / 世代。
- `activity` 的 `working` / `studying` / `adventuring` 仅有枚举定义，`advance` 对其不推进数值；`activityID` / `activityEndAt` 字段 M1 未使用。
- 无每日重置（日常任务属 M2）。
- 在线 tick 每秒落盘一次（`GameStore.tick()` 每次 `delta > 0` 都 `persist()`）；当前存档 < 2KB，性能可接受，M2 如需调整落盘频率须先与用户确认并同步本文件与 `docs/architecture.md`。
- 前后台处理采用 `isForeground` 守卫 + `handleBackground()` / `handleForeground()`，与计划中的 `saveNow()` 不同（原因见 `docs/architecture.md`「与计划的偏差」）。
- 存档写入错误被 `try?` 吞掉，无失败提示或重试（读档错误的 `notice` 仅覆盖损坏与高版本两种情况）。
- 美术素材（Task 0）已归档并导入；模拟器人工验收（计划 Task 10 Step 4）待用户执行确认。
