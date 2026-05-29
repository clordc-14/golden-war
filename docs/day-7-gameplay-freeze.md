# 第 7 天玩法冻结记录

日期：2026-05-29  
阶段标记：`v0.2 local full rules`

## 冻结结论

本地完整玩法第一版进入冻结。第 8-12 天可以重构规则架构，但不应改变当前 UI、测试场景和自动测试依赖的核心规则入口；如果必须调整入口，需要同步更新本记录、README 和对应自动化测试。

第 1-7 天范围内不再加入新玩法。后续趣味规则先进入 backlog，等规则模块拆分完成后再按“配置 → 校验 → 结算 → UI → 测试场景 → 自动测试”的流程接入。

## 已冻结玩法范围

- 2-4 名本地玩家、RPS 决定行动权、行动提交后统一结算、胜负检查。
- 核心道具：小刀、盾牌、枪、子弹、铲子、箱子、大炮、炮弹、替身、替身盾牌、公司、钥匙。
- 核心状态：存活/淘汰、金钱、上层/下层、远离/靠近/不同层、枪瞄准、大炮双目标瞄准、箱子状态。
- 核心交互：购买与持有上限、赚钱、靠近/远离、挖洞换层、枪瞄准/逃离瞄准、箱子塞入/上锁/抽氧/开锁/逃出、大炮开火、替身防御、公司收入、攻击冲突 RPS、攻击失效重选。
- 本地试玩入口：经济购买、距离/层级/瞄准、攻击与盾牌、同时攻击平局、箱子控制链、大炮双目标、替身防御、公司收入、2/3/4 人演示路线。

## 核心规则接口冻结

第 8-12 天重构时，以下入口需要保持行为兼容：

- `GameState.create_local_room(player_count, config)`
- `GameState.start_game(room)`
- `GameState.start_next_round(room)`
- `GameState.submit_rps(room, player_id, choice)`
- `GameState.resolve_rps(room)`
- `GameState.get_available_actions(room, player_id, config)`
- `GameState.validate_action(room, player_id, action, config)`
- `GameState.submit_action(room, player_id, action, config)`
- `GameState.resolve_actions(room, config)`
- `GameState.apply_action(room, player_id, action, config)`
- `GameState.resolve_damage(room, attacker_id, target_id, attack_type)`
- `GameState.check_victory(room)`
- `GameState.get_pair_distance(room, a, b)`
- `GameState.set_pair_distance(room, a, b, distance)`
- `GameState.get_relation_from_self(room, self_id, target_id)`
- `GameState.clear_invalid_relations_for_player(room, player_id)`
- `GameState.add_event(room, message)`

冻结的数据约定：

- UI 和测试只通过 `type` + `payload` 提交行动意图，不直接修改金钱、道具、生死、距离、瞄准或箱子状态。
- `room["events"]` 保留最近可见日志，`room["event_history"]` 保留完整复盘日志。
- 道具价格和持有上限继续由 `data/game_config.json` 和 `GameConfig.DEFAULT_CONFIG` 提供。
- `ActionTypes.gd` 中的阶段、行动、道具、距离、层级、RPS 和箱子状态字符串保持兼容。

## 自动验收范围

第 7 天冻结验收应至少运行：

```powershell
& 'D:\Godot\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64_console.exe' --headless --log-file 'D:\New project\godot_gameplay_freeze_day7.log' --path 'D:\New project' --script res://scripts/tests/GameplayFreezeReadinessTest.gd
& 'D:\Godot\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64_console.exe' --headless --log-file 'D:\New project\godot_demo_readiness_day7.log' --path 'D:\New project' --script res://scripts/tests/DemoReadinessTest.gd
& 'D:\Godot\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64_console.exe' --headless --log-file 'D:\New project\godot_full_rules_day7.log' --path 'D:\New project' --script res://scripts/tests/FullRulesReadinessTest.gd
& 'D:\Godot\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64_console.exe' --headless --log-file 'D:\New project\godot_rule_boundary_day7.log' --path 'D:\New project' --script res://scripts/tests/RuleBoundaryQaTest.gd
& 'D:\Godot\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64_console.exe' --headless --log-file 'D:\New project\godot_event_log_day7.log' --path 'D:\New project' --script res://scripts/tests/EventLogFlowTest.gd
```

本次执行记录：

- `GameplayFreezeReadinessTest.gd`：通过。
- `DemoReadinessTest.gd`：通过。
- `TestScenarioFlowTest.gd`：通过。
- `FullRulesReadinessTest.gd`：通过。
- `RuleBoundaryQaTest.gd`：通过。
- `EventLogFlowTest.gd`：通过。
- 核心专项测试：`BoxFlowTest.gd`、`CannonFlowTest.gd`、`SubstituteDefenseFlowTest.gd`、`CompanyEconomyFlowTest.gd`、`AttackConflictFlowTest.gd`、`ReselectActionFlowTest.gd`、`AttackDefenseFlowTest.gd`、`DistanceAimFlowTest.gd`、`EconomyFlowTest.gd`、`RpsFlowTest.gd` 均通过。

## 已知问题

- Windows 导出暂未生成 `builds/windows/GoldenWarDemo.exe`，原因是当前机器缺少 Godot 4.6.2 Windows Export Templates。
- `GameState.gd` 已经承担校验、结算、日志、回合推进等职责；第 8-12 天应优先拆分，但保持上方公开入口稳定。
- Godot 默认 `user://logs` 在本机偶发写入失败；headless 验收建议统一使用工作区内 `--log-file`。
- UI 仍是本地 demo 级别，足够验证规则，但新手引导、tooltip、动效、音效和公开试玩级 UX 留到后续阶段。

## 未来趣味玩法 backlog

优先级按“低美术成本、低接口冲击、容易自动化验证”排序：

1. 反制瞄准道具：一次性清除枪瞄准或大炮瞄准，适合验证新道具接入流程。
2. 临时保护状态：下一次普通攻击无效，但不抵挡大炮和箱子抽氧，用于扩展防御优先级。
3. 暴露状态：被暴露玩家下回合无法逃离瞄准或更容易被瞄准，用于扩展临时状态持续时间。
4. 资源奖励回合：特定回合全员或特定层级获得额外金钱，用于验证回合推进中的地图事件。
5. 强制换层道具：改变目标层级但不直接造成伤害，用于测试层级和瞄准清理规则。
6. 轻量角色被动：例如开局多 1 金或首次赚钱额外 +1，只作为后续平衡实验。
7. 特殊胜负条件：记录为远期实验，不进入第一轮公开试玩主规则。

## 下一阶段入口

第 8 天开始拆分验证器：优先从 `GameState.gd` 中抽出行动校验和购买校验，目标是新增 `ActionValidator` 与 `PurchaseValidator`，并保持本记录中的公开入口和测试行为不变。
