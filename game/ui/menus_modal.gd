extends RefCounted

## 菜单、行军图、章节前导、路线抉择、结算出屏与系统弹窗界面。

const D = preload("res://game/data.gd")
const C = preload("res://game/core.gd")
const S = preload("res://game/save.gd")
const UiKit = preload("res://game/ui/ui_kit.gd")

var app: Node
var kit: UiKit

func _init(p_app: Node = null, p_kit: UiKit = null) -> void:
	app = p_app
	kit = p_kit

func show_title() -> void:
	kit.close_modal()
	app.screen = "title"
	kit.clear_ui()
	app.campaign = {}
	var preview_campaign: Dictionary = C.new_campaign("normal")
	app.battle = C.create_battle(preview_campaign, 0)
	app.view.set_battle(app.battle)
	app.view.focus_tile(6, 6)
	app.audio.music("title")
	app.audio.weather("clear")
	app.audio.duck(false)
	var v: VBoxContainer = kit.panel_at(app.ui, Rect2(0, 0, 0.37, 1), Vector4(42, 24, -12, -24))
	kit.heading(v, "一部关于选择与代价的战棋史诗", "灰　冠", "余 烬 誓 约")
	kit.spacer(v, 8)
	v.add_child(kit.label("王冠空了，粮仓也空了。\n而账本上的战争，才刚刚开始。", 20, UiKit.MUTED))
	kit.spacer(v, 8)
	kit.button("启程　／　新游戏", show_new_game, v)
	kit.button("继续旅程", app.continue_game, v, not app.has_save())
	kit.button("读取存档", func() -> void: show_saves(false), v)
	kit.button("设置", show_settings, v)
	kit.button("操作说明", show_help, v)
	kit.button("制作人员", show_credits, v)
	kit.button("退出游戏", func() -> void: app.get_tree().quit(), v)
	kit.spacer(v, 10)
	v.add_child(kit.label("原创故事 · 五场战役 · 两种结局\n键鼠操作　｜　原生 HD-2D", 14, UiKit.MUTED))
	kit.focus_first()

func show_new_game() -> void:
	var v: VBoxContainer = kit.open_modal("选择旅途的重量", 660)
	v.add_child(kit.label("难度可以在游戏中调低。每种难度都包含完整剧情。\n主线关键人物计时后撤退；可选同伴芬恩在普通/困难会永久阵亡。", 18, UiKit.MUTED))
	kit.button("简单　｜　敌军较弱 · 8次回溯 · 无永久阵亡", func() -> void: app.start_game("easy"), v)
	kit.button("普通　｜　标准战术 · 3次回溯 · 非关键角色会阵亡", func() -> void: app.start_game("normal"), v)
	kit.button("困难　｜　精锐敌军 · 1次回溯 · 更积极的进攻", func() -> void: app.start_game("hard"), v)
	kit.button("返回", app.close_modal, v)
	kit.focus_first(app.modal)

func show_world() -> void:
	kit.close_modal()
	app.screen = "world"
	app.campaign["phase"] = "world"
	kit.clear_ui()
	app.audio.music("world")
	app.audio.weather("clear")
	app.audio.duck(false)
	var map: Control = load("res://game/world_map.gd").new()
	map.anchor_left = 0.39
	map.anchor_top = 0.07
	map.anchor_right = 0.97
	map.anchor_bottom = 0.72
	map.chapter = int(app.campaign.chapter)
	map.route = str(app.campaign.route)
	map.node_selected.connect(app.chapter_intro)
	app.ui.add_child(map)
	var v: VBoxContainer = kit.panel_at(app.ui, Rect2(0, 0, 0.36, 1))
	kit.heading(v, "艾尔德兰王国 · 行军图", "山河与灰烬", "每一条粮道，都有人守着。")
	kit.spacer(v, 20)
	for i: int in D.LEVELS.size():
		var level: Dictionary = D.LEVELS[i]
		var mark: String = "已完成" if i < int(app.campaign.chapter) else ("当前战役" if i == int(app.campaign.chapter) else "尚未抵达")
		kit.button("%s　%s\n%s" % ["ⅠⅡⅢⅣⅤ"[i], level.name, mark], func() -> void: app.chapter_intro(i), v, i != int(app.campaign.chapter))
	kit.spacer(v, 12)
	kit.button("进入营地", func() -> void: app.show_camp("队伍"), v)
	kit.button("存档与读档", func() -> void: show_saves(true), v)
	kit.button("暂停菜单", show_pause, v)
	var info: VBoxContainer = kit.panel_at(app.ui, Rect2(0.67, 0.69, 0.33, 0.31))
	info.add_child(kit.label("军情与立场", 23, UiKit.GOLD))
	info.add_child(kit.label("石庭议会守城征粮，芦湾同盟封锁水道。圣灯教廷调停战争，维萨联邦提供借贷。", 18))
	info.add_child(kit.label("路线：%s　　军资：%d" % [kit.route_name(), int(app.campaign.gold)], 18, UiKit.MUTED))
	kit.focus_first()

func chapter_intro(index: int) -> void:
	kit.clear_ui()
	app.screen = "chapter"
	var v: VBoxContainer = kit.panel_at(app.ui, Rect2(0.24, 0.22, 0.52, 0.56))
	var level: Dictionary = D.LEVELS[index]
	kit.heading(v, "终章" if index == 4 else "第%s章" % ["一", "二", "三", "四"][index], level.name, level.subtitle)
	kit.spacer(v, 30)
	v.add_child(kit.label(level.objective, 22, UiKit.MUTED))
	kit.spacer(v, 22)
	kit.button("继续前行", func() -> void: app.begin_chapter(index), v)
	kit.button("返回行军图", app.show_world, v)
	kit.focus_first()

func show_choice() -> void:
	app.screen = "choice"
	kit.clear_ui()
	var v: VBoxContainer = kit.panel_at(app.ui, Rect2(0.18, 0.21, 0.64, 0.58))
	kit.heading(v, "第三章 · 无法两全", "在水声淹没答案之前", "选择将改变同伴、霜阶堡对阵的旧友，以及这场战争的结局。")
	kit.spacer(v, 18)
	kit.button("执行封闸　｜　保住主城粮道，东村将被洪水吞没", func() -> void: app.select_route("order"), v)
	kit.button("拒绝封闸　｜　救下东岸乡民，主城粮船将无法抵达", func() -> void: app.select_route("chaos"), v)
	v.add_child(kit.label("这不是一道善恶题。两边等待的，都是活着的人。", 18, UiKit.MUTED))
	kit.focus_first()

func show_battle_result(result: String) -> void:
	app.screen = "result"
	kit.clear_ui()
	app.audio.music(result)
	app.audio.sfx(result)
	var v: VBoxContainer = kit.panel_at(app.ui, Rect2(0.28, 0.22, 0.44, 0.56))
	if result == "victory":
		kit.heading(v, "战役结束", "胜利并非终点", "让活下来的人，把名字写回名册。")
		v.add_child(kit.label("完成目标：" + str(D.LEVELS[int(app.battle.level_index)].objective), 21))
		kit.button("清点队伍 · 继续剧情", app.finish_victory, v)
	else:
		kit.heading(v, "战役结束", "灯火暂熄", "这段历史，仍然可以重写。")
		v.add_child(kit.label("队伍失去战斗力，或未能保住撤离目标。", 21))
		kit.button("重新挑战本关", app.start_battle, v)
		kit.button("读取战前自动存档", func() -> void: app.load_campaign(S.load_slot("auto")), v)
		kit.button("返回标题", app.show_title, v)
	kit.focus_first()

func show_saves(can_save: bool) -> void:
	var v: VBoxContainer = kit.open_modal("旅途档案", 850)
	v.add_child(kit.label("三个手动存档位，另有独立战前自动档。存档保存在本机用户目录。", 18, UiKit.MUTED))
	for slot: String in ["1", "2", "3", "auto"]:
		var saved: Dictionary = S.load_slot(slot)
		var r: HBoxContainer = kit.row(v)
		var text: String = ("战前自动" if slot == "auto" else "手动档 " + slot)
		text += "　空" if saved.is_empty() else "　第%d战 · %s" % [mini(5, int(saved.chapter) + 1), str({"order": "秩序", "chaos": "自由", "": "未抉择"}.get(saved.get("route", ""), "未抉择"))]
		var l: Label = kit.label(text, 19)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.add_child(l)
		if slot != "auto":
			kit.button("保存", func() -> void:
				var vv: VBoxContainer = kit.open_modal("覆盖存档？", 580)
				vv.add_child(kit.label("将当前旅途写入手动档%s。原存档保留一份备份。" % slot, 19))
				kit.button("确认保存", func() -> void:
					kit.toast("存档成功" if S.save_slot(slot, app.campaign) else "存档失败")
					show_saves(can_save), vv)
				kit.button("取消", func() -> void: show_saves(can_save), vv), r, not can_save)
		kit.button("读取", func() -> void: app.load_campaign(S.load_slot(slot)), r, saved.is_empty())
	kit.button("打开存档文件夹", func() -> void: OS.shell_open(OS.get_user_data_dir()), v)
	kit.button("返回", app.close_modal, v)
	kit.focus_first(app.modal)

func show_pause() -> void:
	var v: VBoxContainer = kit.open_modal("旅途暂歇", 540)
	kit.button("继续", app.close_modal, v)
	kit.button("设置", show_settings, v)
	kit.button("存档与读档", func() -> void: show_saves(app.screen in ["world", "camp"]), v)
	kit.button("对话记录", app.show_history, v, app.campaign.is_empty())
	kit.button("操作说明", show_help, v)
	kit.button("返回标题", func() -> void:
		var vv: VBoxContainer = kit.open_modal("返回标题？", 580)
		vv.add_child(kit.label("未保存的进度将丢失。战前自动存档仍会保留。", 20))
		kit.button("确认返回", app.show_title, vv)
		kit.button("继续旅程", app.close_modal, vv), v)
	kit.focus_first(app.modal)

func setting_slider(v: Node, title: String, key: String, lo: float, hi: float, step: float) -> void:
	var r: HBoxContainer = kit.row(v)
	var l: Label = kit.label(title, 17)
	l.custom_minimum_size.x = 210
	r.add_child(l)
	var slider := HSlider.new()
	slider.min_value = lo
	slider.max_value = hi
	slider.step = step
	slider.value = float(app.settings.get(key, lo))
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size.x = 250
	r.add_child(slider)
	var val: Label = kit.label("%.2f" % slider.value, 16, UiKit.MUTED)
	val.custom_minimum_size.x = 65
	r.add_child(val)
	slider.value_changed.connect(func(value: float) -> void:
		app.settings[key] = value
		val.text = "%.2f" % value
		app.apply_settings()
		app.persist_settings())

func setting_toggle(v: Node, title: String, key: String) -> void:
	var c := CheckButton.new()
	c.text = title
	c.button_pressed = bool(app.settings.get(key, false))
	v.add_child(c)
	c.toggled.connect(func(value: bool) -> void:
		app.settings[key] = value
		app.apply_settings()
		app.persist_settings())

func show_settings() -> void:
	var v: VBoxContainer = kit.open_modal("设置 · 即时生效", 930)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size.y = 570
	v.add_child(sc)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(content)
	content.add_child(kit.label("画面", 23, UiKit.GOLD))
	setting_slider(content, "亮度 / Gamma", "brightness", 0.65, 1.5, 0.05)
	var r: HBoxContainer = kit.row(content)
	r.add_child(kit.label("窗口分辨率", 18))
	var resolution := OptionButton.new()
	for text: String in ["1280 × 800", "1440 × 900", "1920 × 1080"]:
		resolution.add_item(text)
	resolution.select(int(app.settings.resolution))
	r.add_child(resolution)
	resolution.item_selected.connect(func(index: int) -> void:
		app.settings.resolution = index
		app.apply_settings()
		app.persist_settings())
	setting_toggle(content, "全屏显示", "fullscreen")
	setting_toggle(content, "垂直同步", "vsync")
	setting_toggle(content, "移轴景深", "dof")
	setting_toggle(content, "Bloom 泛光", "bloom")
	setting_toggle(content, "环境粒子与天气", "particles")
	content.add_child(kit.label("CRT 显像管 · 同时作用于界面", 23, UiKit.GOLD))
	var presets: HBoxContainer = kit.row(content)
	for i: int in 4:
		kit.button(["关闭", "轻度", "标准", "复古"][i], func() -> void:
			app.set_crt(i)
			show_settings(), presets)
	setting_slider(content, "扫描线", "scanline", 0, 0.6, 0.02)
	setting_slider(content, "屏幕曲率", "curvature", 0, 0.15, 0.005)
	setting_slider(content, "暗角", "vignette", 0, 0.8, 0.02)
	setting_slider(content, "色差", "aberration", 0, 0.006, 0.0002)
	setting_slider(content, "荧光点阵", "mask_strength", 0, 0.7, 0.02)
	setting_slider(content, "轻微闪烁", "flicker", 0, 0.12, 0.004)
	setting_slider(content, "噪点", "noise", 0, 0.15, 0.005)
	content.add_child(kit.label("音频", 23, UiKit.GOLD))
	setting_slider(content, "主音量", "master", 0, 1, 0.02)
	setting_slider(content, "背景音乐", "music", 0, 1, 0.02)
	setting_slider(content, "音效", "sfx", 0, 1, 0.02)
	content.add_child(kit.label("游戏性", 23, UiKit.GOLD))
	setting_slider(content, "文字速度（字/秒）", "text_speed", 10, 180, 5)
	setting_slider(content, "战斗动画速度", "animation_speed", 0.5, 3, 0.25)
	setting_toggle(content, "自动播放对白", "auto_play")
	setting_toggle(content, "跳过已读剧情", "skip_read")
	if not app.campaign.is_empty():
		var rr: HBoxContainer = kit.row(content)
		rr.add_child(kit.label("降低难度", 18))
		for difficulty: String in ["easy", "normal", "hard"]:
			var rank: Dictionary = {"easy": 0, "normal": 1, "hard": 2}
			kit.button({"easy": "简单", "normal": "普通", "hard": "困难"}[difficulty], func() -> void:
				kit.report_result(C.lower_difficulty(app.campaign, app.battle if app.screen == "battle" else {}, difficulty))
				show_settings(), rr, int(rank[difficulty]) >= int(rank[app.campaign.difficulty]))
	kit.button("完成", app.close_modal, v)
	kit.focus_first(app.modal)

func show_help() -> void:
	var v: VBoxContainer = kit.open_modal("操作说明", 920)
	v.add_child(kit.label("鼠标左键　选择地格或目标；攻击必须在预测面板再次确认。\nQ / E　镜头按90°旋转；滚轮　缩放。\n空格 / Enter　显示完整台词，再次按下推进。\nEsc　暂停 / 返回；R　战术回溯；Tab　切换敌方目标。", 22))
	v.add_child(kit.label("战斗：每个单位按WT独立行动。每次可移动一次、攻击或使用技能与道具一次。结束行动时默认朝向刚才的目标，方向键可微调。仅移动或仅行动将更快再次行动。\n高地和侧背攻击有优势；森林提升回避，水与雪影响移动和元素。说服芬恩需要靠近，降低其生命会提高成功率。\n倒地单位在自己的3次行动后撤退或永久阵亡，可用复苏药或神官技能救援。", 20, UiKit.MUTED))
	v.add_child(kit.label("营地：补充药品、学习职业技能、分配属性点、转职和编队。手动存档仅在地图/营地可用；每战开始前会自动保存。", 20))
	kit.button("明白了", app.close_modal, v)
	kit.focus_first(app.modal)

func show_credits() -> void:
	var v: VBoxContainer = kit.open_modal("制作人员与素材署名", 900)
	v.add_child(kit.label("灰冠：余烬誓约\n原创世界观、剧本、战斗系统、程序化像素美术与音乐。\n开发使用AI辅助设计与代码制作；游戏运行不调用AI服务。", 23))
	v.add_child(kit.label("Godot Engine　—　Juan Linietsky、Ariel Manzur 与 Godot contributors　MIT\nBlender　—　Blender Foundation　GPL（制作工具，不随游戏分发）\nNoto Sans CJK SC　—　Google / Adobe / Noto contributors　SIL OFL 1.1\n像素图、纹理、场景模型、音乐、音效　—　本项目原创程序生成　CC0\nPillow / NumPy / fontTools　—　仅构建工具，完整署名见随包 CREDITS.md。", 19, UiKit.MUTED))
	kit.button("完整引擎许可证", show_engine_licenses, v)
	kit.button("返回", app.close_modal, v)
	kit.focus_first(app.modal)

func show_engine_licenses() -> void:
	var v: VBoxContainer = kit.open_modal("Godot 与内置依赖的完整许可证", 1000)
	var text := RichTextLabel.new()
	text.custom_minimum_size = Vector2(940, 520)
	text.text = Engine.get_license_text() + "\n\n"
	for entry: Dictionary in Engine.get_copyright_info():
		text.text += str(entry) + "\n\n"
	for key: String in Engine.get_license_info():
		text.text += key + "\n" + str(Engine.get_license_info()[key]) + "\n\n"
	v.add_child(text)
	kit.button("返回名单", show_credits, v)
	kit.focus_first(app.modal)

func show_ending() -> void:
	app.screen = "ending"
	kit.clear_ui()
	app.audio.music("victory")
	var v: VBoxContainer = kit.panel_at(app.ui, Rect2(0.23, 0.17, 0.54, 0.66))
	kit.heading(v, "余烬誓约 · 完", "有罪的秩序" if app.campaign.route == "order" else "不被赦免的自由", "王冠没有找到主人。人们却找回了说出名字的权利。")
	kit.spacer(v, 30)
	v.add_child(kit.label("你走过了五场战役，见证了一个选择留下的全部回声。\n这不是所有人的胜利，但这份历史没有再被涂改。", 23))
	kit.spacer(v, 20)
	kit.button("制作人员", show_credits, v)
	kit.button("保存这段历史", func() -> void: show_saves(true), v)
	kit.button("返回标题 · 开启另一条路线", app.show_title, v)
	kit.focus_first()
