extends RefCounted

## 标题画面、行军图、章节前导、路线抉择、结算出屏与所有系统弹窗界面。

const D = preload("res://game/data.gd")
const C = preload("res://game/core.gd")
const S = preload("res://game/save.gd")
const HUD = preload("res://game/battle_hud_art.gd")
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

	# 左侧电影级渐隐暗幕，让右侧 3D 港口夜景自由呼吸
	var shade := HUD.new("vignette_left", UiKit.GOLD)
	shade.anchor_left = 0.0
	shade.anchor_top = 0.0
	shade.anchor_right = 0.52
	shade.anchor_bottom = 1.0
	app.ui.add_child(shade)

	var left_col := MarginContainer.new()
	left_col.anchor_left = 0.0
	left_col.anchor_top = 0.0
	left_col.anchor_right = 0.36
	left_col.anchor_bottom = 1.0
	left_col.offset_left = 48
	left_col.offset_top = 36
	left_col.offset_bottom = -32
	left_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	app.ui.add_child(left_col)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	left_col.add_child(v)

	# 顶部灰冠余烬纹章 + 标题区
	var top_bar := kit.row(v)
	top_bar.add_theme_constant_override("separation", 12)
	top_bar.alignment = BoxContainer.ALIGNMENT_BEGIN
	kit.crest(top_bar, 44, UiKit.GOLD)
	var kicker_lbl := kit.label("一部关于选择与代价的战棋史诗", 14, UiKit.GOLD)
	kicker_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top_bar.add_child(kicker_lbl)

	var main_title := kit.label("灰　冠", 52, UiKit.GOLD_BRIGHT)
	main_title.add_theme_constant_override("outline_size", 3)
	main_title.add_theme_color_override("font_outline_color", Color("16100b"))
	v.add_child(main_title)
	kit.rule(v, UiKit.GOLD, 10)
	v.add_child(kit.label("余　烬　誓　约", 21, UiKit.GOLD))

	# 带左侧金线的诗意引言
	var quote_row := kit.row(v)
	quote_row.add_theme_constant_override("separation", 12)
	var accent := ColorRect.new()
	accent.color = UiKit.GOLD
	accent.custom_minimum_size = Vector2(3, 44)
	accent.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	quote_row.add_child(accent)
	quote_row.add_child(kit.label("王冠空了，粮仓也空了。\n而账本上的战争，才刚刚开始。", 17, UiKit.MUTED))

	kit.spacer(v, 10)
	var start_btn := kit.button("◆  启程　／　新游戏", show_new_game, v, false, "primary")
	start_btn.custom_minimum_size.y = 48
	start_btn.add_theme_font_size_override("font_size", 20)
	var sheen := kit.sheen_material()
	if sheen != null:
		start_btn.material = sheen
	kit.button("继续旅程", app.continue_game, v, not app.has_save(), "ghost")
	kit.button("读取存档", func() -> void: show_saves(false), v, false, "ghost")
	kit.button("设置", show_settings, v, false, "ghost")
	kit.button("操作说明", show_help, v, false, "ghost")
	kit.button("制作人员", show_credits, v, false, "ghost")
	kit.button("退出游戏", func() -> void: app.get_tree().quit(), v, false, "ghost")

	# 右下角精致版本徽章
	var badge := kit.card_panel(app.ui, Color(0.05, 0.042, 0.036, 0.80), Color("5b4732"), 14, 8)
	badge.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	badge.offset_left = -456
	badge.offset_top = -56
	badge.offset_right = -24
	badge.offset_bottom = -20
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ver_lbl := kit.label("原创故事 · 五场战役 · 两种结局 ｜ 键鼠操作 · 原生 HD-2D", 13, UiKit.MUTED)
	ver_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	ver_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.add_child(ver_lbl)

	kit.animate_in(left_col, 0.24)
	kit.focus_first()

func show_new_game() -> void:
	var v: VBoxContainer = kit.open_modal("选择旅途的重量", 700)
	v.add_child(kit.label("难度可以在游戏中调低。每种难度都包含完整剧情。\n主线关键人物计时后撤退；可选同伴芬恩在普通 / 困难会永久阵亡。", 16, UiKit.MUTED))
	var diffs: Array[Array] = [
		["简单", "敌军较弱 · 8 次战术回溯 · 无永久阵亡", "easy", UiKit.GREEN],
		["普通", "标准战术 · 3 次战术回溯 · 非关键角色会阵亡", "normal", UiKit.GOLD],
		["困难", "精锐敌军 · 1 次战术回溯 · 更积极的进攻", "hard", UiKit.RED],
	]
	for item: Array in diffs:
		var b := kit.button("%s　｜　%s" % [item[0], item[1]], func() -> void: app.start_game(str(item[2])), v, false, "primary" if item[2] == "normal" else "default")
		b.custom_minimum_size.y = 48
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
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

	# 左侧行军手账面板
	var v: VBoxContainer = kit.decorated_panel(app.ui, Rect2(0.02, 0.03, 0.34, 0.94), Vector4.ZERO, "panel", Vector4(22, 18, 22, 18))
	v.add_theme_constant_override("separation", 8)
	kit.heading(v, "岚汀王国 · 行军图", "山河与灰烬", "每一条粮道，都有人守着。")
	kit.rule(v, UiKit.BRASS, 8)

	var list_scroll := ScrollContainer.new()
	list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(list_scroll)
	var ch_list := VBoxContainer.new()
	ch_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ch_list.add_theme_constant_override("separation", 8)
	list_scroll.add_child(ch_list)

	var roman: Array[String] = ["Ⅰ", "Ⅱ", "Ⅲ", "Ⅳ", "Ⅴ"]
	for i: int in D.LEVELS.size():
		var level: Dictionary = D.LEVELS[i]
		var is_cur: bool = i == int(app.campaign.chapter)
		var is_done: bool = i < int(app.campaign.chapter)
		var mark: String = "已完成" if is_done else ("◆ 当前战役" if is_cur else "尚未抵达")
		var btn := kit.button("%s  %s　｜　%s" % [roman[i], level.name, mark], func() -> void: app.chapter_intro(i), ch_list, not is_cur, "primary" if is_cur else "default")
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.custom_minimum_size.y = 46

	kit.rule(v, UiKit.BRASS, 8)
	var foot := kit.row(v)
	kit.button("进入营地", func() -> void: app.show_camp("队伍"), foot, false, "primary")
	kit.button("存档与读档", func() -> void: show_saves(true), foot)
	kit.button("暂停", show_pause, foot)

	# 右上世界地图海图区
	var map: Control = load("res://game/world_map.gd").new()
	map.anchor_left = 0.36
	map.anchor_top = 0.03
	map.anchor_right = 0.98
	map.anchor_bottom = 0.74
	map.chapter = int(app.campaign.chapter)
	map.route = str(app.campaign.route)
	map.node_selected.connect(app.chapter_intro)
	app.ui.add_child(map)

	# 右下军情与立场情报栏
	var info: VBoxContainer = kit.decorated_panel(app.ui, Rect2(0.36, 0.76, 0.62, 0.21), Vector4.ZERO, "panel", Vector4(22, 14, 22, 14))
	info.add_theme_constant_override("separation", 6)
	var top_info := kit.row(info)
	var info_title := kit.label("军情与立场", 21, UiKit.GOLD_BRIGHT)
	top_info.add_child(info_title)
	var r_pill := kit.pill("路线 · %s" % kit.route_name(), Color(0.16, 0.12, 0.08, 0.9), UiKit.GOLD, UiKit.GOLD_BRIGHT, 13)
	top_info.add_child(r_pill)
	var g_pill := kit.pill("军资 %d 金" % int(app.campaign.gold), Color(0.18, 0.14, 0.07, 0.9), UiKit.GOLD, UiKit.GOLD_BRIGHT, 13)
	top_info.add_child(g_pill)
	info.add_child(kit.label("石庭议会守城征粮，芦湾同盟封锁水道。圣灯教廷调停战争，维萨联邦提供借贷。", 16, UiKit.PAPER))
	kit.focus_first()

func chapter_intro(index: int) -> void:
	kit.clear_ui()
	app.screen = "chapter"
	var v: VBoxContainer = kit.decorated_panel(app.ui, Rect2(0.22, 0.18, 0.56, 0.64), Vector4.ZERO, "panel", Vector4(34, 26, 34, 26))
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var level: Dictionary = D.LEVELS[index]
	kit.crest(v, 48, UiKit.GOLD)
	var ch_kicker: String = "终章" if index == 4 else "第%s章" % ["一", "二", "三", "四"][index]
	var k_lbl := kit.label(ch_kicker, 16, UiKit.GOLD)
	k_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(k_lbl)
	var t_lbl := kit.label(str(level.name), 42, UiKit.GOLD_BRIGHT)
	t_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t_lbl)
	var s_lbl := kit.label(str(level.subtitle), 19, UiKit.MUTED)
	s_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(s_lbl)
	kit.rule(v, UiKit.GOLD, 12)
	var obj_card := kit.card_box(v, UiKit.GOLD, 18, 12)
	var ot := kit.label("战役目标", 13, UiKit.GOLD)
	ot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	obj_card.add_child(ot)
	var ov := kit.label(str(level.objective), 20, UiKit.PAPER)
	ov.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	obj_card.add_child(ov)
	kit.spacer(v, 8)
	var acts := kit.row(v)
	acts.alignment = BoxContainer.ALIGNMENT_CENTER
	var go_btn := kit.button("继续前行", func() -> void: app.begin_chapter(index), acts, false, "primary")
	go_btn.custom_minimum_size.x = 180
	var back_btn := kit.button("返回行军图", app.show_world, acts)
	back_btn.custom_minimum_size.x = 160
	kit.animate_in(v.get_parent().get_parent(), 0.22)
	kit.focus_first()

func show_choice() -> void:
	app.screen = "choice"
	kit.clear_ui()
	var v: VBoxContainer = kit.decorated_panel(app.ui, Rect2(0.12, 0.14, 0.76, 0.72), Vector4.ZERO, "panel", Vector4(30, 24, 30, 24))
	kit.heading(v, "第三章 · 无法两全", "在水声淹没答案之前", "选择将改变同伴、霜阶堡对阵的旧友，以及这场战争的结局。")
	kit.rule(v, UiKit.GOLD, 10)
	var cols := kit.row(v)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 18)

	var c_order := kit.card_box(cols, HUD.ICE, 18, 16)
	c_order.add_theme_constant_override("separation", 10)
	var o_head := kit.row(c_order)
	var o_ico := HUD.new("order", HUD.ICE)
	o_ico.custom_minimum_size = Vector2(26, 26)
	o_head.add_child(o_ico)
	o_head.add_child(kit.label("秩序 · 执行封闸", 24, HUD.ICE))
	c_order.add_child(kit.label("保住主城粮道，但东村将在今夜被蓄水淹没。", 18, UiKit.PAPER))
	c_order.add_child(kit.label("旧友莉娅将因此离队；粮运官阿尔德里克愿意为你作证并同行。", 15, UiKit.MUTED))
	kit.spacer(c_order, 4)
	kit.button("执行封闸", func() -> void: app.select_route("order"), c_order, false, "primary")

	var c_chaos := kit.card_box(cols, HUD.CRIMSON, 18, 16)
	c_chaos.add_theme_constant_override("separation", 10)
	var ch_head := kit.row(c_chaos)
	var ch_ico := HUD.new("chaos", HUD.CRIMSON)
	ch_ico.custom_minimum_size = Vector2(26, 26)
	ch_head.add_child(ch_ico)
	ch_head.add_child(kit.label("自由 · 拒绝封闸", 24, HUD.CRIMSON))
	c_chaos.add_child(kit.label("打开泄洪口救下东岸乡民，但主城粮船无法按期抵达。", 18, UiKit.PAPER))
	c_chaos.add_child(kit.label("骑士罗兰将与你决裂离队；舟队领航希尔维娅将加入你的战线。", 15, UiKit.MUTED))
	kit.spacer(c_chaos, 4)
	kit.button("拒绝封闸", func() -> void: app.select_route("chaos"), c_chaos, false, "danger")

	var foot := kit.label("这不是一道善恶题。两边等待的，都是活着的人。", 16, UiKit.GOLD)
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(foot)
	kit.focus_first()

func show_battle_result(result: String) -> void:
	app.screen = "result"
	kit.clear_ui()
	app.audio.music(result)
	app.audio.sfx(result)
	var is_win: bool = result == "victory"
	var v: VBoxContainer = kit.decorated_panel(app.ui, Rect2(0.24, 0.18, 0.52, 0.64), Vector4.ZERO, "panel", Vector4(32, 26, 32, 26), UiKit.GOLD if is_win else HUD.CRIMSON)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	kit.crest(v, 52, UiKit.GOLD_BRIGHT if is_win else HUD.CRIMSON)
	if is_win:
		kit.heading(v, "战役结束", "胜利并非终点", "让活下来的人，把名字写回名册。")
		kit.rule(v, UiKit.GOLD, 10)
		var card := kit.card_box(v, UiKit.GOLD, 16, 12)
		card.add_child(kit.label("达成目标：" + str(D.LEVELS[int(app.battle.level_index)].objective), 19, UiKit.PAPER))
		kit.spacer(v, 8)
		kit.button("清点队伍 · 继续剧情", app.finish_victory, v, false, "primary")
	else:
		kit.heading(v, "战役结束", "灯火暂熄", "这段历史，仍然可以重写。")
		kit.rule(v, HUD.CRIMSON, 10)
		v.add_child(kit.label("队伍失去战斗力，或未能保住撤离目标。", 19, UiKit.PAPER))
		kit.spacer(v, 8)
		kit.button("重新挑战本关", app.start_battle, v, false, "primary")
		kit.button("读取战前自动存档", func() -> void: app.load_campaign(S.load_slot("auto")), v)
		kit.button("返回标题", app.show_title, v)
	kit.focus_first()

func show_saves(can_save: bool) -> void:
	var v: VBoxContainer = kit.open_modal("旅途档案", 820)
	v.add_child(kit.label("三个手动存档位，另有独立战前自动档。存档保存在本机用户目录。", 16, UiKit.MUTED))
	for slot: String in ["1", "2", "3", "auto"]:
		var saved: Dictionary = S.load_slot(slot)
		var slot_card := kit.card_box(v, UiKit.GOLD if not saved.is_empty() else Color("4a3a2b"), 14, 9)
		var r: HBoxContainer = kit.row(slot_card)
		r.alignment = BoxContainer.ALIGNMENT_CENTER
		var title_txt: String = "战前自动档" if slot == "auto" else "手动档案 " + slot
		r.add_child(kit.pill(title_txt, Color(0.16, 0.12, 0.08, 0.9), UiKit.GOLD if slot != "auto" else HUD.ICE, UiKit.GOLD_BRIGHT, 13))
		var detail: String = "空档案位" if saved.is_empty() else "第 %d 战 · %s" % [mini(5, int(saved.chapter) + 1), str({"order": "秩序", "chaos": "自由", "": "未抉择"}.get(saved.get("route", ""), "未抉择"))]
		var l: Label = kit.label(detail, 17, UiKit.PAPER if not saved.is_empty() else UiKit.MUTED)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.add_child(l)
		if slot != "auto":
			var save_btn := kit.button("保存", func() -> void:
				var vv: VBoxContainer = kit.open_modal("覆盖存档？", 540)
				vv.add_child(kit.label("将当前旅途写入手动档 %s。原存档保留一份备份。" % slot, 18))
				kit.button("确认保存", func() -> void:
					kit.toast("存档成功" if S.save_slot(slot, app.campaign) else "存档失败")
					show_saves(can_save), vv, false, "primary")
				kit.button("取消", func() -> void: show_saves(can_save), vv), r, not can_save)
			save_btn.custom_minimum_size.x = 84
		var load_btn := kit.button("读取", func() -> void: app.load_campaign(S.load_slot(slot)), r, saved.is_empty(), "primary" if not saved.is_empty() else "default")
		load_btn.custom_minimum_size.x = 84
	var foot := kit.row(v)
	kit.button("打开存档文件夹", func() -> void: OS.shell_open(OS.get_user_data_dir()), foot)
	kit.button("返回", app.close_modal, foot, false, "primary")
	kit.focus_first(app.modal)

func show_pause() -> void:
	var v: VBoxContainer = kit.open_modal("旅途暂歇", 500)
	kit.button("继续", app.close_modal, v, false, "primary")
	kit.button("设置", show_settings, v)
	kit.button("存档与读档", func() -> void: show_saves(app.screen in ["world", "camp"]), v)
	kit.button("对话记录", app.show_history, v, app.campaign.is_empty())
	kit.button("操作说明", show_help, v)
	kit.button("返回标题", func() -> void:
		var vv: VBoxContainer = kit.open_modal("返回标题？", 540)
		vv.add_child(kit.label("未保存的进度将丢失。战前自动存档仍会保留。", 18))
		kit.button("确认返回", app.show_title, vv, false, "danger")
		kit.button("继续旅程", app.close_modal, vv, false, "primary"), v, false, "danger")
	kit.focus_first(app.modal)

func setting_slider(v: Node, title: String, key: String, lo: float, hi: float, step: float) -> void:
	var r: HBoxContainer = kit.row(v)
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	var l: Label = kit.label(title, 16)
	l.custom_minimum_size.x = 200
	l.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	r.add_child(l)
	var slider := HSlider.new()
	slider.min_value = lo
	slider.max_value = hi
	slider.step = step
	slider.value = float(app.settings.get(key, lo))
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.add_child(slider)
	var val: Label = kit.label("%.2f" % slider.value, 15, UiKit.GOLD)
	val.custom_minimum_size.x = 60
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val.size_flags_horizontal = Control.SIZE_SHRINK_END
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
	c.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	v.add_child(c)
	c.toggled.connect(func(value: bool) -> void:
		app.settings[key] = value
		app.apply_settings()
		app.persist_settings())

func show_settings() -> void:
	var v: VBoxContainer = kit.open_modal("设置 · 即时生效", 880)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size.y = 470
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 12)
	sc.add_child(content)

	var g_display := kit.card_box(content, UiKit.BRASS, 16, 12)
	g_display.add_child(kit.label("画面与显示", 20, UiKit.GOLD_BRIGHT))
	setting_slider(g_display, "亮度 / Gamma", "brightness", 0.65, 1.5, 0.05)
	var r: HBoxContainer = kit.row(g_display)
	r.add_child(kit.label("窗口分辨率", 16))
	var resolution := OptionButton.new()
	for text: String in ["1280 × 800", "1440 × 900", "1920 × 1080"]:
		resolution.add_item(text)
	resolution.select(int(app.settings.resolution))
	r.add_child(resolution)
	resolution.item_selected.connect(func(index: int) -> void:
		app.settings.resolution = index
		app.apply_settings()
		app.persist_settings())
	var toggle_grid := GridContainer.new()
	toggle_grid.columns = 2
	toggle_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g_display.add_child(toggle_grid)
	setting_toggle(toggle_grid, "全屏显示", "fullscreen")
	setting_toggle(toggle_grid, "垂直同步", "vsync")
	setting_toggle(toggle_grid, "移轴景深", "dof")
	setting_toggle(toggle_grid, "Bloom 泛光", "bloom")
	setting_toggle(toggle_grid, "环境粒子与天气", "particles")

	var g_crt := kit.card_box(content, UiKit.BRASS, 16, 12)
	g_crt.add_child(kit.label("CRT 显像管 · 同时作用于界面", 20, UiKit.GOLD_BRIGHT))
	var presets: HBoxContainer = kit.row(g_crt)
	var preset_names: Array[String] = ["关闭", "轻度", "标准", "复古"]
	for i: int in 4:
		var active: bool = int(app.settings.get("crt", 0)) == i
		kit.button(preset_names[i], func() -> void:
			app.set_crt(i)
			show_settings(), presets, false, "primary" if active else "default")
	setting_slider(g_crt, "扫描线", "scanline", 0, 0.6, 0.02)
	setting_slider(g_crt, "屏幕曲率", "curvature", 0, 0.15, 0.005)
	setting_slider(g_crt, "暗角", "vignette", 0, 0.8, 0.02)
	setting_slider(g_crt, "色差", "aberration", 0, 0.006, 0.0002)
	setting_slider(g_crt, "荧光点阵", "mask_strength", 0, 0.7, 0.02)
	setting_slider(g_crt, "轻微闪烁", "flicker", 0, 0.12, 0.004)
	setting_slider(g_crt, "噪点", "noise", 0, 0.15, 0.005)

	var g_audio := kit.card_box(content, UiKit.BRASS, 16, 12)
	g_audio.add_child(kit.label("音频", 20, UiKit.GOLD_BRIGHT))
	setting_slider(g_audio, "主音量", "master", 0, 1, 0.02)
	setting_slider(g_audio, "背景音乐", "music", 0, 1, 0.02)
	setting_slider(g_audio, "音效", "sfx", 0, 1, 0.02)

	var g_play := kit.card_box(content, UiKit.BRASS, 16, 12)
	g_play.add_child(kit.label("游戏性", 20, UiKit.GOLD_BRIGHT))
	setting_slider(g_play, "文字速度（字/秒）", "text_speed", 10, 180, 5)
	setting_slider(g_play, "战斗动画速度", "animation_speed", 0.5, 3, 0.25)
	var play_toggles := kit.row(g_play)
	setting_toggle(play_toggles, "自动播放对白", "auto_play")
	setting_toggle(play_toggles, "跳过已读剧情", "skip_read")
	if not app.campaign.is_empty():
		var rr: HBoxContainer = kit.row(g_play)
		rr.add_child(kit.label("降低难度", 16))
		for difficulty: String in ["easy", "normal", "hard"]:
			var rank: Dictionary = {"easy": 0, "normal": 1, "hard": 2}
			kit.button({"easy": "简单", "normal": "普通", "hard": "困难"}[difficulty], func() -> void:
				kit.report_result(C.lower_difficulty(app.campaign, app.battle if app.screen == "battle" else {}, difficulty))
				show_settings(), rr, int(rank[difficulty]) >= int(rank[app.campaign.difficulty]))

	kit.button("完成", app.close_modal, v, false, "primary")
	kit.focus_first(app.modal)

func show_help() -> void:
	var v: VBoxContainer = kit.open_modal("操作说明", 860)
	var c1 := kit.card_box(v, UiKit.GOLD, 16, 10)
	c1.add_child(kit.label("快捷操作", 18, UiKit.GOLD_BRIGHT))
	c1.add_child(kit.label("鼠标左键　选择地格或目标；攻击必须在预测面板再次确认。\nQ / E　镜头按 90° 旋转；滚轮　缩放视角。\n空格 / Enter　显示完整台词，再次按下推进。\nEsc　暂停 / 返回；R　战术回溯；Tab　切换敌方目标。", 17))
	var c2 := kit.card_box(v, UiKit.BRASS, 16, 10)
	c2.add_child(kit.label("战棋规则与提示", 18, UiKit.GOLD_BRIGHT))
	c2.add_child(kit.label("每个单位按 WT 独立行动。每次可移动一次、攻击或使用技能与道具一次。结束行动时默认朝向刚才的目标，方向键可微调。仅移动或仅行动将更快再次行动。\n高地和侧背攻击有优势；森林提升回避，水与雪影响移动和元素。说服芬恩需要靠近，降低其生命会提高成功率。\n倒地单位在自己的 3 次行动后撤退或永久阵亡，可用复苏药或神官技能救援。", 16, UiKit.MUTED))
	var c3 := kit.card_box(v, UiKit.BRASS, 16, 10)
	c3.add_child(kit.label("营地与存档：补充药品、学习职业技能、分配属性点、转职和编队。手动存档仅在地图 / 营地可用；每战开始前会自动保存。", 16))
	kit.button("明白了", app.close_modal, v, false, "primary")
	kit.focus_first(app.modal)

func show_credits() -> void:
	var v: VBoxContainer = kit.open_modal("制作人员与素材署名", 860)
	var c1 := kit.card_box(v, UiKit.GOLD, 16, 12)
	c1.add_child(kit.label("灰冠：余烬誓约", 22, UiKit.GOLD_BRIGHT))
	c1.add_child(kit.label("原创世界观、剧本、战斗系统、程序化像素美术与音乐。\n开发使用 AI 辅助设计与代码制作；游戏运行不调用 AI 服务。", 17))
	var c2 := kit.card_box(v, UiKit.BRASS, 16, 12)
	c2.add_child(kit.label("Godot Engine　—　Juan Linietsky、Ariel Manzur 与 Godot contributors　MIT\nBlender　—　Blender Foundation　GPL（制作工具，不随游戏分发）\nNoto Sans CJK SC　—　Google / Adobe / Noto contributors　SIL OFL 1.1\n像素图、纹理、场景模型、音乐、音效　—　本项目原创程序生成　CC0\nPillow / NumPy / fontTools　—　仅构建工具，完整署名见随包 CREDITS.md。", 16, UiKit.MUTED))
	var foot := kit.row(v)
	kit.button("完整引擎许可证", show_engine_licenses, foot)
	kit.button("返回", app.close_modal, foot, false, "primary")
	kit.focus_first(app.modal)

func show_engine_licenses() -> void:
	var v: VBoxContainer = kit.open_modal("Godot 与内置依赖的完整许可证", 920)
	var text := RichTextLabel.new()
	text.custom_minimum_size = Vector2(840, 440)
	text.text = Engine.get_license_text() + "\n\n"
	for entry: Dictionary in Engine.get_copyright_info():
		text.text += str(entry) + "\n\n"
	for key: String in Engine.get_license_info():
		text.text += key + "\n" + str(Engine.get_license_info()[key]) + "\n\n"
	v.add_child(text)
	kit.button("返回名单", show_credits, v, false, "primary")
	kit.focus_first(app.modal)

func show_ending() -> void:
	app.screen = "ending"
	kit.clear_ui()
	app.audio.music("victory")
	var v: VBoxContainer = kit.decorated_panel(app.ui, Rect2(0.20, 0.14, 0.60, 0.72), Vector4.ZERO, "panel", Vector4(36, 28, 36, 28), UiKit.GOLD)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	kit.crest(v, 56, UiKit.GOLD_BRIGHT)
	kit.heading(v, "余烬誓约 · 完", "有罪的秩序" if app.campaign.route == "order" else "不被赦免的自由", "王冠没有找到主人。人们却找回了说出名字的权利。")
	kit.rule(v, UiKit.GOLD, 12)
	var card := kit.card_box(v, UiKit.GOLD, 18, 14)
	card.add_child(kit.label("你走过了五场战役，见证了一个选择留下的全部回声。\n这不是所有人的胜利，但这份历史没有再被涂改。", 20, UiKit.PAPER))
	kit.spacer(v, 10)
	var acts := kit.row(v)
	kit.button("制作人员", show_credits, acts)
	kit.button("保存这段历史", func() -> void: show_saves(true), acts)
	kit.button("返回标题 · 开启另一条路线", app.show_title, acts, false, "primary")
	kit.focus_first()
