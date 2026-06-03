# Golden War Demo 后续开发计划与阶段记录

版本：v0.33
日期：2026-06-03
当前目标：第 1-16 天已把本地完整规则、重构和趣味玩法稳定到 `v0.25 fun rules`；第 17 天起不再把 UI/美术放到最后，而是先建立可上架 demo 使用的“画面化可玩基线”，再把联机、试玩包和 Steam 等平台发布要求一起推进。

## 开发顺序原则

新的主线顺序：

```text
1-7 天当前规则补全与稳定
→ 8-12 天规则架构重构
→ 额外趣味玩法扩展
→ 画面化可玩基线与素材包
→ 联机与画面状态同步
→ Steam/itch.io 试玩包与公开试玩
→ 最终成品内容扩展
```

原则：

- 第 1-7 天只收尾已确定玩法：箱子、大炮、替身、公司、钥匙、攻击冲突、重选、测试场景、日志和基础行动面板。
- 第 7 天结束时做玩法锁定检查，确认当前核心规则可试玩、可解释、测试可跑。
- 第 8-12 天先重构规则架构，把当前 2000 行级别的 `GameState.gd` 拆成更适合扩展的规则模块。
- 重构完成后再新增额外趣味玩法，避免把未验证的新规则继续堆进单个大文件。
- 第 17 天后必须把“玩家看到的游戏”从文字演绎升级为实际 2D 画面：双层场景、角色小人、道具图标、状态标记、动作反馈和少量提示文本一起表达局势。
- 事件日志继续保留为开发调试和复盘工具，但公开试玩默认只显示一到两行短提示；玩家理解行动结果应主要依赖画面、动作、图标和音效。
- 美术方向优先采用像素风 2D，目标是低成本、清晰、可迭代：`AnimatedSprite2D` 小人、32x32 或 48x48 道具图标、Tween/粒子反馈、少量音效占位。不要在本阶段投入复杂立绘、骨骼动画或大型场景资源。
- 联机、UI、美术和试玩包从第 17 天起按 Steam demo 可发布约束设计：独立 demo 构建、可截图的真实玩法画面、可复现联机流程、清晰房间码/游客模式、Windows 导出和服务端部署脚本。
- 画面优化的具体素材规格、Godot 接入步骤、排版和验收清单见 `docs/visual-optimization-guide.md`。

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
- 第 5 天规则边界 QA 已新增 `RuleBoundaryQaTest.gd`，覆盖不同层、淘汰、箱子、瞄准、公司收入、替身防御之间的交互。
- 第 6 天演示包验收已新增 2/3/4 人演示路线，并扩展 `DemoReadinessTest.gd`。
- 第 7 天玩法冻结检查已新增 `GameplayFreezeReadinessTest.gd`，冻结当前 `v0.2 local full rules` 规则入口、已知问题和未来趣味玩法 backlog。
- 试玩改进已并入主文档：行动面板隐藏不可选项、大炮两步瞄准、未瞄准近距离直射、箱中赚钱/购买，以及牛仔对决扩展入口。
- 第 10 天回合推进重构已新增 `RoundManager.gd`，拆出 RPS、行动队列、下一回合和胜负检查；`GameState.gd` 保留冻结公开入口并转发到回合管理模块。
- 第 11 天事件系统独立已新增 `EventLogger.gd`，统一结构化事件记录、可见日志裁剪和复盘日志格式化；`GameState.gd` 保留冻结 `add_event` 入口并转发到事件模块。
- 第 12 天回归与冻结已扩展 `GameplayFreezeReadinessTest.gd`，新增 UI 统一规则入口静态契约；完整规则测试组串行通过，重构后行为作为第 13 天趣味玩法扩展基线。
- 第 13 天趣味玩法筛选已锁定两项 demo 范围：牛仔对决反应排序、特殊道具三件套（反制瞄准、临时保护、强制换层）；后续实现按玩法模块接入，不回退核心规则冻结入口。
- 第 14 天牛仔对决已接入配置开关、反应阶段、反应点击提交、多人互打链路排序、UI 入口、测试场景和 `CowboyDuelFlowTest.gd`；旧 RPS 攻击冲突模式保留为配置回退。
- 第 15 天特殊道具三件套已接入配置开关、随机刷新调度、前一回合预告、本回合生成、行动权获取、独立特殊道具栏、反制瞄准、临时保护、强制换层、UI 展示、测试场景和 `SpecialItemFlowTest.gd`；刷新调度固定满足前 5 回合不出现、出现后至少间隔 3 个完整回合、每个刷新回合只出现一种随机道具。反制瞄准现在由使用者为原瞄准方选择新的存活目标或放弃瞄准，新目标必须排除使用者和原瞄准方；临时保护按盾牌式防御结算，优先级高于盾牌，持续 3 回合或抵挡一次盾牌可挡伤害后消耗。
- 第 16 天趣味玩法验收已新增 `FunRulesAcceptanceTest.gd`，覆盖 2 人牛仔对决胜负、3 人特殊道具刷新/获取后回合节奏、4 人非互打攻击威胁等级与胜负条件；当前趣味规则阶段标记为 `v0.25 fun rules`。

当前验收状态：

- 已通过：`FunRulesAcceptanceTest.gd`、`SpecialItemFlowTest.gd`、`CowboyDuelFlowTest.gd`、`DemoReadinessTest.gd`、`GameplayFreezeReadinessTest.gd`、`TestScenarioFlowTest.gd`、`FullRulesReadinessTest.gd`、`RuleBoundaryQaTest.gd`、`EventLogFlowTest.gd`、`RpsFlowTest.gd`、`BoxFlowTest.gd`、`CannonFlowTest.gd`、`SubstituteDefenseFlowTest.gd`、`CompanyEconomyFlowTest.gd`、`AttackConflictFlowTest.gd`、`AttackDefenseFlowTest.gd`、`DistanceAimFlowTest.gd`、`EconomyFlowTest.gd` 和 `ReselectActionFlowTest.gd`。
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
- 新攻击冲突玩法：通过攻击冲突模式入口接入；RPS 保留为调试回退，牛仔对决不应直接改散普通攻击结算。
- 新被动效果：通过被动效果结算入口处理，例如回合开始收入、赚钱加成、替身类防御。
- 新地图事件：通过回合推进模块触发，不直接写入 UI。

## 第 13-16 天：额外趣味玩法扩展

本阶段只实现已经通过玩法冻结检查的低美术成本规则内容。大型系统如果会改变核心架构，先记录为后续版本，不在本阶段临时插入。

| 天数 | 目标 | 任务 | 交付物 |
| --- | --- | --- | --- |
| 第 13 天 | 趣味玩法筛选 | 从 backlog 中锁定牛仔对决与特殊道具三件套，明确触发、结算、UI、测试范围 | 已排序玩法清单和实现范围 |
| 第 14 天 | 牛仔对决实现 | 按“配置 → 校验 → 结算 → UI → 测试场景 → 自动测试”接入互打反应排序，保留 RPS 冲突模式回退 | 牛仔对决可试玩 |
| 第 15 天 | 特殊道具实现 | 接入随机回合生成、前一回合/本回合提示、行动权获取，以及反制瞄准改选/放弃、临时保护、强制换层；前 5 回合不出现，出现后至少间隔 3 个完整回合，每个刷新回合只出现一种随机道具 | 特殊道具三件套可试玩 |
| 第 16 天 | 趣味玩法验收 | 试玩 2-4 人局，确认新增玩法不破坏核心节奏、攻击威胁等级和胜负条件 | `v0.25 fun rules` 阶段记录 |

第 13 天筛选结果：

1. 牛仔对决：进入第 14 天实现。互相攻击的玩家进入 5 秒倒计时并比拼鼠标点击反应时间；若多名玩家处于互打链路，按反应时间从快到慢结算各自已提交的攻击。先结算攻击若淘汰后手，后手攻击取消；同反应时间或未点击可按同结算点处理。未参与互打的攻击仍按威胁等级降序结算。
2. 特殊道具三件套：进入第 15 天实现。随机回合生成一个特殊道具，首次出现必须至少在 5 个完整回合之后（最早第 6 回合），两次出现之间至少间隔 3 个完整回合，且一个刷新回合只会出现一种随机道具；在生成回合的前一回合结束时预告，在生成回合开始时提示。刷新物只存在当前回合，回合结束未被获取则消失。当前回合拥有行动权的玩家可消耗本回合行动权获取，已获取道具进入特殊道具栏并可一次性使用。本轮只做反制瞄准、临时保护、强制换层，其他特殊道具继续留在 backlog。反制瞄准使用时，先移除原瞄准方指向使用者的枪/大炮瞄准，再由使用者替原瞄准方选择一名新目标或选择放弃瞄准；可选新目标为场上存活玩家中排除使用者和原瞄准方后的玩家。

第 16 天验收结果：

- 阶段标记：`v0.25 fun rules`。
- 2 人局：牛仔对决可以通过反应时间排序直接完成胜负结算；更快玩家获胜，后手被淘汰后未结算攻击不消耗道具。
- 3 人局：特殊道具最早第 6 回合生成；通过正常 RPS 获得行动权后获取道具，获取动作消耗本回合行动并回到下一回合 RPS 节奏，不直接产生胜负。
- 4 人局：非互打攻击仍按威胁等级结算；大炮先于枪和小刀结算，低威胁攻击者若先被淘汰，原攻击取消且不消耗道具，胜负条件仍由最后存活玩家决定。
- 自动验收：新增 `FunRulesAcceptanceTest.gd`，作为第 13-16 天趣味玩法扩展的阶段闸门；单项回归继续由 `CowboyDuelFlowTest.gd` 与 `SpecialItemFlowTest.gd` 覆盖。

候选玩法池：

- 牛仔对决：已选入第 13-16 天 demo 范围；第 14 天优先接入反应排序。
- 特殊道具：已选入第 13-16 天 demo 范围；第 15 天先做反制瞄准、临时保护、强制换层，其他特殊道具后续再做。
- 临时状态：眩晕、暴露、加速赚钱、下回合失去行动权等。
- 地图事件：周期性上/下层变化、危险层提示、资源奖励回合。
- 角色特性：轻量被动技能，但暂不做复杂职业系统。
- 特殊胜负条件：只作为后续实验，不进入第一轮公开试玩主规则。

## 第 17-24 天：画面化联机原型

| 天数 | 目标 | 任务 | 交付物 |
| --- | --- | --- | --- |
| 第 17 天 | 画面化基线冻结 | 定义主游玩画面：双层像素舞台、2-4 名角色小人、道具/状态图标、动作反馈清单；把文字日志降级为可折叠开发面板 | `docs` 与场景任务都明确“画面优先、文字辅助” |
| 第 18 天 | 最小素材包与场景原型 | 建立 `assets/pixel/`、`scenes/ui/WorldStage.tscn`、角色占位帧、道具图标、瞄准/靠近/淘汰状态标记 | 本地 demo 有实际游戏画面截图，不再只靠卡片和日志 |
| 第 19 天 | 服务端骨架 | 创建 `server/`，接入 TypeScript、Colyseus、Vitest，并保留权威规则迁移边界 | 可启动 Colyseus 服务 |
| 第 20 天 | 房间与游客 | 实现游客昵称、创建/加入 2-4 人房间、房间码、基础错误提示 | 本机浏览器或 Godot 客户端可加入房间 |
| 第 21 天 | 服务端最小规则迁移 | 先迁移 RPS、赚钱、购买、小刀/盾牌/枪闭环，服务端只接收意图并下发快照 | 服务端权威最小对局 |
| 第 22 天 | Godot 在线客户端与画面同步 | 新增 `NetworkClient.gd`，提交意图、接收快照，用快照驱动角色位置、状态图标、行动按钮和短提示 | Godot 可连接本地服务端并显示在线局势 |
| 第 23 天 | 完整规则与关键表现同步 | 迁移箱子、大炮、替身、公司、重选逻辑和已确认趣味玩法；为靠近、瞄准、开火、换层、保护、淘汰接入基础动画 | 2-4 人在线完成一局，主要行动可被画面看懂 |
| 第 24 天 | 联机视觉阶段冻结 | 加入 Colyseus 重连 token、房间恢复、离线提示；写联机 README、视觉验收说明和测试命令 | `v0.3 online visual prototype` 提交 |

## 第 25-34 天：Steam Demo 与公开试玩准备

| 天数 | 目标 | 任务 | 交付物 |
| --- | --- | --- | --- |
| 第 25 天 | HUD 与目标选择试玩化 | HUD 使用图标和短标签表达回合、倒计时、金钱、道具、特殊道具；目标选择直接点角色或状态标记 | 新玩家不读长文本也能完成一局 |
| 第 26 天 | 新手引导与文本瘦身 | 只保留开局 3-5 条操作提示、按钮 tooltip 和失败短句；长规则说明移入菜单/外部说明 | 主流程不被大段对话框打断 |
| 第 27 天 | 动作反馈补全 | 为赚钱、购买、靠近/远离、瞄准、开火、大炮、箱子、换层、保护、淘汰补 Tween/粒子/音效占位 | 行动反馈不再只靠文字 |
| 第 28 天 | 素材包第一轮整理 | 清理像素角色、道具、状态、UI 图标命名和导入设置；补最少可上架截图所需画面 | `assets/pixel/` 可持续扩展 |
| 第 29 天 | 联机试玩稳定性 | 断线重连、房间码复制、游客重进、服务端错误短提示、多人一局冒烟测试 | 小范围在线试玩可用 |
| 第 30 天 | Windows/Steam 构建预检 | 安装或确认 Godot Export Templates，导出 Windows x86_64 包；检查启动参数、窗口模式、日志路径、崩溃复现方式 | 可提交平台 build review 的 Windows 包候选 |
| 第 31 天 | 服务端部署最小化 | 服务端 Dockerfile、Compose、环境变量样例、本地一键启动；避免复杂账号系统 | 可复现在线试玩环境 |
| 第 32 天 | Alpha 数据与反馈 | PostgreSQL 或轻量日志记录对局、胜负、购买、淘汰来源、平均局长；游戏内反馈入口可选 | 最小数据表和反馈收集 |
| 第 33 天 | Steam/itch.io 试玩包 | 准备 demo App ID 构建目录、SteamPipe 上传草案、真实玩法截图、短描述、玩家模式说明、房间码说明 | 小范围试玩链接/平台提交流程草案 |
| 第 34 天 | 复盘与下一轮排期 | 整理反馈、平衡问题、素材缺口、Steam 页面缺项和最终版功能差异 | `v0.4 Steam demo candidate` 计划 |

## 第 17 天后新增闸门：画面化与平台上架

第 18 天结束前必须确认：

- 主画面有实际游戏舞台，而不是只由玩家卡片、按钮和事件日志组成。至少能看到上层/下层区域、角色小人、道具或状态图标、当前行动目标和行动反馈。
- 每个公开试玩会出现的核心行动都有最小视觉表达：RPS 手势、赚钱金币跳字、购买道具入栏、靠近/远离移动、枪/大炮瞄准准星、射击/开炮反馈、箱子控制、挖地/换层、盾牌/临时保护、淘汰。
- 文字只承担辅助：按钮标签、tooltip、失败短句、短 toast 和可折叠开发日志；不得让公开试玩主要依赖长事件日志或大段对话框理解战局。
- 像素素材包按角色、道具、状态、特效、UI 图标分目录管理，命名可被代码直接引用；临时占位资源允许存在，但必须符合最终画面比例和动作语义。

第 24 天结束前必须确认：

- 联机快照能驱动画面状态，而不是只刷新文字日志；断线、重连、等待玩家、行动锁定都需要有画面状态。
- Godot 客户端仍只提交意图，权威状态来自 Colyseus 服务端；本地模式和在线模式共用同一套表现组件。
- 2-4 人在线局能录制或截图出足够清楚的实际玩法画面，用于后续 Steam/itch.io 页面素材。

第 34 天结束前必须确认：

- Steam demo 按独立 demo 构建准备：独立 App ID/构建目录、独立内容说明、独立截图和玩家模式标注；不要把最终版未包含在 demo 的功能写进 demo 页面。
- 第一轮公开 demo 不强依赖 Steamworks SDK。游客昵称、房间码和外部 Colyseus 服务端先满足试玩；Steam Overlay、成就、云存档、Steam Datagram Relay 等作为后续增强项评估。
- Demo 默认关闭成就；如未来需要保留进度，优先评估与正式版共享云存档，而不是在 demo 内直接发成就。
- Windows 包、服务端部署、商店素材和测试账号流程都能复现；截图必须来自实际 demo 画面。

## 玩法冻结检查清单

阶段标记：`v0.2 local full rules`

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

第 13 天筛选结束后必须确认：

- 牛仔对决只替换互打攻击的冲突排序，不改变非互打攻击的威胁等级结算。
- 特殊道具先以独立特殊道具栏、回合刷新物和一次性使用动作接入，不混入普通购买价格表；首次出现最早第 6 回合，两次出现之间至少间隔 3 个完整回合，且每个刷新回合只生成一种随机道具。
- 反制瞄准、临时保护、强制换层都必须通过行动校验、结算、事件日志和测试场景覆盖；反制瞄准的 payload 需要覆盖改选目标和放弃瞄准，临时保护需要覆盖 3 回合持续和盾牌可挡伤害的优先消耗。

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
- 新增趣味玩法可以新增行动类型、阶段或房间字段，但必须继续走 `validate_action`、`submit_action`、`resolve_actions` 和 `add_event` 入口。

## 已知问题

- Windows 导出暂未生成 `builds/windows/GoldenWarDemo.exe`，原因是当前机器缺少 Godot 4.6.2 Windows Export Templates。
- `GameState.gd` 已经承担校验、结算、日志、回合推进等职责；第 8-12 天应优先拆分，但保持上方公开入口稳定。
- Godot 默认 `user://logs` 在本机偶发写入失败；headless 验收建议统一使用工作区内 `--log-file`。
- UI 仍是本地 demo 级别，只适合验证规则；第 17-18 天必须先建立画面化基线和像素素材包，避免公开试玩继续依赖长文本日志。
- Steam 等平台上架前还缺少独立 demo 构建目录、真实玩法截图、商店素材、构建上传脚本、服务端部署说明和外部账号试玩验证。

## 未来趣味玩法 backlog

优先级按“低美术成本、低接口冲击、容易自动化验证”排序：

1. 反制瞄准道具：已选入特殊道具三件套。若玩家被枪或大炮瞄准，可一次性使用；使用者替原瞄准方选择新的存活目标或放弃瞄准，新目标必须排除使用者和原瞄准方。
2. 临时保护状态：已选入特殊道具三件套。使用后生成持续三回合、作用等同盾牌但优先级高于盾牌的保护罩；保护罩抵挡一次盾牌可挡伤害后立即消耗。
3. 暴露状态：被暴露玩家下回合无法逃离瞄准或更容易被瞄准，用于扩展临时状态持续时间。
4. 资源奖励回合：特定回合全员或特定层级获得额外金钱，用于验证回合推进中的地图事件。
5. 强制换层道具：已选入特殊道具三件套。使用后根据自己当前层级在上层/下层之间交换，并复用层级切换后的靠近和瞄准清理规则。
6. 牛仔对决：已选入第 13-16 天趣味玩法扩展。互相攻击玩家进入 5 秒倒计时并比较鼠标点击反应时间；多人参与时按反应时间排序结算。
7. 轻量角色被动：例如开局多 1 金或首次赚钱额外 +1，只作为后续平衡实验。
8. 特殊胜负条件：记录为远期实验，不进入第一轮公开试玩主规则。

## 验收命令

优先运行：

```powershell
& 'D:\Godot\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64_console.exe' --headless --log-file 'D:\New project\godot_test.log' --path 'D:\New project' --script res://scripts/tests/FunRulesAcceptanceTest.gd
& 'D:\Godot\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64_console.exe' --headless --log-file 'D:\New project\godot_test.log' --path 'D:\New project' --script res://scripts/tests/DemoReadinessTest.gd
& 'D:\Godot\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64_console.exe' --headless --log-file 'D:\New project\godot_test.log' --path 'D:\New project' --script res://scripts/tests/GameplayFreezeReadinessTest.gd
& 'D:\Godot\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64_console.exe' --headless --log-file 'D:\New project\godot_test.log' --path 'D:\New project' --script res://scripts/tests/SpecialItemFlowTest.gd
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
