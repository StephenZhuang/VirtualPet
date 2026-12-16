# 美术素材清单

素材库规范见 `.qoder/rules/40-art-assets.md`。本清单是素材库的单一事实源：新增 / 换版归档后同步更新。

## 角色形象（art/concepts/）

| 文件 | 内容 | 源图（vibe_images/） |
|------|------|----------------------|
| `turtle_chibi_base_v2.png` | 乌龟 Q 版基础形象 v2 | `turtle_chibi_base_v2_1797294474465_9e55cf8f.png` |
| `turtle_chibi_v1.png` | 乌龟 Q 版形象概念稿 v1 | `turtle_concept_chibi_1797209878131_a100902f.png` |
| `turtle_boy_v1.png` | 乌龟男孩形象概念稿 v1 | `turtle_concept_boy_1797209866251_928fff12.png` |
| `turtle_girl_v1.png` | 乌龟女孩形象概念稿 v1 | `turtle_concept_girl_1797209891327_a9149d5c.png` |

## 动作（art/actions/）

| 文件 | 内容 | 源图（vibe_images/） |
|------|------|----------------------|
| `turtle_hello_v1.png` | 打招呼 | `turtle_action_hello_1797294502646_b2900ede.png` |
| `turtle_eat_v1.png` | 进食 | `turtle_action_eat_1797294518438_b5938a75.png` |
| `turtle_bath_v1.png` | 洗澡 | `turtle_action_bath_1797294565896_388ee220.png` |
| `turtle_play_v1.png` | 玩耍 | `turtle_action_play_1797294550442_2c8b7cef.png` |
| `turtle_sleep_v1.png` | 睡觉 | `turtle_action_sleep_1797294534881_2458366e.png` |

> 以上单帧动作图保留为源图，App 采用序列帧 v1（见下）。

## M1 动作序列（4 帧/套）

每套 4 帧均为 1024×1024 RGBA 透明 PNG，由对应的 2×2 生成源图切片、去背景并放大生成，已去除「AI 生成」水印；帧命名 `turtle_<主题>_v1_<帧号>.png`，App imageset 名为 `turtle_<主题>_<帧号>`。

| 主题 | 归档文件（art/actions/） | App imageset | 生成源图（vibe_images/） | 状态 |
|------|---------------------------|--------------|--------------------------|------|
| idle | `turtle_idle_v1_01.png` … `turtle_idle_v1_04.png` | `turtle_idle_01` … `turtle_idle_04` | `turtle_action_idle_sheet_test_1797419513779_a4efa69e.png` | 已确认并入库（v1） |
| hello | `turtle_hello_v1_01.png` … `turtle_hello_v1_04.png` | `turtle_hello_01` … `turtle_hello_04` | `turtle_action_hello_sheet_1797419551083_50b7c3d3.png` | 已确认并入库（v1） |
| eat | `turtle_eat_v1_01.png` … `turtle_eat_v1_04.png` | `turtle_eat_01` … `turtle_eat_04` | `turtle_action_eat_sheet_1797419571542_506bb2c3.png` | 已确认并入库（v1） |
| bath | `turtle_bath_v1_01.png` … `turtle_bath_v1_04.png` | `turtle_bath_01` … `turtle_bath_04` | `turtle_action_bath_sheet_1797419589966_fffb791c.png` | 已确认并入库（v1） |
| play | `turtle_play_v1_01.png` … `turtle_play_v1_04.png` | `turtle_play_01` … `turtle_play_04` | `turtle_action_play_sheet_1797419625011_38c41126.png` | 已确认并入库（v1） |
| sleep | `turtle_sleep_v1_01.png` … `turtle_sleep_v1_04.png` | `turtle_sleep_01` … `turtle_sleep_04` | `turtle_action_sleep_sheet_1797419646572_d3280c83.png` | 已确认并入库（v1） |

## 家园场景图

| 文件（art/scenes/） | 内容 | App imageset | 源图（vibe_images/） | 状态 |
|---------------------|------|--------------|----------------------|------|
| `home_lv1_v1.png` | 纸箱小窝 Lv1 场景（无乌龟主体） | `home_lv1_cardboard` | `home_lv1_cardboard_scene_1797419662025_d23e4e28.png` | 已确认并入库（v1） |
| `home_lv2_v1.png` | 落叶小屋 Lv2 场景（无乌龟主体） | `home_lv2_leaves` | `home_lv2_leaves_scene_1797421750679_8a69d2f4.png` | 已入库（v1，待人工验收） |
| `home_lv3_v1.png` | 贝壳小筑 Lv3 场景（无乌龟主体） | `home_lv3_shells` | `home_lv3_shells_scene_1797421783916_7b904e32.png` | 已入库（v1，待人工验收） |
| `home_lv4_v1.png` | 珊瑚别墅 Lv4 场景（无乌龟主体） | `home_lv4_coral` | `home_lv4_coral_scene_1797421799487_1590a81c.png` | 已入库（v1，待人工验收） |
| `home_lv5_v1.png` | 海洋宫殿 Lv5 场景（无乌龟主体） | `home_lv5_palace` | `home_lv5_palace_scene_1797421824067_8f3bd763.png` | 已入库（v1，待人工验收） |

## 接入 App

已导入 `Assets.xcassets`：24 个序列帧 imageset（`turtle_{idle,hello,eat,bath,play,sleep}_{01..04}`）与 5 个场景 imageset（`home_lv1_cardboard`、`home_lv2_leaves`、`home_lv3_shells`、`home_lv4_coral`、`home_lv5_palace`），共 29 个。App 采用版本：序列帧 v1、Lv1 场景图 v1；Lv2–Lv5 场景图 v1（待人工验收）。
