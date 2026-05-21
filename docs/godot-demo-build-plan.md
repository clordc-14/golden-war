# Godot 本地完整玩法 Demo 构建计划书

版本：v0.1  
日期：2026-05-10  
目标引擎：Godot 4.x  
对应设计文档：`docs/game-development-design.md`

## 1. 目标与边界

### 1.1 Demo 目标

本计划用于指导个人开发者快速构建一个可玩的 Godot 本地 demo。首版 demo 不追求最终美术和联网体验，而是优先验证完整玩法逻辑是否成立。

首版 demo 必须做到：

- 支持 2 至 4 名本地玩家。
- 支持同一台电脑轮流操作。
- 完整跑通回合流程：回合开始、石头剪刀布、行动权判定、行动选择、行动结算、胜负检查。
- 实现核心道具闭环：小刀、盾牌、枪、子弹、铲子。
- 实现核心状态：存活、淘汰、金钱、层级、远离、靠近、不同层、枪瞄准。
- 用 2D 卡片、按钮、图标占位和事件日志表达游戏状态。
- 让开发者可以反复本地测试并调整规则。

### 1.2 首版不做内容

首版 demo 明确不做：

- 在线联机、账号、匹配、房间列表。
- WebSocket 或 Socket.IO 服务端。
- 断线重连、观战、聊天。
- 完整角色美术、动画、音效。
- 箱子、大炮、替身、替身盾牌、公司、钥匙。
- 攻击双方同回合互打时的追加石头剪刀布判定。
- 攻击目标逃离后 20 秒重选。

这些内容放入后续里程碑，避免首版范围失控。

### 1.3 开发原则

- 规则先行，表现后补：先让纯逻辑正确，再做 UI 和动画。
- 客户端也按“权威规则层”思路组织：UI 只提交意图，规则引擎负责判断是否合法。
- 状态全部显式展示：玩家为什么不能行动、为什么攻击失败，都必须在事件日志中看得到。
- 数据配置化：价格、上限、倒计时写入配置，方便后续平衡。
- 所有核心规则都要能通过本地测试场景复现。

## 2. 推荐 Godot 项目结构

在仓库根目录创建 Godot 项目，推荐结构如下：

```text
D:\New project\
  project.godot
  docs\
    game-development-design.md
    godot-demo-build-plan.md
  scenes\
    MainGame.tscn
    ui\
      PlayerCard.tscn
      ActionPanel.tscn
      RpsPanel.tscn
      EventLog.tscn
      TargetPicker.tscn
  scripts\
    core\
      GameConfig.gd
      GameState.gd
      RuleEngine.gd
      ActionTypes.gd
      TestScenarios.gd
    ui\
      MainGame.gd
      PlayerCard.gd
      ActionPanel.gd
      RpsPanel.gd
      EventLog.gd
      TargetPicker.gd
  data\
    game_config.json
  assets\
    icons\
    placeholders\
```

如果后续想把 Godot 项目放进子目录，也可以使用 `godot/` 作为项目根，但首版建议直接在仓库根目录建 Godot 项目，路径更短，资源引用更简单。

## 3. 核心数据设计

### 3.1 枚举与常量

在 `scripts/core/ActionTypes.gd` 中集中维护字符串常量，避免各脚本手写魔法字符串。

推荐常量：

```gdscript
const PHASE_SETUP := "SETUP"
const PHASE_RPS_SELECT := "RPS_SELECT"
const PHASE_RPS_RESOLVE := "RPS_RESOLVE"
const PHASE_ACTION_SELECT := "ACTION_SELECT"
const PHASE_ACTION_RESOLVE := "ACTION_RESOLVE"
const PHASE_GAME_OVER := "GAME_OVER"

const LAYER_UPPER := "UPPER"
const LAYER_LOWER := "LOWER"

const DISTANCE_FAR := "FAR"
const DISTANCE_NEAR := "NEAR"
const RELATION_DIFFERENT_LAYER := "DIFFERENT_LAYER"

const RPS_ROCK := "ROCK"
const RPS_SCISSORS := "SCISSORS"
const RPS_PAPER := "PAPER"
const RPS_FORFEIT := "FORFEIT"
```

首版行动类型：

```gdscript
const ACTION_PASS := "PASS"
const ACTION_EARN := "EARN"
const ACTION_BUY := "BUY"
const ACTION_MOVE_AWAY := "MOVE_AWAY"
const ACTION_DIG := "DIG"
const ACTION_ESCAPE_AIM := "ESCAPE_AIM"
const ACTION_KNIFE_APPROACH := "KNIFE_APPROACH"
const ACTION_KNIFE_ATTACK := "KNIFE_ATTACK"
const ACTION_GUN_AIM := "GUN_AIM"
const ACTION_GUN_SHOOT := "GUN_SHOOT"
const ACTION_SHOVEL_APPROACH := "SHOVEL_APPROACH"
const ACTION_SHOVEL_ATTACK := "SHOVEL_ATTACK"
```

首版购买项：

```gdscript
const ITEM_KNIFE := "knife"
const ITEM_SHIELD := "shield"
const ITEM_GUN := "gun"
const ITEM_BULLET := "bullet"
const ITEM_SHOVEL := "shovel"
```

### 3.2 配置表

在 `data/game_config.json` 中维护首版配置：

```json
{
  "timers": {
    "rpsSelectSeconds": 6,
    "actionSelectSeconds": 20
  },
  "players": {
    "minPlayers": 2,
    "maxPlayers": 4
  },
  "prices": {
    "knife": 1,
    "shield": 1,
    "gun": 2,
    "bullet": 1,
    "shovel": 3
  },
  "caps": {
    "knife": 1,
    "shield": 1,
    "gun": 1,
    "bullets": 3,
    "shovel": 1
  }
}
```

`GameConfig.gd` 负责读取 JSON，并提供默认值兜底。读取失败时使用内置默认配置，同时在事件日志中提示配置加载失败。

### 3.3 玩家状态

`GameState.gd` 中每名玩家使用 Dictionary 表示即可，首版不需要自定义 Resource。

推荐结构：

```gdscript
{
  "id": "P1",
  "name": "玩家 1",
  "seat_index": 0,
  "alive": true,
  "money": 0,
  "layer": "UPPER",
  "inventory": {
    "knife": 0,
    "shield": 0,
    "gun": 0,
    "bullets": 0,
    "shovel": 0
  },
  "gun_aim_target_id": ""
}
```

说明：

- `gun_aim_target_id` 为空字符串表示没有有效瞄准。
- 铲子挖地不消耗铲子；铲子攻击后消耗铲子。
- 小刀攻击后消耗小刀。
- 枪射击后只消耗子弹，不消耗枪。

### 3.4 房间状态

`GameState.gd` 维护全局房间状态：

```gdscript
var room := {
  "phase": "SETUP",
  "round": 0,
  "current_player_id": "",
  "players": {},
  "player_order": [],
  "distances": {},
  "pending_rps": {},
  "action_player_queue": [],
  "pending_actions": {},
  "winner_id": "",
  "result": "",
  "events": []
}
```

字段说明：

- `players`：玩家 ID 到玩家状态的映射。
- `player_order`：按座位顺序保存玩家 ID。
- `distances`：两名玩家的距离状态，键使用排序后的 `pair_key(a, b)`。
- `pending_rps`：本轮石头剪刀布选择。
- `action_player_queue`：本轮获得行动权、等待轮流选择行动的玩家列表。
- `pending_actions`：当前行动选择结果。首版可以轮流结算，也可以收集后统一结算；推荐先轮流选择、再按优先级统一结算。
- `events`：最近事件日志，最多保留 80 条。

### 3.5 距离与层级

`GameState.gd` 提供：

```gdscript
func pair_key(a: String, b: String) -> String
func get_pair_distance(a: String, b: String) -> String
func set_pair_distance(a: String, b: String, distance: String) -> void
func get_relation_from_self(self_id: String, target_id: String) -> String
func clear_invalid_relations_for_player(player_id: String) -> void
```

规则：

- 玩家不同层时，展示关系为 `DIFFERENT_LAYER`。
- 玩家切换层级后，与所有不同层玩家的靠近关系重置为 `FAR`。
- 玩家切换层级后，清理自己发起的枪瞄准，也清理其他玩家指向自己的枪瞄准。

## 4. 规则引擎设计

`RuleEngine.gd` 只处理规则，不直接操作 UI 节点。所有函数接收 `GameState` 或其中的 room/player 数据，返回结果和事件。

### 4.1 初始化

必要函数：

```gdscript
func create_local_room(player_count: int) -> Dictionary
func start_game(room: Dictionary) -> Dictionary
func start_next_round(room: Dictionary) -> Dictionary
```

初始化规则：

- 玩家数量限制为 2 至 4。
- 所有玩家开局存活、金钱 0、上层、无道具。
- 所有玩家两两距离为 `FAR`。
- 开始游戏后进入第 1 回合的 `RPS_SELECT` 阶段。

### 4.2 RPS 判定

必要函数：

```gdscript
func submit_rps(room: Dictionary, player_id: String, choice: String) -> Dictionary
func resolve_rps(room: Dictionary) -> Dictionary
```

判定规则：

- 只有存活玩家参与 RPS。
- 未选择的存活玩家按 `FORFEIT` 处理。
- 有效选择只出现 1 种手势：无人获得行动权。
- 有效选择出现 3 种手势：无人获得行动权。
- 有效选择出现 2 种手势：克制对方的手势获胜，所有选择胜出手势的玩家获得行动权。
- 全员弃权：无人获得行动权。

RPS 结算后：

- 如果无人获得行动权，直接进入胜负检查，然后进入下一回合。
- 如果有人获得行动权，进入 `ACTION_SELECT` 阶段，并按座位顺序轮流选择行动。

### 4.3 行动可用性

必要函数：

```gdscript
func get_available_actions(room: Dictionary, player_id: String) -> Array
func validate_action(room: Dictionary, player_id: String, action: Dictionary) -> Dictionary
```

`get_available_actions` 返回数组，每项包含：

```gdscript
{
  "type": "BUY",
  "label": "购买小刀",
  "enabled": true,
  "reason": "",
  "payload": { "item": "knife" },
  "requires_target": false
}
```

不可用行动也要返回，用于 UI 置灰和显示原因。例如：

- 金钱不足。
- 已达到持有上限。
- 没有枪，不能买子弹。
- 没有子弹，不能射击。
- 目标不同层，不能靠近或瞄准。
- 未靠近，不能近战攻击。
- 没有被瞄准，不能逃离瞄准。

首版行动：

- 赚钱。
- 购买小刀、盾牌、枪、子弹、铲子。
- 靠近、小刀攻击。
- 枪瞄准、枪射击。
- 铲子攻击、挖地。
- 逃离瞄准。
- 远离。
- 放弃。

### 4.4 行动结算顺序

首版仍按设计文档的优先级结算，但范围缩小：

1. 状态解除与位移：逃离瞄准、远离、挖地。
2. 经济与购买：赚钱、购买。
3. 建立关系：靠近、枪瞄准。
4. 攻击与淘汰：小刀攻击、枪射击、铲子攻击。

必要函数：

```gdscript
func submit_action(room: Dictionary, player_id: String, action: Dictionary) -> Dictionary
func resolve_actions(room: Dictionary) -> Dictionary
func apply_action(room: Dictionary, player_id: String, action: Dictionary) -> Dictionary
```

首版为了降低复杂度，行动选择可以轮流进行，但结算仍统一执行。所有获得行动权的玩家提交行动后，再按优先级结算。

### 4.5 购买规则

购买结果结构：

```gdscript
{
  "ok": true,
  "reason": "",
  "events": []
}
```

购买规则：

- 小刀：价格 1，上限 1。
- 盾牌：价格 1，上限 1。
- 枪：价格 2，上限 1，购买后子弹 +1，但不得超过 3。
- 子弹：价格 1，需要已有枪，子弹上限 3。
- 铲子：价格 3，上限 1。

失败原因要可读：

- `金钱不足`
- `已达到持有上限`
- `需要先拥有枪`
- `当前状态不能购买`

### 4.6 攻击与防御

首版攻击类型：

- 小刀攻击。
- 枪射击。
- 铲子攻击。

共同规则：

- 目标必须存活。
- 小刀和铲子攻击要求双方同层且关系为靠近。
- 枪射击要求有枪、有子弹，且目标已被瞄准或与枪手同层靠近；目标不能不同层。
- 小刀攻击后小刀 -1。
- 铲子攻击后铲子 -1。
- 枪射击后子弹 -1。

防御优先级：

1. 盾牌。
2. 无防御则淘汰。

首版暂不实现替身和替身盾牌。

防御结算：

```gdscript
func resolve_damage(room: Dictionary, attacker_id: String, target_id: String, attack_type: String) -> Dictionary
```

规则：

- 目标有盾牌时，盾牌 -1，目标存活。
- 目标没有盾牌时，`alive = false`。
- 玩家被淘汰后，清理该玩家相关靠近关系和枪瞄准。
- 淘汰事件必须写入事件日志。

### 4.7 胜负检查

必要函数：

```gdscript
func check_victory(room: Dictionary) -> Dictionary
```

规则：

- 存活玩家数量为 1：进入 `GAME_OVER`，记录 winner_id。
- 存活玩家数量为 0：进入 `GAME_OVER`，result 为 `DRAW`。
- 存活玩家数量大于 1：继续下一回合。

首版如果多个玩家在同一结算点被淘汰导致 0 人存活，显示平局。

## 5. UI 与场景设计

### 5.1 MainGame.tscn

主场景负责布局和流程调度，不直接写复杂规则。

建议区域：

- 顶部状态栏：回合数、当前阶段、当前操作玩家、倒计时。
- 左侧玩家区：所有玩家卡片。
- 中央关系区：上层/下层两个区域，展示玩家所在层级和关系提示。
- 右侧事件日志。
- 底部操作区：RPS 面板或行动面板。

`MainGame.gd` 职责：

- 创建本地房间。
- 调用规则引擎推进阶段。
- 刷新所有 UI。
- 管理当前本地操作玩家。
- 在 RPS 阶段轮流让存活玩家选择石头剪刀布。
- 在行动阶段轮流让获得行动权的玩家选择行动。

### 5.2 PlayerCard.tscn

展示单名玩家状态。

必须显示：

- 玩家名和座位号。
- 存活/淘汰。
- 金钱。
- 层级：上层/下层。
- 道具数量：小刀、盾牌、枪、子弹、铲子。
- 是否被枪瞄准。
- 与当前操作玩家的关系：自己、远离、靠近、不同层。

视觉建议：

- 存活玩家使用正常亮度。
- 淘汰玩家灰化。
- 当前操作玩家高亮边框。
- 被瞄准玩家显示红色准星小标记。

### 5.3 RpsPanel.tscn

RPS 面板包含：

- 当前选择玩家名。
- 石头、剪刀、布三个按钮。
- 放弃按钮。
- 选择后显示“已锁定”。

首版本地轮流操作时，可以不隐藏上一名玩家选择；如果需要模拟真实对战，可在选择后自动清空面板并提示交给下一名玩家。

### 5.4 ActionPanel.tscn

行动面板包含：

- 当前行动玩家名。
- 行动按钮列表。
- 购买区。
- 目标选择区。
- 确认按钮。
- 放弃按钮。

交互规则：

- 可用行动按钮正常显示。
- 不可用行动按钮置灰，并在鼠标悬停或旁边小字显示原因。
- 需要目标的行动先选择行动，再显示合法目标。
- 不合法目标不显示，或显示为灰色并附原因。

### 5.5 EventLog.tscn

事件日志必须能帮助开发者调试规则。

事件格式建议：

```text
第 3 回合：玩家 1 购买了枪，获得 1 发子弹。
第 3 回合：玩家 2 选择石头，玩家 3 选择剪刀，玩家 2 获得行动权。
第 4 回合：玩家 1 瞄准了玩家 2。
第 5 回合：玩家 1 射击玩家 2，玩家 2 的盾牌被消耗。
```

最多保留 80 条，超出后删除最旧事件。

## 6. 开发任务拆分

### 阶段 A：Godot 项目与基础骨架

目标：项目能打开，主界面能显示空状态。

任务：

1. 创建 Godot 4.x 2D 项目。
2. 建立推荐目录结构。
3. 创建 `MainGame.tscn` 和 `MainGame.gd`。
4. 创建 `GameConfig.gd`，读取 `data/game_config.json`。
5. 创建基础 UI 占位：顶部栏、玩家区、行动区、事件日志。

验收：

- Godot 可以运行主场景。
- 界面能显示“未开始”状态。
- 配置加载成功或使用默认配置。

### 阶段 B：房间与玩家初始化

目标：能创建 2 至 4 名本地玩家并显示状态。

任务：

1. 实现 `create_local_room(player_count)`。
2. 初始化玩家状态和两两距离。
3. 渲染玩家卡片。
4. 添加“开始游戏”按钮。
5. 开始游戏后进入第 1 回合。

验收：

- 可选择 2、3、4 名玩家。
- 所有玩家开局金钱 0、上层、存活、无道具。
- 所有玩家两两关系为远离。

### 阶段 C：RPS 回合流程

目标：能通过石头剪刀布决定行动权。

任务：

1. 实现 RPS 选择队列。
2. 实现石头、剪刀、布、放弃按钮。
3. 实现 `resolve_rps` 多人判定。
4. 显示获得行动权的玩家列表。
5. 无人获得行动权时自动进入下一回合。

验收：

- 2 人普通胜负正确。
- 多人两种手势时胜出手势玩家都获得行动权。
- 三种手势同时出现时无人行动。
- 全员同手势时无人行动。
- 全员放弃时无人行动。

### 阶段 D：经济与购买

目标：行动权玩家可以赚钱或购买核心道具。

任务：

1. 实现行动选择队列。
2. 实现赚钱行动。
3. 实现购买小刀、盾牌、枪、子弹、铲子。
4. 实现购买校验和失败原因。
5. 刷新玩家卡片和事件日志。

验收：

- 赚钱后金钱 +1。
- 金钱足够时购买成功并扣钱。
- 枪购买成功时枪 +1、子弹 +1。
- 没有枪时不能购买子弹。
- 达到上限时不能继续购买。

### 阶段 E：距离、层级与瞄准

目标：能表现远离、靠近、不同层、枪瞄准。

任务：

1. 实现 `pair_key`、距离读取和写入。
2. 实现基础靠近行动：获得行动权即可靠近同层存活玩家。
3. 实现远离行动。
4. 实现枪瞄准。
5. 实现逃离瞄准。
6. 实现铲子挖地。
7. 挖地后清理不同层的靠近和瞄准关系。

验收：

- 靠近后双方都显示靠近。
- 靠近不要求持有小刀或铲子。
- 远离后双方恢复远离。
- 挖地后玩家切换层级。
- 不同层显示为不同层。
- 不同层不能靠近或瞄准。
- 任一方切换层级后枪瞄准失效。

### 阶段 F：攻击、防御与淘汰

目标：核心攻击链路可玩。

任务：

1. 实现小刀攻击。
2. 实现枪射击。
3. 实现铲子攻击。
4. 实现盾牌防御。
5. 实现淘汰状态。
6. 淘汰后清理该玩家相关距离和瞄准。
7. 实现胜负检查。

验收：

- 小刀和铲子必须靠近后才能攻击。
- 枪必须有子弹，并且目标已被瞄准或与枪手靠近时才能射击。
- 盾牌抵挡一次攻击后消耗。
- 无盾牌目标被淘汰。
- 淘汰玩家不能继续参与 RPS 或行动。
- 最后一名存活玩家胜利。
- 0 名存活玩家时平局。

### 阶段 G：可玩性整理

目标：demo 能被其他人顺畅试玩。

任务：

1. 优化主界面信息密度。
2. 给不可用行动补充清晰原因。
3. 补充事件日志文本。
4. 增加“重开本局”按钮。
5. 增加测试场景入口，例如直接给玩家加钱或发道具。
6. 增加 README 式说明入口，说明首版范围。

验收：

- 新玩家不看代码也能理解当前该谁操作。
- 每次行动后状态变化清楚。
- 关键失败原因能在 UI 中看到。
- 可以连续玩多局。

## 7. 本地测试场景

建议在 `TestScenarios.gd` 中提供快速测试入口，方便开发者不用从 0 金钱慢慢攒。

### 7.1 RPS 测试

- 场景 1：P1 石头，P2 剪刀，P1 获得行动权。
- 场景 2：P1 石头，P2 石头，无人行动。
- 场景 3：P1 石头，P2 剪刀，P3 剪刀，P1 获得行动权。
- 场景 4：P1 石头，P2 剪刀，P3 布，无人行动。

### 7.2 购买测试

- P1 金钱 1，可购买小刀或盾牌。
- P1 金钱 2，可购买枪，购买后子弹为 1。
- P1 没有枪时，购买子弹按钮置灰。
- P1 子弹为 3 时，购买子弹按钮置灰。

### 7.3 距离与层级测试

- P1 获得行动权，P2 同层，P1 可靠近 P2。
- P1 靠近 P2 后，P1 可攻击 P2。
- P1 有铲子，挖地后切换到下层。
- P1 下层、P2 上层时，双方显示不同层，不能靠近或瞄准。

### 7.4 攻击测试

- P1 有小刀且靠近 P2，P2 无盾牌，攻击后 P2 淘汰。
- P1 有小刀且靠近 P2，P2 有盾牌，攻击后 P2 存活且盾牌消耗。
- P1 有枪和子弹并瞄准 P2，射击后按盾牌规则结算。
- P1 有铲子且靠近 P2，攻击后铲子消耗。

### 7.5 胜负测试

- 2 人局中 P1 淘汰 P2 后，P1 胜利。
- 多人局中淘汰到只剩 1 人时，进入游戏结束。
- 调试场景中所有玩家同时淘汰时，结果为平局。

## 8. 后续里程碑

### M2：完整道具与状态机

在核心闭环稳定后，再加入完整设计文档中的复杂道具。

新增内容：

- 箱子：靠近、塞入、上锁、抽空氧气。
- 大炮：瞄准最多两名目标、开炮、炮弹。
- 替身：赚钱加成、防御抵挡。
- 替身盾牌：保护替身，抵挡小刀、枪、铲子。
- 公司：每回合自动收入。
- 钥匙：开锁但不消耗。
- 完整防御优先级。
- 攻击目标逃离导致行动失效后的重选机制。
- 攻击双方互打时的攻击顺序 RPS。

M2 完成标准：设计文档第 8 至 17 节的核心边界情况均可本地复现。

### M3：多人在线升级

联网阶段建议引入独立服务端，而不是让 Godot 客户端直接互相同步。

推荐架构：

- Node.js/TypeScript 服务端负责房间、状态机、规则结算。
- Godot 客户端通过 WebSocket 发送意图并接收快照。
- Godot 只做展示和输入，不直接修改权威状态。

服务端事件参考设计文档：

- `room.join`
- `rps.choose`
- `action.choose`
- `room.snapshot`
- `phase.changed`
- `rps.resolved`
- `action.resolved`
- `player.eliminated`
- `game.over`
- `error.toast`

M3 完成标准：2 至 4 名玩家可在局域网或本机多开客户端完成一局。

### M4：表现、平衡与发布

最后再投入表现层和发布准备。

新增内容：

- 2D 人物立绘或小人动画。
- 道具图标和状态特效。
- 倒计时动画、淘汰动画、开枪反馈、挖地反馈。
- 音效和简单背景音乐。
- 新手提示和道具说明。
- 平衡数据记录：平均局长、道具购买率、淘汰来源、胜率。
- Windows 可执行包导出。

## 9. 推荐开发节奏

个人开发者建议按 7 至 14 天完成首版本地 demo。

建议安排：

- 第 1 天：Godot 项目、目录、配置、基础 UI。
- 第 2 天：玩家状态、房间初始化、玩家卡片。
- 第 3 天：RPS 流程和行动权。
- 第 4 天：赚钱和购买。
- 第 5 天：距离、靠近、远离、瞄准。
- 第 6 天：铲子挖地和层级失效。
- 第 7 天：攻击、防御、淘汰、胜负。
- 第 8 至 10 天：UI 整理、事件日志、测试场景。
- 第 11 至 14 天：试玩、修规则、准备演示包。

如果时间更紧，可以先只做 2 人局，再扩展到 3 至 4 人局。

## 10. 最小可演示版本定义

当以下流程可完整跑通时，首版 demo 即可视为完成：

1. 启动游戏，选择 2 至 4 名本地玩家。
2. 点击开始游戏，进入第 1 回合。
3. 所有存活玩家轮流选择石头、剪刀、布。
4. 系统判定行动权。
5. 行动权玩家轮流赚钱、购买或使用道具。
6. 玩家可以靠近、瞄准、挖地、攻击。
7. 攻击会正确消耗道具、盾牌或淘汰目标。
8. 层级不同会阻止靠近和瞄准。
9. 只剩一名玩家存活时显示胜利。
10. 事件日志能解释整局发生了什么。

## 11. 关键注意事项

- 不要一开始做联网。联网会放大调试成本，应该等本地规则稳定后再做。
- 不要用真实坐标距离替代设计中的距离状态。这个游戏的距离是离散关系：远离、靠近、不同层。
- 不要让 UI 直接改金钱、道具或存活状态。UI 必须调用规则函数。
- 不要在首版加入所有道具。箱子、大炮和替身会显著增加边界情况。
- 事件日志非常重要。规则复杂时，日志比动画更能帮助调试。
- 每新增一个道具动作，都先写校验，再写结算，最后接 UI。

## 12. 首版完成后的下一步

首版本地 demo 完成后，建议按以下顺序继续：

1. 找 2 至 3 位玩家试玩 10 局，记录卡住的 UI 和规则争议。
2. 根据试玩反馈调整道具价格和行动节奏。
3. 再实现箱子、大炮、替身等完整道具。
4. 把 `RuleEngine` 的规则迁移或复刻到 TypeScript 服务端。
5. Godot 客户端改为接收服务端快照，而不是自己结算权威状态。
6. 制作更完整的 2D 角色、道具和动画表现。
