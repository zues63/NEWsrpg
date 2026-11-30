# 发布验证命令

以下命令均在项目目录执行，使用本机已核实的Godot绝对路径；不要求修改PATH。主入口scripts/build.ps1自动导入、测试与导出。

## 自动化脚本

- `tests/test_core.gd`：规则、成长、地图、存档、难度与四次完整战役；`--verify-failure`证明失败退出码。
- `tests/test_flow.gd`：真实main界面流程、完整对白和战中事件、普通两路线合法战斗、每关存读档继续、最终结局。
- `tests/test_ui.gd`：标题与菜单、难度、移动、方向结束、营地、分支、设置与结局；headless为避免瞬时批量音效资源堆积不播放声音。
- `tests/test_layout.gd`：三种逻辑视口的可见控件边界。
- `tests/test_resources.gd`：全部资产加载与中文Font.has_char。
- `tests/test_audio.gd -- --test-audio`：真正的音频时钟、播放、切歌、duck、静音与清理。
- `tests/test_settings.gd -- write`后另进程`-- read`：设置重启持久化，测试后还原原设置。
- `tests/test_failure_flow.gd`：五关失败界面与重试；以强制倒地触发，不冒充战斗策略通关。
- `tests/test_story_conditions.gd`：说服失败不入队、未招募/已阵亡台词过滤、防止营地绕过战前剧情。
- `tests/test_route_configurations.gd`：招募/未招募的双路线终章编成。
- `tests/inspect_render.gd`：只读列出当前引擎真实的渲染设置与同步API，诊断用。
- `tests/profile_rules.gd`：headless纯规则CPU抽样，非GPU性能。
- `tests/test_invalid_save.gd`：拒绝结构损坏存档。
- `tests/view_smoke.gd`：五关视图、拾取坐标、剧情演员移动与清理。
- `tests/test_input.gd`：必须非headless；实际viewport鼠标事件驱动格子移动和方向按钮。报告里的短时帧数据不是正式性能基准。
- 主场景用户参数`--autotest`：原生GPU截图五关、CRT四档、地图、营地、设置、剧情；导出包使用`--capture-dir=绝对目录`可指定截图输出。

所有运行均须同时检查退出码和日志里的SCRIPT ERROR/SHADER ERROR/ERROR；Godot原生脚本出错不必然给非零退出码。最终证据汇总ACCEPTANCE.md与PROGRESS.md。渲染实例错误的复现/排除过程单独记录在RENDER_DIAGNOSTICS.md，功能测试汇总不覆盖该问题。
