# Golden War 本地生存 Demo

这是一个 Godot 4.x 本地试玩 demo，用来验证石头剪刀布驱动的回合流程、行动权、核心道具、距离/层级、攻击防御和胜负结算。

## 当前首版范围

- 2 至 4 名本地玩家轮流操作。
- 回合流程：石头剪刀布、行动选择、统一结算、胜负检查。
- 核心道具：小刀、盾牌、枪、子弹、铲子。
- 核心状态：存活/淘汰、金钱、上层/下层、远离/靠近/不同层、枪瞄准。
- 测试场景入口：经济购买、距离层级、攻击盾牌、同时攻击平局、演示包验收。

## 本地运行

1. 用 Godot 4.6 或更新版本打开仓库根目录。
2. 运行主场景 `scenes/MainGame.tscn`。
3. 在底部选择玩家数量并开始游戏，或载入测试场景做快速试玩。

## 自动化验收

在安装了 Godot 命令行后，可以用下列脚本做演示前检查：

```powershell
godot --headless --path . --script res://scripts/tests/RpsFlowTest.gd
godot --headless --path . --script res://scripts/tests/EconomyFlowTest.gd
godot --headless --path . --script res://scripts/tests/DistanceAimFlowTest.gd
godot --headless --path . --script res://scripts/tests/AttackDefenseFlowTest.gd
godot --headless --path . --script res://scripts/tests/TestScenarioFlowTest.gd
godot --headless --path . --script res://scripts/tests/DemoReadinessTest.gd
```

## 演示包准备

项目已提供 Windows Desktop 导出预设，默认输出到 `builds/windows/GoldenWarDemo.exe`。导出前先跑一遍 `DemoReadinessTest.gd`，再用 Godot 的 Export 菜单或命令行导出。

导出机器需要安装与编辑器版本匹配的 Godot Export Templates。本项目当前使用 Godot 4.6.2，对应模板目录通常是 `AppData/Roaming/Godot/export_templates/4.6.2.stable/`。

## 后续开发计划

当前阶段变更记录、完整玩法收尾安排、联机和公开试玩排期见 `docs/post-demo-development-roadmap.md`。
