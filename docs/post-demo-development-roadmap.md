# Golden War Demo 后续开发计划与阶段记录

版本：v0.2  
日期：2026-05-21  
当前目标：把首版本地 demo 推进为“本地完整玩法第一版”，再分阶段进入架构重构、联机和公开试玩。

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

当前验收状态：

- 已通过：`DemoReadinessTest.gd`。
- 待复跑：单项 headless 测试在当前机器上触发 Godot 4.6.2 崩溃；建议关闭正在运行的 Godot 编辑器进程后逐个复跑。

## 第 1-7 天：本地完整玩法收尾

| 天数 | 目标 | 任务 | 交付物 |
| --- | --- | --- | --- |
| 第 1 天 | 稳定当前规则补全 | 复跑所有旧测试和新增测试，修复箱子、大炮、替身、公司、重选逻辑中的失败点 | 全部 Godot headless 规则测试通过 |
| 第 2 天 | 完整玩法试玩场景 | 给箱子、大炮、替身、公司新增测试场景入口，方便不从零攒钱也能试玩 | `TestScenarios.gd` 新增完整玩法场景 |
| 第 3 天 | 行动面板整理 | 将行动按钮按经济、移动、瞄准、攻击、控制、防御分组，减少按钮淹没感 | 更清晰的本地行动面板 |
| 第 4 天 | 事件日志升级 | 补齐每个复杂结算的日志，包括防御消耗、箱子状态、攻击冲突、重选原因 | 可用日志复盘整局 |
| 第 5 天 | 规则边界 QA | 检查不同层、淘汰、箱子、瞄准、公司收入、替身防御之间的交互 | 边界问题清单和修复 |
| 第 6 天 | 演示包验收 | 用 2-4 人局跑完整玩法演示路线，准备可交给别人试玩的 Windows 包 | 新版 demo 验收清单 |
| 第 7 天 | 阶段冻结 | 提交本地完整玩法第一版，记录已知问题和下一阶段入口 | `v0.2 local full rules` 提交 |

## 第 8-12 天：规则架构重构

| 天数 | 目标 | 任务 | 交付物 |
| --- | --- | --- | --- |
| 第 8 天 | 拆分验证器 | 从 `GameState.gd` 拆出行动校验和购买校验 | `ActionValidator`、`PurchaseValidator` |
| 第 9 天 | 拆分战斗结算 | 拆出攻击、防御、伤害、冲突 RPS | `CombatResolver`、`DefenseResolver` |
| 第 10 天 | 拆分回合推进 | 拆出 RPS、行动队列、下一回合、胜负检查 | `RoundManager` |
| 第 11 天 | 事件系统独立 | 统一事件结构，避免纯文本日志散落在规则里 | `EventLogger` |
| 第 12 天 | 回归与冻结 | 保持 UI 调用入口稳定，跑完整规则测试 | 重构后行为与重构前一致 |

## 第 13-20 天：Colyseus 联机原型

| 天数 | 目标 | 任务 | 交付物 |
| --- | --- | --- | --- |
| 第 13 天 | 服务端骨架 | 创建 `server/`，接入 TypeScript、Colyseus、Vitest | 可启动 Colyseus 服务 |
| 第 14 天 | 房间与游客 | 实现游客昵称、创建/加入 2-4 人房间 | 本机浏览器或客户端可加入房间 |
| 第 15 天 | 服务端规则迁移 | 先迁移 RPS、赚钱、购买、小刀/盾牌闭环 | 服务端权威最小对局 |
| 第 16 天 | 完整道具迁移 | 迁移箱子、大炮、替身、公司、重选逻辑 | 服务端规则测试覆盖完整玩法 |
| 第 17 天 | Godot 在线客户端 | 新增 `NetworkClient.gd`，提交意图、接收快照 | Godot 可连接本地服务端 |
| 第 18 天 | 状态同步 UI | 用服务端快照刷新玩家卡片、行动面板、日志 | 2-4 人在线完成一局 |
| 第 19 天 | 断线重连 | Colyseus 重连 token、房间恢复、离线提示 | 基础重连可用 |
| 第 20 天 | 联机阶段冻结 | 写联机 README 和测试说明 | `v0.3 online prototype` 提交 |

## 第 21-30 天：公开试玩准备

| 天数 | 目标 | 任务 | 交付物 |
| --- | --- | --- | --- |
| 第 21-23 天 | UI/UX 试玩级整理 | HUD、tooltip、目标选择、道具说明、新手提示 | 新玩家能独立试玩 |
| 第 24-25 天 | 反馈表现 | 加入基础动画、Tween、粒子、音效占位 | 行动反馈不再只靠文字 |
| 第 26 天 | Web Export | 验证 Godot 浏览器导出、适配 itch.io 页面尺寸 | 可本地打开 Web 包 |
| 第 27 天 | Docker 部署 | 服务端 Dockerfile、Compose、本地一键启动 | 本地在线试玩环境 |
| 第 28 天 | Alpha 数据 | PostgreSQL 记录对局、胜负、购买、淘汰来源 | 最小数据表和写入 |
| 第 29 天 | 公开试玩包 | itch.io 流程、游客模式、房间码说明 | 小范围试玩链接 |
| 第 30 天 | 复盘与排期 | 整理反馈、平衡问题、下一阶段美术需求 | `v0.4 public playtest` 计划 |

## 验收命令

优先运行：

```powershell
& 'D:\Godot\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64_console.exe' --headless --path 'D:\New project' --script res://scripts/tests/DemoReadinessTest.gd
```

关闭 Godot 编辑器后逐个运行：

```powershell
& 'D:\Godot\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64_console.exe' --headless --path 'D:\New project' --script res://scripts/tests/BoxFlowTest.gd
& 'D:\Godot\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64_console.exe' --headless --path 'D:\New project' --script res://scripts/tests/CannonFlowTest.gd
& 'D:\Godot\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64_console.exe' --headless --path 'D:\New project' --script res://scripts/tests/SubstituteDefenseFlowTest.gd
& 'D:\Godot\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64_console.exe' --headless --path 'D:\New project' --script res://scripts/tests/CompanyEconomyFlowTest.gd
& 'D:\Godot\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64_console.exe' --headless --path 'D:\New project' --script res://scripts/tests/AttackConflictFlowTest.gd
& 'D:\Godot\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64_console.exe' --headless --path 'D:\New project' --script res://scripts/tests/ReselectActionFlowTest.gd
& 'D:\Godot\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64_console.exe' --headless --path 'D:\New project' --script res://scripts/tests/FullRulesReadinessTest.gd
```
