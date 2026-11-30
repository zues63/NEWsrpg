# 灰冠：余烬誓约

原创简体中文 HD-2D 战棋RPG：WT独立行动、高低差、八职业、五场战役、可选说服招募与双路线结局。

**交付状态：可运行的发布候选构建，M5尚未全部通过。** 已验证普通/简单两路线通关与界面流程；Godot4.7.2 Forward+切图时仍有原生particles/multimesh空引用日志，发布EXE也能复现。没有将该问题隐藏或声称修复。请先看 [ACCEPTANCE.md](ACCEPTANCE.md) 的边界与证据。

## 运行

Windows x86_64发行包内双击 **GreyCrown.exe**。首次游玩可先读 [START_HERE.md](START_HERE.md)。无需安装Godot、Python、Node或.NET，无网络要求。使用Forward+渲染，显卡须支持Vulkan；本工程不把兼容渲染路径的画面效果等同于Forward+。开发与验收进度见 [PROGRESS.md](PROGRESS.md)。

源工程用Godot **4.7.2** 打开`project.godot`，按F6/F5运行。Mono或标准编辑器都可以，本项目只用GDScript。

## 构建

素材已经包含在源码中，日常构建不用重新生成。命令中的绝对路径是本机已核实安装位置；其他机器替换为自己的Godot路径。

```powershell
& "C:\GodotNET\Godot_v4.7.2-stable_mono_win64\Godot_v4.7.2-stable_mono_win64_console.exe" --headless --path . --import
```

```powershell
& "C:\GodotNET\Godot_v4.7.2-stable_mono_win64\Godot_v4.7.2-stable_mono_win64_console.exe" --headless --path . --script res://tests/test_core.gd
```

```powershell
& "C:\GodotNET\Godot_v4.7.2-stable_mono_win64\Godot_v4.7.2-stable_mono_win64_console.exe" --headless --path . --script res://tests/test_ui.gd
```

先创建build/windows目录，再导出（需要匹配4.7.2.stable的Windows模板）。本机使用Mono编辑器加标准模板，export_presets.cfg的custom_template已指向实际安装路径；其他机器须更改这两个路径，或用标准编辑器并清空custom_template使用默认模板：

```powershell
New-Item -ItemType Directory -Force build/windows
```

```powershell
& "C:\GodotNET\Godot_v4.7.2-stable_mono_win64\Godot_v4.7.2-stable_mono_win64_console.exe" --headless --path . --export-release "Windows Desktop" build/windows/GreyCrown.exe
```

## 操作

|输入|功能|
|---|---|
|鼠标左键|选择移动格或目标；查看预测后点“确认执行”|
|Q / E|镜头按90°旋转|
|滚轮|缩放战场|
|空格 / Enter|显示完整台词；再次按下推进|
|Esc|暂停或关闭当前菜单|
|R|打开战术回溯|
|Tab|循环敌人目标|

每单位每次行动可移动一次、攻击/施法/用道具一次，然后选择朝向结束。只做一种动作会更早再次行动。高地、侧背、地形与天气均有影响。技能在营地学习和强化；升级后可手动或推荐加点。阮渡仅能在第三战通过实际说服成功加入，低HP更易成功；未招募也能继续故事。

永久阵亡：主线关键人物计时后撤退；可选同伴阮渡在普通/困难下倒地计时耗尽会永久阵亡，简单难度则撤退。后续剧情会过滤已阵亡同伴的发言。

营地可编队、换装备、转职、加点、学技能、购买补给、阅读人物志与存档。前两战队伍随剧情增加；主角必须出战。战前有自动存档；阵亡计数在倒地单位自己的行动时刻递减，使用复苏药或复生技能救援。

## 剧情与存档

第一章烬潮港，第二章断碑峡，第三章苇湾雨村（封闸/拒令），第四章霜阶堡（与旧友对峙），终章灰冠神殿。选择改变同伴和结局。序章独立，不额外增加第六战。

存档在Godot `user://`（Windows通常为`%APPDATA%/Godot/app_userdata/灰冠：余烬誓约`），游戏档案菜单可直接打开文件夹。三个手动槽与独立战前自动槽；JSON含版本、分支与完整成长，写入保留备份。可复制整个用户目录迁移存档；设置独立保存。不写安装目录，不上传数据。

## 工程结构

- `game/`：data纯数据、core规则、save存档、view立体战场、world_map节点地图、audio音频、main界面流程。
- `assets/`：剧情JSON、像素图、头像、地形纹理、GLB模型、WAV、字体与清单。
- `shaders/`：水、移轴景深与全屏CRT。
- `scripts/`：原始素材生成器、STORY编译器、字体覆盖/子集工具。
- `tests/`：规则与界面回归、素材报告、字体/剧情统计、原生截图。
- `features/`：战斗、成长与战役的设计明细。

重新编译剧本：运行scripts/compile_story.py；重建字体需要downloads/noto-source/NotoSansCJKsc-Regular.otf与OFL，使用Python3.12、fontTools、Brotli。重建图像/音乐需要Pillow、NumPy；模型生成需要Blender5.2，参见生成器参数。

开发调试：引擎用户参数`--debug-game`显示战斗调试按钮；`--autotest`自动抓取实际GPU截图并退出，不保存正式存档。强制胜负只检验界面流程，不算合法策略通关证明。

## 文档与许可

[GDD](GDD.md) · [完整剧本](STORY.md) · [技术决策](DECISIONS.md) · [资产清单](ASSETS.md) · [架构](ARCHITECTURE.md) · [进度与验收](PROGRESS.md) · [署名](CREDITS.md)

代码MIT；原创文本及生成资产CC0（限可授予权利）；Noto字体OFL，Godot及其依赖遵循各自许可证。详细来源见CREDITS和游戏内完整引擎许可证。
