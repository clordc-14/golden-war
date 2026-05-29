# Golden War Demo 后续开发计划与阶段记录

版本：v0.3  
日期：2026-05-23  
当前目标：先把已确定规则稳定到“本地完整玩法第一版”，再完成规则架构重构；重构后再扩展额外趣味玩法，最后进入联机、公开试玩和美术表现。

## 开发顺序原则

新的主线顺序：

```text
1-7 天当前规则补全与稳定
→ 8-12 天规则架构重构
→ 额外趣味玩法扩展
→ 联机
→ UI/UX
→ 美术动画音效
```

原则：

- 第 1-7 天只收尾已确定玩法：箱子、大炮、替身、公司、钥匙、攻击冲突、重选、测试场景、日志和基础行动面板。
- 第 7 天结束时做玩法锁定检查，确认当前核心规则可试玩、可解释、测试可跑。
- 第 8-12 天先重构规则架构，把当前 2000 行级别的 `GameState.gd` 拆成更适合扩展的规则模块。
- 重构完成后再新增额外趣味玩法，避免把未验证的新规则继续堆进单个大文件。
- 额外趣味玩法优先做低美术成本的规则内容；成套美术、动画、音效等到玩法和联机更稳定后再投入。

## 当前阶段记录

本轮已完成：

- 建立首个 Git 基线提交：`9d493c8 chore: establish playable demo baseline`。
- 更新 `.gitignore`，排除 Godot 本地缓存、导出包和本地检查日志。
- 扩展本地规则层，新增箱子、大炮、替身、替身盾牌、公司、钥匙、炮弹等完整设计道具。
- 扩展行动类型，新增塞入箱子、上锁、抽空氧气、逃出箱子、开锁、大炮瞄准、大炮开炮。
- 更新购买配置，补全完整道具价格和持有上限。
- 防御结算升级为完整优先级：盾牌、替身盾牌、替身、淘汰。
- 加入公司回合收入、替身赚钱加成、大炮双目标瞄准、箱子控制状态、攻击冲突 RPS 和攻击失效后的重选入口。
- 更新玩家卡片展示，显示箱子状态、大炮瞄准目标和完整道具数量。
- 新增完整玩法测试文件：`BoxFlowTest`、`CannonFlowTest`、`SubstituteDefenseFlowTest`、`CompanyEconomyFlowTest`、`AttackConflictFlowTest`、`ReselectActionFlowTest`、`FullRulesReadinessTest`。
- 第 5 天规则边界 QA 已新增 `RuleBoundaryQaTest.gd` 和 `docs/day-5-rule-boundary-qa.md`，覆盖不同层、淘汰、箱子、瞄准、公司收入、替身防御之间的交互。
- 第 6 天演示包验收已新增 2/3/4 人演示路线，扩展 `DemoReadinessTest.gd`，并记录 `docs/day-6-demo-acceptance.md`。
- 第 7 天玩法冻结检查已新增 `GameplayFreezeReadinessTest.gd` 和 `docs/day-7-gameplay-freeze.md`，冻结当前 `v0.2 local full rules` 规则入口、已知问题和未来趣味玩法 backlog。

当前验收状态：

- 已通过：`GameplayFreezeReadinessTest.gd`、`DemoReadinessTest.gd`、`TestScenarioFlowTest.gd`、`FullRulesReadinessTest.gd`、`RuleBoundaryQaTest.gd`、`EventLogFlowTest.gd` 和核心专项规则测试组合。
- Windows 导出预设已校验；当前机器缺少 Godot 4.6.2 Windows Export Templates，暂未生成 `builds/windows/GoldenWarDemo.exe`。

## 第 1-7 天：本地完整玩法收尾

| 天数 | 目标 | 任务 | 交付物 |
| --- | --- | --- | --- |
| 第 1 天 | 稳定当前规则补全 | 复跑所有旧测试和新增测试，修复箱子、大炮、替身、公司、重选逻辑中的失败点 | 全部 Godot headless 规则测试通过 |
| 第 2 天 | 完整玩法试玩场景 | 给箱子、大炮、替身、公司新增测试场景入口，方便不从零攒钱也能试玩 | `TestScenarios.gd` 新增完整玩法场景 |
| 第 3 天 | 行动面板整理 | 将行动按钮按经济、移动、瞄准、攻击、控制、防御分组，减少按钮淹没感 | 更清晰的本地行动面板 |
| 第 4 天 | 事件日志升级 | 补齐每个复杂结算的日志，包括防御消耗、箱子状态、攻击冲突、重选原因 | 可用日志复盘整局 |
| 第 5 天 | 规则边界 QA | 检查不同层、淘汰、箱子、瞄准、公司收入、替身防御之间的交互 | 边界问题清单和修复 |
| 第 6 天 | 演示包验收 | 用 2-4 人局跑完整玩法演示路线，准备可交给别人试玩的 Windows 包 | 新版 demo 验收清单 |
| 第 7 天 | 玩法冻结检查 | 提交本地完整玩法第一版，记录已知问题、冻结当前核心规则接口，并整理未来趣味玩法 backlog | `v0.2 local full rules` 提交和玩法冻结记录 |

## 第 8-12 天：规则架构重构

| 天数 | 目标 | 任务 | 交付物 |
| --- | --- | --- | --- |
| 第 8 天 | 拆分验证器 | 从 `GameState.gd` 拆出行动校验和购买校验 | `ActionValidator`、`PurchaseValidator` |
| 第 9 天 | 拆分战斗结算 | 拆出攻击、防御、伤害、冲突 RPS | `CombatResolver`、`DefenseResolver` |
| 第 10 天 | 拆分回合推进 | 拆出 RPS、行动队列、下一回合、胜负检查 | `RoundManager` |
| 第 11 天 | 事件系统独立 | 统一事件结构，避免纯文本日志散落在规则里 | `EventLogger` |
| 第 12 天 | 回归与冻结 | 保持 UI 调用入口稳定，跑完整规则测试 | 重构后行为与重构前一致 |

重构要预留的扩展点：

- 新道具：通过统一购买校验、行动校验和结算入口接入。
- 新状态：通过玩家状态字段、状态持续时间和事件日志统一管理。
- 新攻击类型：通过攻击类型矩阵、防御优先级和威胁等级接入。
- 新被动效果：通过被动效果结算入口处理，例如回合开始收入、赚钱加成、替身类防御。
- 新地图事件：通过回合推进模块触发，不直接写入 UI。

## 第 13-16 天：额外趣味玩法扩展

本阶段只实现已经通过玩法冻结检查的低美术成本规则内容。大型系统如果会改变核心架构，先记录为后续版本，不在本阶段临时插入。

| 天数 | 目标 | 任务 | 交付物 |
| --- | --- | --- | --- |
| 第 13 天 | 趣味玩法筛选 | 从 backlog 中选择 1-2 个低风险玩法，例如特殊道具、临时状态、地图事件或反制机制 | 已排序玩法清单和实现范围 |
| 第 14 天 | 第一项玩法实现 | 按“配置 → 校验 → 结算 → UI → 测试场景 → 自动测试”接入第一个趣味玩法 | 第一个趣味玩法可试玩 |
| 第 15 天 | 第二项玩法实现 | 接入第二个趣味玩法，或加深第一个玩法的反制关系 | 第二个趣味玩法或增强版本 |
| 第 16 天 | 趣味玩法验收 | 试玩 2-4 人局，确认新增玩法不破坏核心节奏和胜负条件 | `v0.25 fun rules` 阶段记录 |

候选玩法池：

- 特殊道具：一次性干扰、反制瞄准、临时保护、强制换层等。
- 临时状态：眩晕、暴露、加速赚钱、下回合失去行动权等。
- 地图事件：周期性上/下层变化、危险层提示、资源奖励回合。
- 角色特性：轻量被动技能，但暂不做复杂职业系统。
- 特殊胜负条件：只作为后续实验，不进入第一轮公开试玩主规则。

## 第 17-24 天：Colyseus 联机原型

| 天数 | 目标 | 任务 | 交付物 |
| --- | --- | --- | --- |
| 第 17 天 | 服务端骨架 | 创建 `server/`，接入 TypeScript、Colyseus、Vitest | 可启动 Colyseus 服务 |
| 第 18 天 | 房间与游客 | 实现游客昵称、创建/加入 2-4 人房间 | 本机浏览器或客户端可加入房间 |
| 第 19 天 | 服务端规则迁移 | 先迁移 RPS、赚钱、购买、小刀/盾牌闭环 | 服务端权威最小对局 |
| 第 20 天 | 完整道具迁移 | 迁移箱子、大炮、替身、公司、重选逻辑和已确认趣味玩法 | 服务端规则测试覆盖完整玩法 |
| 第 21 天 | Godot 在线客户端 | 新增 `NetworkClient.gd`，提交意图、接收快照 | Godot 可连接本地服务端 |
| 第 22 天 | 状态同步 UI | 用服务端快照刷新玩家卡片、行动面板、日志 | 2-4 人在线完成一局 |
| 第 23 天 | 断线重连 | Colyseus 重连 token、房间恢复、离线提示 | 基础重连可用 |
| 第 24 天 | 联机阶段冻结 | 写联机 README 和测试说明 | `v0.3 online prototype` 提交 |

## 第 25-34 天：公开试玩准备

| 天数 | 目标 | 任务 | 交付物 |
| --- | --- | --- | --- |
| 第 25-27 天 | UI/UX 试玩级整理 | HUD、tooltip、目标选择、道具说明、新手提示 | 新玩家能独立试玩 |
| 第 28-29 天 | 反馈表现 | 加入基础动画、Tween、粒子、音效占位 | 行动反馈不再只靠文字 |
| 第 30 天 | Web Export | 验证 Godot 浏览器导出、适配 itch.io 页面尺寸 | 可本地打开 Web 包 |
| 第 31 天 | Docker 部署 | 服务端 Dockerfile、Compose、本地一键启动 | 本地在线试玩环境 |
| 第 32 天 | Alpha 数据 | PostgreSQL 记录对局、胜负、购买、淘汰来源 | 最小数据表和写入 |
| 第 33 天 | 公开试玩包 | itch.io 流程、游客模式、房间码说明 | 小范围试玩链接 |
| 第 34 天 | 复盘与排期 | 整理反馈、平衡问题、下一阶段美术需求 | `v0.4 public playtest` 计划 |

## 玩法冻结检查清单

第 7 天结束前必须确认：

- 当前已确定规则全部可试玩：箱子、大炮、替身、公司、钥匙、攻击冲突和重选机制。
- 当前规则都有事件日志解释，不需要读代码才能理解结算结果。
- 2-4 人本地局至少跑完一轮完整演示路线。
- 自动测试能覆盖主要边界；如果 Godot headless 崩溃，需要记录环境原因和可复现命令。
- 未来趣味玩法只进入 backlog，不直接混进第 1-7 天收尾范围。

第 12 天重构结束前必须确认：

- 重构前后 `DemoReadinessTest` 和完整规则测试行为一致。
- UI 仍通过统一规则入口提交意图，不直接改金钱、道具、生死、距离、瞄准或箱子状态。
- 新增玩法可以通过配置、校验、结算、UI、测试场景和自动测试的固定流程接入。

## 验收命令

优先运行：

```powershell
& 'D:\Godot\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64_console.exe' --headless --log-file 'D:\New project\godot_test.log' --path 'D:\New project' --script res://scripts/tests/DemoReadinessTest.gd
& 'D:\Godot\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64_console.exe' --headless --log-file 'D:\New project\godot_test.log' --path 'D:\New project' --script res://scripts/tests/GameplayFreezeReadinessTest.gd
```

关闭 Godot 编辑器后逐个运行：

```powershell
& 'D:\Godot\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64_console.exe' --headless --log-file 'D:\New project\godot_test.log' --path 'D:\New project' --script res://scripts/tests/BoxFlowTest.gd
& 'D:\Godot\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64_console.exe' --headless --log-file 'D:\New project\godot_test.log' --path 'D:\New project' --script res://scripts/tests/CannonFlowTest.gd
& 'D:\Godot\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64_console.exe' --headless --log-file 'D:\New project\godot_test.log' --path 'D:\New project' --script res://scripts/tests/SubstituteDefenseFlowTest.gd
& 'D:\Godot\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64_console.exe' --headless --log-file 'D:\New project\godot_test.log' --path 'D:\New project' --script res://scripts/tests/CompanyEconomyFlowTest.gd
& 'D:\Godot\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64_console.exe' --headless --log-file 'D:\New project\godot_test.log' --path 'D:\New project' --script res://scripts/tests/AttackConflictFlowTest.gd
& 'D:\Godot\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64_console.exe' --headless --log-file 'D:\New project\godot_test.log' --path 'D:\New project' --script res://scripts/tests/ReselectActionFlowTest.gd
& 'D:\Godot\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64_console.exe' --headless --log-file 'D:\New project\godot_test.log' --path 'D:\New project' --script res://scripts/tests/FullRulesReadinessTest.gd
& 'D:\Godot\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64_console.exe' --headless --log-file 'D:\New project\godot_test.log' --path 'D:\New project' --script res://scripts/tests/RuleBoundaryQaTest.gd
& 'D:\Godot\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64_console.exe' --headless --log-file 'D:\New project\godot_test.log' --path 'D:\New project' --script res://scripts/tests/EventLogFlowTest.gd
```
