# 第 6 天 demo 验收清单

日期：2026-05-29

目标：用 2-4 人局跑完整玩法演示路线，确认 Windows demo 包在交给别人试玩前具备可解释、可复现、可导出的状态。

## 验收范围

- 2 人局：能从行动权进入攻击结算，并明确展示淘汰与胜利。
- 3 人局：能快速展示箱子流程、大炮双目标、替身抵挡和攻击消耗。
- 4 人局：能一次性检查完整首版核心道具、瞄准、不同层限制、箱子状态、公司收入和事件日志。
- Windows 包：保留 `Windows Demo` 导出预设，输出到 `builds/windows/GoldenWarDemo.exe`，使用嵌入 pck 方便分发。

## 自动验收

优先运行：

```powershell
& 'D:\Godot\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64_console.exe' --headless --log-file 'D:\New project\godot_test.log' --path 'D:\New project' --script res://scripts/tests/DemoReadinessTest.gd
```

覆盖点：

- 2/3/4 人演示场景都能创建，并带有显示名称和说明。
- 2 人演示路线能直接结算到 P1 获胜。
- 3 人演示路线能展示箱子上锁、大炮开火、替身抵挡和炮弹消耗。
- 4 人演示包验收场景包含小刀、枪、子弹、铲子、箱子、大炮、炮弹、替身、替身盾牌、公司、钥匙。
- `Windows Demo` 导出预设、目标平台、导出路径和嵌入 pck 设置存在。

## 手动试玩路线

1. 载入“2 人演示路线”，让 P1 使用小刀攻击 P2，确认进入游戏结束且 P1 获胜。
2. 载入“3 人演示路线”，先确认 P1 能给 P2 的箱子上锁，再重载场景让 P1 大炮开炮，确认 P2 被淘汰、P3 的替身被消耗。
3. 载入“4 人演示包验收”，确认 P1 的完整道具栏、P2 盾牌与枪瞄准、P3 下层限制、P4 箱子状态都能在玩家卡片和行动面板看到。
4. 在 4 人验收场景中尝试瞄准 P3，确认显示“目标不同层”；尝试枪射击 P2、箱子上锁 P4、大炮开炮，确认可用行动和日志说明一致。
5. 在 4 人验收场景中让 P1 放弃行动，进入下一回合后确认公司收入增加 1 金。

## 导出前检查

- 关闭正在运行的 Godot 编辑器，避免 headless 脚本与编辑器争用项目缓存。
- 先跑 `DemoReadinessTest.gd`，再按需要复跑完整规则专项测试。
- 确认已安装 Godot 4.6.2 匹配的 Windows Export Templates。
- 通过后执行 Windows 导出：

```powershell
& 'D:\Godot\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64_console.exe' --headless --path 'D:\New project' --export-release 'Windows Demo' 'D:\New project\builds\windows\GoldenWarDemo.exe'
```

## 本次执行记录

- `DemoReadinessTest.gd`：通过。
- `TestScenarioFlowTest.gd`：通过。
- `FullRulesReadinessTest.gd`：通过。
- `RuleBoundaryQaTest.gd`：通过。
- Windows 导出：未生成 `builds/windows/GoldenWarDemo.exe`。沙箱内和沙箱外重试均失败，原因是本机缺少 Godot 4.6.2 Windows Export Templates：
  - `C:/Users/崔长润/AppData/Roaming/Godot/export_templates/4.6.2.stable/windows_debug_x86_64.exe`
  - `C:/Users/崔长润/AppData/Roaming/Godot/export_templates/4.6.2.stable/windows_release_x86_64.exe`
