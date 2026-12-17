# 开局领养分幕式开场 实现计划

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 把首次启动的领养从占位椭圆 + 转圈升级为四幕式小开场（相遇 → 取名 → 破壳 → 初见）：场景美术 + 宠物蛋三态 + 破壳动画 + 绘本旁白 + 步骤提示 + 2 个新音效，生蛋传承复用同一破壳演出。

**Architecture:** 纯 UI 层改造，不动 `GameStore` / `GameRules` / 数据模型 / 存档格式。新增 `OnboardingCopy`（文案模板）、`AdoptionSceneView`（场景 + 蛋/小龟前景 + 粒子 + 旁白/气泡卡片）、`HatchPerformanceView`（约 4 秒单时间线破壳演出，开局幕 3 与生蛋传承共用），重写 `OnboardingView` 为四幕容器，`GenerationNamingView` 确认取名后整屏复用 `HatchPerformanceView`。建档仍只在幕 4「带{名字}回家」调用 `store.completeOnboarding(name:)`。

**Tech Stack:** Swift + SwiftUI（iOS 27.2+，`SWIFT_DEFAULT_ACTOR_ISOLATION=MainActor`）、SpriteKit（复用现有 `PetStageView` / `PetStageScene`）、AVFoundation（复用 `AudioController`）、`TimelineView` + `Canvas` 程序绘制粒子、`tools/generate_audio.py` 合成音效、ImageGen + Python PIL 抠图产出美术素材。

**设计事实源：** `docs/superpowers/specs/2026-12-17-onboarding-opening-design.md`（与主规格冲突处以它为准）。动手前先通读该设计文档 §3–§12。

---

## 开工前必读（上下文速查）

- 规则：`.qoder/rules/10-change-management.md`（文档先行、提交规范）、`40-art-assets.md`（素材归档、用户看图确认门）、`50-testing.md`（构建 / 单测命令）
- 现有文件（将被改 / 被复用）：
  - `VirtualPet/VirtualPet/Domain/GameEvents.swift`：`nonisolated enum SoundEffect`（当前 12 个 case + `resourceName` switch）
  - `VirtualPet/VirtualPet/Features/Onboarding/OnboardingView.swift`：占位实现（椭圆 + TextField + 1.2s 转圈 `EggHatchAnimation`，待整体重写，`EggHatchAnimation` 删除）
  - `VirtualPet/VirtualPet/Features/Archive/GenerationNamingView.swift`：取名页 + `isHatching` 1.2s 转圈，待改为复用 `HatchPerformanceView`
  - `VirtualPet/VirtualPet/Features/Pet/PetStageView.swift`：`PetStageView(loop: StageLoop, action: StageAction?, stageScale: Double = 1)`；**只在 `.onChange(of: action)` 时 `scene.playOnce(action)`**，所以小龟出场时先传 `action: nil`，稍后再切 `.hello` 才会触发单次打招呼
  - `VirtualPet/VirtualPet/Store/GameStore.swift`：`completeOnboarding(name:) -> Bool`、`breedNextGeneration(name:) -> Bool`、`playUISound(_ effect: SoundEffect)`（经 `onSound` → `AudioController.play`，自动受设置页音效开关控制）
  - `VirtualPet/VirtualPet/Domain/GameRules+Progress.swift`：`GameRules.validateGenerationName(_ raw: String, previousName: String) -> String?`（返回 trim 后的合法名字）
  - `tools/generate_audio.py`：Python 标准库合成 WAV → `afconvert` 转 `.m4a`，输出到 `VirtualPet/VirtualPet/Audio/`；已有辅助函数 `note(freq, dur, amp, attack, decay, harmonics, vib, vib_rate)`、`water_noise(dur, amp, tau, smooth, seed)`、`mix(buf, start_sec, samples)`、`buf_for(dur)`；音色常量 `BELL` / `WARM` / `SOFT`；`SFX` 字典注册全部短音效
- 图像环境：`python3` 有 PIL 11.3.0（无 numpy）；`sips` 可用；无 ImageMagick
- 素材规格：序列帧 / 蛋三态 1024×1024 RGBA 透明底 PNG；`adopt_nest` 场景 1024×1536 竖构图 PNG
- 验证命令（非交互，Bash 设 `timeout: 600000`）：
  - 编译：`xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'generic/platform=iOS Simulator' build 2>&1 | tail -n 25`
  - 单测：`xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests 2>&1 | tail -n 40`
- 本特性**不改业务逻辑、不新增单元测试**（设计 §10 已确认：现有 112 项单测全绿即可）；每个代码任务的验证落点是「编译通过」，最后任务跑全量单测
- 每完成一个任务提交一次 commit（Conventional Commits，中文描述，逐条对照实际改动）

---

## 文件结构总览

| 文件 | 动作 | 职责 |
|------|------|------|
| `VirtualPet/VirtualPet/Domain/GameEvents.swift` | 改 | `SoundEffect` 增加 `.crack` / `.hatch` |
| `tools/generate_audio.py` | 改 | 新增 `sfx_crack()` / `sfx_hatch()` 合成函数并注册到 `SFX`；docstring 12 → 14 |
| `VirtualPet/VirtualPet/Audio/sfx_crack.m4a`、`sfx_hatch.m4a` | 新增 | 2 个新音效（脚本生成） |
| `tools/cutout_background.py` | 新增 | PIL 纯色背景抠图脚本（蛋三态用） |
| `vibe_images/*.png`（4 张） | 新增 | ImageGen 源图存档 |
| `art/scenes/adopt_nest_v1.png` | 新增 | 领养场景正式素材 |
| `art/actions/turtle_egg_v1_01.png` … `_03.png` | 新增 | 宠物蛋三态正式素材（抠好透明底） |
| `VirtualPet/VirtualPet/Assets.xcassets/{adopt_nest,turtle_egg_01,turtle_egg_02,turtle_egg_03}.imageset/` | 新增 | 4 个 imageset |
| `VirtualPet/VirtualPet/Features/Onboarding/OnboardingCopy.swift` | 新增 | 文案模板 + `{名字}` 插值 |
| `VirtualPet/VirtualPet/Features/Onboarding/AdoptionSceneView.swift` | 新增 | 场景组合 + `AdoptionSceneMetrics` + `SparkleParticles` + `NarrationCard` + `SpeechBubble` |
| `VirtualPet/VirtualPet/Features/Onboarding/HatchPerformanceView.swift` | 新增 | 破壳演出：`HatchPhase` + `HatchEggView` + `HatchBurstView` + 时间线 |
| `VirtualPet/VirtualPet/Features/Onboarding/OnboardingView.swift` | 重写 | 四幕容器 `OnboardingAct` + 步骤点 + 取名 + 主按钮 + `BreathingEggView`；删除 `EggHatchAnimation` |
| `VirtualPet/VirtualPet/Features/Archive/GenerationNamingView.swift` | 改 | 确认取名后整屏 `HatchPerformanceView`，结束后 `breedNextGeneration(name:)` |
| `docs/art-assets.md` | 改 | 新素材 4 行 + 音频 2 行 + imageset 数 29 → 33 |
| `.qoder/rules/40-art-assets.md` | 改 | 登记主题 `egg`（3 状态）与场景 `adopt_nest`（1024×1536 例外） |
| `docs/architecture.md` | 改 | Onboarding 文件与职责、UI 瞬时状态、音效 14 种、资源数、偏差表 |
| `docs/acceptance-checklist.md` | 改 | A 节重写、F/G/I 节更新 |
| `AGENTS.md`、`.qoder/rules/00-project-overview.md` | 改 | 当前阶段补一行「开局领养分幕式开场已实现（2026-12-17）」 |

**明确不改**：`GameStore.swift`、`GameRules*.swift`、`GameStateModels.swift`、`SaveRepository.swift`、`SettingsStore.swift`、`PetStageView.swift`、`PetStageScene.swift`、`RootView.swift`、`docs/data-model.md`、主规格 `docs/superpowers/specs/2026-12-16-virtualpet-game-design.md`（设计确认时已同步）。

---

### Task 1: 破壳音效（`SoundEffect.crack` / `.hatch` + 合成脚本 + 音频文件 + 清单音频行）

**Files:**
- Modify: `VirtualPet/VirtualPet/Domain/GameEvents.swift`
- Modify: `tools/generate_audio.py`
- Create: `VirtualPet/VirtualPet/Audio/sfx_crack.m4a`、`VirtualPet/VirtualPet/Audio/sfx_hatch.m4a`（脚本生成）
- Modify: `docs/art-assets.md`（音频表）

- [ ] **Step 1: 扩展 `SoundEffect`**

在 `VirtualPet/VirtualPet/Domain/GameEvents.swift` 中把枚举首行与 `resourceName` switch 改为：

```swift
nonisolated enum SoundEffect: String, CaseIterable, Equatable {
    case tap, purchase, feed, bath, play, hello, sleep, wake, levelUp, claim, sick, heal, crack, hatch

    var resourceName: String {
        switch self {
        case .tap: return "sfx_tap"
        case .purchase: return "sfx_purchase"
        case .feed: return "sfx_feed"
        case .bath: return "sfx_bath"
        case .play: return "sfx_play"
        case .hello: return "sfx_hello"
        case .sleep: return "sfx_sleep"
        case .wake: return "sfx_wake"
        case .levelUp: return "sfx_levelup"
        case .claim: return "sfx_claim"
        case .sick: return "sfx_sick"
        case .heal: return "sfx_heal"
        case .crack: return "sfx_crack"
        case .hatch: return "sfx_hatch"
        }
    }
}
```

- [ ] **Step 2: 更新 `tools/generate_audio.py` 的 docstring**

把开头第 4 行 `输出：VirtualPet/VirtualPet/Audio/ 下 12 个 sfx_*.m4a + bgm_main.m4a` 改为：

```
输出：VirtualPet/VirtualPet/Audio/ 下 14 个 sfx_*.m4a + bgm_main.m4a
```

- [ ] **Step 3: 在 `tools/generate_audio.py` 中新增两个合成函数**

在 `sfx_heal()` 函数之后、`# MARK: - BGM` 注释之前插入：

```python
def sfx_crack():
    buf = buf_for(0.32)
    mix(buf, 0.0, water_noise(0.12, amp=0.22, tau=0.035, smooth=0.55, seed=11))
    mix(buf, 0.0, note(1650.00, 0.06, amp=0.30, attack=0.002, decay=0.018, harmonics=BELL))
    mix(buf, 0.11, water_noise(0.16, amp=0.28, tau=0.04, smooth=0.6, seed=13))
    mix(buf, 0.11, note(1380.00, 0.08, amp=0.26, attack=0.002, decay=0.022, harmonics=BELL))
    return buf


def sfx_hatch():
    buf = buf_for(0.82)
    mix(buf, 0.0, water_noise(0.20, amp=0.30, tau=0.06, smooth=0.5, seed=17))
    mix(buf, 0.0, glide(520.00, 1040.00, 0.18, amp=0.20, attack=0.005, decay=0.10))
    for idx, freq in enumerate((523.25, 659.25, 783.99, 1046.50)):
        mix(buf, 0.12 + idx * 0.08, note(freq, 0.20, amp=0.34, attack=0.004, decay=0.085, harmonics=BELL))
    mix(buf, 0.44, note(1318.51, 0.34, amp=0.32, attack=0.005, decay=0.14, harmonics=BELL))
    return buf
```

在 `SFX` 字典末尾（`"sfx_heal": sfx_heal,` 之后）追加：

```python
    "sfx_crack": sfx_crack,
    "sfx_hatch": sfx_hatch,
```

- [ ] **Step 4: 运行脚本生成音频并确认增量**

Run:
```bash
cd /Users/stephenzhuang/workspace/qoderWorkspace/VirtualPet && python3 tools/generate_audio.py && git status --short VirtualPet/VirtualPet/Audio
```
Expected: 输出列表含 `sfx_crack.m4a`、`sfx_hatch.m4a` 两行且字节数 > 1000；`git status` 只显示 `?? VirtualPet/VirtualPet/Audio/sfx_crack.m4a` 与 `?? VirtualPet/VirtualPet/Audio/sfx_hatch.m4a`。
若已有 `sfx_*.m4a` 显示被修改（编码器元数据差异），执行 `git checkout -- VirtualPet/VirtualPet/Audio/<被修改的文件>` 恢复原文件，本次只新增两个音效。

- [ ] **Step 5: 更新 `docs/art-assets.md` 音频表**

在音频表 `sfx_heal.m4a` 行之后（`bgm_main.m4a` 之前）插入两行：

```markdown
| `sfx_crack.m4a` | 0.32s | 两下短促蛋壳轻响（噪声 + 高频短音） | 破壳演出裂纹阶段（约 1.0s；开局第 3 幕与生蛋传承共用） |
| `sfx_hatch.m4a` | 0.82s | 破壳声 + 上行琶音欢呼收束 | 破壳演出破壳 / 出场阶段（约 2.0s；开局第 3 幕与生蛋传承共用） |
```

- [ ] **Step 6: 编译验证**

Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'generic/platform=iOS Simulator' build 2>&1 | tail -n 25`
Expected: 末尾 `** BUILD SUCCEEDED **`，0 错误。

- [ ] **Step 7: 提交**

```bash
git add VirtualPet/VirtualPet/Domain/GameEvents.swift tools/generate_audio.py VirtualPet/VirtualPet/Audio/sfx_crack.m4a VirtualPet/VirtualPet/Audio/sfx_hatch.m4a docs/art-assets.md
git commit -m "feat(audio): 新增破壳音效 sfx_crack / sfx_hatch 并扩展 SoundEffect"
```

---

### Task 2: 生成领养场景与宠物蛋三态候选素材（ImageGen + 去水印 + 抠图 + 用户看图确认）

> **执行方式：本任务必须由主控直接执行（不要派后台子代理）**：Step 6 需要把候选图展示给用户并等待确认（规则：素材采用前需给用户看图确认）。未经用户确认，禁止进入 Task 3。

**Files:**
- Create: `tools/cutout_background.py`
- Create: `vibe_images/adopt_nest_scene_<时间戳>_<哈希>.png` 等 4 张源图存档
- 中间产物：`/tmp/onboarding-assets/egg01.png`、`egg02.png`、`egg03.png`（抠图候选，不进仓库）

- [ ] **Step 1: 写抠图脚本 `tools/cutout_background.py`**

```python
#!/usr/bin/env python3
"""将纯色背景素材抠成透明底 RGBA PNG（PIL）。

用法：python3 tools/cutout_background.py <输入.png> <输出.png> [容差=48]
做法：取顶部两角平均色为背景色，从四边向内 flood fill 剔除与背景色接近（RGB 绝对差之和 ≤ 容差）
的连通区域；紧邻透明区的 1px 保留边缘按与背景色距离映射半透明 alpha。
"""
import sys
from collections import deque

from PIL import Image


def cutout(src_path, dst_path, tolerance=48):
    image = Image.open(src_path).convert("RGBA")
    width, height = image.size
    px = image.load()
    bg = tuple((px[0, 0][i] + px[width - 1, 0][i]) // 2 for i in range(3))

    def is_bg(x, y):
        r, g, b, _ = px[x, y]
        return abs(r - bg[0]) + abs(g - bg[1]) + abs(b - bg[2]) <= tolerance

    visited = [[False] * width for _ in range(height)]
    queue = deque()
    for x in range(width):
        for y in (0, height - 1):
            if not visited[y][x] and is_bg(x, y):
                visited[y][x] = True
                queue.append((x, y))
    for y in range(height):
        for x in (0, width - 1):
            if not visited[y][x] and is_bg(x, y):
                visited[y][x] = True
                queue.append((x, y))
    while queue:
        x, y = queue.popleft()
        for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if 0 <= nx < width and 0 <= ny < height and not visited[ny][nx] and is_bg(nx, ny):
                visited[ny][nx] = True
                queue.append((nx, ny))

    for y in range(height):
        for x in range(width):
            if visited[y][x]:
                px[x, y] = (0, 0, 0, 0)

    edge = []
    for y in range(height):
        for x in range(width):
            if visited[y][x]:
                continue
            for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if 0 <= nx < width and 0 <= ny < height and visited[ny][nx]:
                    edge.append((x, y))
                    break
    for x, y in edge:
        r, g, b, _ = px[x, y]
        dist = abs(r - bg[0]) + abs(g - bg[1]) + abs(b - bg[2])
        alpha = max(40, min(255, int(255 * dist / (tolerance * 2))))
        px[x, y] = (r, g, b, alpha)

    image.save(dst_path)


def main():
    if len(sys.argv) < 3:
        print(__doc__)
        sys.exit(1)
    tolerance = int(sys.argv[3]) if len(sys.argv) > 3 else 48
    cutout(sys.argv[1], sys.argv[2], tolerance)


if __name__ == "__main__":
    main()
```

- [ ] **Step 2: 生成领养场景候选（ImageGen）**

调用 `ImageGen` 工具：
- `name`: `adopt_nest_scene`
- `size`: `1024x1536`
- `images`: `["/Users/stephenzhuang/workspace/qoderWorkspace/VirtualPet/art/scenes/home_lv1_v1.png"]`
- `prompt`:

```
竖构图 2:3，暖色 3D 黏土玩具质感的场景插画，参考第一张图的圆润黏土建模、柔和暖光与奶油色调。午后的窗台一角：浅色木质窗台桌面，背景是奶油色墙面和一扇透进暖阳的窗户，窗边挂着半透明纱帘，旁边有一盆小绿植；画面中央偏下放着一个空着的米色针织软垫小窝（圆形蓬松软垫，中央微微凹陷，供一颗蛋安放）。画面中不要出现蛋、乌龟、任何动物、人物、文字、字母、标志、水印；主体居中构图，四周柔和留白，光线温暖柔和，景深自然。
```

用 `Read` 查看返回图：确认无水印、软垫位于中央偏下（约画面高度 60%–65% 处）且画面里没有蛋 / 乌龟 / 文字。
若出现「AI 生成」水印：再调一次 `ImageGen`（`name`: `adopt_nest_scene_clean`，`size`: `1024x1536`，`images`: `[带水印图路径]`，`prompt`: `只移除画面右下角的水印文字，画面其它所有内容、构图、颜色、光照完全保持不变，不要添加任何新元素。`），`Read` 复核无水印后用新图作为最终源图。
（若多轮去除仍不干净或构图不合格，重新生成整张。）

- [ ] **Step 3: 生成完整蛋候选（ImageGen）**

调用 `ImageGen`：
- `name`: `turtle_egg_whole`
- `size`: `1024x1024`
- `images`: `["/Users/stephenzhuang/workspace/qoderWorkspace/VirtualPet/art/concepts/turtle_chibi_base_v2.png"]`
- `prompt`:

```
Q 版 3D 黏土玩具质感的乌龟蛋，参考第一张图的圆润黏土材质、柔和暖光与奶油色调。一颗完整的奶油色椭圆蛋直立在画面正中央，蛋壳表面有柔和细腻的哑光质感，点缀几处浅棕色小圆斑；蛋占画面高度约 65%；背景是绝对平整的纯绿色（chroma key，纯 #00FF00），无阴影、无投影、无渐变、无地面、无文字、无水印。
```

`Read` 查看：蛋居中、完整无裂纹、背景为均匀纯绿（无阴影 / 渐变）、无水印；若有水印用同样方式做一次「只移除右下角水印」的编辑并复核。记录最终源图路径。

- [ ] **Step 4: 生成裂纹蛋与破壳空壳候选（图生图，保证同机位）**

1. 裂纹蛋：`ImageGen`（`name`: `turtle_egg_cracked`，`size`: `1024x1024`，`images`: `[Step 3 的完整蛋最终源图路径]`），`prompt`:

```
严格基于第一张图修改：同一颗奶油色带浅棕斑点的乌龟蛋，位置、大小、角度、光照与纯绿色（#00FF00）背景完全一致；只在蛋壳中部增加一条清晰、锯齿状的深色裂纹（从蛋壳一侧延伸到另一侧），蛋仍保持完整外形；其它所有内容保持不变，无文字、无水印。
```

`Read` 复核：同机位、裂纹清晰、纯绿背景、无水印（有水印则只去水印再复核）。

2. 破壳空壳：`ImageGen`（`name`: `turtle_egg_shell`，`size`: `1024x1024`，`images`: `[Step 3 的完整蛋最终源图路径]`），`prompt`:

```
严格基于第一张图修改：同一颗奶油色带浅棕斑点的乌龟蛋，位置、大小、角度、光照与纯绿色（#00FF00）背景完全一致；蛋壳上半部分破开缺失，留下带锯齿状裂口边缘的半截空蛋壳（像开口的蛋壳碗），空壳内部可见白色 / 奶油色的蛋壳内壁（不要露出绿色背景），下半部分蛋壳仍立在原位；其它所有内容保持不变，无文字、无水印。
```

`Read` 复核：空壳内部必须是白色 / 奶油色内壁（不是绿色）、纯绿外背景、无水印。

- [ ] **Step 5: 抠图 + 对位与质量校验**

Run（三条命令依次执行，输出到 `/tmp/onboarding-assets/`）：

```bash
mkdir -p /tmp/onboarding-assets
python3 tools/cutout_background.py <完整蛋最终源图路径> /tmp/onboarding-assets/egg01.png
python3 tools/cutout_background.py <裂纹蛋最终源图路径> /tmp/onboarding-assets/egg02.png
python3 tools/cutout_background.py <破壳空壳最终源图路径> /tmp/onboarding-assets/egg03.png
python3 - <<'PY'
from PIL import Image
for p in ("/tmp/onboarding-assets/egg01.png", "/tmp/onboarding-assets/egg02.png", "/tmp/onboarding-assets/egg03.png"):
    im = Image.open(p)
    print(p, im.size, im.mode, im.getchannel("A").getbbox())
PY
```

Expected: 三张均为 `(1024, 1024) RGBA`；`egg01` 与 `egg02` 的 bbox 四边相差 ≤ 20px；`egg03`（空壳）的左右 / 下边与 `egg01` 相差 ≤ 25px、上边更靠下（壳变矮）。
用 `Read` 逐张查看抠图结果：无绿色残留边、蛋体无被误抠的洞（若有明显绿边或破洞：可将容差调小 / 调大重跑 `cutout_background.py`，或回 Step 3/4 用更干净的纯绿背景重生成）。

- [ ] **Step 6: 源图存入 `vibe_images/` 并请用户看图确认（门禁）**

1. 把 4 张**最终源图**（去水印后的场景原图、完整蛋 / 裂纹蛋 / 空壳的纯绿底原图）复制到 `vibe_images/`，命名沿用现有源图风格 `<描述>_<epoch毫秒>_<8位hex>.png`，例如：

```bash
cp <场景最终源图> vibe_images/adopt_nest_scene_$(python3 -c 'import time,secrets; print(f"{int(time.time()*1000)}_{secrets.token_hex(4)}")').png
cp <完整蛋最终源图> vibe_images/turtle_egg_whole_$(python3 -c 'import time,secrets; print(f"{int(time.time()*1000)}_{secrets.token_hex(4)}")').png
cp <裂纹蛋最终源图> vibe_images/turtle_egg_cracked_$(python3 -c 'import time,secrets; print(f"{int(time.time()*1000)}_{secrets.token_hex(4)}")').png
cp <空壳最终源图> vibe_images/turtle_egg_shell_$(python3 -c 'import time,secrets; print(f"{int(time.time()*1000)}_{secrets.token_hex(4)}")').png
ls -l vibe_images | tail -n 6
```

记下 4 个实际文件名（Task 3 写进 `docs/art-assets.md`）。

2. 向用户展示候选图（场景源图 + `/tmp/onboarding-assets/egg01.png`、`egg02.png`、`egg03.png`），用 `AskUserQuestion` 请用户确认：采用 / 重生成哪张。**只有用户确认后才能进入 Task 3；用户要求调整则回到 Step 2–5 重生成。**

---

### Task 3: 归档 4 张素材、导入 `Assets.xcassets`、登记清单与规则

**Files:**
- Create: `art/scenes/adopt_nest_v1.png`、`art/actions/turtle_egg_v1_01.png`、`art/actions/turtle_egg_v1_02.png`、`art/actions/turtle_egg_v1_03.png`
- Create: `VirtualPet/VirtualPet/Assets.xcassets/adopt_nest.imageset/`、`turtle_egg_01.imageset/`、`turtle_egg_02.imageset/`、`turtle_egg_03.imageset/`
- Modify: `docs/art-assets.md`、`.qoder/rules/40-art-assets.md`

- [ ] **Step 1: 复制归档到 `art/`**

```bash
cp vibe_images/<adopt_nest_scene_源图>.png art/scenes/adopt_nest_v1.png
cp /tmp/onboarding-assets/egg01.png art/actions/turtle_egg_v1_01.png
cp /tmp/onboarding-assets/egg02.png art/actions/turtle_egg_v1_02.png
cp /tmp/onboarding-assets/egg03.png art/actions/turtle_egg_v1_03.png
shasum -a 256 art/scenes/adopt_nest_v1.png vibe_images/<adopt_nest_scene_源图>.png
```

Expected: 场景图两份 sha256 一致；三张蛋文件为 1024×1024 RGBA（`sips -g pixelWidth -g pixelHeight -g hasAlpha art/actions/turtle_egg_v1_0*.png` 确认）。

- [ ] **Step 2: 导入 `Assets.xcassets` 4 个 imageset**

每个 imageset 一个目录，`Contents.json` 与 png 同名（沿用现有 imageset 格式）：

```bash
cd VirtualPet/VirtualPet/Assets.xcassets
for pair in "adopt_nest:adopt_nest" "turtle_egg_01:turtle_egg_v1_01" "turtle_egg_02:turtle_egg_v1_02" "turtle_egg_03:turtle_egg_v1_03"; do
  name="${pair%%:*}"; src="${pair##*:}"
  mkdir -p "${name}.imageset"
  if [ "$name" = "adopt_nest" ]; then
    cp "../../../art/scenes/${src}.png" "${name}.imageset/${name}.png"
  else
    cp "../../../art/actions/${src}.png" "${name}.imageset/${name}.png"
  fi
done
```

为 4 个目录各写入 `Contents.json`（内容完全相同，仅下面的文件名不需要改——imageset 内 png 文件名即 `<name>.png`）：

```json
{
  "images": [
    {
      "filename": "adopt_nest.png",
      "idiom": "universal"
    }
  ],
  "info": {
    "author": "xcode",
    "version": 1
  }
}
```

（其余 3 个把 `filename` 分别改为 `turtle_egg_01.png` / `turtle_egg_02.png` / `turtle_egg_03.png`。）
也可直接把 `home_lv1_cardboard.imageset/Contents.json` 复制到各目录后改 `filename`。

- [ ] **Step 3: 更新 `docs/art-assets.md`**

在「家园场景图」表之后、「接入 App」之前新增一节（把 `<源图文件名>` 换成 Task 2 实际文件名）：

```markdown
## 领养场景与宠物蛋（2026-12-17）

| 文件（art/scenes/） | 内容 | App imageset | 源图（vibe_images/） | 状态 |
|---------------------|------|--------------|----------------------|------|
| `adopt_nest_v1.png` | 领养场景：暖阳窗台 / 木桌一角、软垫小窝（无蛋与乌龟；1024×1536 竖构图，全屏场景规格例外） | `adopt_nest` | `<adopt_nest_scene 源图文件名>` | 已入库（v1，待人工验收） |

| 文件（art/actions/） | 内容 | App imageset | 源图（vibe_images/） | 状态 |
|----------------------|------|--------------|----------------------|------|
| `turtle_egg_v1_01.png` | 宠物蛋·完整（奶油色带柔斑，1024×1024 RGBA 透明底） | `turtle_egg_01` | `<turtle_egg_whole 源图文件名>`（去绿底抠图） | 已入库（v1，待人工验收） |
| `turtle_egg_v1_02.png` | 宠物蛋·裂纹（同机位同锚点） | `turtle_egg_02` | `<turtle_egg_cracked 源图文件名>`（去绿底抠图） | 已入库（v1，待人工验收） |
| `turtle_egg_v1_03.png` | 宠物蛋·破壳空壳（同机位同锚点） | `turtle_egg_03` | `<turtle_egg_shell 源图文件名>`（去绿底抠图） | 已入库（v1，待人工验收） |
```

并把「接入 App」段改为：

```markdown
## 接入 App

已导入 `Assets.xcassets`，共 33 个 imageset：24 个动作序列帧 imageset（`turtle_{idle,hello,eat,bath,play,sleep}_{01..04}`）、5 个家园场景 imageset（`home_lv1_cardboard`、`home_lv2_leaves`、`home_lv3_shells`、`home_lv4_coral`、`home_lv5_palace`）、1 个领养场景 imageset（`adopt_nest`）与 3 个宠物蛋三态 imageset（`turtle_egg_01` … `turtle_egg_03`）。App 采用版本：序列帧 v1、Lv1 场景图 v1、领养场景与宠物蛋三态 v1（待人工验收）；Lv2–Lv5 场景图 v1（待人工验收）。
```

- [ ] **Step 4: 更新 `.qoder/rules/40-art-assets.md`**

1. 「目录职责」中 `art/scenes/` 行改为：

```
  - `art/scenes/`：场景图（家园 Lv1–Lv5 与领养场景，无宠物主体）
```

2. 「命名规范」列表追加两条（放在「家园场景图」行之后）：

```
- 领养场景图：`art/scenes/adopt_nest_v<版本>.png`，App imageset `adopt_nest`；1024×1536 竖构图，为全屏场景规格例外（见下）
- 蛋状态图：`art/actions/turtle_egg_v<版本>_<两位状态号>.png`（`01` 完整 / `02` 裂纹 / `03` 破壳空壳；同机位同锚点），App imageset `turtle_egg_<两位状态号>`，1024×1024 RGBA 透明底
```

3. 「主题用英文单词」行改为：

```
- 主题用英文单词：`chibi_base` / `chibi` / `boy` / `girl` / `idle` / `hello` / `eat` / `bath` / `play` / `sleep` / `egg`（3 状态）；场景名：`home_lv<n>` / `adopt_nest`；新主题先登记再使用
```

4. 「当前规格」行改为：

```
- 当前规格：1024×1024、RGBA 带透明背景 PNG（全屏场景图 `adopt_nest` 为 1024×1536 PNG 例外）；生成 / 导出新素材保持该规格，除非需求另有要求
```

- [ ] **Step 5: 编译验证资源目录**

Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'generic/platform=iOS Simulator' build 2>&1 | tail -n 25`
Expected: `** BUILD SUCCEEDED **`。

- [ ] **Step 6: 提交**

```bash
git add tools/cutout_background.py vibe_images art/scenes/adopt_nest_v1.png art/actions/turtle_egg_v1_01.png art/actions/turtle_egg_v1_02.png art/actions/turtle_egg_v1_03.png VirtualPet/VirtualPet/Assets.xcassets/adopt_nest.imageset VirtualPet/VirtualPet/Assets.xcassets/turtle_egg_01.imageset VirtualPet/VirtualPet/Assets.xcassets/turtle_egg_02.imageset VirtualPet/VirtualPet/Assets.xcassets/turtle_egg_03.imageset docs/art-assets.md .qoder/rules/40-art-assets.md
git commit -m "feat(art): 入库领养场景与宠物蛋三态素材并导入 App"
```

---

### Task 4: 文案模板 `OnboardingCopy` + 场景组件 `AdoptionSceneView`

**Files:**
- Create: `VirtualPet/VirtualPet/Features/Onboarding/OnboardingCopy.swift`
- Create: `VirtualPet/VirtualPet/Features/Onboarding/AdoptionSceneView.swift`

- [ ] **Step 1: 创建 `OnboardingCopy.swift`**

```swift
import Foundation

enum OnboardingCopy {
    static func fill(_ template: String, name: String) -> String {
        template.replacingOccurrences(of: "{名字}", with: name)
    }

    // 幕 1 · 相遇
    static let actMeetNarration = "午后的窗台，有一颗蛋，正在等它的主人。"
    static let actMeetButton = "轻轻靠近"

    // 幕 2 · 取名
    static let actNameNarration = "给它取个名字吧，这样它就知道是在叫自己啦。"
    static let actNamePlaceholder = "给小龟取个名字"
    static let actNameHint = "取好名字，它才会醒来哦"
    static let actNameButton = "就叫这个名字"

    // 幕 3 · 破壳
    static let hatchWobble = "蛋壳轻轻晃了一下…"
    static let hatchCrack = "咔嚓——裂开了一条缝！"
    static let hatchBorn = "{名字}，破壳啦！"

    // 幕 4 · 初见
    static let actFirstMeetBubble = "你好呀，我是{名字}！"
    static let actFirstMeetNarration = "欢迎来到这个世界，{名字}。"
    static let actFirstMeetButton = "带{名字}回家"
}
```

- [ ] **Step 2: 创建 `AdoptionSceneView.swift`**

```swift
import SwiftUI

/// 领养场景（1024×1536 竖构图）的公共尺寸与锚点
enum AdoptionSceneMetrics {
    /// 场景图中软垫蛋窝锚点的纵向位置（相对场景图高度；验收对位偏差时微调）
    static let nestAnchorY: CGFloat = 0.63
    /// 蛋宽占场景图宽度的比例
    static let eggWidthRatio: CGFloat = 0.26
    /// 小龟舞台边长占场景图宽度的比例
    static let turtleWidthRatio: CGFloat = 0.60
}

/// 领养场景组合：场景背景 + 前景（蛋或小龟）+ 星光粒子
struct AdoptionSceneView<Foreground: View>: View {
    var sparkleOpacity: Double = 0.5
    let foreground: (CGSize) -> Foreground
    @State private var appeared = false

    init(sparkleOpacity: Double = 0.5, @ViewBuilder foreground: @escaping (CGSize) -> Foreground) {
        self.sparkleOpacity = sparkleOpacity
        self.foreground = foreground
    }

    var body: some View {
        GeometryReader { proxy in
            let scale = max(proxy.size.width / 1024, proxy.size.height / 1536)
            let imageSize = CGSize(width: 1024 * scale, height: 1536 * scale)
            ZStack {
                Color(red: 0.97, green: 0.93, blue: 0.85)
                Image("adopt_nest")
                    .resizable()
                    .frame(width: imageSize.width, height: imageSize.height)
                    .accessibilityHidden(true)
                SparkleParticles()
                    .frame(width: proxy.size.width, height: proxy.size.height)
                    .opacity(sparkleOpacity)
                foreground(imageSize)
                    .position(
                        x: proxy.size.width / 2,
                        y: proxy.size.height / 2 + (AdoptionSceneMetrics.nestAnchorY - 0.5) * imageSize.height
                    )
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .clipped()
        }
        .ignoresSafeArea(.container, edges: .all)
        .opacity(appeared ? 1 : 0)
        .task {
            withAnimation(.easeOut(duration: 0.4)) { appeared = true }
        }
    }
}

/// 柔和漂浮星光（SwiftUI 程序绘制，不依赖素材；减弱动态效果时隐藏）
private struct SparkleParticles: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date()

    var body: some View {
        if reduceMotion {
            Color.clear
        } else {
            TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
                Canvas { canvas, size in
                    let t = context.date.timeIntervalSince(start)
                    for index in 0..<14 {
                        let seed = Double(index) * 0.618
                        let fx = CGFloat((seed * 7.13).truncatingRemainder(dividingBy: 1.0))
                        let speed = 0.06 + 0.08 * (seed * 3.7).truncatingRemainder(dividingBy: 1.0)
                        let phase = (t * speed + seed).truncatingRemainder(dividingBy: 1.0)
                        let fy = CGFloat(1.0 - 0.92 * phase)
                        let opacity = sin(phase * .pi) * 0.6
                        let radius = CGFloat(2.0 + 3.0 * (seed * 5.3).truncatingRemainder(dividingBy: 1.0))
                        let center = CGPoint(x: size.width * (0.08 + 0.84 * fx), y: size.height * fy)
                        let rect = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
                        canvas.fill(Path(ellipseIn: rect), with: .color(.white.opacity(opacity)))
                    }
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}

/// 绘本感旁白卡片（圆角材质底，深色模式可读）
struct NarrationCard: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.body.weight(.medium))
            .multilineTextAlignment(.center)
            .foregroundStyle(.primary)
            .padding(.horizontal, 20)
            .padding(.vertical, 14)
            .frame(maxWidth: 420)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .shadow(color: .black.opacity(0.08), radius: 6, y: 2)
            .contentTransition(.opacity)
            .accessibilityAddTraits(.isStaticText)
    }
}

/// 小龟台词气泡
struct SpeechBubble: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.headline)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(Color.accentColor.opacity(0.3), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.08), radius: 5, y: 2)
    }
}

#Preview {
    AdoptionSceneView { size in
        Image("turtle_egg_01")
            .resizable()
            .scaledToFit()
            .frame(width: size.width * AdoptionSceneMetrics.eggWidthRatio)
    }
}
```

- [ ] **Step 3: 编译验证**

Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'generic/platform=iOS Simulator' build 2>&1 | tail -n 25`
Expected: `** BUILD SUCCEEDED **`（新文件按目录自动纳入 target）。

- [ ] **Step 4: 提交**

```bash
git add VirtualPet/VirtualPet/Features/Onboarding/OnboardingCopy.swift VirtualPet/VirtualPet/Features/Onboarding/AdoptionSceneView.swift
git commit -m "feat(onboarding): 新增领养场景组件与开场文案模板"
```

---

### Task 5: 可复用破壳演出组件 `HatchPerformanceView`

**Files:**
- Create: `VirtualPet/VirtualPet/Features/Onboarding/HatchPerformanceView.swift`

- [ ] **Step 1: 创建 `HatchPerformanceView.swift`**

```swift
import SwiftUI

enum HatchPhase: Equatable {
    case wobble, cracked, hatched
}

/// 可复用破壳演出：场景背景 + 蛋三态 + 粒子 + 小龟出场 + 三句旁白（同一时间线驱动，约 4 秒）
struct HatchPerformanceView: View {
    let name: String
    let onSound: (SoundEffect) -> Void
    let onFinished: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var phase: HatchPhase = .wobble
    @State private var phaseStart = Date()
    @State private var showTurtle = false
    @State private var stageAction: StageAction?
    @State private var burstStart: Date?

    var body: some View {
        ZStack {
            AdoptionSceneView(sparkleOpacity: phase == .hatched ? 1.0 : 0.45) { size in
                let side = size.width * AdoptionSceneMetrics.turtleWidthRatio
                ZStack {
                    if showTurtle {
                        PetStageView(loop: .idle, action: stageAction, stageScale: 1.15)
                            .frame(width: side, height: side)
                            .offset(y: -size.width * 0.05)
                            .allowsHitTesting(false)
                            .transition(reduceMotion ? .opacity : .scale(scale: 0.5).combined(with: .opacity))
                    }
                    HatchEggView(phase: phase, phaseStart: phaseStart)
                        .frame(
                            width: size.width * AdoptionSceneMetrics.eggWidthRatio,
                            height: size.width * AdoptionSceneMetrics.eggWidthRatio
                        )
                    if let burstStart {
                        HatchBurstView(startDate: burstStart)
                            .frame(width: side, height: side)
                            .allowsHitTesting(false)
                    }
                }
            }
            VStack {
                Spacer()
                NarrationCard(text: narration)
                    .padding(.horizontal, 24)
                    .padding(.bottom, 40)
            }
        }
        .task { await runSequence() }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(narration)
    }

    private var narration: String {
        switch phase {
        case .wobble:
            return OnboardingCopy.hatchWobble
        case .cracked:
            return OnboardingCopy.hatchCrack
        case .hatched:
            return OnboardingCopy.fill(OnboardingCopy.hatchBorn, name: name)
        }
    }

    private func runSequence() async {
        try? await Task.sleep(for: .seconds(1.0))
        guard !Task.isCancelled else { return }
        withAnimation(.easeInOut(duration: 0.2)) {
            phaseStart = Date()
            phase = .cracked
        }
        onSound(.crack)
        try? await Task.sleep(for: .seconds(1.0))
        guard !Task.isCancelled else { return }
        let popAnimation: Animation = reduceMotion
            ? .easeInOut(duration: 0.2)
            : .spring(response: 0.35, dampingFraction: 0.55)
        withAnimation(popAnimation) {
            phaseStart = Date()
            phase = .hatched
            showTurtle = true
            burstStart = Date()
        }
        onSound(.hatch)
        try? await Task.sleep(for: .seconds(0.45))
        guard !Task.isCancelled else { return }
        stageAction = .hello
        try? await Task.sleep(for: .seconds(1.4))
        guard !Task.isCancelled else { return }
        onFinished()
    }
}

/// 宠物蛋三态 + 摇晃 / 呼吸 / 裂纹白闪（TimelineView 驱动；减弱动态效果时静止）
struct HatchEggView: View {
    let phase: HatchPhase
    let phaseStart: Date
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: reduceMotion)) { context in
            let t = max(0, context.date.timeIntervalSince(phaseStart))
            let rotation = reduceMotion ? 0 : sin(t * (phase == .cracked ? 15 : 9)) * amplitude
            let shakeX = (!reduceMotion && phase == .cracked) ? sin(t * 42) * 2.5 : 0
            let breathe = reduceMotion ? 1.0 : 1.0 + 0.02 * sin(t * 2.6)
            let flash = (!reduceMotion && phase == .cracked) ? max(0, 1 - t / 0.25) * 0.8 : 0
            Image(imageName)
                .resizable()
                .scaledToFit()
                .rotationEffect(.degrees(rotation))
                .offset(x: shakeX)
                .scaleEffect(breathe)
                .brightness(flash)
                .accessibilityHidden(true)
        }
    }

    private var amplitude: Double {
        switch phase {
        case .wobble: return 4
        case .cracked: return 8
        case .hatched: return 0
        }
    }

    private var imageName: String {
        switch phase {
        case .wobble: return "turtle_egg_01"
        case .cracked: return "turtle_egg_02"
        case .hatched: return "turtle_egg_03"
        }
    }
}

/// 破壳瞬间的光环 + 星光粒子爆开（程序绘制；减弱动态效果时隐藏）
struct HatchBurstView: View {
    let startDate: Date
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if reduceMotion {
            Color.clear
        } else {
            TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
                Canvas { canvas, size in
                    let t = context.date.timeIntervalSince(startDate)
                    let progress = min(max(t / 0.9, 0), 1)
                    guard progress > 0, progress < 1 else { return }
                    let center = CGPoint(x: size.width / 2, y: size.height / 2)
                    let eased = 1 - pow(1 - progress, 3)
                    let ringRadius = CGFloat(30 + eased * 130)
                    let ringRect = CGRect(
                        x: center.x - ringRadius,
                        y: center.y - ringRadius,
                        width: ringRadius * 2,
                        height: ringRadius * 2
                    )
                    canvas.stroke(
                        Path(ellipseIn: ringRect),
                        with: .color(.white.opacity((1 - progress) * 0.6)),
                        lineWidth: 3
                    )
                    for index in 0..<18 {
                        let angle = Double(index) / 18 * .pi * 2 + 0.3
                        let distance = 90 + Double(index % 3) * 34
                        let x = center.x + CGFloat(eased * cos(angle) * distance)
                        let y = center.y + CGFloat(eased * sin(angle) * distance * 0.8)
                        let radius = CGFloat(3 + Double((index * 7) % 5))
                        let rect = CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)
                        canvas.fill(Path(ellipseIn: rect), with: .color(.yellow.opacity((1 - progress) * 0.9)))
                    }
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}

#Preview("破壳演出") {
    HatchPerformanceView(name: "丸子", onSound: { _ in }, onFinished: {})
}
```

- [ ] **Step 2: 编译验证**

Run: `xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'generic/platform=iOS Simulator' build 2>&1 | tail -n 25`
Expected: `** BUILD SUCCEEDED **`。若出现类型转换错误，检查 `CGFloat(...)` 显式转换是否被误删。

- [ ] **Step 3: 提交**

```bash
git add VirtualPet/VirtualPet/Features/Onboarding/HatchPerformanceView.swift
git commit -m "feat(onboarding): 新增可复用破壳演出组件 HatchPerformanceView"
```

---

### Task 6: 领养页重写为四幕式开场 `OnboardingView`

**Files:**
- Modify（整文件重写）: `VirtualPet/VirtualPet/Features/Onboarding/OnboardingView.swift`

- [ ] **Step 1: 用以下完整内容替换 `OnboardingView.swift`**

```swift
import SwiftUI

enum OnboardingAct: Int, CaseIterable {
    case meet, naming, hatching, firstMeet

    var stepIndex: Int { rawValue }
}

struct OnboardingView: View {
    let store: GameStore
    @State private var act: OnboardingAct = .meet
    @State private var name = ""
    @State private var createFailed = false
    @FocusState private var isNameFocused: Bool
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        ZStack {
            switch act {
            case .meet:
                meetAct
            case .naming:
                namingAct
            case .hatching:
                HatchPerformanceView(
                    name: trimmedName,
                    onSound: { store.playUISound($0) },
                    onFinished: { act = .firstMeet }
                )
            case .firstMeet:
                firstMeetAct
            }
        }
        .animation(.easeInOut(duration: 0.35), value: act)
        .alert("提示", isPresented: $createFailed) {
            Button("好", role: .cancel) {}
        } message: {
            Text("名字不能为空，请重新取一个名字。")
        }
    }

    // MARK: - 幕 1 相遇

    private var meetAct: some View {
        ZStack {
            AdoptionSceneView(sparkleOpacity: 0.5) { size in
                BreathingEggView()
                    .frame(width: size.width * AdoptionSceneMetrics.eggWidthRatio,
                           height: size.width * AdoptionSceneMetrics.eggWidthRatio)
            }
            VStack(spacing: 16) {
                OnboardingStepDots(current: act.stepIndex)
                    .padding(.top, 8)
                Spacer()
                NarrationCard(text: OnboardingCopy.actMeetNarration)
                    .padding(.horizontal, 24)
                PrimaryActionButton(title: OnboardingCopy.actMeetButton) {
                    store.playUISound(.tap)
                    act = .naming
                }
                .padding(.bottom, 16)
            }
        }
    }

    // MARK: - 幕 2 取名

    private var namingAct: some View {
        ZStack {
            AdoptionSceneView(sparkleOpacity: 0.5) { size in
                BreathingEggView()
                    .frame(width: size.width * AdoptionSceneMetrics.eggWidthRatio,
                           height: size.width * AdoptionSceneMetrics.eggWidthRatio)
            }
            VStack(spacing: 0) {
                OnboardingStepDots(current: act.stepIndex)
                    .padding(.top, 8)
                Spacer(minLength: 12)
                namingControlsContainer
            }
        }
        .task {
            try? await Task.sleep(for: .milliseconds(350))
            isNameFocused = true
        }
    }

    @ViewBuilder
    private var namingControlsContainer: some View {
        if verticalSizeClass == .compact {
            ScrollView {
                namingControls
            }
            .scrollDismissesKeyboard(.interactively)
        } else {
            namingControls
        }
    }

    private var namingControls: some View {
        VStack(spacing: 12) {
            NarrationCard(text: OnboardingCopy.actNameNarration)
                .padding(.horizontal, 24)
            TextField(OnboardingCopy.actNamePlaceholder, text: $name)
                .textFieldStyle(.roundedBorder)
                .font(.title3)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 280)
                .focused($isNameFocused)
                .submitLabel(.done)
                .onSubmit(submitName)
                .padding(.horizontal, 24)
            Text(OnboardingCopy.actNameHint)
                .font(.footnote.weight(.medium))
                .foregroundStyle(.primary.opacity(0.75))
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(.regularMaterial, in: Capsule())
            PrimaryActionButton(
                title: OnboardingCopy.actNameButton,
                isEnabled: !trimmedName.isEmpty,
                action: submitName
            )
            .padding(.top, 4)
        }
        .padding(.bottom, 16)
    }

    private func submitName() {
        guard !trimmedName.isEmpty else { return }
        store.playUISound(.tap)
        isNameFocused = false
        act = .hatching
    }

    // MARK: - 幕 4 初见

    private var firstMeetAct: some View {
        ZStack {
            AdoptionSceneView(sparkleOpacity: 0.8) { size in
                PetStageView(loop: .idle, action: nil, stageScale: 1.15)
                    .frame(width: size.width * AdoptionSceneMetrics.turtleWidthRatio,
                           height: size.width * AdoptionSceneMetrics.turtleWidthRatio)
                    .allowsHitTesting(false)
            }
            VStack(spacing: 12) {
                OnboardingStepDots(current: act.stepIndex)
                    .padding(.top, 8)
                Spacer()
                SpeechBubble(text: OnboardingCopy.fill(OnboardingCopy.actFirstMeetBubble, name: trimmedName))
                    .padding(.horizontal, 24)
                NarrationCard(text: OnboardingCopy.fill(OnboardingCopy.actFirstMeetNarration, name: trimmedName))
                    .padding(.horizontal, 24)
                PrimaryActionButton(
                    title: OnboardingCopy.fill(OnboardingCopy.actFirstMeetButton, name: trimmedName)
                ) {
                    store.playUISound(.tap)
                    if !store.completeOnboarding(name: name) {
                        createFailed = true
                    }
                }
                .padding(.top, 4)
                .padding(.bottom, 16)
            }
        }
    }
}

// MARK: - 共享子组件

private struct OnboardingStepDots: View {
    let current: Int
    private let total = 4

    var body: some View {
        HStack(spacing: 8) {
            ForEach(0..<total, id: \.self) { index in
                Capsule()
                    .fill(dotColor(index))
                    .frame(width: index == current ? 22 : 8, height: 8)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: current)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("领养进度 \(current + 1) / \(total)")
    }

    private func dotColor(_ index: Int) -> Color {
        if index == current { return .accentColor }
        if index < current { return .accentColor.opacity(0.45) }
        return .secondary.opacity(0.3)
    }
}

private struct PrimaryActionButton: View {
    let title: String
    var isEnabled = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.headline)
                .frame(maxWidth: 280)
                .frame(minHeight: 44)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .disabled(!isEnabled)
    }
}

private struct BreathingEggView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var breathing = false

    var body: some View {
        Image("turtle_egg_01")
            .resizable()
            .scaledToFit()
            .scaleEffect(breathing ? 1.02 : 1.0)
            .animation(
                reduceMotion ? nil : .easeInOut(duration: 1.2).repeatForever(autoreverses: true),
                value: breathing
            )
            .task { breathing = true }
            .accessibilityHidden(true)
    }
}

#Preview("领养开场") {
    OnboardingView(store: .preview(state: nil))
}
```

- [ ] **Step 2: 确认旧组件已彻底移除**

Run: `grep -rn "EggHatchAnimation" VirtualPet docs .qoder || echo "no references"`
Expected: `no references`（`GenerationNamingView.swift` 在 Task 7 才改，此步应只剩该文件的报错引用——若 grep 有输出，必须只允许 `VirtualPet/VirtualPet/Features/Archive/GenerationNamingView.swift` 中出现，Task 7 完成后再次 grep 应为 0 处）。

- [ ] **Step 3: 编译验证（此时 `GenerationNamingView` 仍引用旧 `EggHatchAnimation` 会编译失败，属预期——立即进入 Task 7 一并修复后验证）**

Task 6 与 Task 7 是同一编译单元，按顺序连续完成两个任务后再编译：本任务不单独编译 / 提交，Task 7 完成后统一验证并分别提交两个 commit。

---

### Task 7: 生蛋传承复用 `HatchPerformanceView`

**Files:**
- Modify（整文件重写）: `VirtualPet/VirtualPet/Features/Archive/GenerationNamingView.swift`

- [ ] **Step 1: 用以下完整内容替换 `GenerationNamingView.swift`**

```swift
import SwiftUI

struct GenerationNamingView: View {
    let store: GameStore
    let previousName: String
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var errorText: String?
    @State private var pendingName: String?

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        if let pendingName {
            HatchPerformanceView(
                name: pendingName,
                onSound: { store.playUISound($0) },
                onFinished: { completeBreed(pendingName) }
            )
        } else {
            namingForm
        }
    }

    private var namingForm: some View {
        VStack(spacing: 24) {
            HStack {
                Button("取消") { dismiss() }
                    .frame(minWidth: 44, minHeight: 44)
                Spacer()
            }
            Spacer()
            Ellipse()
                .fill(Color(red: 0.96, green: 0.93, blue: 0.82))
                .frame(width: 120, height: 150)
                .overlay(Ellipse().stroke(Color.brown.opacity(0.25), lineWidth: 2))
            TextField("给新一代取名", text: $name)
                .textFieldStyle(.roundedBorder)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 280)
                .submitLabel(.done)
            if let errorText {
                Text(errorText)
                    .font(.caption)
                    .foregroundStyle(.red)
            }
            Button("确认") { confirm() }
                .buttonStyle(.borderedProminent)
                .frame(minHeight: 44)
                .disabled(trimmedName.isEmpty)
            Spacer()
        }
        .padding()
    }

    private func confirm() {
        guard let valid = GameRules.validateGenerationName(name, previousName: previousName) else {
            errorText = "名字不能为空或与上一代相同"
            return
        }
        errorText = nil
        pendingName = valid
    }

    private func completeBreed(_ newName: String) {
        if store.breedNextGeneration(name: newName) {
            dismiss()
        } else {
            pendingName = nil
        }
    }
}

#Preview {
    GenerationNamingView(store: .preview(), previousName: "小龟")
}
```

- [ ] **Step 2: 确认旧组件无残留引用**

Run: `grep -rn "EggHatchAnimation\|isHatching" VirtualPet/VirtualPet || echo "clean"`
Expected: `clean`。

- [ ] **Step 3: 编译 + 单测验证**

Run:
```bash
xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'generic/platform=iOS Simulator' build 2>&1 | tail -n 25
xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests 2>&1 | tail -n 40
```
Expected: `** BUILD SUCCEEDED **`；`** TEST SUCCEEDED **` 且执行测试数为 112、0 失败。
若编译报错，常见原因与修法：`store.playUISound` 签名不符（应为 `playUISound(_ effect: SoundEffect)`）；`OnboardingCopy` 键名拼写不符（对照 Task 4 定义）；`AdoptionSceneMetrics` 成员名不符（对照 Task 4 定义）。

- [ ] **Step 4: 分别提交 Task 6 与 Task 7 两个 commit**

```bash
git add VirtualPet/VirtualPet/Features/Onboarding/OnboardingView.swift
git commit -m "feat(onboarding): 领养流程重写为四幕式开场"
git add VirtualPet/VirtualPet/Features/Archive/GenerationNamingView.swift
git commit -m "feat(archive): 生蛋传承复用破壳演出组件"
git status --short
```
Expected: 第二个 commit 成功，`git status --short` 为空。

---

### Task 8: 文档回写 + 全量验证 + 交付人工验收

**Files:**
- Modify: `docs/architecture.md`
- Modify: `docs/acceptance-checklist.md`
- Modify: `AGENTS.md`
- Modify: `.qoder/rules/00-project-overview.md`

- [ ] **Step 1: 更新 `docs/architecture.md`**

逐条查找替换：

1. 第 3 行改为：`- 状态：M1–M4 + 开局领养分幕式开场实现事实源（以实际代码为准，2026-12-17 回写）`
2. 第 65 行领养说明替换为：

```markdown
- 领养：`OnboardingView` 四幕式开场（`OnboardingAct`：相遇 `meet` → 取名 `naming` → 破壳 `hatching` → 初见 `firstMeet`），流程状态只在视图内；仅第 4 幕点「带{名字}回家」调用 `store.completeOnboarding(name:)`，内部经 `GameRules.makeInitialState` 建档并立即落盘；前三幕退出 App 不产生存档。幕 3 与生蛋传承共用 `HatchPerformanceView`（`AdoptionSceneView` 场景背景 + `HatchEggView` 蛋三态 + `HatchBurstView` 粒子爆开 + `PetStageView` 小龟 idle / hello + 三句旁白 + `.crack` / `.hatch` 音效，约 4 秒单时间线；开启「减弱动态效果」省去摇晃 / 粒子 / 白闪，时间线时长不变）。
```

3. 第 66 行生蛋传承说明替换为：

```markdown
- 生蛋传承：档案页「生蛋」→ 二次确认（保留 / 重置说明）→ `GenerationNamingView`（取名必填、`validateGenerationName` 校验非空且 ≠ 上一代；「取消」放弃且不丢进度）→ 整屏 `HatchPerformanceView`（与开局相同的破壳演出，含 `adopt_nest` 背景与三句旁白；演出期间无取消按钮）→ 结束后 `store.breedNextGeneration(name:)`，失败回到取名页（`pendingName` 复位、不新增错误提示），成功触发 `.generationBorn` 事件（toast + 音效）。
```

4. §2.6 UI 瞬时状态中：`GenerationNamingView` 的 `name` / `errorText` / `isHatching` 改为 `name` / `errorText` / `pendingName`；`OnboardingView` 的 `name` / `isHatching` 改为 `act` / `name` / `createFailed` / `isNameFocused`（另含步骤点 `OnboardingStepDots`、取名自动聚焦）。
5. 文件职责表中 `Domain/GameEvents.swift` 行的 `SoundEffect`（12 种，`resourceName`）改为 `SoundEffect`（14 种，`resourceName`）。
6. 文件职责表 UI 部分：把 `Features/Onboarding/OnboardingView.swift` 一行替换为下面 4 行：

```markdown
| `Features/Onboarding/OnboardingView.swift` | 领养四幕容器：`OnboardingAct`（相遇 / 取名 / 破壳 / 初见）、顶部步骤点 `OnboardingStepDots`（幕 3 演出中隐藏）、旁白卡片、取名输入（自动聚焦、trim 非空校验、按钮与 submit 同校验）、主按钮 `PrimaryActionButton`、`BreathingEggView` 蛋呼吸；仅幕 4 调 `store.completeOnboarding(name:)` |
| `Features/Onboarding/OnboardingCopy.swift` | 开局领养文案模板与 `{名字}` 插值（`fill(_:name:)`） |
| `Features/Onboarding/AdoptionSceneView.swift` | 领养场景组合：`AdoptionSceneMetrics`（锚点 0.63 / 蛋宽 0.26 / 小龟舞台 0.60）、`adopt_nest` 等比填充 + 前景槽 + `SparkleParticles` 漂浮星光 + `NarrationCard` 旁白卡片 / `SpeechBubble` 台词气泡 |
| `Features/Onboarding/HatchPerformanceView.swift` | 可复用破壳演出：`HatchPhase`（wobble / cracked / hatched）、`HatchEggView`（蛋三态 + 摇晃 / 呼吸 / 裂纹白闪）、`HatchBurstView`（光环 + 粒子爆开）、约 4 秒单时间线（旁白 / `.crack` `.hatch` 音效 / 小龟弹出与 hello / `onFinished`）；减弱动态效果降级 |
```

7. `Features/Archive/GenerationNamingView.swift` 行改为：

```markdown
| `Features/Archive/GenerationNamingView.swift` | 新一代取名页：必填、`validateGenerationName` 校验（非空且 ≠ 上一代）、取消放弃、确认后整屏 `HatchPerformanceView` 破壳演出，结束后 `breedNextGeneration(name:)`；失败回到取名页 |
```

8. 资源表 `Assets.xcassets` 行改为：

```markdown
| `VirtualPet/VirtualPet/Assets.xcassets/` | 33 个 imageset：24 个动作序列帧（`turtle_{idle,hello,eat,bath,play,sleep}_{01..04}`）+ 5 个家园场景（`home_lv1_cardboard`、`home_lv2_leaves`、`home_lv3_shells`、`home_lv4_coral`、`home_lv5_palace`）+ 1 个领养场景（`adopt_nest`）+ 3 个宠物蛋三态（`turtle_egg_01` … `turtle_egg_03`）、`AccentColor`、`AppIcon` |
```

`Audio/` 行改为：`| VirtualPet/VirtualPet/Audio/ | 14 个 sfx_*.m4a + bgm_main.m4a（随目录同步打包进 App） |`

9. 渲染 / 资源章节（约 240 行）：
   - 「当前资源状态」改为：`- **当前资源状态**：24 个序列帧 imageset + 5 个家园场景 imageset + 1 个领养场景 imageset + 3 个宠物蛋三态 imageset（共 33 个，已导入 Assets.xcassets）；归档与采用版本见 docs/art-assets.md（Lv2–Lv5 场景图、领养场景与蛋三态待用户人工验收）。`
   - 在该节追加一条渲染说明：`- 开局领养：adopt_nest 场景以 scaledToFill 计算等比铺满尺寸并按 AdoptionSceneMetrics 对位前景（蛋宽 = 场景宽 × 0.26，小龟舞台边长 = 场景宽 × 0.60，锚点纵向 0.63）；蛋三态 turtle_egg_01..03 由 SwiftUI Image 切换 + TimelineView 驱动摇晃 / 呼吸 / 白闪；小龟复用 PetStageView（先传 action: nil，出场 0.45s 后切 .hello 触发单次打招呼，再 idle 循环）；粒子与光效由 Canvas 程序绘制。`
10. 音频章节（约 246 行）：短音效列表从 12 个改为 14 个，追加 `/ sfx_crack / sfx_hatch`，数量措辞「12 个短音效」改「14 个短音效」。
11. §6 偏差表：
    - 「生蛋取名页」行改为：`| 生蛋取名页 | 破壳演出复用 | 2026-12-17 起 EggHatchAnimation 删除，改为与开局幕 3 共用 HatchPerformanceView（整屏 adopt_nest 场景 + 蛋三态 + 旁白 + 音效）；GenerationNamingView 通过 fullScreenCover 展示，上一代名字在打开前捕获 |`
    - 「音频数量」行中「实现 12 个短音效」改为「实现 14 个短音效（2026-12-17 新增 crack / hatch）」。
    - 新增一行：`| 开局领养开场 | 2026-12-17 四幕式设计 | 已实现四幕式开场（OnboardingCopy / AdoptionSceneView / HatchPerformanceView / OnboardingView；GenerationNamingView 复用破壳演出）；素材、文案、节奏与设备适配待用户模拟器人工验收 |`

- [ ] **Step 2: 更新 `docs/acceptance-checklist.md`**

1. 标题行改为 `# 丸子龟人工验收清单（M1–M4 + 开局领养）`
2. 把 `## A. 首次启动与领养` 整节（从该标题到 `## B.` 之前）替换为：

```markdown
## A. 开局领养（四幕式开场）

- [ ] 首次启动进入第 1 幕「相遇」：`adopt_nest` 场景铺满、蛋在软垫上轻微呼吸、旁白「午后的窗台，有一颗蛋，正在等它的主人。」、顶部 4 个步骤点（第 1 个高亮）、按钮「轻轻靠近」
- [ ] 点「轻轻靠近」→ 第 2 幕「取名」：旁白「给它取个名字吧，这样它就知道是在叫自己啦。」、输入框自动聚焦（placeholder「给小龟取个名字」）、提示「取好名字，它才会醒来哦」、步骤点第 2 个高亮
- [ ] 第 2 幕名字为空或纯空白时「就叫这个名字」不可用；点键盘完成（submit）也不会进入下一幕；输入名字后按钮可用
- [ ] 确认后进入第 3 幕「破壳」约 4 秒（无按钮、步骤点隐藏）：摇晃（旁白「蛋壳轻轻晃了一下…」）→ 裂纹蛋 + 白闪 + 蛋壳轻响（旁白「咔嚓——裂开了一条缝！」）→ 破壳空壳 + 光效粒子 + 小龟弹出并打招呼 + 破壳音（旁白「{名字}，破壳啦！」）→ 自动进第 4 幕
- [ ] 第 4 幕「初见」：小龟待机、台词气泡「你好呀，我是{名字}！」、旁白「欢迎来到这个世界，{名字}。」、步骤点第 4 个高亮、按钮「带{名字}回家」
- [ ] 点「带{名字}回家」→ 进入宠物页；头部名字与输入的名字一致
- [ ] 第 1–3 幕任意时刻（含破壳演出中）杀进程重开：回到第 1 幕，未产生存档
- [ ] 开启系统「减弱动态效果」：破壳演出仍约 4 秒完成，无摇晃 / 粒子 / 白闪，蛋三态切换、小龟出现、旁白与音效正常
- [ ] 设置页关闭音效后，破壳演出无蛋壳轻响 / 破壳音
- [ ] 横竖屏 / iPad / 深色模式：场景裁切与对位正常（蛋落在软垫上、小龟居中），旁白与控件清晰可读
- [ ] 新素材观感确认：领养场景图与蛋三态无「AI 生成」水印、三态同机位对位、画风与家园 Lv1 场景一致
- [ ] 宠物页头部显示：名字、阶段与 Lv、成长条、佩戴称号或阶段称谓、贝壳余额、家园徽标、设置入口
- [ ] 杀进程重开：进度保留，不再出现开局领养
- [ ] 重置存档后重启：重新进入第 1 幕，进度清空
```

3. F 节中把 `- [ ] 确认取名 → 破壳动画 → 进入新一代：世代历史新增上一代；已解锁图鉴 / 称号 / 成就 / 回忆录保留（以清单为准）` 替换为：

```markdown
- [ ] 确认取名 → 整屏破壳演出（与开局第 3 幕相同的场景 / 蛋三态 / 三句旁白 / 蛋壳轻响与破壳音；演出期间无取消按钮）→ 结束后进入新一代：世代历史新增上一代；已解锁图鉴 / 称号 / 成就 / 回忆录保留（以清单为准）
```

4. G 节「短音效听感确认（12 个）」行替换为：

```markdown
- [ ] 短音效听感确认（14 个）：tap / purchase / feed / bath / play / hello / sleep / wake / levelup / claim / sick / heal / crack / hatch
```

5. I 节第 9 行（音频数量）现状改为：`实现 14 个短音效 + 1 首 BGM（含 tap / claim / crack / hatch）`。

- [ ] **Step 3: 更新 `AGENTS.md` 与 `.qoder/rules/00-project-overview.md`**

1. `AGENTS.md` 首段「…M1–M4 代码实现、美术素材与音频素材接入完成，并通过编译与单元测试；模拟器 / 真机人工验收待用户完成。」补一句：`开局领养分幕式开场（相遇 → 取名 → 破壳 → 初见）已实现（2026-12-17）。`
2. `.qoder/rules/00-project-overview.md`「- 当前阶段：」行末尾补：`；开局领养分幕式开场（四幕 + 破壳演出，2026-12-17）已实现，待随人工验收一并确认`

- [ ] **Step 4: 全量验证**

Run:
```bash
xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'generic/platform=iOS Simulator' build 2>&1 | tail -n 25
xcodebuild -project VirtualPet/VirtualPet.xcodeproj -scheme VirtualPet -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:VirtualPetTests 2>&1 | tail -n 40
git status --short
```
Expected: `** BUILD SUCCEEDED **`；`** TEST SUCCEEDED **`（112 个单元测试 0 失败）；工作区仅有本任务要提交的 4 个文档改动。

- [ ] **Step 5: 对照设计文档自检（逐条勾选并写进交付说明）**

- [ ] 四幕流程、文案表（设计 §3.3）逐条与 `OnboardingCopy` 一致（含标点与省略号 `…`）
- [ ] 步骤点 4 个：幕 1/2/4 显示，幕 3 隐藏（`OnboardingView` 幕 3 分支不渲染 `OnboardingStepDots`）
- [ ] 幕 3 时间线：1.0s 切裂纹 + `.crack`；2.0s 切空壳 + 小龟弹出 + `.hatch`；0.45s 后 `.hello`；1.4s 后 `onFinished`（总约 3.85s）
- [ ] 减弱动态效果：`HatchEggView` 静止、`HatchBurstView` / `SparkleParticles` 隐藏、`BreathingEggView` 不呼吸，时间线仍按约 4s 推进
- [ ] 建档唯一时点：全仓库 grep `completeOnboarding` 仅 `OnboardingView.firstMeetAct` 按钮回调一处 UI 调用
- [ ] `GenerationNamingView` 确认后整屏 `HatchPerformanceView`，`onFinished` 才调 `breedNextGeneration(name:)`，失败回取名页
- [ ] `EggHatchAnimation` 已删除且无残留引用
- [ ] 素材 4 张已归档 `art/`、源图在 `vibe_images/`、4 个 imageset 在 `Assets.xcassets`、`docs/art-assets.md` 与 `.qoder/rules/40-art-assets.md` 已登记
- [ ] 2 个音效在 `Audio/`、`SoundEffect` 含 `.crack` / `.hatch`、`docs/art-assets.md` 音频表 14 行

- [ ] **Step 6: 提交**

```bash
git add docs/architecture.md docs/acceptance-checklist.md AGENTS.md .qoder/rules/00-project-overview.md
git commit -m "docs: 回写开局领养开场架构、验收清单与项目概览"
git log --oneline -n 8 && git status --short
```

- [ ] **Step 7: 交付说明（给用户的收尾消息）**

向用户说明：自动验证结果（编译 + 112 项单测）、本次 6 个 commit 的列表、并提醒按 `docs/acceptance-checklist.md` A 节在模拟器 / 真机完成人工验收（AI 不宣称 UI / 音频 / 设备适配已验证）；说明若蛋与软垫 / 小龟位置有偏差可微调 `AdoptionSceneMetrics.nestAnchorY` / `eggWidthRatio` / `turtleWidthRatio`，演出节奏可在 `HatchPerformanceView.runSequence()` 微调。

---

## 风险与注意事项（执行时留意）

- **素材对位**：场景图软垫不在 `nestAnchorY = 0.63` 附近或蛋三态机位不一致时，先尝试微调 `AdoptionSceneMetrics`，仍不行再按 Task 2 流程重新生成（需再次用户确认）。
- **抠图质量**：`cutout_background.py` 只对「与边框连通的纯色背景」生效；空壳内部必须是白色 / 奶油色内壁（不是绿色），否则会出现绿洞。
- **编译单元**：Task 6 与 Task 7 必须都完成后再编译（`OnboardingView.swift` 删除 `EggHatchAnimation` 会让未改的 `GenerationNamingView.swift` 编译失败），所以编译验证与提交放在 Task 7 末尾。
- **Simulator / 真机 UI 验证**：AI 只做编译与单测；界面观感、音频听感、横竖屏 / iPad / 深色 / 减弱动态效果由用户按验收清单人工确认。
- **不越界**：不要改 `GameStore` / `GameRules` / 存档 / `PetStageView` / `RootView`；不要删除或改名 `art/`、`vibe_images/` 中任何已有文件；不要 push。
