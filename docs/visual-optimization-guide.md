# Golden War 画面优化与素材接入指南

版本：v0.1  
日期：2026-06-03  
对应文档：`docs/post-demo-development-roadmap.md`、`docs/game-development-design.md`、`docs/godot-demo-build-plan.md`

## 1. 目标

本指南用于把当前规则验证型 UI 升级为可用于公开试玩和 Steam demo 的实际游戏画面。目标不是一次性做完整商业美术，而是先建立一套可扩展、可替换、能清楚表达行为动作的 2D 像素风表现层。

第 17 天后的画面目标：

- 主流程从“玩家卡片 + 行动按钮 + 事件日志”升级为“双层舞台 + 角色小人 + 道具/状态图标 + 动作反馈 + 短提示”。
- 事件日志保留为开发调试和复盘面板，公开试玩默认折叠。
- 玩家不读长文字，也能看懂谁在行动、谁被瞄准、谁靠近谁、谁被箱子控制、谁受到防御、谁被淘汰。
- 所有商店截图、试玩截图和宣传素材都来自实际画面化 demo。

## 2. 当前项目接入点

当前项目已有：

- 主场景：`scenes/MainGame.tscn`
- 主 UI 脚本：`scripts/ui/MainGame.gd`
- 玩家卡片：`scenes/ui/PlayerCard.tscn`、`scripts/ui/PlayerCard.gd`
- 行动分组：`scripts/ui/ActionPanelGroups.gd`
- 规则状态：`scripts/core/GameState.gd`
- 结构化事件：`scripts/core/EventLogger.gd`
- 测试场景：`scripts/core/TestScenarios.gd`

`MainGame.gd` 目前在 `_build_main_area()` 中创建三列布局：

- 左侧：玩家区。
- 中央：`层级与关系` 文字说明。
- 右侧：事件日志。

第一轮画面优化应优先替换中央区域：新增 `WorldStage.tscn`，把上层/下层、角色、状态和目标选择放到中间；保留原本 `relation_placeholder` 作为折叠调试文本，避免一次改动过大。

## 3. 推荐文件结构

新增目录和文件建议如下：

```text
D:\New project\
  assets\
    pixel\
      characters\
        p1_idle.png
        p1_action.png
        shared_player_sheet.png
      items\
        knife.png
        shield.png
        gun.png
        bullet.png
        box.png
        shovel.png
        cannon.png
        cannonball.png
        substitute.png
        company.png
        key.png
        counter_aim.png
        temporary_protection.png
        force_layer_swap.png
      statuses\
        aim.png
        cannon_aim.png
        near.png
        different_layer.png
        boxed.png
        locked.png
        action_right.png
        eliminated.png
        protected.png
      effects\
        coin_pop.png
        muzzle_flash.png
        cannon_flash.png
        shield_flash.png
        smoke_puff.png
        layer_swap.png
      ui\
        button_frame.png
        panel_frame.png
        toast_frame.png
    audio\
      sfx\
        earn.wav
        buy.wav
        aim.wav
        shoot.wav
        shield.wav
        eliminate.wav
  scenes\
    ui\
      WorldStage.tscn
      ShortEventToast.tscn
  scripts\
    ui\
      WorldStage.gd
      ActionFX.gd
      AssetCatalog.gd
```

`AssetCatalog.gd` 可选。如果素材路径越来越多，建议集中维护路径；如果第一轮素材很少，也可以直接在 `WorldStage.gd` 中 preload。

## 4. 素材规格

### 4.1 像素风通用规格

- 角色基础尺寸：`48x48`。如果动作很简单，也可用 `32x48`。
- 道具图标：`32x32`。
- 状态图标：`24x24` 或 `32x32`。
- 特效帧：`64x64`，用于枪口、大炮、烟尘、防御闪光。
- UI 图标：`24x24` 或 `32x32`。
- 推荐导出格式：透明背景 PNG。
- 像素边缘必须清晰，不做模糊缩放。

### 4.2 角色最小动作表

第一轮不需要完整逐帧动画，但每名玩家至少要能表达这些状态：

| 状态 | 表现方式 | 最小实现 |
| --- | --- | --- |
| 待机 | 角色站在当前层级 | 1 帧 |
| 当前行动者 | 外框、脚底光圈或头顶行动权图标 | 图标/描边 |
| 被选为目标 | 角色闪烁或高亮边框 | Tween 闪烁 |
| 靠近/远离 | 角色位置移动、关系线变化 | Tween 位移 |
| 瞄准/被瞄准 | 目标身上显示准星 | 状态图标 |
| 攻击 | 攻击者短暂前冲或播放枪口/炮口特效 | Tween + 特效 |
| 防御成功 | 目标身上闪盾牌/保护罩 | 图标闪光 |
| 淘汰 | 灰化、倒下或淡出 | 调低透明度/灰化 |

### 4.3 自定义素材命名

命名应稳定、短、可从代码直接映射：

```text
characters/player_base.png
characters/player_palette_1.png
items/knife.png
items/cannonball.png
statuses/temporary_protection.png
effects/muzzle_flash.png
```

不要使用 `新建图像.png`、`图标最终2.png` 这类名称。源文件可以放在 `assets/source/`，导出的游戏内 PNG 放进 `assets/pixel/`。

## 5. Godot 导入设置

像素素材导入后需要保持锐利：

1. 在 Godot FileSystem 中选中 PNG。
2. Import 面板中关闭纹理过滤，或把过滤设置为 Nearest。
3. 关闭 Mipmaps。
4. 压缩优先选择 Lossless 或适合 2D UI 的无损设置。
5. Reimport。

项目级建议：

- Project Settings 中把 Canvas Texture 默认过滤设置为 Nearest。
- `WorldStage` 根节点或角色节点设置 `texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST`。
- 显示比例尽量按整数倍缩放，例如 1x、2x、3x，避免像素边缘发糊。

## 6. WorldStage 设计

### 6.1 场景树建议

`WorldStage.tscn` 建议使用 Control 节点体系，方便接入当前 `MainGame.gd` 的 UI 布局。

```text
WorldStage (Control)
  StageFrame (PanelContainer)
    StageRoot (Control)
      UpperLayer (ColorRect)
      LowerLayer (ColorRect)
      RelationLines (Control)
      PlayerLayer (Control)
      EffectLayer (Control)
      StatusOverlay (Control)
```

说明：

- `UpperLayer` 和 `LowerLayer` 负责显示上下层区域。
- `RelationLines` 用 `_draw()` 画靠近线、瞄准线、大炮锁定线。
- `PlayerLayer` 放每个玩家的角色节点，角色节点建议用 `TextureButton`，方便目标选择点击。
- `EffectLayer` 播放金币、枪口、大炮、盾牌、烟尘等短特效。
- `StatusOverlay` 放短期状态图标和当前行动者提示。

### 6.2 WorldStage API

`WorldStage.gd` 第一轮只需要一个稳定入口：

```gdscript
extends Control
class_name WorldStage

signal target_selected(player_id: String)

func render(room: Dictionary, reference_player_id: String, game_state) -> void:
	# 只读取 room 和 game_state，不直接修改规则状态。
	pass

func play_events(events: Array) -> void:
	# 根据新增事件播放 ActionFX。
	pass
```

`render()` 只负责把当前状态画出来；`play_events()` 只负责播放表现，不改变 `room`。

### 6.3 玩家位置规则

第一轮不需要真实地图寻路。用固定槽位即可：

```text
2 人：0.30, 0.70
3 人：0.20, 0.50, 0.80
4 人：0.16, 0.39, 0.61, 0.84
```

推荐坐标：

- 上层 Y：舞台高度的 `0.32`
- 下层 Y：舞台高度的 `0.72`
- X：按座位号取上述比例

靠近关系不改变规则坐标，只用关系线、轻微靠拢 Tween 或脚底图标表达。不要把真实像素距离当作规则距离。

## 7. 接入 MainGame.gd

### 7.1 添加预加载与变量

在 `scripts/ui/MainGame.gd` 顶部增加：

```gdscript
const WorldStageScene := preload("res://scenes/ui/WorldStage.tscn")

var world_stage: WorldStage
var last_fx_event_count := 0
```

如果暂时没有给 `WorldStage.gd` 加 `class_name WorldStage`，变量类型可先写成 `Control`。

### 7.2 替换中央文字区域

当前 `_build_main_area()` 中央是 `relation_panel` 和 `relation_placeholder`。第一轮推荐保留原面板，但把 `WorldStage` 放在上方：

```gdscript
var relation_panel := _make_section("游戏舞台")
relation_panel.custom_minimum_size = Vector2(560, 0)
relation_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
relation_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL

var relation_content := relation_panel.find_child("Content", true, false) as VBoxContainer

world_stage = WorldStageScene.instantiate()
world_stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
world_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
relation_content.add_child(world_stage)

relation_placeholder = _make_body_label()
relation_placeholder.visible = false
relation_content.add_child(relation_placeholder)
```

这样可以先实现画面，同时不丢失原来的关系调试文本。

### 7.3 在渲染流程里同步舞台

在 `_render_room()` 中，`_render_relations(current_player_id)` 后增加：

```gdscript
if world_stage != null:
	world_stage.render(room, current_player_id, game_state)
	_play_world_stage_events()
```

新增事件播放函数：

```gdscript
func _play_world_stage_events() -> void:
	var history: Array = room.get("event_history", room.get("events", []))
	if world_stage == null:
		last_fx_event_count = history.size()
		return

	if history.size() < last_fx_event_count:
		last_fx_event_count = 0

	var new_events := history.slice(last_fx_event_count, history.size())
	world_stage.play_events(new_events)
	last_fx_event_count = history.size()
```

注意：如果载入测试场景或重开本局，需要把 `last_fx_event_count = 0`。

## 8. ActionFX 事件映射

当前事件已有 `message`、`category`、`details` 字段。第一轮可以先根据 `message` 关键词播放表现，后续再逐步给规则层补 `details`。

### 8.1 第一轮关键词映射

| 事件关键词 | 视觉反馈 | 音效 |
| --- | --- | --- |
| `赚取`、`公司带来` | 金币从玩家身上跳起 | `earn.wav` |
| `购买了` | 道具图标飞入玩家状态栏 | `buy.wav` |
| `靠近` | 两名玩家之间出现靠近线 | 可选 |
| `拉开距离` | 靠近线断开 | 可选 |
| `瞄准` | 目标身上出现准星 | `aim.wav` |
| `射击`、`攻击` | 攻击方向闪光/短冲 | `shoot.wav` |
| `大炮`、`开炮` | 炮口闪光和舞台轻微震动 | `shoot.wav` |
| `盾牌抵挡`、`临时保护抵挡` | 防御闪光 | `shield.wav` |
| `塞入箱子`、`上锁` | 箱子/锁图标出现 | 可选 |
| `切换到`、`强制换层` | 烟尘和上下层移动 | 可选 |
| `淘汰` | 角色灰化/淡出 | `eliminate.wav` |
| `牛仔对决` | 倒计时、开火提示 | 可选 |
| `特殊道具生成` | 特殊道具图标闪烁 | 可选 |

### 8.2 后续结构化事件建议

当画面逻辑稳定后，建议在规则层 `add_event()` 时补 details，例如：

```gdscript
add_event(room, "%s 瞄准了 %s。" % [...], "aim", {
	"actor_id": player_id,
	"target_id": target_id,
	"action_type": ActionTypesScript.ACTION_GUN_AIM,
})
```

这样 `ActionFX` 就不用猜文字，能直接根据 `category` 和 `details` 找到玩家节点。

## 9. 状态图标映射

`WorldStage` 每次 render 时，应根据 `room` 当前状态刷新图标：

| 状态来源 | 显示 |
| --- | --- |
| `room["current_player_id"]` | 当前行动者光圈 |
| `room["action_player_queue"]` | 有行动权图标 |
| `player["alive"] == false` | 淘汰灰化 |
| `player["layer"]` | 上层/下层位置 |
| `game_state.get_relation_from_self(room, a, b)` | 靠近线或不同层提示 |
| `player["gun_aim_target_id"]` | 目标准星 |
| `player["cannon_aim_target_ids"]` | 大炮准星 |
| `player["box_state"]` | 箱子/锁图标 |
| `player["temporary_protection_rounds"]` | 保护罩图标 |
| `room["active_special_item"]` | 舞台中央特殊道具刷新物 |
| `room["next_special_item"]` | 顶部或角落预告小图标 |

## 10. 排版规范

### 10.1 1280x720 最小布局

推荐最小布局：

```text
┌──────────────────────────────────────────────┐
│ 顶部 HUD：回合 / 阶段 / 倒计时 / 配置          │ 64px
├──────────┬──────────────────────┬────────────┤
│ 玩家状态 │      WorldStage       │ 短提示/日志 │
│ 260px    │      自适应           │ 280px       │
├──────────┴──────────────────────┴────────────┤
│ 行动面板：分组按钮 / RPS / 牛仔对决            │ 180-220px
└──────────────────────────────────────────────┘
```

当前底部操作区较高，后续可以从 `300px` 逐步压到 `220px` 左右，让舞台获得更多空间。

### 10.2 1920x1080 推荐布局

- 左侧玩家区：`300-340px`
- 中央舞台：至少 `900px` 宽
- 右侧短提示/日志：`320-380px`
- 底部操作区：`220-260px`

### 10.3 文本压缩原则

- 主舞台上只出现昵称短标、数字、图标和一行短提示。
- 道具说明放 tooltip，不放大段常驻文字。
- 失败原因不超过一句话，例如“目标不同层”“需要先瞄准”“金钱不足”。
- 长日志和完整规则说明放折叠面板或菜单。

## 11. 性能与可维护性

### 11.1 节点复用

当前 `MainGame.gd` 每次渲染会重建部分 UI。`WorldStage` 不建议每次删除重建所有角色节点，而应复用：

```gdscript
var player_nodes := {}

func _ensure_player_node(player_id: String) -> Control:
	if player_nodes.has(player_id):
		return player_nodes[player_id]
	var node := _create_player_node(player_id)
	player_nodes[player_id] = node
	player_layer.add_child(node)
	return node
```

这样 Tween、图标和点击状态更稳定，也减少频繁分配。

### 11.2 素材加载

- 常用图标用 preload 或 `AssetCatalog.gd` 缓存。
- 不要在每帧 `load()` 贴图。
- 小图标可以后续合并成 atlas，但第一轮先保证命名清晰。

### 11.3 动效克制

- 每个行动只需要 0.15-0.45 秒反馈。
- 不要让动画阻塞规则推进。
- 大炮、淘汰等关键事件可以更明显；购买、赚钱保持轻量。
- 同时事件很多时，优先播淘汰、防御、攻击、特殊道具，普通赚钱和购买可只更新图标。

## 12. 推荐实施顺序

### 第 1 步：素材目录和导入设置

- 建立 `assets/pixel/characters`、`items`、`statuses`、`effects`、`ui`。
- 放入最小占位 PNG。
- 设置 Nearest 过滤和无 mipmap。
- 先用占位像素块也可以，但尺寸要按最终规格。

### 第 2 步：WorldStage 静态展示

- 创建 `WorldStage.tscn` 和 `WorldStage.gd`。
- 在中央面板显示上层/下层。
- 根据 `room["player_order"]` 和 `player["layer"]` 显示角色。
- 显示当前行动者、淘汰、被瞄准、箱子、保护罩图标。

验收：载入 2/3/4 人测试场景时，角色和状态位置正确。

### 第 3 步：目标选择接入

- 需要目标时，让 `WorldStage` 高亮合法目标。
- 点击角色后触发 `target_selected(player_id)`。
- 第一轮可以仍保留行动面板按钮；第二轮再把目标按钮合并到舞台点击。

验收：靠近、瞄准、攻击、箱子、大炮目标选择能从舞台上看懂。

### 第 4 步：短提示和折叠日志

- 新增 `ShortEventToast.tscn`。
- 默认只显示最近 1-2 条关键事件。
- 完整 `event_log` 改成折叠面板或调试开关。

验收：事件日志隐藏时仍能完成一局试玩。

### 第 5 步：ActionFX

- 从 `event_history` 增量读取新事件。
- 播放金币、购买、瞄准、攻击、防御、淘汰、换层、特殊道具动画。
- 先按关键词映射，后续再补结构化 details。

验收：第 17 天后画面化试玩路线全部通过。

### 第 6 步：排版和截图检查

- 检查 1280x720。
- 检查 1920x1080。
- 检查 2/3/4 人局。
- 确认没有文字遮挡角色、按钮、状态图标。
- 截 5 张真实 gameplay 图，作为 Steam demo 页面素材候选。

## 13. 画面验收清单

必须通过：

- 不打开事件日志时，能看懂当前回合、当前阶段、当前行动者和可选目标。
- 2 人演示路线中，小刀攻击、盾牌防御、淘汰能通过画面看懂。
- 3 人演示路线中，箱子、大炮、替身、不同层能通过图标/动作看懂。
- 4 人演示路线中，玩家数量增加后 UI 不重叠。
- 牛仔对决有明确倒计时和点击反馈。
- 特殊道具有预告、生成、获取、使用和消失反馈。
- 1280x720 和 1920x1080 下可截图。
- 文字提示短，不出现大段对话框遮挡主舞台。

## 14. 不建议做的事

- 不要在第一轮做复杂骨骼动画或大尺寸角色立绘。
- 不要把真实像素距离当作规则距离，规则距离仍是远离、靠近、不同层。
- 不要让 `WorldStage` 直接修改金钱、道具、生命、层级或距离。
- 不要把每个事件都做成长动画，避免节奏拖慢。
- 不要把所有规则说明堆在主界面；主界面只保留行动必需信息。
- 不要用最终版没有的功能截图宣传 demo。

## 15. 完成定义

当以下条件满足时，可认为第 17-18 天画面化基线完成：

- `WorldStage` 已接入 `MainGame` 中央区域。
- 上层/下层、2-4 名玩家、当前行动者、目标候选、关键状态图标可显示。
- 事件日志可折叠，主流程有短提示。
- 至少 8 个核心反馈可见：赚钱、购买、靠近/远离、瞄准、攻击、防御、换层、淘汰。
- 2/3/4 人演示路线在不读长日志的情况下可理解。
- 截图可用于后续 Steam demo 页面草案。
