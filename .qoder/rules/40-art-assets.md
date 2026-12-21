---
trigger: model_decision
description: 新增、修改、归档美术素材，处理 art/ 或 vibe_images/ 下的图片，或将素材导入 App 资源时必须加载
---

# 美术素材规范

## 目录职责

- `vibe_images/`：AI 生成源图存档（只读）——工具生成的原始文件名 `<描述>_<时间戳>_<哈希>.png` 保持原样，不改名、不修改、不删除
- `art/`：正式素材库，按用途分目录：
  - `art/concepts/`：角色形象与概念图（基础形象、造型）
  - `art/actions/`：角色动作图
  - `art/scenes/`：场景图（家园 Lv1–Lv5 与领养场景，无宠物主体）
  - `art/items/`：商品美术图（22 个商品 + 宠物医院服务，各 1 张）
  - `art/icons/`：应用图标（1024×1024 满幅无圆角 PNG，导入 `AppIcon.appiconset` 时须去 alpha 转 RGB）
- 两者均不直接打包进 App；进 App 的图片走 `Assets.xcassets`（见 20-architecture）
- 素材清单（文件 ↔ 内容 ↔ 源图）以 `docs/art-assets.md` 为单一事实源

## 命名规范

- 格式：`<角色>_<主题>_v<版本>.png`，全小写 snake_case；当前角色 `turtle`（乌龟）
- 逐帧序列源文件：`art/actions/<角色>_<主题>_v<版本>_<两位帧号>.png`（例：`turtle_idle_v1_01.png`）；App imageset 名去掉版本：`<角色>_<主题>_<两位帧号>`（例：`turtle_idle_01`）
- 家园场景图：`art/scenes/home_lv<n>_v<版本>.png`（Lv1 为 `home_lv1_v1.png`）
- 领养场景图：`art/scenes/adopt_nest_v<版本>.png`，App imageset `adopt_nest`；1024×1536 竖构图，为全屏场景规格例外（见下）
- 活动地点场景图：`art/scenes/scene_<地点>_v<版本>.png`（例：`scene_street_v1.png`），App imageset `scene_<地点>`（例：`scene_street`），1024×1024 PNG 无宠物主体
- 蛋状态图：`art/actions/turtle_egg_v<版本>_<两位状态号>.png`（`01` 完整 / `02` 裂纹 / `03` 破壳空壳；同机位同锚点），App imageset `turtle_egg_<两位状态号>`，1024×1024 RGBA 透明底
- 商品美术图：`art/items/item_<商品id>_v<版本>.png`（例：`item_seaweed_seed_v1.png`、`item_hospital_v1.png`），App imageset `item_<商品id>`，1024×1024 RGBA 透明底
- 序列帧主题与帧数登记：`idle`(4) / `hello`(4) / `eat`(4) / `bath`(4) / `play`(4) / `sleep`(4)；活动忙碌循环主题（= 活动 id，各 4 帧）：`flyer` / `waiter` / `librarian` / `diving_guide` / `marine_researcher` / `diving_coach` / `aquarium_star` / `deep_sea_captain` / `primary_school` / `middle_school` / `university` / `reading` / `swimming` / `music` / `marine_studies` / `art_cultivation` / `sports_science` / `shoal_walk` / `coral_reef` / `mangrove_hike` / `deep_sea_treasure`；道具专属演出主题（各 4 帧，2026-12-21 登记）：`eat_seaweed_seed` / `eat_small_shrimp` / `eat_seaweed` / `eat_turtle_food` / `eat_fruit_platter` / `eat_seafood_feast` / `play_frisbee` / `play_blocks` / `play_puzzle` / `play_rc_sailboat` / `play_rc_submarine`（App imageset `turtle_<主题>_01..04`；皮球不新增主题，沿用 `turtle_play`）
- 主题用英文单词：`chibi_base` / `chibi` / `boy` / `girl` / `idle` / `hello` / `eat` / `bath` / `play` / `sleep` / `egg`（3 状态）/ `appicon`（应用图标）/ 21 个活动忙碌循环主题（同上） / 11 个道具专属演出主题（同上）；场景名：`home_lv<n>` / `adopt_nest` / `scene_<地点>`（15 个：`street` / `restaurant` / `library` / `lab` / `pool` / `aquarium` / `ship` / `classroom` / `music_room` / `art_room` / `gym` / `shoal` / `coral_reef` / `mangrove` / `deep_sea`）；商品主题（商品 id + 医院服务 `hospital`，共 23 个）：`seaweed_seed` / `small_shrimp` / `seaweed` / `turtle_food` / `fruit_platter` / `seafood_feast` / `soap` / `bubble_bath` / `spa_package` / `ball` / `frisbee` / `blocks` / `puzzle` / `rc_sailboat` / `rc_submarine` / `cold_medicine` / `shell_wind_chime` / `starfish_painting` / `seaweed_pot` / `coral_ornament` / `warm_night_light` / `starlight_projector` / `hospital`；新主题先登记再使用
- 版本号从 `v1` 起整数递增

## 版本与归档

- 已归档素材只读：修改内容一律另存 `v<下一版本>.png`，禁止覆盖、改名或删除旧版本；废弃版本保留原位
- 新素材入库固定步骤：
  1. 生成原图留在 `vibe_images/`（不移动、不改名）
  2. 复制选中的图到 `art/` 对应目录，命名为 `<角色>_<主题>_v<版本>.png`（与源图内容一致，不做二次压缩）
  3. 同步更新 `docs/art-assets.md`（文件、内容、源图）
  4. 需要进 App 时再导入 `Assets.xcassets`（沿用同名作为 imageset 名称），并在清单登记采用版本
- 换用新版本时旧版本保留，在 `docs/art-assets.md` 标注当前采用版本
- 当前规格：1024×1024、RGBA 带透明背景 PNG（全屏场景图 `adopt_nest` 为 1024×1536 PNG 例外）；生成 / 导出新素材保持该规格，除非需求另有要求
- ImageGen 生成图如带"AI 生成"水印，须二次编辑去除水印后才能作为候选素材归档

## AI 行为约束

- 禁止擅自删除、覆盖、重命名 `vibe_images/` 或 `art/` 下的已有文件（含用户自己放入的文件）
- 未经用户确认不采用新形象 / 新版本进 App，不擅自修改角色设定与画风方向
- 归档素材前核对与源图一致（如 sha 校验），确认没有误改内容
