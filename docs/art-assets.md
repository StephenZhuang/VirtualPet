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

## 道具专属演出序列（4 帧/套，2026-12-21 新增）

每套 4 帧均为 1024×1024 RGBA 透明 PNG，以现有 `turtle_eat` / `turtle_play` 2×2 套图为基准用 ImageGen 编辑替换道具（保持角色造型、画风、机位与四格布局），经 `tools/cutout_background.py` 抠透明底 + `tools/slice_action_sheet.py` 切片放大生成，已去除「AI 生成」水印；帧命名 `turtle_<主题>_v1_<帧号>.png`，App imageset 名为 `turtle_<主题>_<帧号>`。喂食 / 玩耍完成播放所选道具专属序列（皮球沿用 `turtle_play`；`turtle_eat` 仅作缺失兜底）。

| 主题 | 归档文件（art/actions/） | App imageset | 生成源图（vibe_images/） | 状态 |
|------|---------------------------|--------------|--------------------------|------|
| eat_seaweed | `turtle_eat_seaweed_v1_01.png` … `turtle_eat_seaweed_v1_04.png` | `turtle_eat_seaweed_01` … `turtle_eat_seaweed_04` | `turtle_eat_seaweed_sheet_flat_1797825365073_0c61e870.png`（首次生成背景有竖直渐变，编辑压平背景后抠图） | 已确认并入库（v1，待人工验收） |
| eat_seaweed_seed | `turtle_eat_seaweed_seed_v1_01.png` … `turtle_eat_seaweed_seed_v1_04.png` | `turtle_eat_seaweed_seed_01` … `turtle_eat_seaweed_seed_04` | `turtle_action_eat_seaweed_seed_sheet_flat_1797825630311_1595e390.png`（首次生成背景有竖直渐变，编辑压平背景后抠图） | 已确认并入库（v1，待人工验收） |
| eat_small_shrimp | `turtle_eat_small_shrimp_v1_01.png` … `turtle_eat_small_shrimp_v1_04.png` | `turtle_eat_small_shrimp_01` … `turtle_eat_small_shrimp_04` | `turtle_action_eat_small_shrimp_sheet_flat_1797825642801_8cc91175.png`（首次生成背景有竖直渐变，编辑压平背景后抠图） | 已确认并入库（v1，待人工验收） |
| eat_turtle_food | `turtle_eat_turtle_food_v1_01.png` … `turtle_eat_turtle_food_v1_04.png` | `turtle_eat_turtle_food_01` … `turtle_eat_turtle_food_04` | `turtle_action_eat_turtle_food_sheet_flat_1797825654424_2c7bbb46.png`（首次生成背景有竖直渐变，编辑压平背景后抠图） | 已确认并入库（v1，待人工验收） |
| eat_fruit_platter | `turtle_eat_fruit_platter_v1_01.png` … `turtle_eat_fruit_platter_v1_04.png` | `turtle_eat_fruit_platter_01` … `turtle_eat_fruit_platter_04` | `turtle_action_eat_fruit_platter_sheet_flat_1797825667480_b5d2c3b2.png`（首次生成背景有竖直渐变，编辑压平背景后抠图） | 已确认并入库（v1，待人工验收） |
| eat_seafood_feast | `turtle_eat_seafood_feast_v1_01.png` … `turtle_eat_seafood_feast_v1_04.png` | `turtle_eat_seafood_feast_01` … `turtle_eat_seafood_feast_04` | `turtle_action_eat_seafood_feast_sheet_v2_flat_1797825760595_16710e89.png`（v1 带热气抠图残渣，v2 去掉热气重生成并压平背景后抠图） | 已确认并入库（v1，待人工验收） |
| play_frisbee | `turtle_play_frisbee_v1_01.png` … `turtle_play_frisbee_v1_04.png` | `turtle_play_frisbee_01` … `turtle_play_frisbee_04` | `turtle_action_play_frisbee_sheet_flat_1797826176129_1f03d495.png`（首次生成背景有竖直渐变，编辑压平背景后抠图） | 已确认并入库（v1，待人工验收） |
| play_blocks | `turtle_play_blocks_v1_01.png` … `turtle_play_blocks_v1_04.png` | `turtle_play_blocks_01` … `turtle_play_blocks_04` | `turtle_action_play_blocks_sheet_flat_1797826189400_a7cafba9.png`（首次生成背景有竖直渐变，编辑压平背景后抠图） | 已确认并入库（v1，待人工验收） |
| play_puzzle | `turtle_play_puzzle_v1_01.png` … `turtle_play_puzzle_v1_04.png` | `turtle_play_puzzle_01` … `turtle_play_puzzle_04` | `turtle_action_play_puzzle_sheet_flat_1797826202242_923db880.png`（首次生成背景有竖直渐变，编辑压平背景后抠图） | 已确认并入库（v1，待人工验收） |
| play_rc_sailboat | `turtle_play_rc_sailboat_v1_01.png` … `turtle_play_rc_sailboat_v1_04.png` | `turtle_play_rc_sailboat_01` … `turtle_play_rc_sailboat_04` | `turtle_action_play_rc_sailboat_sheet_flat_1797826216365_06f0210c.png`（首次生成背景有竖直渐变，编辑压平背景后抠图；白帆亮边以容差 12 抠图避免残渣） | 已确认并入库（v1，待人工验收） |
| play_rc_submarine | `turtle_play_rc_submarine_v1_01.png` … `turtle_play_rc_submarine_v1_04.png` | `turtle_play_rc_submarine_01` … `turtle_play_rc_submarine_04` | `turtle_action_play_rc_submarine_sheet_flat_1797826228457_6e4bf323.png`（首次生成背景有竖直渐变，编辑压平背景后抠图） | 已确认并入库（v1，待人工验收） |

## 家园场景图

| 文件（art/scenes/） | 内容 | App imageset | 源图（vibe_images/） | 状态 |
|---------------------|------|--------------|----------------------|------|
| `home_lv1_v1.png` | 纸箱小窝 Lv1 场景（无乌龟主体） | `home_lv1_cardboard` | `home_lv1_cardboard_scene_1797419662025_d23e4e28.png` | 已确认并入库（v1） |
| `home_lv2_v1.png` | 落叶小屋 Lv2 场景（无乌龟主体） | `home_lv2_leaves` | `home_lv2_leaves_scene_1797421750679_8a69d2f4.png` | 已入库（v1，待人工验收） |
| `home_lv3_v1.png` | 贝壳小筑 Lv3 场景（无乌龟主体） | `home_lv3_shells` | `home_lv3_shells_scene_1797421783916_7b904e32.png` | 已入库（v1，待人工验收） |
| `home_lv4_v1.png` | 珊瑚别墅 Lv4 场景（无乌龟主体） | `home_lv4_coral` | `home_lv4_coral_scene_1797421799487_1590a81c.png` | 已入库（v1，待人工验收） |
| `home_lv5_v1.png` | 海洋宫殿 Lv5 场景（无乌龟主体） | `home_lv5_palace` | `home_lv5_palace_scene_1797421824067_8f3bd763.png` | 已入库（v1，待人工验收） |

## 领养场景与宠物蛋（2026-12-17）

| 文件（art/scenes/） | 内容 | App imageset | 源图（vibe_images/） | 状态 |
|---------------------|------|--------------|----------------------|------|
| `adopt_nest_v1.png` | 领养场景：暖阳窗台 / 木桌一角、软垫小窝（无蛋与乌龟；1024×1536 竖构图，全屏场景规格例外） | `adopt_nest` | `adopt_nest_scene_1797469616137_1766f46c.png` | 已入库（v1，待人工验收） |

| 文件（art/actions/） | 内容 | App imageset | 源图（vibe_images/） | 状态 |
|----------------------|------|--------------|----------------------|------|
| `turtle_egg_v1_01.png` | 宠物蛋·完整（奶油色带柔斑，1024×1024 RGBA 透明底） | `turtle_egg_01` | `turtle_egg_whole_1797469637399_1fa9b319.png`（去绿底抠图） | 已留档（v1，被 v2 取代） |
| `turtle_egg_v1_02.png` | 宠物蛋·裂纹（同机位同锚点） | `turtle_egg_02` | `turtle_egg_cracked_1797469661954_c5326c13.png`（去绿底抠图） | 已留档（v1，被 v2 取代） |
| `turtle_egg_v1_03.png` | 宠物蛋·破壳空壳（同机位同锚点） | `turtle_egg_03` | `turtle_egg_shell_1797469675067_abbcb590.png`（去绿底抠图） | 已留档（v1，被 v2 取代） |
| `turtle_egg_v2_01.png` | 宠物蛋·完整 v2（匹配领养场景的立体光影：右上窗光 / 左下暗部，蛋壳颗粒质感；1024×1024 RGBA 透明底，蛋体 bbox 289,191–742,844） | `turtle_egg_01` | `turtle_egg_v2_whole_1797475573199_1a3bf602.png`（去绿底抠图） | 已入库（v2，采用版本，待人工验收） |
| `turtle_egg_v2_02.png` | 宠物蛋·裂纹 v2（同底图同机位，横向锯齿裂纹） | `turtle_egg_02` | `turtle_egg_v2_cracked_1797475594638_bddce3db.png`（去绿底抠图） | 已入库（v2，采用版本，待人工验收） |
| `turtle_egg_v2_03.png` | 宠物蛋·破壳空壳 v2（同机位，下半空壳 + 顶部破口） | `turtle_egg_03` | `turtle_egg_v2_shell_1797475613876_fe6900f4.png`（去绿底抠图） | 已入库（v2，采用版本，待人工验收） |

## 活动忙碌循环序列（21 套 × 4 帧，2026-12-17）

每套 4 帧均为 1024×1024 RGBA 透明 PNG，由 2×2 生成套图经 `tools/cutout_background.py` 抠透明底 + `tools/slice_action_sheet.py` 切片放大生成，已去除「AI 生成」水印；帧命名 `turtle_<主题>_v1_<帧号>.png`，App imageset 名为 `turtle_<主题>_<帧号>`；主题名 = 活动 id。

| 主题 | 归档文件（art/actions/） | App imageset | 生成源图（vibe_images/） | 状态 |
|------|---------------------------|--------------|--------------------------|------|
| flyer | `turtle_flyer_v1_01.png` … `turtle_flyer_v1_04.png` | `turtle_flyer_01` … `turtle_flyer_04` | `turtle_busy_flyer_sheet_clean2_1797492674261_f130fd68.png`（去阴影、第 4 帧改为手持传单后抠图） | 已确认并入库（v1） |
| waiter | `turtle_waiter_v1_01.png` … `turtle_waiter_v1_04.png` | `turtle_waiter_01` … `turtle_waiter_04` | `turtle_busy_waiter_sheet_clean_1797493194764_3b588290.png`（重生成后编辑去阴影） | 已确认并入库（v1） |
| librarian | `turtle_librarian_v1_01.png` … `turtle_librarian_v1_04.png` | `turtle_librarian_01` … `turtle_librarian_04` | `turtle_busy_librarian_sheet_clean_1797493209809_9d4fc678.png`（重生成含固定书架后编辑去阴影） | 已确认并入库（v1） |
| diving_guide | `turtle_diving_guide_v1_01.png` … `turtle_diving_guide_v1_04.png` | `turtle_diving_guide_01` … `turtle_diving_guide_04` | `turtle_busy_diving_guide_sheet_clean2_1797493280267_91fa1daa.png`（重生成后编辑补面镜与水花，种子抠图清除腿间背景残留） | 已确认并入库（v1） |
| marine_researcher | `turtle_marine_researcher_v1_01.png` … `turtle_marine_researcher_v1_04.png` | `turtle_marine_researcher_01` … `turtle_marine_researcher_04` | `turtle_busy_marine_researcher_sheet_clean_1797493242268_a9e85eca.png`（重生成四格全穿实验服后编辑去阴影） | 已确认并入库（v1） |
| diving_coach | `turtle_diving_coach_v1_01.png` … `turtle_diving_coach_v1_04.png` | `turtle_diving_coach_01` … `turtle_diving_coach_04` | `turtle_busy_diving_coach_sheet_clean_1797493255501_9649f245.png`（重生成后编辑补挂绳哨子并去阴影） | 已确认并入库（v1） |
| aquarium_star | `turtle_aquarium_star_v1_01.png` … `turtle_aquarium_star_v1_04.png` | `turtle_aquarium_star_01` … `turtle_aquarium_star_04` | `turtle_busy_aquarium_star_sheet_clean2_1797495003229_d9de8179.png`（首次编辑未去净脚底地面阴影，二次编辑去阴影后抠图） | 已确认并入库（v1） |
| deep_sea_captain | `turtle_deep_sea_captain_v1_01.png` … `turtle_deep_sea_captain_v1_04.png` | `turtle_deep_sea_captain_01` … `turtle_deep_sea_captain_04` | `turtle_busy_deep_sea_captain_sheet_clean_1797494834767_cde3e4b0.png`（编辑去阴影并统一四格背景） | 已确认并入库（v1） |
| primary_school | `turtle_primary_school_v1_01.png` … `turtle_primary_school_v1_04.png` | `turtle_primary_school_01` … `turtle_primary_school_04` | `turtle_busy_primary_school_sheet_clean_1797494848815_9c68135f.png`（编辑去阴影并统一四格背景） | 已确认并入库（v1） |
| middle_school | `turtle_middle_school_v1_01.png` … `turtle_middle_school_v1_04.png` | `turtle_middle_school_01` … `turtle_middle_school_04` | `turtle_busy_middle_school_sheet_clean_1797494865713_38db3fba.png`（编辑去阴影并统一四格背景） | 已确认并入库（v1） |
| university | `turtle_university_v1_01.png` … `turtle_university_v1_04.png` | `turtle_university_01` … `turtle_university_04` | `turtle_busy_university_sheet_clean_1797494882098_1ad7b9b1.png`（编辑去阴影并统一四格背景） | 已确认并入库（v1） |
| reading | `turtle_reading_v1_01.png` … `turtle_reading_v1_04.png` | `turtle_reading_01` … `turtle_reading_04` | `turtle_busy_reading_sheet_clean_1797495386245_39b5d933.png`（编辑去阴影并统一四格背景；容差 30 抠图以免浅色书页被抠穿） | 已确认并入库（v1） |
| swimming | `turtle_swimming_v1_01.png` … `turtle_swimming_v1_04.png` | `turtle_swimming_01` … `turtle_swimming_04` | `turtle_busy_swimming_sheet_clean_1797495403520_61bcdc6f.png`（编辑去阴影并统一四格背景；容差 30 抠图并连通域清除腿间背景残留） | 已确认并入库（v1） |
| music | `turtle_music_v1_01.png` … `turtle_music_v1_04.png` | `turtle_music_01` … `turtle_music_04` | `turtle_busy_music_sheet_clean_1797495421043_6997cd89.png`（编辑去阴影并统一四格背景） | 已确认并入库（v1） |
| marine_studies | `turtle_marine_studies_v1_01.png` … `turtle_marine_studies_v1_04.png` | `turtle_marine_studies_01` … `turtle_marine_studies_04` | `turtle_busy_marine_studies_sheet_clean_1797495437753_23d851be.png`（编辑去阴影、统一背景并去掉四格分隔线；容差 30 抠图并连通域清除器械与身体间背景残留） | 已确认并入库（v1） |
| art_cultivation | `turtle_art_cultivation_v1_01.png` … `turtle_art_cultivation_v1_04.png` | `turtle_art_cultivation_01` … `turtle_art_cultivation_04` | `turtle_busy_art_cultivation_sheet_clean2_1797495679313_df6c1ef3.png`（首次编辑去阴影统一背景，二次编辑把画布面提白以免与奶油底同色被抠穿；容差 30 抠图并连通域清除画架与手臂间背景残留） | 已确认并入库（v1） |
| sports_science | `turtle_sports_science_v1_01.png` … `turtle_sports_science_v1_04.png` | `turtle_sports_science_01` … `turtle_sports_science_04` | `turtle_busy_sports_science_sheet_clean2_1797496581593_662a1303.png`（首次编辑去阴影统一背景，二次编辑在第 4 格地面补上同款哑铃以免道具凭空消失） | 已确认并入库（v1） |
| shoal_walk | `turtle_shoal_walk_v1_01.png` … `turtle_shoal_walk_v1_04.png` | `turtle_shoal_walk_01` … `turtle_shoal_walk_04` | `turtle_busy_shoal_walk_sheet_clean_1797496487640_f2f8a55c.png`（编辑去地面阴影但保留脚边浅蓝水花，统一四格背景） | 已确认并入库（v1） |
| coral_reef | `turtle_coral_reef_v1_01.png` … `turtle_coral_reef_v1_04.png` | `turtle_coral_reef_01` … `turtle_coral_reef_04` | `turtle_busy_coral_reef_sheet_clean_1797496503312_1e972b9f.png`（编辑去阴影统一背景；容差 24 抠图并连通域清除珊瑚与贝壳间背景残留，贝壳与眼白完好） | 已确认并入库（v1） |
| mangrove_hike | `turtle_mangrove_hike_v1_01.png` … `turtle_mangrove_hike_v1_04.png` | `turtle_mangrove_hike_01` … `turtle_mangrove_hike_04` | `turtle_busy_mangrove_hike_sheet_clean_1797496516177_86886a85.png`（编辑去阴影统一背景并把地图提白以免与奶油底同色被抠穿；容差 24 抠图并连通域清除第 1 格背景残留） | 已确认并入库（v1） |
| deep_sea_treasure | `turtle_deep_sea_treasure_v1_01.png` … `turtle_deep_sea_treasure_v1_04.png` | `turtle_deep_sea_treasure_01` … `turtle_deep_sea_treasure_04` | `turtle_busy_deep_sea_treasure_sheet_clean_1797496534542_0074bf6c.png`（编辑去阴影统一背景并把贝壳与珍珠提白；容差 24 抠图。已知小瑕疵：装饰珍珠下半与原奶油底同色被抠成半珠形，尺寸极小） | 已确认并入库（v1） |

## 活动地点场景（15 张，2026-12-17）

1024×1024 PNG、无乌龟主体、暖色 3D 黏土画风；按地点归并共用（21 个活动 → 15 张场景）；归档 `art/scenes/scene_<地点>_v1.png`，App imageset `scene_<地点>`。

| 场景（imageset） | 归档文件（art/scenes/） | 内容 | 对应活动 | 生成源图（vibe_images/） | 状态 |
|------|------|------|------|------|------|
| `scene_street` | `scene_street_v1.png` | 暖阳街角 / 小广场，路灯、公告栏 | 发传单 | `scene_street_1797492410178_9389ba5a.png` | 已确认并入库（v1） |
| `scene_restaurant` | `scene_restaurant_v1.png` | 温馨小餐厅，餐桌、出餐台 | 餐厅服务员 | `scene_restaurant_1797493420948_015b6207.png` | 已确认并入库（v1） |
| `scene_library` | `scene_library_v1.png` | 木书架阅览区 | 图书管理员、阅读课 | `scene_library_clean_1797493514973_c8e7ca3c.png`（编辑将阅览桌移至左侧、腾出中央空位） | 已确认并入库（v1） |
| `scene_lab` | `scene_lab_v1.png` | 海洋研究实验室，实验台、烧瓶、显微镜 | 海洋研究员、海洋学进修 | `scene_lab_1797493472072_2148bb7e.png` | 已确认并入库（v1） |
| `scene_pool` | `scene_pool_v1.png` | 室内泳池 / 训练池 | 游泳课、潜水教练 | `scene_pool_1797493489721_16a081e6.png` | 已确认并入库（v1） |
| `scene_aquarium` | `scene_aquarium_v1.png` | 海洋馆表演池，看台灯光 | 海洋馆明星 | `scene_aquarium_1797494687573_58f61c95.png` | 已确认并入库（v1） |
| `scene_ship` | `scene_ship_v1.png` | 深海考察船甲板，舵轮、海面 | 深海考察队长 | `scene_ship_1797494702894_9169e427.png` | 已确认并入库（v1） |
| `scene_classroom` | `scene_classroom_v1.png` | 明亮教室，黑板、课桌椅 | 小学课程、中学课程、大学课程 | `scene_classroom_1797494720003_94cc4b80.png` | 已确认并入库（v1） |
| `scene_music_room` | `scene_music_room_v1.png` | 音符装饰、钢琴 / 谱架 | 音乐课 | `scene_music_room_1797495290516_7808853c.png` | 已确认并入库（v1） |
| `scene_art_room` | `scene_art_room_v1.png` | 画架、调色盘 | 艺术修养进修 | `scene_art_room_1797495308809_7d754c03.png` | 已确认并入库（v1） |
| `scene_gym` | `scene_gym_v1.png` | 哑铃架、瑜伽垫 | 运动科学进修 | `scene_gym_1797496160103_505d3b62.png` | 已确认并入库（v1） |
| `scene_shoal` | `scene_shoal_v1.png` | 阳光浅滩、水波、小石子 | 浅滩漫步 | `scene_shoal_1797496177362_8109b571.png` | 已确认并入库（v1） |
| `scene_coral_reef` | `scene_coral_reef_v1.png` | 清澈海底珊瑚礁 | 珊瑚礁探索、潜水导游 | `scene_coral_reef_1797493452765_9536a1e5.png` | 已确认并入库（v1） |
| `scene_mangrove` | `scene_mangrove_v1.png` | 红树林栈道 / 林间 | 红树林远足 | `scene_mangrove_1797496195129_2d37d403.png` | 已确认并入库（v1） |
| `scene_deep_sea` | `scene_deep_sea_v1.png` | 深蓝海底、微光 | 深海寻宝 | `scene_deep_sea_1797496212291_3ae52d9a.png` | 已确认并入库（v1） |

## 商品美术（23 张，2026-12-17）

每张为 1024×1024 RGBA 透明底 PNG，由 6 张 2×2 生成套图经纯平蓝底编辑 + `tools/cutout_background.py` 抠透明底 + `tools/slice_item_sheet.py` 切片放大生成（生成源图无「AI 生成」水印）；归档命名 `item_<商品id>_v1.png`，App imageset 名为 `item_<商品id>`（含 `item_hospital`）；画风为暖色 3D 黏土 / 玩具质感。

| imageset | 归档文件（art/items/） | 内容 | 源图（vibe_images/） | 状态 |
|----------|------------------------|------|----------------------|------|
| `item_seaweed_seed` | `item_seaweed_seed_v1.png` | 海草种子：一撮草绿色圆润种子，顶部冒出两片嫩芽 | `item_sheet1_food_v1_clean2_1797502355792_76c20472.png`（原始生成 `item_sheet1_food_v1_1797501967664_97607ccb.png`） | 已入库（v1，待人工验收） |
| `item_small_shrimp` | `item_small_shrimp_v1.png` | 小虾米：一小堆粉橘色小虾米，干燥酥脆 | 同上（套图 1） | 已入库（v1，待人工验收） |
| `item_seaweed` | `item_seaweed_v1.png` | 海草：一束新鲜翠绿的宽叶海草，叶片舒展 | 同上（套图 1） | 已入库（v1，待人工验收） |
| `item_turtle_food` | `item_turtle_food_v1.png` | 龟粮：一小碗浅棕色圆粒龟粮，点缀果蔬色颗粒 | 同上（套图 1） | 已入库（v1，待人工验收） |
| `item_fruit_platter` | `item_fruit_platter_v1.png` | 水果拼盘：圆盘上摆满切块水果，色彩缤纷 | `item_sheet2_care_v1_clean2_1797502402113_d9a5f250.png`（原始生成 `item_sheet2_care_v1_1797502013364_54f81d69.png`） | 已入库（v1，待人工验收） |
| `item_seafood_feast` | `item_seafood_feast_v1.png` | 海鲜大餐：大盘海鲜（小鱼、虾仁、贝肉）堆叠，丰盛诱人 | 同上（套图 2） | 已入库（v1，待人工验收） |
| `item_soap` | `item_soap_v1.png` | 普通香皂：奶白色圆角香皂，表面带细腻泡沫 | 同上（套图 2） | 已入库（v1，待人工验收） |
| `item_bubble_bath` | `item_bubble_bath_v1.png` | 泡泡浴液：淡蓝色泡泡浴液瓶，瓶口飘出几颗彩色泡泡 | 同上（套图 2） | 已入库（v1，待人工验收） |
| `item_spa_package` | `item_spa_package_v1.png` | SPA 套餐：洗护瓶、叠好的毛巾与一朵小花 | `item_sheet3_play_v1_clean2_1797502428627_9d9cf892.png`（原始生成 `item_sheet3_play_v1_1797502036522_35d4f589.png`） | 已入库（v1，待人工验收） |
| `item_ball` | `item_ball_v1.png` | 皮球：彩色条纹小皮球，圆滚滚带高光 | 同上（套图 3） | 已入库（v1，待人工验收） |
| `item_frisbee` | `item_frisbee_v1.png` | 飞盘：亮色圆形飞盘，微微倾斜带动感 | 同上（套图 3） | 已入库（v1，待人工验收） |
| `item_blocks` | `item_blocks_v1.png` | 积木：几块彩色木质积木堆叠成小塔 | 同上（套图 3） | 已入库（v1，待人工验收） |
| `item_puzzle` | `item_puzzle_v1.png` | 拼图：散落并已拼合几块的海洋图案拼图 | `item_sheet4_models_v1_clean2_1797502503025_202a2108.png`（原始生成 `item_sheet4_models_v1_1797502070734_0adca8d4.png`） | 已入库（v1，待人工验收） |
| `item_rc_sailboat` | `item_rc_sailboat_v1.png` | 遥控帆船：迷你遥控帆船，白色船帆配木色船身与小遥控器 | 同上（套图 4） | 已入库（v1，待人工验收） |
| `item_rc_submarine` | `item_rc_submarine_v1.png` | 遥控潜水艇：圆润的黄色迷你潜水艇模型，带舷窗与螺旋桨 | 同上（套图 4） | 已入库（v1，待人工验收） |
| `item_cold_medicine` | `item_cold_medicine_v1.png` | 感冒药：小药瓶配两粒胶囊，浅蓝标签 | 同上（套图 4） | 已入库（v1，待人工验收） |
| `item_shell_wind_chime` | `item_shell_wind_chime_v1.png` | 贝壳风铃：奶白与粉色小贝壳串成的风铃，顶部挂环、下垂铃绳 | `item_sheet5_decor_v1_clean2_1797502518024_5b346946.png`（原始生成 `item_sheet5_decor_v1_1797502110479_6567445c.png`） | 已入库（v1，待人工验收） |
| `item_starfish_painting` | `item_starfish_painting_v1.png` | 海星挂画：木质画框里画着一只橘色海星，背景浅蓝海水 | 同上（套图 5） | 已入库（v1，待人工验收） |
| `item_seaweed_pot` | `item_seaweed_pot_v1.png` | 海草盆栽：圆润陶盆里种着一丛翠绿海草 | 同上（套图 5） | 已入库（v1，待人工验收） |
| `item_coral_ornament` | `item_coral_ornament_v1.png` | 珊瑚摆件：粉橘色鹿角珊瑚造型小摆件，带底座 | 同上（套图 5） | 已入库（v1，待人工验收） |
| `item_warm_night_light` | `item_warm_night_light_v1.png` | 暖光小夜灯：圆润小夜灯，灯罩透出柔和橘色暖光 | `item_sheet6_ambience_v3_clean2_1797502589174_33611655.png`（原始生成 `item_sheet6_ambience_v3_1797502242227_b2a94b3d.png`；v1/v2 弃用留档 `item_sheet6_ambience_v1_1797502136508_be183f3b.png`、`item_sheet6_ambience_v2_1797502174778_e622aadf.png`） | 已入库（v1，待人工验收） |
| `item_starlight_projector` | `item_starlight_projector_v1.png` | 星空投影灯：圆球形星空投影灯，灯身带星月图案，周围点缀小星星 | 同上（套图 6） | 已入库（v1，待人工验收） |
| `item_hospital` | `item_hospital_v1.png` | 宠物医院：圆润暖色小诊所建筑，门牌带爱心与十字标识 | 同上（套图 6） | 已入库（v1，待人工验收） |

## 应用图标（art/icons/）

| 文件 | 内容 | App 使用位置 | 源图（vibe_images/） | 状态 |
|------|------|--------------|----------------------|------|
| `turtle_appicon_v1.png` | App 图标：暖阳招手大头像（米杏渐变底小龟近景挥爪，1024×1024，满幅无圆角） | `AppIcon.appiconset`（`turtle_appicon_v1.png`，去 alpha 转 RGB） | `virtualpet_appicon_a_warm_portrait_1797472101854_a3c0c51e.png` | 已确认并入库（v1，待人工验收） |

## 启动屏（2026-12-17）

| 资源 | 类型 | 内容 | 源素材 | 状态 |
|------|------|------|--------|------|
| `launch_mascot` | imageset（1x / 2x / 3x：260 / 520 / 780 px，RGBA 透明底） | 启动屏居中图：挥手小龟（主体水平 / 垂直居中，四周透明留白约 8%） | `art/actions/turtle_hello_v1_01.png`（主体平移居中后等比缩放导出，无新增归档素材） | 已入库（v1，待人工验收） |
| `launch_background` | colorset | 启动屏背景纯色，sRGB(0.996, 0.965, 0.898)，与 `GameTheme.backgroundTop` 同色 | — | 已入库（v1，待人工验收） |

- 配置：`VirtualPet/Info.plist` 的 `UILaunchScreen` 字典（`UIColorName` = `launch_background`、`UIImageName` = `launch_mascot`、`UIImageRespectsSafeAreaInsets` = true）；不使用 storyboard，符合 iOS 27 提审要求

## 接入 App

已导入 `Assets.xcassets`，共 200 个 imageset：24 个基础动作序列帧 imageset（`turtle_{idle,hello,eat,bath,play,sleep}_{01..04}`）、84 个忙碌活动专属序列帧 imageset（21 个活动主题 `turtle_<主题>_{01..04}`）、44 个道具专属演出序列帧 imageset（11 个道具主题 `turtle_{eat,play}_<主题>_{01..04}`，见「道具专属演出序列」表）、5 个家园场景 imageset（`home_lv1_cardboard`、`home_lv2_leaves`、`home_lv3_shells`、`home_lv4_coral`、`home_lv5_palace`）、15 个活动地点场景 imageset（`scene_street` 等，见上表）、1 个领养场景 imageset（`adopt_nest`）、3 个宠物蛋三态 imageset（`turtle_egg_01` … `turtle_egg_03`）、23 个商品美术 imageset（`item_<商品id>`，16 消耗品 + 6 装饰品 + `item_hospital`）与 1 个启动屏居中图 imageset（`launch_mascot`）；另有 `AppIcon.appiconset`（应用图标 `turtle_appicon_v1.png`，深色 / 着色外观槽位暂留空由系统自动处理）与 `launch_background` colorset（启动屏背景色）。App 采用版本：序列帧 v1（含 21 套忙碌活动动画、11 套道具专属演出动画（待人工验收））、Lv1 场景图 v1、领养场景 v1、宠物蛋三态 v2（待人工验收）；Lv2–Lv5 场景图 v1（待人工验收）；15 张活动地点场景 v1（待人工验收）；应用图标 v1（待人工验收）；启动屏素材 v1（待人工验收）；商品美术 23 张 v1（待人工验收）。

## 界面字体（VirtualPet/VirtualPet/Fonts/）

- 字体：Resource Han Rounded CN（资源圆体）v0.990，作者 CyanoHao，来源 <https://github.com/CyanoHao/Resource-Han-Rounded>；许可证 SIL Open Font License 1.1（`Fonts/OFL.txt` 全文随 App 附带）。
- 子集化：原字体单字重 10 MB 以上，经 fontTools `pyftsubset` 裁剪为 7552 字（ASCII + 常用符号 + GB2312 全字集 + App 源码出现的全部字符），保留 3 个字重；覆盖当前全部界面文案，若新增 GB2312 之外的生僻字需重新子集化并替换文件。
- 打包方式：`.ttf` 放在 `VirtualPet/VirtualPet/Fonts/`，随目录同步自动加入 App bundle 资源；`UIAppFonts` 注册键维护在 `VirtualPet/Info.plist`（与 Xcode 自动生成的 Info.plist 合并）。
- 使用位置：`Support/GameTheme.swift` 的 `Font.game(_:weight:)` 与语义化字号（游戏化页面全部文字）；开局领养四幕流程保持系统字体。

| 文件 | 字重 | PostScript 名 | 体积 |
|------|------|---------------|------|
| `ResourceHanRoundedCN-Regular.ttf` | Regular | `Resource-Han-Rounded-CN-Regular` | 约 3.2 MB |
| `ResourceHanRoundedCN-Bold.ttf` | Bold | `Resource-Han-Rounded-CN-Bold` | 约 3.1 MB |
| `ResourceHanRoundedCN-Heavy.ttf` | Heavy | `Resource-Han-Rounded-CN-Heavy` | 约 3.0 MB |
| `OFL.txt` | — | SIL OFL 1.1 许可证全文 | — |

## 音频（VirtualPet/VirtualPet/Audio/）

- 生成方式：`tools/generate_audio.py`（Python 标准库合成单声道 WAV → macOS `afconvert` 编码 AAC `.m4a`；仓库根目录执行 `python3 tools/generate_audio.py` 可完整重建）。原创程序合成，无第三方素材，无版权限制。
- 打包方式：`.m4a` 文件放在 `VirtualPet/VirtualPet/Audio/`，随工程目录同步自动加入 App bundle 资源（不经过 `Assets.xcassets`）。
- 播放：`Services/AudioController.swift`（`AVAudioPlayer`，`.ambient` 会话；BGM 循环；音效 / BGM 开关见设置页）。

| 文件 | 时长 | 音色说明 | 使用位置 |
|------|------|----------|----------|
| `sfx_tap.m4a` | 0.07s | 短促高频点击音 | 通用按钮反馈（Tab 切换、设置入口、称号佩戴/卸下、设置页开关预览） |
| `sfx_purchase.m4a` | 0.34s | 双音上行「到账」叮声 | 购买道具 / 装饰品 |
| `sfx_feed.m4a` | 0.30s | 三连短促低音「咀嚼」 | 喂食完成 |
| `sfx_bath.m4a` | 0.46s | 水声噪声 + 上滑水泡音 | 洗澡完成 |
| `sfx_play.m4a` | 0.42s | 四音上行琶音 | 玩耍完成 |
| `sfx_hello.m4a` | 0.36s | 两音上行问候音 | 打招呼 |
| `sfx_sleep.m4a` | 0.62s | 三音下行舒缓音 | 进入睡眠 |
| `sfx_wake.m4a` | 0.38s | 两音上行唤醒音 | 唤醒 |
| `sfx_levelup.m4a` | 0.78s | 琶音 + 和弦收束 | 阶段提升 / 等级提升 |
| `sfx_claim.m4a` | 0.40s | 双音上行领取音 | 任务领取、成就 / 称号解锁、图鉴完成、活动完成结算、家园升级、联赛晋级、生蛋诞生 |
| `sfx_sick.m4a` | 0.58s | 两音下行带颤音 | 宠物生病 |
| `sfx_heal.m4a` | 0.60s | 三音上行清亮音 | 治疗恢复（吃药 / 医院 / 求助 / 自然自愈） |
| `sfx_crack.m4a` | 0.32s | 两下短促蛋壳轻响（噪声 + 高频短音） | 破壳演出裂纹阶段（约 1.0s；开局第 3 幕与生蛋传承共用） |
| `sfx_hatch.m4a` | 0.82s | 破壳声 + 上行琶音欢呼收束 | 破壳演出破壳 / 出场阶段（约 2.0s；开局第 3 幕与生蛋传承共用） |
| `bgm_main.m4a` | 19.2s | C 大调五声音阶音乐盒循环 + 和弦铺底 | 全局背景音乐（循环播放） |
