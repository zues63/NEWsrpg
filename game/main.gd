extends Node

const D = preload("res://game/data.gd")
const C = preload("res://game/core.gd")
const S = preload("res://game/save.gd")
const V = preload("res://game/view.gd")
const A = preload("res://game/audio.gd")
const HUD = preload("res://game/battle_hud_art.gd")
const INK := Color("111c2c")
const PAPER := Color("ede2c8")
const GOLD := Color("d4b079")
const MUTED := Color("8ca9a3")
const RED := Color("d5714d")
const FACING_NAMES: Array[String] = ["↑ 北", "→ 东", "↓ 南", "← 西"]
const DEFAULTS := {"brightness":1.0,"resolution":0,"fullscreen":false,"vsync":true,"bloom":true,"dof":true,"particles":true,"master":0.75,"music":0.65,"sfx":0.8,"text_speed":55.0,"auto_play":false,"animation_speed":1.0,"skip_read":false,"crt":0,"scanline":0.12,"curvature":0.025,"vignette":0.2,"aberration":0.0007,"mask_strength":0.08,"flicker":0.012,"noise":0.008}

var campaign: Dictionary = {}
var battle: Dictionary = {}
var settings: Dictionary = DEFAULTS.duplicate(true)
var stories: Dictionary = {}
var view: Node3D
var audio: Node
var ui: Control
var modal_root: Control
var modal: PanelContainer
var toast_label: Label
var theme: Theme
var crt: ShaderMaterial
var screen: String = "title"
var modal_return: Callable
var mode: String = "move"
var chosen_skill: String = "attack"
var target_id: String = ""
var hovered: Vector2i = Vector2i(-1,-1)
var ai_wait: float = 0.0
var action_lock: float = 0.0
var facing_target: Vector2i = Vector2i(-1, -1)
var facing_override: int = -1
var phase_scene_pending: bool = false
var scene_queue: Array = []
var dialogue_lines: Array = []
var dialogue_index: int = 0
var dialogue_scene: String = ""
var dialogue_done: Callable
var dialogue_text: RichTextLabel
var dialogue_elapsed: float = 0.0
var shown_chars: float = 0.0
var current_line: Dictionary = {}
var used_events: Dictionary = {}
var story_back_screen: String = ""
var camp_tab: String = "队伍"
var camp_selected: String = "shen"
var battle_panel: VBoxContainer
var forecast_box: VBoxContainer
var terrain_label: Label
var movement_cost_label: Label
var order_box: HBoxContainer
var roster_box: VBoxContainer
var command_box: HBoxContainer
var end_action_button: Button
var objective_label: Label
var inspected_unit_id: String = ""
var movement_options: Dictionary = {}
var pending_plan: Dictionary = {}
var queued_attack: Dictionary = {}
var ai_banner_label: Label
var ai_pending_turn: Dictionary = {}
var debug_game: bool = false
var auto_test: bool = false
var capture_root: String = "res://tests/screenshots"
var previous_focus: Control

func _ready() -> void:
	debug_game = OS.get_cmdline_user_args().has("--debug-game")
	auto_test = OS.get_cmdline_user_args().has("--autotest")
	if not OS.has_feature("editor"): capture_root="user://verification"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): capture_root=arg.trim_prefix("--capture-dir=")
	settings.merge(S.load_settings(), true)
	sanitize_settings()
	if auto_test:
		settings["fullscreen"] = false
	stories = JSON.parse_string(FileAccess.get_file_as_string("res://assets/story.json"))
	theme = make_theme()
	view = V.new()
	add_child(view)
	view.tile_clicked.connect(on_tile)
	view.tile_hovered.connect(on_hover)
	audio = A.new()
	add_child(audio)
	view.event_played.connect(play_event_sound)
	var canvas := CanvasLayer.new()
	canvas.layer = 5
	add_child(canvas)
	ui = Control.new()
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.theme = theme
	canvas.add_child(ui)
	modal_root = Control.new()
	modal_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	modal_root.theme = theme
	canvas.add_child(modal_root)
	toast_label = Label.new()
	toast_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	toast_label.position = Vector2(-350, 104)
	toast_label.size = Vector2(700,48)
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.add_theme_color_override("font_color", GOLD)
	toast_label.add_theme_stylebox_override("normal", box(Color(0.04,0.07,0.11,0.95), GOLD))
	toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_label.hide()
	canvas.add_child(toast_label)
	var fx := CanvasLayer.new()
	fx.layer = 100
	add_child(fx)
	var full := ColorRect.new()
	full.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	full.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crt = ShaderMaterial.new()
	crt.shader = load("res://shaders/crt.gdshader")
	full.material = crt
	fx.add_child(full)
	apply_settings()
	show_title()
	if auto_test:
		call_deferred("run_visual_test")

func sanitize_settings() -> void:
	for key: String in DEFAULTS:
		var expected: int=typeof(DEFAULTS[key])
		var actual: int=typeof(settings.get(key))
		if expected in [TYPE_INT,TYPE_FLOAT]:
			if actual not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(settings[key])): settings[key]=DEFAULTS[key]
		elif actual!=expected: settings[key]=DEFAULTS[key]
	settings.resolution=clampi(int(settings.resolution),0,2)
	settings.crt=clampi(int(settings.crt),0,3)
	settings.text_speed=clampf(float(settings.text_speed),10,180)
	settings.animation_speed=clampf(float(settings.animation_speed),0.5,3)
	settings.brightness=clampf(float(settings.brightness),0.65,1.5)
	for key: String in ["master","music","sfx","scanline","curvature","vignette","aberration","mask_strength","flicker","noise"]:
		settings[key]=clampf(float(settings[key]),0,1)

func box(color: Color, border: Color = Color.TRANSPARENT, width: int = 1) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = color
	b.border_color = border
	b.set_border_width_all(width)
	b.content_margin_left = 18
	b.content_margin_right = 18
	b.content_margin_top = 12
	b.content_margin_bottom = 12
	return b

func make_theme() -> Theme:
	var t := Theme.new()
	t.default_font = load("res://assets/fonts/grey-crown.otf")
	t.default_font_size = 18
	t.set_color("font_color", "Label", PAPER)
	t.set_color("default_color", "RichTextLabel", PAPER)
	t.set_color("font_color", "Button", PAPER)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", Color("66716f"))
	t.set_stylebox("normal", "Button", box(Color(0.07,0.11,0.17,0.93),Color("405052")))
	t.set_stylebox("hover", "Button", box(Color("28394b"), GOLD))
	t.set_stylebox("pressed", "Button", box(Color("37494e"), GOLD,2))
	t.set_stylebox("focus", "Button", box(Color(0,0,0,0), GOLD,2))
	t.set_stylebox("disabled", "Button", box(Color(0.05,0.07,0.10,0.8),Color("28343b")))
	t.set_stylebox("panel", "PanelContainer", box(Color(0.035,0.06,0.095,0.96),Color("687365")))
	t.set_constant("separation", "VBoxContainer", 10)
	t.set_constant("separation", "HBoxContainer", 12)
	t.set_constant("h_separation", "GridContainer", 12)
	t.set_constant("v_separation", "GridContainer", 10)
	return t

func label(text: String, size: int = 18, color: Color = PAPER) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

func button(text: String, fn: Callable, parent: Node, disabled: bool = false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = 42
	b.disabled = disabled
	b.pressed.connect(func() -> void:
		audio.sfx("confirm")
		fn.call())
	b.mouse_entered.connect(func() -> void: audio.sfx("cursor"))
	parent.add_child(b)
	return b

func clear_ui() -> void:
	for child: Node in ui.get_children():
		ui.remove_child(child)
		child.queue_free()
	battle_panel = null
	forecast_box = null
	terrain_label = null
	movement_cost_label = null
	order_box = null
	roster_box = null
	command_box = null
	end_action_button = null
	objective_label = null

func panel_at(parent: Control, anchor: Rect2, margins: Vector4 = Vector4(24,24,-24,-24)) -> VBoxContainer:
	var p := PanelContainer.new()
	p.anchor_left = anchor.position.x
	p.anchor_top = anchor.position.y
	p.anchor_right = anchor.end.x
	p.anchor_bottom = anchor.end.y
	p.offset_left = margins.x
	p.offset_top = margins.y
	p.offset_right = margins.z
	p.offset_bottom = margins.w
	parent.add_child(p)
	var v := VBoxContainer.new()
	p.add_child(v)
	return v

func heading(parent: Node, kicker: String, title: String, subtitle: String = "") -> void:
	parent.add_child(label(kicker, 15, GOLD))
	parent.add_child(label(title, 36))
	if not subtitle.is_empty():
		parent.add_child(label(subtitle, 17, MUTED))

func row(parent: Node) -> HBoxContainer:
	var r := HBoxContainer.new()
	parent.add_child(r)
	return r

func spacer(parent: Node, height: float = 12) -> void:
	var s := Control.new()
	s.custom_minimum_size.y = height
	parent.add_child(s)

func portrait(char_id: String, emotion: String = "normal", pixels: int = 96) -> TextureRect:
	var t := TextureRect.new()
	var path: String = "res://assets/portraits/%s-%s.png" % [char_id,emotion]
	if ResourceLoader.exists(path):
		t.texture = load(path)
	elif ResourceLoader.exists("res://assets/sprites/%s.png" % char_id):
		var atlas:=AtlasTexture.new()
		atlas.atlas=load("res://assets/sprites/%s.png" % char_id)
		atlas.region=Rect2(0,96,32,48)
		t.texture=atlas
	t.custom_minimum_size = Vector2(pixels,pixels)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var is_hd: bool = t.texture != null and not (t.texture is AtlasTexture) and t.texture.get_width() > 128
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if is_hd else CanvasItem.TEXTURE_FILTER_NEAREST
	return t

func standee_texture(char_id: String) -> Texture2D:
	var path: String = "res://assets/standees/%s.png" % char_id
	if not char_id.is_empty() and ResourceLoader.exists(path):
		return load(path)
	return null

func focus_first(parent: Node = ui) -> void:
	for n: Node in parent.find_children("*", "Button", true, false):
		if not n.disabled and n.is_visible_in_tree():
			call_deferred("safe_focus",n)
			return

func safe_focus(control: Control) -> void:
	if is_instance_valid(control) and control.is_inside_tree() and control.is_visible_in_tree():
		control.grab_focus()

func show_title() -> void:
	close_modal()
	screen = "title"
	clear_ui()
	campaign = {}
	var preview_campaign: Dictionary = C.new_campaign("normal")
	battle = C.create_battle(preview_campaign,0)
	view.set_battle(battle)
	view.focus_tile(6,6)
	audio.music("title")
	audio.weather("clear")
	audio.duck(false)
	var v: VBoxContainer = panel_at(ui,Rect2(0,0,0.37,1),Vector4(42,24,-12,-24))
	heading(v,"一部关于选择与代价的战棋史诗","灰　冠","余 烬 誓 约")
	spacer(v,8)
	v.add_child(label("王冠空了，粮仓也空了。\n而账本上的战争，才刚刚开始。",20,MUTED))
	spacer(v,8)
	button("启程　／　新游戏",show_new_game,v)
	button("继续旅程",continue_game,v,not has_save())
	button("读取存档",func() -> void: show_saves(false),v)
	button("设置",show_settings,v)
	button("操作说明",show_help,v)
	button("制作人员",show_credits,v)
	button("退出游戏",func() -> void: get_tree().quit(),v)
	spacer(v,10)
	v.add_child(label("原创故事 · 五场战役 · 两种结局\n键鼠操作　｜　原生 HD-2D",14,MUTED))
	focus_first()

func has_save() -> bool:
	for slot: String in ["auto","1","2","3"]:
		if not S.load_slot(slot).is_empty():
			return true
	return false

func continue_game() -> void:
	var order: Array=["1","2","3","auto"]
	var latest: Dictionary={}
	var latest_time: float=-1
	for slot: String in order:
		var saved: Dictionary=S.load_slot(slot)
		if not saved.is_empty():
			var timestamp: float=float(saved.get("saved_at",saved.get("timestamp",0)))
			if timestamp>=latest_time:
				latest=saved
				latest_time=timestamp
	if not latest.is_empty():
		load_campaign(latest)
		return
	toast("尚无可读取的存档")

func open_modal(title: String, width: int = 800) -> VBoxContainer:
	close_modal()
	previous_focus = get_viewport().gui_get_focus_owner()
	for control: Node in ui.find_children("*","Control",true,false):
		control.set_meta("previous_focus_mode",control.focus_mode)
		control.focus_mode=Control.FOCUS_NONE
	var shade := ColorRect.new()
	shade.color = Color(0.01,0.025,0.045,0.83)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal_root.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal_root.add_child(center)
	modal = PanelContainer.new()
	modal.custom_minimum_size = Vector2(width,0)
	center.add_child(modal)
	var v := VBoxContainer.new()
	modal.add_child(v)
	audio.sfx("menu")
	v.add_child(label(title,30,GOLD))
	var sep := HSeparator.new()
	v.add_child(sep)
	return v

func close_modal() -> void:
	if not is_instance_valid(modal_root):
		return
	if is_instance_valid(modal): audio.sfx("cancel")
	for child: Node in modal_root.get_children():
		modal_root.remove_child(child)
		child.queue_free()
	modal = null
	for control: Node in ui.find_children("*","Control",true,false):
		if control.has_meta("previous_focus_mode"):
			control.focus_mode=control.get_meta("previous_focus_mode")
			control.remove_meta("previous_focus_mode")
	if is_instance_valid(previous_focus) and previous_focus.is_inside_tree():
		previous_focus.grab_focus()

func show_new_game() -> void:
	var v: VBoxContainer = open_modal("选择旅途的重量",660)
	v.add_child(label("难度可以在游戏中调低。每种难度都包含完整剧情。\n主线关键人物计时后撤退；可选同伴芬恩在普通/困难会永久阵亡。",18,MUTED))
	button("简单　｜　敌军较弱 · 8次回溯 · 无永久阵亡",func() -> void: start_game("easy"),v)
	button("普通　｜　标准战术 · 3次回溯 · 非关键角色会阵亡",func() -> void: start_game("normal"),v)
	button("困难　｜　精锐敌军 · 1次回溯 · 更积极的进攻",func() -> void: start_game("hard"),v)
	button("返回",close_modal,v)
	focus_first(modal)

func start_game(difficulty: String) -> void:
	close_modal()
	campaign = C.new_campaign(difficulty)
	used_events = {}
	battle = C.create_battle(campaign,0)
	view.set_battle(battle)
	play_scenes(["prologue"],show_world)

func show_world() -> void:
	close_modal()
	screen = "world"
	campaign["phase"] = "world"
	clear_ui()
	audio.music("world")
	audio.weather("clear")
	audio.duck(false)
	var map: Control=load("res://game/world_map.gd").new()
	map.anchor_left=0.39
	map.anchor_top=0.07
	map.anchor_right=0.97
	map.anchor_bottom=0.72
	map.chapter=int(campaign.chapter)
	map.route=str(campaign.route)
	map.node_selected.connect(chapter_intro)
	ui.add_child(map)
	var v: VBoxContainer = panel_at(ui,Rect2(0,0,0.36,1))
	heading(v,"艾尔德兰王国 · 行军图","山河与灰烬","每一条粮道，都有人守着。")
	spacer(v,20)
	for i: int in D.LEVELS.size():
		var level: Dictionary = D.LEVELS[i]
		var mark: String = "已完成" if i < int(campaign.chapter) else ("当前战役" if i == int(campaign.chapter) else "尚未抵达")
		button("%s　%s\n%s" % ["ⅠⅡⅢⅣⅤ"[i],level.name,mark],func() -> void: chapter_intro(i),v,i!=int(campaign.chapter))
	spacer(v,12)
	button("进入营地",func() -> void: show_camp("队伍"),v)
	button("存档与读档",func() -> void: show_saves(true),v)
	button("暂停菜单",show_pause,v)
	var info: VBoxContainer = panel_at(ui,Rect2(0.67,0.69,0.33,0.31))
	info.add_child(label("军情与立场",23,GOLD))
	info.add_child(label("石庭议会守城征粮，芦湾同盟封锁水道。圣灯教廷调停战争，维萨联邦提供借贷。",18))
	info.add_child(label("路线：%s　　军资：%d" % [route_name(),int(campaign.gold)],18,MUTED))
	focus_first()

func route_name() -> String:
	return {"":"尚未抉择","order":"秩序 · 封闸","chaos":"自由 · 拒令"}.get(campaign.get("route",""),"尚未抉择")

func chapter_intro(index: int) -> void:
	clear_ui()
	screen = "chapter"
	var v: VBoxContainer = panel_at(ui,Rect2(0.24,0.22,0.52,0.56))
	var level: Dictionary = D.LEVELS[index]
	heading(v,"终章" if index==4 else "第%s章" % ["一","二","三","四"][index],level.name,level.subtitle)
	spacer(v,30)
	v.add_child(label(level.objective,22,MUTED))
	spacer(v,22)
	button("继续前行",func() -> void: begin_chapter(index),v)
	button("返回行军图",show_world,v)
	focus_first()

func stage_preview(index: int) -> Dictionary:
	var copy: Dictionary=campaign.duplicate(true)
	copy.chapter=index
	copy.phase="world"
	if index>=2 and str(copy.route).is_empty():
		C.choose_route(copy,"order")
	var preview: Dictionary=C.create_battle(copy,index)
	return preview

func begin_chapter(index: int) -> void:
	battle = stage_preview(index)
	view.set_battle(battle)
	var key: String = "pre%d" % (index+1)
	if index==3:
		key += str(campaign.route)
	var seq: Array = [key]
	if index==2 and str(campaign.route).is_empty():
		seq.append("choice")
		play_scenes(seq,show_choice)
	else:
		play_scenes(seq,show_deployment)

func show_choice() -> void:
	screen = "choice"
	clear_ui()
	var v: VBoxContainer = panel_at(ui,Rect2(0.18,0.21,0.64,0.58))
	heading(v,"第三章 · 无法两全","在水声淹没答案之前","选择将改变同伴、霜阶堡对阵的旧友，以及这场战争的结局。")
	spacer(v,18)
	button("执行封闸　｜　保住主城粮道，东村将被洪水吞没",func() -> void: select_route("order"),v)
	button("拒绝封闸　｜　救下东岸乡民，主城粮船将无法抵达",func() -> void: select_route("chaos"),v)
	v.add_child(label("这不是一道善恶题。两边等待的，都是活着的人。",18,MUTED))
	focus_first()

func select_route(route: String) -> void:
	campaign.phase="world"
	C.choose_route(campaign,route)
	battle = C.create_battle(campaign,2)
	view.set_battle(battle)
	play_scenes([route+"3"],show_deployment)

func show_deployment() -> void:
	campaign.flags["briefed_%d" % int(campaign.chapter)]=true
	show_camp("出战")

func start_battle() -> void:
	close_modal()
	if not auto_test and not campaign.flags.get("briefed_%d" % int(campaign.chapter),false):
		begin_chapter(int(campaign.chapter))
		return
	campaign["phase"] = "world"
	if not auto_test and not S.save_slot("auto",campaign):
		toast("战前自动存档失败，请检查存储空间")
	if campaign.is_empty() or int(campaign.chapter)>=5: return
	battle = C.create_battle(campaign,int(campaign.chapter))
	if battle.is_empty():
		toast("当前编队无法出战，请确认主角在队且路线已选择")
		show_camp("出战")
		return
	used_events = {}
	view.set_battle(battle)
	screen = "battle"
	action_lock = 0.0
	facing_target = Vector2i(-1, -1)
	facing_override = -1
	phase_scene_pending = false
	audio.music("boss" if int(campaign.chapter)==4 else "battle")
	audio.weather(str(battle.map.weather))
	audio.duck(false)
	mode = "move"
	chosen_skill = "attack"
	ai_wait = 0.7
	show_battle_ui()
	if int(campaign.chapter)==0:
		toast("点蓝格移动，点敌人查看攻击预测。结束行动时自动朝向上次目标，方向键可调整。",7.0)

func active() -> Dictionary:
	return C.active_unit(battle)

func unit_by_id(id: String) -> Dictionary:
	for u: Dictionary in battle.get("units",[]):
		if str(u.id)==id:
			return u
	return {}

func player_control() -> bool:
	var u: Dictionary = active()
	return screen=="battle" and not u.is_empty() and u.team=="player" and not is_instance_valid(modal) and action_lock<=0.0

func show_battle_ui() -> void:
	clear_ui()
	inspected_unit_id = ""
	hovered = Vector2i(-1,-1)
	var title: VBoxContainer = hud_frame(Rect2(0,0,0,0),Vector4(18,15,347,105),"shade")
	title.add_child(label(str(D.LEVELS[int(battle.level_index)].name),25,HUD.LIGHT))
	objective_label = label("",16,PAPER)
	title.add_child(objective_label)

	var order: VBoxContainer = hud_frame(Rect2(0.5,0,0,0),Vector4(-292,13,292,108),"shade")
	order_box = row(order)
	order_box.alignment = BoxContainer.ALIGNMENT_CENTER
	order_box.add_theme_constant_override("separation",7)

	var ai_banner_panel := PanelContainer.new()
	ai_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ai_banner_panel.add_theme_stylebox_override("panel", box(Color(0.22, 0.09, 0.08, 0.92), Color("e6896b"), 2))
	hud_place(ai_banner_panel, Rect2(0.5, 0, 0, 0), Vector4(-270, 114, 270, 156))
	ai_banner_label = label("", 20, Color("ffe8c2"))
	ai_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ai_banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ai_banner_panel.add_child(ai_banner_label)
	ai_banner_panel.hide()
	ai_pending_turn = {}

	var menus := HBoxContainer.new()
	hud_place(menus,Rect2(1,0,0,0),Vector4(-178,17,-18,66))
	hud_command("", "log", show_battle_log, menus, false, false, "战斗记录")
	hud_command("", "help", show_help, menus, false, false, "操作说明")
	hud_command("", "menu", show_pause, menus, false, false, "菜单与设置")

	var roster_scroll := ScrollContainer.new()
	roster_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	roster_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	roster_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	hud_place(roster_scroll,Rect2(0,0,0,1),Vector4(12,146,116,-145))
	roster_box = VBoxContainer.new()
	roster_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	roster_scroll.add_child(roster_box)
	battle_panel = hud_frame(Rect2(0,0,0,1),Vector4(124,145,420,-150))
	forecast_box = hud_frame(Rect2(1,0.23,0,0),Vector4(-286,0,-16,505 if debug_game else 385))

	var dock: VBoxContainer = hud_frame(Rect2(0.5,1,0,0),Vector4(-351,-126,351,-14),"dock")
	command_box = row(dock)
	command_box.alignment = BoxContainer.ALIGNMENT_CENTER
	command_box.add_theme_constant_override("separation",10)
	var end := HBoxContainer.new()
	hud_place(end,Rect2(1,1,0,0),Vector4(-219,-99,-18,-31))
	end_action_button = hud_command("结束行动","wait",end_player_turn,end,false,false,"默认朝向上次目标，方向键可调整")
	end_action_button.add_theme_font_size_override("font_size",18)
	end_action_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	refresh_battle()

func hud_place(control: Control, anchor: Rect2, offsets: Vector4) -> void:
	ui.add_child(control)
	control.anchor_left = anchor.position.x
	control.anchor_top = anchor.position.y
	control.anchor_right = anchor.end.x
	control.anchor_bottom = anchor.end.y
	control.offset_left = offsets.x
	control.offset_top = offsets.y
	control.offset_right = offsets.z
	control.offset_bottom = offsets.w

func hud_frame(anchor: Rect2, offsets: Vector4, kind: String = "panel") -> VBoxContainer:
	var panel := HUD.new(kind)
	hud_place(panel,anchor,offsets)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var inset := MarginContainer.new()
	panel.add_child(inset)
	inset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inset.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left","right","top","bottom"]:
		var margin: int = 16 if side in ["left","right"] else 12
		inset.add_theme_constant_override("margin_"+side,margin)
	var content := VBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation",8)
	inset.add_child(content)
	return content

func hud_rule(parent: Node) -> void:
	var rule := HUD.new("rule")
	rule.custom_minimum_size.y = 9
	parent.add_child(rule)

func hud_button(text: String, fn: Callable, parent: Node, disabled: bool = false, icon: String = "") -> Button:
	var b := button(text,fn,parent,disabled)
	b.add_theme_font_size_override("font_size",17)
	b.add_theme_color_override("font_color",HUD.LIGHT)
	b.add_theme_color_override("font_disabled_color",Color("948579"))
	for state: String in ["normal","hover","pressed","focus","disabled"]:
		var style := box(Color("241c17"),Color("69513b"))
		style.set_corner_radius_all(6)
		style.content_margin_top = 4
		style.content_margin_bottom = 4
		style.content_margin_left = 37 if not icon.is_empty() else 9
		style.content_margin_right = 9
		match state:
			"hover","pressed":
				style.bg_color = Color("493224")
				style.border_color = HUD.BRASS
			"focus":
				style.bg_color = Color.TRANSPARENT
				style.border_color = HUD.CYAN
			"disabled":
				style.bg_color = Color("1a1614")
				style.border_color = Color("43362e")
		b.add_theme_stylebox_override(state,style)
	if not icon.is_empty():
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var glyph := HUD.new(icon,HUD.SHADE.lightened(0.25) if disabled else HUD.BRASS)
		b.add_child(glyph)
		glyph.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
		glyph.offset_left = 9
		glyph.offset_right = 30
		glyph.offset_top = -10
		glyph.offset_bottom = 10
	return b

func hud_command(text: String, icon: String, fn: Callable, parent: Node, disabled: bool, selected: bool, hint: String = "") -> Button:
	var b := hud_button(text,fn,parent,disabled)
	var compact: bool = parent != command_box
	b.custom_minimum_size = Vector2(44,44) if compact else Vector2(100,81)
	b.tooltip_text = hint
	var tint: Color = HUD.CYAN if selected and not disabled else (Color("655347") if disabled else HUD.BRASS)
	var frame := HUD.new("round" if compact else "tile",tint)
	b.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.show_behind_parent = true
	b.add_theme_color_override("font_color",HUD.CYAN if selected and not disabled else HUD.LIGHT)
	for state: String in ["normal","hover","pressed","focus","disabled"]:
		var style: StyleBoxFlat = b.get_theme_stylebox(state).duplicate()
		style.bg_color = Color.TRANSPARENT
		if state in ["normal","disabled"]:
			style.border_color = Color.TRANSPARENT
		style.content_margin_top = 46 if not compact else 3
		b.add_theme_stylebox_override(state,style)
	var glyph := HUD.new(icon,HUD.SHADE.lightened(0.25) if disabled else HUD.LIGHT)
	b.add_child(glyph)
	glyph.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	if compact and not text.is_empty():
		b.add_theme_font_size_override("font_size",23)
		b.add_theme_constant_override("outline_size",3)
		b.add_theme_color_override("font_outline_color",Color("19120e"))
		for state: String in ["normal","hover","pressed","focus","disabled"]:
			var style: StyleBoxFlat = b.get_theme_stylebox(state)
			style.content_margin_left = 47
		glyph.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
		glyph.offset_left = 17
		glyph.offset_right = 43
		glyph.offset_top = -13
		glyph.offset_bottom = 13
	else:
		var radius: float = 12.0 if compact else 17.0
		glyph.offset_left = -radius
		glyph.offset_right = radius
		glyph.offset_top = 10
		glyph.offset_bottom = 10 + radius * 2
	return b

func clean_children(node: Node) -> void:
	for child: Node in node.get_children():
		node.remove_child(child)
		child.queue_free()

func refresh_battle() -> void:
	if screen!="battle" or not is_instance_valid(battle_panel):
		return
	for unit: Dictionary in battle.units:
		unit["max_hp"] = C.stats(unit).hp
	view.sync(battle)
	var u: Dictionary = active()
	objective_label.text = goal_text()
	refresh_battle_roster(u)
	if u.is_empty():
		return
	if inspected_unit_id==str(u.id) or unit_by_id(inspected_unit_id).get("removed",true):
		inspected_unit_id = ""
	refresh_unit_panel(u)
	refresh_commands(u)
	if u.team=="player":
		if is_instance_valid(ai_banner_label) and is_instance_valid(ai_banner_label.get_parent()):
			ai_banner_label.get_parent().hide()
		ai_pending_turn = {}
	view.select_unit(u)
	update_facing_preview(u)
	movement_options = C.reachable(battle,u) if u.team=="player" and mode=="move" and not u.moved else {}
	pending_plan = {}
	target_id = ""
	var range_cells: Dictionary = C.action_range(battle,u,chosen_skill) if u.team=="player" and mode=="action" else movement_options
	if u.team=="player" and mode=="action" and not u.moved and not u.acted:
		for candidate: Dictionary in battle.units:
			if candidate.get("removed", false) or str(candidate.id) == str(u.id):
				continue
			var key: String = "%d,%d" % [int(candidate.x), int(candidate.z)]
			if range_cells.has(key):
				continue
			var plan: Dictionary = C.best_attack_plan(battle, u, candidate, chosen_skill)
			if bool(plan.get("valid", false)):
				range_cells[key] = {"x": int(candidate.x), "z": int(candidate.z)}
	view.highlight(range_cells, mode=="action")
	target_id = ""
	show_idle_forecast(u)

func refresh_battle_roster(u: Dictionary) -> void:
	clean_children(order_box)
	clean_children(roster_box)
	var sorted: Array = battle.units.filter(func(unit: Dictionary) -> bool: return not unit.get("removed",false))
	sorted.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		return int(a.ready_at)<int(b.ready_at) if int(a.ready_at)!=int(b.ready_at) else str(a.id)<str(b.id))
	if not u.is_empty():
		sorted.erase(u)
		sorted.push_front(u)
	for i: int in mini(8,sorted.size()):
		var unit: Dictionary = sorted[i]
		var card := VBoxContainer.new()
		card.add_theme_constant_override("separation",2)
		order_box.add_child(card)
		var tint: Color = HUD.CYAN if i==0 and unit==u else (Color("be735a") if unit.team=="enemy" else HUD.BRASS)
		var tile := HUD.new("tile",tint)
		tile.custom_minimum_size = Vector2(58,52)
		tile.tooltip_text = "%s · %s" % [unit.name,D.CLASSES[unit.class_id].name]
		tile.mouse_filter = Control.MOUSE_FILTER_PASS
		card.add_child(tile)
		var face := hud_portrait(unit,0)
		tile.add_child(face)
		face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		face.offset_left = 3
		face.offset_right = -3
		face.offset_top = 3
		face.offset_bottom = -2
		var timing := label("WT %d" % maxi(0,int(unit.ready_at)-int(battle.time)),13,tint.lightened(0.2))
		timing.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card.add_child(timing)
	for ally: Dictionary in battle.units:
		if ally.team!="player" or ally.removed:
			continue
		var selected: bool = str(ally.id)==inspected_unit_id if not inspected_unit_id.is_empty() else ally==u
		var entry := hud_button("",inspect_battle_unit.bind(str(ally.id)),roster_box)
		entry.custom_minimum_size.y = 75
		entry.tooltip_text = "查看%s" % str(ally.name)
		var tile := HUD.new("tile",HUD.CYAN if selected else HUD.BRASS)
		entry.add_child(tile)
		tile.show_behind_parent = true
		tile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		entry.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
		var face := portrait(str(ally.char_id),"normal",0)
		entry.add_child(face)
		face.position = Vector2(1,5)
		face.size = Vector2(53,63)
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var info := label("%s\n%d/%d" % [ally.name,ally.hp,C.stats(ally).hp],14,HUD.LIGHT)
		entry.add_child(info)
		info.position = Vector2(53,13)
		info.size.x = 47
		info.autowrap_mode = TextServer.AUTOWRAP_OFF
		info.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if int(ally.hp)<=0:
			face.modulate = Color("958977")
			info.add_theme_color_override("font_color",RED)

func inspect_battle_unit(id: String) -> void:
	inspected_unit_id = "" if id==str(active().get("id","")) or id==inspected_unit_id else id
	refresh_battle_roster(active())
	refresh_unit_panel(active())

func hud_portrait(unit: Dictionary, pixels: int) -> TextureRect:
	var face := portrait(str(unit.char_id),"normal",pixels)
	if face.texture is AtlasTexture:
		var sprite: AtlasTexture = face.texture
		sprite.region = Rect2(3,100,24,24)
	return face

func refresh_unit_panel(current: Dictionary) -> void:
	clean_children(battle_panel)
	var u: Dictionary = current if inspected_unit_id.is_empty() else unit_by_id(inspected_unit_id)
	var st: Dictionary = C.stats(u)
	var cls: Dictionary = D.CLASSES[u.class_id]
	var head := row(battle_panel)
	head.add_theme_constant_override("separation",7)
	head.add_child(hud_portrait(u,106))
	var detail := VBoxContainer.new()
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.alignment = BoxContainer.ALIGNMENT_CENTER
	detail.add_theme_constant_override("separation",4)
	head.add_child(detail)
	detail.add_child(label(str(u.name),27,HUD.LIGHT))
	detail.add_child(label("Lv.%d  %s" % [u.level,cls.name],17))
	detail.add_child(label("%s · %s" % [element_name(u.element),alignment_name(u.alignment)],15,HUD.BRASS))
	hud_resource(battle_panel,"heart","%d/%d" % [u.hp,st.hp],u.hp,st.hp,Color("c86450"))
	hud_resource(battle_panel,"mana","%d/%d" % [u.mp,st.mp],u.mp,st.mp,Color("65b8d8"))
	hud_rule(battle_panel)
	battle_panel.add_child(label("防御 %d    移动 %d    跳跃 %d" % [st.defense,st.move,st.jump],17))
	hud_rule(battle_panel)
	battle_panel.add_child(label("职业特性",19,HUD.LIGHT))
	battle_panel.add_child(label(str(D.PASSIVE_NAMES.get(cls.passive,"")),16,HUD.BRASS))
	if int(u.hp)<=0:
		battle_panel.add_child(label("倒地 · 救援倒计时 %d" % int(u.down),16,RED))
	if not inspected_unit_id.is_empty():
		hud_button("返回行动单位",inspect_battle_unit.bind(inspected_unit_id),battle_panel)
	elif u.team=="player":
		hud_rule(battle_panel)
		hud_button("普通攻击",select_skill.bind("attack"),battle_panel,bool(u.acted),"attack")
		hud_button("职业技能",show_skills,battle_panel,bool(u.acted),"skill")
		hud_button("道具",show_items,battle_panel,bool(u.acted),"item")
		hud_button("说服／招募",select_skill.bind("persuade"),battle_panel,bool(u.acted),"help")
	else:
		battle_panel.add_child(label("敌方正在行动…" if u.team=="enemy" else "乡民正在撤离…",18,RED))
	hud_button("战术回溯 · %d" % int(battle.rewinds_left),show_rewind,battle_panel,int(battle.rewinds_left)<=0)

func hud_resource(parent: Node, icon: String, value: String, current: int, maximum: int, color: Color) -> void:
	var line := row(parent)
	line.add_theme_constant_override("separation",7)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	var glyph := HUD.new(icon,color.lightened(0.18))
	glyph.custom_minimum_size = Vector2(20,20)
	line.add_child(glyph)
	var count := label(value,16,color.lightened(0.5))
	count.custom_minimum_size.x = 65
	count.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	line.add_child(count)
	var bar := ProgressBar.new()
	bar.max_value = maximum
	bar.value = current
	bar.show_percentage = false
	bar.custom_minimum_size.y = 10
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var track := box(Color("141013"),Color("5b4635"))
	track.set_corner_radius_all(4)
	var fill := box(color.darkened(0.16),color.lightened(0.32))
	fill.set_corner_radius_all(4)
	for style: StyleBoxFlat in [track,fill]:
		style.content_margin_left = 0
		style.content_margin_right = 0
		style.content_margin_top = 0
		style.content_margin_bottom = 0
	bar.add_theme_stylebox_override("background",track)
	bar.add_theme_stylebox_override("fill",fill)
	line.add_child(bar)

func refresh_commands(u: Dictionary) -> void:
	clean_children(command_box)
	var mine: bool = u.team=="player"
	var acted: bool = not mine or bool(u.acted)
	hud_command("移动","move",choose_mode.bind("move"),command_box,not mine or bool(u.moved),mode=="move")
	hud_command("普通攻击","attack",select_skill.bind("attack"),command_box,acted,mode=="action" and chosen_skill=="attack")
	var learned: Array = D.CLASSES[u.class_id].skills.filter(func(id: String) -> bool: return int(u.skills.get(id,0))>0)
	for id: String in learned.slice(0,2):
		var skill: Dictionary = D.SKILLS[id]
		var icon: String = "bow" if skill.get("bow",false) else {"buff":"shield","magic":"magic","heal":"heart","revive":"heart","physical":"attack"}.get(skill.type,"skill")
		hud_command(str(skill.name),icon,select_skill.bind(id),command_box,acted or int(u.mp)<int(skill.mp),mode=="action" and chosen_skill==id,"法力 %d · 射程 %d" % [skill.mp,skill.range])
	if learned.size()<2:
		hud_command("职业技能","skill",show_skills,command_box,acted,false)
	hud_command("道具","item",show_items,command_box,acted,mode=="action" and chosen_skill in ["potion","revive_item"])
	hud_command("待机","wait",end_player_turn,command_box,not mine,false,"按当前预览朝向结束行动")
	end_action_button.disabled = not mine

func show_battle_log() -> void:
	var body := open_modal("战斗记录",660)
	var log := RichTextLabel.new()
	log.custom_minimum_size.y = 290
	log.scroll_following = true
	var lines: PackedStringArray = []
	for entry in battle.log:
		lines.append(format_log(entry))
	log.text = "\n".join(lines) if not lines.is_empty() else "暂无战斗记录。"
	body.add_child(log)
	button("返回",close_modal,body)
	focus_first(modal)

func show_idle_forecast(u: Dictionary) -> void:
	clean_children(forecast_box)
	view.trajectory({}, {}, false)
	terrain_label = null
	movement_cost_label = null
	forecast_box.add_child(label("行动预测",24,HUD.LIGHT))
	hud_rule(forecast_box)
	if u.team!="player":
		forecast_box.add_child(label("敌方行动" if u.team=="enemy" else "乡民撤离",21,PAPER))
	elif mode=="move":
		forecast_box.add_child(label("移动",21,PAPER))
		forecast_box.add_child(label("选择蓝色范围内的地格。",16,HUD.BRASS))
		hud_rule(forecast_box)
		forecast_box.add_child(label("移动上限    %d" % int(C.stats(u).move),17))
		movement_cost_label = label("",17)
		forecast_box.add_child(movement_cost_label)
	else:
		var skill: Dictionary = D.SKILLS[chosen_skill]
		forecast_box.add_child(label(str(skill.name),21,PAPER))
		forecast_box.add_child(label("选择目标后查看结果。",16,HUD.BRASS))
		hud_rule(forecast_box)
		var reach: int = maxi(int(skill.range),int(C.stats(u).range)) if chosen_skill=="attack" else int(skill.range)
		forecast_box.add_child(label("基础射程 %d    法力 %d" % [reach,skill.mp],17))
	hud_rule(forecast_box)
	terrain_label = label("",16,HUD.BRASS)
	forecast_box.add_child(terrain_label)
	on_hover(hovered.x,hovered.y)
	if debug_game:
		hud_button("调试：自动执行本行动",func() -> void: C.ai_turn(battle); after_action([]),forecast_box)
		hud_button("调试：本关胜利",func() -> void: battle.outcome="victory"; resolve_battle(),forecast_box)
		hud_button("调试：本关失败",func() -> void: battle.outcome="defeat"; resolve_battle(),forecast_box)

func format_log(entry) -> String:
	if not entry is Dictionary: return str(entry)
	var a: Dictionary=unit_by_id(str(entry.get("actor","")))
	var t: Dictionary=unit_by_id(str(entry.get("target","")))
	var actor: String=str(a.get("name","战场"))
	var target: String=str(t.get("name",""))
	var amount: int=int(entry.get("amount",0))
	match str(entry.get("type","")):
		"move": return actor+"移动到新的位置。"
		"attack": return actor+"向"+target+"发动攻击。"
		"cast": return actor+"施展技能。"
		"hit": return (target+"闪避了攻击。") if amount==0 else "%s受到%d点伤害。" % [target,amount]
		"critical": return actor+"打出了暴击。"
		"heal": return "%s恢复%d点生命。" % [target,amount]
		"down": return target+"倒地，救援计时开始。"
		"card": return actor+("打开物资箱，获得80金币。" if str(entry.get("element",""))=="gold" else "拾取了增益卡片。")
		"recruit": return target+ ("接受了说服，加入我方。" if amount>0 else "拒绝了说服。")
		"level": return "%s升至%d级。" % [actor,amount]
		"phase": return "奥雷利乌斯折断权杖并反转储灯阵。"
		"retreat": return target+"撤离了战场。"
		"death": return target+"永久阵亡。"
		"chest": return actor+"打开了物资箱。"
	return actor+"完成行动。"

func element_name(id: String) -> String:
	return {"none":"无","wind":"风","fire":"火","earth":"地","water":"水","light":"光","dark":"暗"}.get(id,id)

func alignment_name(id: String) -> String:
	return {"order":"秩序","neutral":"中立","chaos":"自由"}.get(id,id)

func goal_text() -> String:
	match int(battle.level_index):
		2: return "乡民撤离 %d / 2 · 击败收债队长" % int(battle.goal.get("rescued",0))
		3: return "城门占领 %d / 3 · 或击败赫伯特" % int(battle.goal.get("gate_count",0))
		4: return "击败奥雷利乌斯的两个阶段"
		_: return str(D.LEVELS[int(battle.level_index)].objective)

func choose_mode(new_mode: String) -> void:
	mode = new_mode
	refresh_battle()

func select_skill(id: String) -> void:
	close_modal()
	chosen_skill = id
	mode = "action"
	refresh_battle()

func on_hover(x: int,z: int) -> void:
	hovered = Vector2i(x,z)
	if screen!="battle" or not is_instance_valid(terrain_label):
		return
	var tile: Dictionary = C.tile(battle,x,z)
	var path: Dictionary = movement_options.get("%d,%d" % [x,z],{})
	if is_instance_valid(movement_cost_label):
		var cost: int = int(path.get("cost",0))
		movement_cost_label.text = "移动消耗    %d" % cost if cost>0 else ("该地格不可达" if not tile.is_empty() and path.is_empty() else "移动消耗    —")
		if bool(active().get("moved",false)):
			movement_cost_label.text = "本次行动已移动"
		view.preview_move(active(),path.get("path",[]))
	if tile.is_empty():
		terrain_label.text = "目标地形    —"
		return
	var terrain: Dictionary = D.TERRAINS[tile.type]
	var detail: String=""
	for u: Dictionary in battle.units:
		if int(u.x)==x and int(u.z)==z and not u.get("removed",false):
			detail="\n%s · HP %d/%d  MP %d" % [u.name,u.hp,C.stats(u).hp,u.mp]
			if int(u.hp)<=0:detail+=" 救援倒计时%d" % int(u.down)
			break
	terrain_label.text = "目标地形    %s · 高度 %d\n效果    %s%s" % [terrain.name,tile.h,terrain.effect,detail]

func on_tile(x: int,z: int) -> void:
	if not player_control():
		return
	var u: Dictionary = active()
	if mode=="move":
		var occupant: Dictionary=C.occupant(battle,x,z,str(u.id))
		if not occupant.is_empty() and occupant.team=="enemy":
			select_skill("attack")
			show_forecast(occupant)
			return
		var result: Dictionary = C.move_unit(battle,u,x,z)
		if result.ok:
			after_action(result.events)
		else:
			toast(str(result.reason))
		return
	var choices: Array=battle.units.filter(func(candidate: Dictionary) -> bool: return int(candidate.x)==x and int(candidate.z)==z and not candidate.get("removed",false))
	choices.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		var revive: bool=chosen_skill=="revive_item" or str(D.SKILLS.get(chosen_skill,{}).get("type",""))=="revive"
		return int(a.hp)<int(b.hp) if revive else int(a.hp)>int(b.hp))
	for target: Dictionary in choices:
		if target_id == str(target.id) and bool(pending_plan.get("valid", false)):
			execute_target()
			return
		show_forecast(target)
		return
	toast("请选中一个单位")

func show_forecast(target: Dictionary) -> void:
	var u: Dictionary = active()
	var plan: Dictionary = C.best_attack_plan(battle,u,target,chosen_skill)
	var p: Dictionary = plan.get("preview", C.preview(battle,u,target,chosen_skill))
	pending_plan = plan
	target_id = str(target.id)
	clean_children(forecast_box)
	terrain_label = null
	movement_cost_label = null
	var needs_move: bool = bool(plan.get("needs_move", false))
	view.preview_move(u, plan.get("path", []) if needs_move else [])
	forecast_box.add_child(label("移动并行动预测" if needs_move else "行动预测",24,HUD.LIGHT))
	hud_rule(forecast_box)
	var head := row(forecast_box)
	head.add_child(hud_portrait(target,62))
	var names := VBoxContainer.new()
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.add_theme_constant_override("separation",3)
	head.add_child(names)
	names.add_child(label(str(target.name),22))
	names.add_child(label(str(D.SKILLS[chosen_skill].name),17,HUD.BRASS))
	hud_rule(forecast_box)
	if bool(plan.get("valid", false)):
		if needs_move:
			var steps: int = maxi(1, (plan.get("path", []) as Array).size() - 1)
			forecast_box.add_child(label("自动移动 %d 格后攻击 · 再次点击目标执行" % steps,15,HUD.CYAN))
		else:
			forecast_box.add_child(label("再次点击目标或点下方确认执行",15,HUD.BRASS))
		forecast_box.add_child(label("成功率　%d%%" % int(p.hit),26,GOLD))
		if int(p.heal)>0:
			forecast_box.add_child(label("恢复生命　%d" % int(p.heal),22))
		elif D.SKILLS[chosen_skill].type in ["physical","magic"]:
			var damage := "预计伤害　%d" % int(p.damage)
			forecast_box.add_child(label(damage+" · 击倒" if p.kill else damage,22,RED if p.kill else PAPER))
		var detail := "消耗法力　%d" % int(D.SKILLS[chosen_skill].mp)
		if int(p.critical)>0:
			detail += "     暴击 %d%%" % int(p.critical)
		var metrics := label(detail,16,HUD.BRASS)
		metrics.tooltip_text = "预计伤害未计入暴击加成。" if int(p.critical)>0 else ""
		metrics.mouse_filter = Control.MOUSE_FILTER_PASS
		forecast_box.add_child(metrics)
		hud_button("确认移攻" if needs_move else "确认执行",execute_target,forecast_box)
	else:
		forecast_box.add_child(label(str(plan.get("reason", p.reason)),20,RED))
	hud_button("取消选择",refresh_battle,forecast_box)
	var origin: Dictionary = plan.get("move_to", u) if needs_move else u
	view.trajectory(origin,target,bool(plan.get("valid", false)))

func execute_target() -> void:
	if not player_control():
		return
	var target: Dictionary = unit_by_id(target_id)
	if target.is_empty():
		return
	var u: Dictionary = active()
	var aimed_cell := Vector2i(int(target.x), int(target.z))
	if bool(pending_plan.get("needs_move", false)) and not bool(u.get("moved", false)):
		var dest: Dictionary = pending_plan.get("move_to", {})
		var move_res: Dictionary = C.move_unit(battle, u, int(dest.get("x", u.x)), int(dest.get("z", u.z)))
		if not move_res.ok:
			toast(str(move_res.reason))
			return
		queued_attack = {"target_id": target_id, "skill_id": chosen_skill, "aimed_cell": aimed_cell}
		pending_plan = {}
		after_action(move_res.events)
		return
	var result: Dictionary = C.perform_action(battle,u,target,chosen_skill)
	if not result.ok:
		toast(str(result.reason))
		return
	pending_plan = {}
	facing_target = aimed_cell
	after_action(result.events)

func play_event_sound(event: Dictionary) -> void:
	var kind: String=str(event.get("type",""))
	var sound: String=""
	match kind:
		"move":
			var actor: Dictionary=unit_by_id(str(event.get("actor","")))
			if not actor.is_empty():
				var terrain: String=str(C.tile(battle,int(actor.x),int(actor.z)).type)
				sound="stepWater" if terrain in ["shallow","swamp"] else ("stepGrass" if terrain in ["grass","forest","snow"] else "stepStone")
		"attack":
			var actor: Dictionary=unit_by_id(str(event.get("actor","")))
			sound="arrow" if not actor.is_empty() and int(C.stats(actor).range)>1 else "sword"
		"cast":
			sound=str(event.get("element","light"))
			if sound=="none": sound="shield"
		"hit":
			if int(event.get("amount",0))==0: sound="dodge"
			else: audio.impact(float(event.get("damage_ratio",0.0)),bool(event.get("critical",false)),bool(event.get("lethal",false)))
		"heal": sound="heal"
		"down":
			if not event.get("paired_hit",false): sound="down"
		"card": sound="coin" if str(event.get("element",""))=="gold" else "card"
		"recruit": sound="persuadeOk" if int(event.get("amount",0))>0 else "persuadeNo"
		"level": sound="level"
		"dodge": sound="dodge"
		"revive": sound="revive"
		"shield": sound="shield"
		"phase": sound="bell"
		"persuade_fail": sound="persuadeNo"
	if not sound.is_empty(): audio.sfx(sound)

func show_ai_banner(text: String) -> void:
	if not is_instance_valid(ai_banner_label):
		return
	var panel: Control = ai_banner_label.get_parent() as Control
	if text.is_empty():
		if panel != null:
			panel.hide()
		return
	ai_banner_label.text = text
	if panel != null:
		panel.show()

func summarize_ai_events(actor: Dictionary, events: Array) -> Dictionary:
	var actor_name: String = str(actor.get("name", "敌方"))
	var moved: bool = false
	var move_path: Array = []
	var action_verb: String = ""
	var target_unit: Dictionary = {}
	var total_dmg: int = 0
	var total_heal: int = 0
	var dodged: bool = false
	for raw: Variant in events:
		if not (raw is Dictionary):
			continue
		var ev: Dictionary = raw
		var t: String = str(ev.get("type", ""))
		if t == "move" and str(ev.get("actor", "")) == str(actor.get("id", "")):
			moved = true
			move_path = ev.get("path", [])
		elif t == "attack":
			action_verb = "攻击"
			target_unit = unit_by_id(str(ev.get("target", "")))
		elif t == "cast":
			action_verb = "施法"
			target_unit = unit_by_id(str(ev.get("target", "")))
		elif t == "hit":
			if target_unit.is_empty():
				target_unit = unit_by_id(str(ev.get("target", "")))
			var amt: int = int(ev.get("amount", 0))
			if amt <= 0:
				dodged = true
			else:
				total_dmg += amt
		elif t == "heal":
			action_verb = "治疗"
			target_unit = unit_by_id(str(ev.get("target", "")))
			total_heal += int(ev.get("amount", 0))
	var summary: String = actor_name
	if not action_verb.is_empty() and not target_unit.is_empty():
		var tname: String = str(target_unit.get("name", "目标"))
		summary = "%s %s%s %s" % [actor_name, "移动并" if moved else "", action_verb, tname]
		if total_dmg > 0:
			summary += "（伤害 %d）" % total_dmg
		elif dodged:
			summary += "（闪避）"
		elif total_heal > 0:
			summary += "（恢复 %d）" % total_heal
	elif moved:
		summary = "%s 移动推进并待机" % actor_name
	else:
		summary = "%s 原地待机" % actor_name
	return {"text": summary, "path": move_path, "target": target_unit}

func after_action(events: Array) -> void:
	action_lock = view.effect(events)
	refresh_battle()
	for event: Dictionary in events:
		if event.get("type","")=="recruit" and int(event.get("amount",0))>0:
			campaign.flags["recruited"] = true
			used_events["event3"] = true
			play_scenes(["event3"],func() -> void: screen="battle"; show_battle_ui())
			return
		if event.get("type","")=="phase" and not used_events.has("event5"):
			phase_scene_pending = true
			return
	if action_lock<=0.0:
		if trigger_battle_event(): return
		if not str(C.outcome(battle)).is_empty(): resolve_battle()

func start_pending_phase_scene() -> bool:
	if not phase_scene_pending:
		return false
	phase_scene_pending = false
	used_events["event5"] = true
	play_scenes(["event5"],func() -> void: screen="battle"; show_battle_ui())
	return true

func trigger_battle_event() -> bool:
	var index: int=int(battle.get("level_index",0))
	if index not in [0,1,3]: return false
	var base: String="event%d" % (index+1)
	var key: String=base+str(campaign.route) if index==3 else base
	if bool(battle.flags.get(base,false)) and not used_events.has(key):
		used_events[key]=true
		play_scenes([key],func() -> void:
			if index==3: C.apply_fort_promotion(battle)
			screen="battle"
			show_battle_ui())
		return true
	return false

func show_skills() -> void:
	var v: VBoxContainer = open_modal("职业技能",670)
	var u: Dictionary = active()
	for id: String in D.CLASSES[u.class_id].skills:
		var skill: Dictionary = D.SKILLS[id]
		var rank: int = int(u.skills.get(id,0))
		button("%s　Lv.%d　MP %d　射程%d" % [skill.name,rank,skill.mp,skill.range],func() -> void: select_skill(id),v,rank<=0 or int(u.mp)<int(skill.mp))
	v.add_child(label("灰色技能需要在营地学习，或当前法力不足。",16,MUTED))
	button("返回",close_modal,v)
	focus_first(modal)

func show_items() -> void:
	var v: VBoxContainer = open_modal("行囊",560)
	for id: String in ["potion","revive_item"]:
		var count: int = int(battle.get("inventory",{}).get(id,0))
		button("%s　×%d" % ["治疗药" if id=="potion" else "复苏药",count],func() -> void: select_skill(id),v,count<=0)
	button("返回",close_modal,v)
	focus_first(modal)

func end_facing(u: Dictionary) -> int:
	if facing_override >= 0:
		return facing_override
	if facing_target.x >= 0 and facing_target != Vector2i(int(u.x), int(u.z)):
		return C._facing_toward(u, {"x": facing_target.x, "z": facing_target.y})
	return int(u.facing)

func update_facing_preview(u: Dictionary) -> void:
	if u.team != "player":
		end_action_button.text = "结束行动"
		view.preview_facing(-1)
		return
	var direction: int = end_facing(u)
	var marker: String = FACING_NAMES[direction]
	end_action_button.text = "结束行动  " + marker
	view.preview_facing(direction)

func end_player_turn() -> void:
	if not player_control():
		return
	var ended: Dictionary = C.end_turn(battle,end_facing(active()))
	if not ended.ok:
		return
	facing_target = Vector2i(-1, -1)
	facing_override = -1
	mode="move"
	ai_wait=0.55
	after_action(ended.get("events",[]))

func show_rewind() -> void:
	if action_lock>0.0:
		return
	var v: VBoxContainer = open_modal("战术回溯",650)
	v.add_child(label("还原行动前的战场与随机状态；已经使用的回溯次数不会返还。",18,MUTED))
	for i: int in mini(8,battle.history.size()):
		button("回到 %d 次己方行动之前" % (i+1),func() -> void:
			var result = C.rewind(battle,i+1)
			facing_target = Vector2i(-1, -1)
			facing_override = -1
			phase_scene_pending = false
			campaign.flags["recruited"]=bool(battle.flags.get("recruited_ruan",campaign.flags.get("recruited",false))) if int(battle.level_index)!=2 else bool(battle.flags.get("recruited_ruan",false))
			used_events={}
			for event_key: String in battle.flags:
				if event_key.begins_with("event") and battle.flags[event_key]:
					used_events[event_key+str(campaign.route) if event_key=="event4" else event_key]=true
			C.apply_fort_promotion(battle)
			close_modal()
			view.sync(battle)
			mode="move"
			ai_wait=0.7
			refresh_battle()
			toast(str(result.get("reason","战场已经回溯")) if result is Dictionary else "战场已经回溯"),v,int(battle.rewinds_left)<=0)
	button("取消",close_modal,v)
	focus_first(modal)

func resolve_battle() -> void:
	var result: String = str(battle.get("outcome",""))
	if result.is_empty():
		result = str(C.outcome(battle))
	if result.is_empty():
		return
	screen = "result"
	clear_ui()
	audio.music(result)
	audio.sfx(result)
	var v: VBoxContainer = panel_at(ui,Rect2(0.28,0.22,0.44,0.56))
	if result=="victory":
		heading(v,"战役结束","胜利并非终点","让活下来的人，把名字写回名册。")
		v.add_child(label("完成目标："+str(D.LEVELS[int(battle.level_index)].objective),21))
		button("清点队伍 · 继续剧情",finish_victory,v)
	else:
		heading(v,"战役结束","灯火暂熄","这段历史，仍然可以重写。")
		v.add_child(label("队伍失去战斗力，或未能保住撤离目标。",21))
		button("重新挑战本关",start_battle,v)
		button("读取战前自动存档",func() -> void: load_campaign(S.load_slot("auto")),v)
		button("返回标题",show_title,v)
	focus_first()

func finish_victory() -> void:
	var index: int = int(battle.level_index)
	C.finish_battle(campaign,battle)
	var scene_id: String = "post%d" % (index+1)
	if index==2:
		scene_id += str(campaign.route)
	if index==4:
		play_scenes([scene_id,"ending"+str(campaign.route).capitalize()],show_ending)
	else:
		play_scenes([scene_id],func() -> void: show_camp("队伍"))

func play_scenes(ids: Array, done: Callable) -> void:
	close_modal()
	scene_queue = ids.duplicate()
	dialogue_done = done
	screen = "dialogue"
	audio.duck(true)
	next_scene()

func next_scene() -> void:
	if scene_queue.is_empty():
		audio.duck(false)
		if view.has_method("end_cinematic"): view.end_cinematic()
		dialogue_done.call()
		return
	dialogue_scene = str(scene_queue.pop_front())
	var recruit: Dictionary = C.roster_unit(campaign,"ruan")
	var recruited: bool = bool(campaign.get("flags",{}).get("recruited",false)) and not recruit.get("dead",false)
	if dialogue_scene=="event3" and not recruited:
		next_scene()
		return
	var scene: Dictionary = stories[dialogue_scene]
	view.begin_story_scene(dialogue_scene)
	dialogue_lines = []
	for line: Dictionary in scene.lines:
		var cond: String = str(line.get("condition","always"))
		if cond=="recruited" and not recruited:
			continue
		if cond=="not_recruited" and recruited:
			continue
		if dialogue_scene=="event3" and line.speaker_id=="captain":
			var captain: Dictionary=unit_by_id(str(battle.goal.get("boss_id","")))
			if captain.is_empty() or int(captain.hp)<=0: continue
		dialogue_lines.append(line)
	dialogue_index = 0
	audio.music("tension" if dialogue_scene.contains("event") or dialogue_scene=="choice" or dialogue_scene.begins_with("ending") else "story")
	show_line()

func show_line() -> void:
	if dialogue_index>=dialogue_lines.size():
		next_scene()
		return
	clear_ui()
	current_line = dialogue_lines[dialogue_index]
	var was_read: bool = campaign.read.has(current_line.id)
	if settings.skip_read and was_read:
		dialogue_index+=1
		show_line()
		return
	if not was_read:
		campaign.read.append(current_line.id)
	campaign.log.append({"speaker":current_line.speaker,"text":current_line.text})
	if campaign.log.size()>600:
		campaign.log.pop_front()
	var emotion: String = current_line.emotion
	var speaker_id: String = current_line.speaker_id
	var portrait_id: String = current_line.portrait_id
	if speaker_id!="narrator":
		view.cinematic(speaker_id,emotion,dialogue_index,not dialogue_scene.begins_with("event"))
	var top: VBoxContainer = panel_at(ui,Rect2(0,0,0.43,0),Vector4(24,20,-20,90))
	top.add_child(label(str(stories[dialogue_scene].location),17,GOLD))
	var standee_tex: Texture2D = standee_texture(portrait_id)
	if standee_tex != null:
		var figure := TextureRect.new()
		figure.texture = standee_tex
		figure.mouse_filter = Control.MOUSE_FILTER_IGNORE
		figure.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		figure.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		figure.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		figure.anchor_left = 0.03
		figure.anchor_top = 0.14
		figure.anchor_right = 0.31
		figure.anchor_bottom = 0.70
		if emotion == "angry":
			figure.modulate = Color(1.06, 0.94, 0.90, 1.0)
		elif emotion == "sad":
			figure.modulate = Color(0.84, 0.90, 1.0, 1.0)
		ui.add_child(figure)
	var v: VBoxContainer = panel_at(ui,Rect2(0.06,0.67,0.88,0.30),Vector4(0,0,0,0))
	var r: HBoxContainer = row(v)
	r.add_theme_constant_override("separation",18)
	if not portrait_id.is_empty() and standee_tex == null:
		r.add_child(portrait(portrait_id,emotion,136))
	var text_col := VBoxContainer.new()
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_child(text_col)
	text_col.add_child(label(str(current_line.speaker),25,GOLD))
	dialogue_text = RichTextLabel.new()
	dialogue_text.text = str(current_line.text)
	dialogue_text.custom_minimum_size.y = 112
	dialogue_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dialogue_text.add_theme_font_size_override("normal_font_size",24)
	dialogue_text.add_theme_constant_override("line_separation",9)
	dialogue_text.visible_characters = 0
	dialogue_text.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			advance_dialogue())
	text_col.add_child(dialogue_text)
	var controls: HBoxContainer = row(v)
	button("记录",show_history,controls)
	button("自动："+("开" if settings.auto_play else "关"),func() -> void:
		settings.auto_play=not settings.auto_play
		persist_settings()
		show_line_controls(),controls)
	button("继续　[空格]",advance_dialogue,controls)
	var info: Label = label("%d / %d　·　%s" % [dialogue_index+1,dialogue_lines.size(),"已读" if was_read else "初次阅读"],14,MUTED)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	controls.add_child(info)
	dialogue_elapsed=0.0
	shown_chars=0.0
	audio.sfx("page")

func show_line_controls() -> void:
	toast("自动播放已"+("开启" if settings.auto_play else "关闭"))

func advance_dialogue() -> void:
	if screen!="dialogue" or is_instance_valid(modal):
		return
	if dialogue_text.visible_characters>=0 and dialogue_text.visible_characters<str(current_line.text).length():
		dialogue_text.visible_characters=-1
		shown_chars=float(str(current_line.text).length())
		return
	dialogue_index+=1
	show_line()

func show_history() -> void:
	var v: VBoxContainer = open_modal("对话记录",1000)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size.y = 510
	v.add_child(sc)
	var lines := VBoxContainer.new()
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(lines)
	for line: Dictionary in campaign.get("log",[]).slice(maxi(0,campaign.get("log",[]).size()-40)):
		lines.add_child(label(str(line.speaker),19,GOLD))
		lines.add_child(label(str(line.text),18))
	button("返回",close_modal,v)
	focus_first(modal)

func show_camp(tab: String = "队伍") -> void:
	if not campaign.is_empty() and int(campaign.chapter)>=5 and tab=="出战": return
	close_modal()
	screen="camp"
	campaign["phase"]="camp"
	camp_tab=tab
	clear_ui()
	audio.music("story")
	audio.weather("clear")
	audio.duck(false)
	var all: VBoxContainer = panel_at(ui,Rect2(0.035,0.035,0.93,0.93),Vector4(0,0,0,0))
	var header: HBoxContainer = row(all)
	var h: Label = label("野营　／　未熄的火",32,GOLD)
	h.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	header.add_child(h)
	header.add_child(label("军资 %d　｜　%s" % [int(campaign.gold),route_name()],18,MUTED))
	var tabs: HBoxContainer = row(all)
	for title: String in ["队伍","装备","成长","技能","转职","商店","人物志","出战"]:
		button(title,func() -> void: show_camp(title),tabs,title==tab)
	var body: HBoxContainer = row(all)
	body.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var left := VBoxContainer.new()
	left.custom_minimum_size.x=245
	body.add_child(left)
	for u: Dictionary in campaign.roster:
		if u.get("removed",false) or u.get("departed",false) or u.get("dead",false):
			continue
		button("%s　Lv.%d\n%s" % [u.name,u.level,D.CLASSES[u.class_id].name],func() -> void: camp_selected=str(u.id); show_camp(camp_tab),left,str(u.id)==camp_selected)
	var sc := ScrollContainer.new()
	sc.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical=Control.SIZE_EXPAND_FILL
	body.add_child(sc)
	var content := VBoxContainer.new()
	content.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	sc.add_child(content)
	var u: Dictionary = camp_unit()
	if not u.is_empty():
		fill_camp(content,u,tab)
	var footer: HBoxContainer = row(all)
	button("存档／读档",func() -> void: show_saves(true),footer)
	button("设置",show_settings,footer)
	button("返回行军图",show_world,footer)
	button("确认编队 · 出战" if tab=="出战" else "前往下一地点",start_battle if tab=="出战" else show_world,footer,int(campaign.chapter)>=5)
	focus_first()

func camp_unit() -> Dictionary:
	for u: Dictionary in campaign.roster:
		if str(u.id)==camp_selected and not u.get("departed",false) and not u.get("dead",false):
			return u
	if not campaign.roster.is_empty():
		camp_selected=str(campaign.roster[0].id)
		return campaign.roster[0]
	return {}

func fill_camp(v: VBoxContainer,u: Dictionary,tab: String) -> void:
	var st: Dictionary=C.stats(u)
	var top: HBoxContainer=row(v)
	top.add_child(portrait(str(u.char_id),"normal",100))
	var intro:=VBoxContainer.new()
	intro.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	top.add_child(intro)
	intro.add_child(label(str(u.name)+"　·　"+str(D.CLASSES[u.class_id].name),27,GOLD))
	intro.add_child(label("等级%d　经验%d　%s / %s" % [u.level,u.xp,element_name(u.element),alignment_name(u.alignment)],18,MUTED))
	match tab:
		"队伍":
			v.add_child(label(str(D.CHARACTERS.get(u.char_id,{}).get("bio","旅途中的同行者。")),21))
			v.add_child(label("生命 %d　法力 %d　移动 %d　跳跃 %d\n攻击 %d　防御 %d　负重 %d" % [st.hp,st.mp,st.move,st.jump,st.power,st.defense,st.weight],21))
			v.add_child(label("职业被动："+str(D.PASSIVE_NAMES.get(D.CLASSES[u.class_id].passive,"")),18,MUTED))
		"出战":
			v.add_child(label("每战最多6人（前两战受剧情队伍限制）。主角必须出战。",20))
			for member: Dictionary in campaign.roster:
				if member.get("departed",false) or member.get("dead",false): continue
				var selected: bool=campaign.deployed.has(member.id)
				button(("◆ " if selected else "◇ ")+str(member.name),func() -> void:
					if str(member.id)=="shen": toast("艾伦必须出战"); return
					report_result(C.set_deployed(campaign,str(member.id),not campaign.deployed.has(member.id)))
					show_camp("出战"),v,bool(member.get("removed",false)))
		"成长":
			v.add_child(label("待分配属性点：%d" % int(u.points),22))
			for key: String in ["str","vit","int","spi","dex","agi"]:
				var names: Dictionary={"str":"力量","vit":"体质","int":"智力","spi":"精神","dex":"灵巧","agi":"敏捷"}
				button("%s　%d　＋" % [names[key],st[key]],func() -> void: C.allocate(campaign,u.id,key); show_camp("成长"),v,int(u.points)<=0)
			var rr: HBoxContainer=row(v)
			button("推荐加点",func() -> void:
				var key: String="int" if u.class_id=="mage" else ("spi" if u.class_id=="cleric" else ("dex" if u.class_id in ["archer","rogue","star"] else "str"))
				while int(u.points)>0: C.allocate(campaign,u.id,key)
				show_camp("成长"),rr,int(u.points)<=0)
			button("重置加点 · 120金",func() -> void: report_result(C.reset_points(campaign,u.id)); show_camp("成长"),rr)
		"技能":
			v.add_child(label("技能点：%d　／　每个技能可强化至3级" % int(u.sp),21))
			for id: String in D.CLASSES[u.class_id].skills:
				var sk: Dictionary=D.SKILLS[id]
				button("%s　Lv.%d　MP%d　射程%d　学习/强化" % [sk.name,int(u.skills.get(id,0)),sk.mp,sk.range],func() -> void: report_result(C.learn_skill(campaign,u.id,id)); show_camp("技能"),v)
			button("重置技能 · 120金",func() -> void: report_result(C.reset_skills(campaign,u.id)); show_camp("技能"),v)
		"转职":
			v.add_child(label("转职80金币。誓卫：Lv4、体质16、秩序；逐星者：Lv4、灵巧16、非秩序。",18,MUTED))
			for id: String in D.CLASSES:
				var cls: Dictionary=D.CLASSES[id]
				button("%s　移动%d / 跳跃%d　｜　%s" % [cls.name,cls.move,cls.jump,D.PASSIVE_NAMES.get(cls.passive,"")],func() -> void: report_result(C.change_class(campaign,u.id,id)); show_camp("转职"),v,id==u.class_id)
		"装备":
			for slot: String in ["weapon","armor","accessory"]:
				var item_id: String=str(u.equipment.get(slot,""))
				v.add_child(label({"weapon":"武器","armor":"防具","accessory":"饰品"}[slot]+"："+str(D.ITEMS.get(item_id,{"name":"未装备"}).name),20,GOLD))
			for id: String in campaign.inventory:
				var item: Dictionary=D.ITEMS.get(id,{})
				if item.is_empty() or int(campaign.inventory[id])<=0 or str(item.get("slot","")) not in ["weapon","armor","accessory"]: continue
				button("装备 %s　×%d　负重%d" % [item.name,campaign.inventory[id],item.weight],func() -> void: report_result(C.equip_item(campaign,u.id,id)); show_camp("装备"),v)
		"商店":
			v.add_child(label("随着章节推进，军需官将带来更好的装备。",19,MUTED))
			for id: String in D.ITEMS:
				var item: Dictionary=D.ITEMS[id]
				if int(item.get("tier",1))>mini(3,1+int(campaign.chapter)/2): continue
				button("%s　%d金　（持有%d）" % [item.name,item.price,int(campaign.inventory.get(id,0))],func() -> void: report_result(C.buy(campaign,id)); show_camp("商店"),v,int(campaign.gold)<int(item.price))
		"人物志":
			var person: Dictionary = D.CHARACTERS.get(u.char_id,{})
			if not person.is_empty():
				var full_name: String = person.full_name if u.char_id!="shen" or int(campaign.chapter)>=2 else person.name
				v.add_child(label(full_name,24,GOLD))
			v.add_child(label("王国编年史",24,GOLD))
			v.add_child(label("灰冠历七十三年：国王病逝，继承人未定。石庭议会以军粮维系城市，芦湾同盟以封锁争取自治，圣灯教廷以救济收拢债务。海峡对岸的维萨联邦，把贷款当作介入内战的门票。",21))
			if int(campaign.chapter)>=2: v.add_child(label("断碑峡之证：税所回执、粮册夹页和收容名录证实，艾伦是前王室监察官埃德蒙·阿什福德的儿子。托马斯·贝克将他抚养成人。",20))
			if not str(campaign.route).is_empty(): v.add_child(label("芦湾之决："+route_name()+"。一位旧友离开，一位新的同行者加入。没有人能以救下的生命抵销另一边的损失。",20))
			if int(campaign.chapter)>=4: v.add_child(label("霜阶堡之证：保税库的誓印与仓门魔纹共用编号。重复抵押的粮食仍在供养奥雷利乌斯掌控的神殿灯阵。",20))
			var ruan: Dictionary=C.roster_unit(campaign,"ruan")
			var recruitment_text: String="芬恩已在战役中阵亡。" if ruan.get("dead",false) else ("芬恩已自愿解甲，加入队伍。" if campaign.flags.get("recruited",false) else "尚未取得芬恩的信任。")
			v.add_child(label("招募记录："+recruitment_text,20,MUTED))
			var villagers: Variant = campaign.flags.get("villagers",{})
			if villagers is Dictionary:
				for i: int in range(D.VILLAGER_NAMES.size()):
					var status: String = {"evacuated":"已撤离","dead":"阵亡","unrescued":"未撤离"}.get(villagers.get("civilian_%d" % i,""),"")
					if not status.is_empty():
						v.add_child(label("%s · %s" % [D.VILLAGER_NAMES[i],status],18,MUTED))

func report_result(result) -> void:
	if result is Dictionary:
		var reason: String=str(result.get("reason",""))
		toast(reason if not reason.is_empty() else ("完成" if result.get("ok",false) else "条件不足"))
	elif result is bool:
		toast("完成" if result else "条件不足")

func show_saves(can_save: bool) -> void:
	var v: VBoxContainer=open_modal("旅途档案",850)
	v.add_child(label("三个手动存档位，另有独立战前自动档。存档保存在本机用户目录。",18,MUTED))
	for slot: String in ["1","2","3","auto"]:
		var saved: Dictionary=S.load_slot(slot)
		var r: HBoxContainer=row(v)
		var text: String=("战前自动" if slot=="auto" else "手动档 "+slot)
		text += "　空" if saved.is_empty() else "　第%d战 · %s" % [mini(5,int(saved.chapter)+1),str({"order":"秩序","chaos":"自由","":"未抉择"}.get(saved.get("route",""),"未抉择"))]
		var l: Label=label(text,19)
		l.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		r.add_child(l)
		if slot!="auto":
			button("保存",func() -> void:
				var vv: VBoxContainer=open_modal("覆盖存档？",580)
				vv.add_child(label("将当前旅途写入手动档%s。原存档保留一份备份。" % slot,19))
				button("确认保存",func() -> void: toast("存档成功" if S.save_slot(slot,campaign) else "存档失败"); show_saves(can_save),vv)
				button("取消",func() -> void: show_saves(can_save),vv),r,not can_save)
		button("读取",func() -> void: load_campaign(S.load_slot(slot)),r,saved.is_empty())
	button("打开存档文件夹",func() -> void: OS.shell_open(OS.get_user_data_dir()),v)
	button("返回",close_modal,v)
	focus_first(modal)

func load_campaign(saved: Dictionary) -> void:
	if saved.is_empty():
		toast("存档不存在或已损坏")
		return
	var restored: bool=S.used_backup
	var load_notice: String=S.last_error
	campaign=saved
	for member: Dictionary in campaign.roster:
		var person: Dictionary = D.CHARACTERS.get(member.char_id,{})
		if not person.is_empty():
			member.name = person.name
	close_modal()
	if restored: toast("主档损坏，已读取备份。"+load_notice,6.0)
	if int(campaign.chapter)>=5:
		show_ending()
		return
	battle=stage_preview(int(campaign.chapter))
	view.set_battle(battle)
	show_world()

func show_pause() -> void:
	var v: VBoxContainer=open_modal("旅途暂歇",540)
	button("继续",close_modal,v)
	button("设置",show_settings,v)
	button("存档与读档",func() -> void: show_saves(screen in ["world","camp"]),v)
	button("对话记录",show_history,v,campaign.is_empty())
	button("操作说明",show_help,v)
	button("返回标题",func() -> void:
		var vv: VBoxContainer=open_modal("返回标题？",580)
		vv.add_child(label("未保存的进度将丢失。战前自动存档仍会保留。",20))
		button("确认返回",show_title,vv)
		button("继续旅程",close_modal,vv),v)
	focus_first(modal)

func setting_slider(v: Node,title: String,key: String,lo: float,hi: float,step: float) -> void:
	var r: HBoxContainer=row(v)
	var l: Label=label(title,17)
	l.custom_minimum_size.x=210
	r.add_child(l)
	var slider:=HSlider.new()
	slider.min_value=lo
	slider.max_value=hi
	slider.step=step
	slider.value=float(settings.get(key,lo))
	slider.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size.x=250
	r.add_child(slider)
	var val: Label=label("%.2f" % slider.value,16,MUTED)
	val.custom_minimum_size.x=65
	r.add_child(val)
	slider.value_changed.connect(func(value: float) -> void:
		settings[key]=value
		val.text="%.2f" % value
		apply_settings()
		persist_settings())

func setting_toggle(v: Node,title: String,key: String) -> void:
	var c:=CheckButton.new()
	c.text=title
	c.button_pressed=bool(settings.get(key,false))
	v.add_child(c)
	c.toggled.connect(func(value: bool) -> void: settings[key]=value; apply_settings(); persist_settings())

func show_settings() -> void:
	var v: VBoxContainer=open_modal("设置 · 即时生效",930)
	var sc:=ScrollContainer.new()
	sc.custom_minimum_size.y=570
	v.add_child(sc)
	var content:=VBoxContainer.new()
	content.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	sc.add_child(content)
	content.add_child(label("画面",23,GOLD))
	setting_slider(content,"亮度 / Gamma","brightness",0.65,1.5,0.05)
	var r: HBoxContainer=row(content)
	r.add_child(label("窗口分辨率",18))
	var resolution:=OptionButton.new()
	for text: String in ["1280 × 800","1440 × 900","1920 × 1080"]: resolution.add_item(text)
	resolution.select(int(settings.resolution))
	r.add_child(resolution)
	resolution.item_selected.connect(func(index: int) -> void: settings.resolution=index; apply_settings(); persist_settings())
	setting_toggle(content,"全屏显示","fullscreen")
	setting_toggle(content,"垂直同步","vsync")
	setting_toggle(content,"移轴景深","dof")
	setting_toggle(content,"Bloom 泛光","bloom")
	setting_toggle(content,"环境粒子与天气","particles")
	content.add_child(label("CRT 显像管 · 同时作用于界面",23,GOLD))
	var presets: HBoxContainer=row(content)
	for i: int in 4:
		button(["关闭","轻度","标准","复古"][i],func() -> void: set_crt(i); show_settings(),presets)
	setting_slider(content,"扫描线","scanline",0,0.6,0.02)
	setting_slider(content,"屏幕曲率","curvature",0,0.15,0.005)
	setting_slider(content,"暗角","vignette",0,0.8,0.02)
	setting_slider(content,"色差","aberration",0,0.006,0.0002)
	setting_slider(content,"荧光点阵","mask_strength",0,0.7,0.02)
	setting_slider(content,"轻微闪烁","flicker",0,0.12,0.004)
	setting_slider(content,"噪点","noise",0,0.15,0.005)
	content.add_child(label("音频",23,GOLD))
	setting_slider(content,"主音量","master",0,1,0.02)
	setting_slider(content,"背景音乐","music",0,1,0.02)
	setting_slider(content,"音效","sfx",0,1,0.02)
	content.add_child(label("游戏性",23,GOLD))
	setting_slider(content,"文字速度（字/秒）","text_speed",10,180,5)
	setting_slider(content,"战斗动画速度","animation_speed",0.5,3,0.25)
	setting_toggle(content,"自动播放对白","auto_play")
	setting_toggle(content,"跳过已读剧情","skip_read")
	if not campaign.is_empty():
		var rr: HBoxContainer=row(content)
		rr.add_child(label("降低难度",18))
		for difficulty: String in ["easy","normal","hard"]:
			var rank: Dictionary={"easy":0,"normal":1,"hard":2}
			button({"easy":"简单","normal":"普通","hard":"困难"}[difficulty],func() -> void:
				report_result(C.lower_difficulty(campaign,battle if screen=="battle" else {},difficulty))
				show_settings(),rr,int(rank[difficulty])>=int(rank[campaign.difficulty]))
	button("完成",close_modal,v)
	focus_first(modal)

func set_crt(preset: int) -> void:
	settings.crt=preset
	var params: Array=[[],[0.12,0.015,0.15,0.0005,0.07,0.008,0.005],[0.24,0.04,0.3,0.001,0.16,0.018,0.012],[0.4,0.075,0.45,0.002,0.32,0.04,0.035]]
	if preset>0:
		var keys: Array=["scanline","curvature","vignette","aberration","mask_strength","flicker","noise"]
		for i: int in keys.size(): settings[keys[i]]=params[preset][i]
	apply_settings()
	persist_settings()

func apply_settings() -> void:
	if is_instance_valid(crt):
		crt.set_shader_parameter("enabled",0.0 if int(settings.crt)==0 else 1.0)
		crt.set_shader_parameter("gamma",float(settings.brightness))
		for key: String in ["scanline","curvature","vignette","aberration","mask_strength","flicker","noise"]:
			crt.set_shader_parameter(key,float(settings[key]))
	if is_instance_valid(view): view.apply_settings(settings)
	if is_instance_valid(audio): audio.apply_settings(settings)
	if DisplayServer.get_name()!="headless" and not auto_test:
		var desired: int=DisplayServer.WINDOW_MODE_FULLSCREEN if settings.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode()!=desired: DisplayServer.window_set_mode(desired)
		if not settings.fullscreen:
			var sizes: Array=[Vector2i(1280,800),Vector2i(1440,900),Vector2i(1920,1080)]
			if DisplayServer.window_get_size()!=sizes[int(settings.resolution)]: DisplayServer.window_set_size(sizes[int(settings.resolution)])
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if settings.vsync else DisplayServer.VSYNC_DISABLED)

func persist_settings() -> void:
	if not auto_test: S.save_settings(settings)

func show_help() -> void:
	var v: VBoxContainer=open_modal("操作说明",920)
	v.add_child(label("鼠标左键　选择地格或目标；攻击必须在预测面板再次确认。\nQ / E　镜头按90°旋转；滚轮　缩放。\n空格 / Enter　显示完整台词，再次按下推进。\nEsc　暂停 / 返回；R　战术回溯；Tab　切换敌方目标。",22))
	v.add_child(label("战斗：每个单位按WT独立行动。每次可移动一次、攻击或使用技能与道具一次。结束行动时默认朝向刚才的目标，方向键可微调。仅移动或仅行动将更快再次行动。\n高地和侧背攻击有优势；森林提升回避，水与雪影响移动和元素。说服芬恩需要靠近，降低其生命会提高成功率。\n倒地单位在自己的3次行动后撤退或永久阵亡，可用复苏药或神官技能救援。",20,MUTED))
	v.add_child(label("营地：补充药品、学习职业技能、分配属性点、转职和编队。手动存档仅在地图/营地可用；每战开始前会自动保存。",20))
	button("明白了",close_modal,v)
	focus_first(modal)

func show_credits() -> void:
	var v: VBoxContainer=open_modal("制作人员与素材署名",900)
	v.add_child(label("灰冠：余烬誓约\n原创世界观、剧本、战斗系统、程序化像素美术与音乐。\n开发使用AI辅助设计与代码制作；游戏运行不调用AI服务。",23))
	v.add_child(label("Godot Engine　—　Juan Linietsky、Ariel Manzur 与 Godot contributors　MIT\nBlender　—　Blender Foundation　GPL（制作工具，不随游戏分发）\nNoto Sans CJK SC　—　Google / Adobe / Noto contributors　SIL OFL 1.1\n像素图、纹理、场景模型、音乐、音效　—　本项目原创程序生成　CC0\nPillow / NumPy / fontTools　—　仅构建工具，完整署名见随包 CREDITS.md。",19,MUTED))
	button("完整引擎许可证",show_engine_licenses,v)
	button("返回",close_modal,v)
	focus_first(modal)

func show_engine_licenses() -> void:
	var v: VBoxContainer=open_modal("Godot 与内置依赖的完整许可证",1000)
	var text:=RichTextLabel.new()
	text.custom_minimum_size=Vector2(940,520)
	text.text=Engine.get_license_text()+"\n\n"
	for entry: Dictionary in Engine.get_copyright_info():
		text.text+=str(entry)+"\n\n"
	for key: String in Engine.get_license_info():
		text.text+=key+"\n"+str(Engine.get_license_info()[key])+"\n\n"
	v.add_child(text)
	button("返回名单",show_credits,v)
	focus_first(modal)

func show_ending() -> void:
	screen="ending"
	clear_ui()
	audio.music("victory")
	var v: VBoxContainer=panel_at(ui,Rect2(0.23,0.17,0.54,0.66))
	heading(v,"余烬誓约 · 完","有罪的秩序" if campaign.route=="order" else "不被赦免的自由","王冠没有找到主人。人们却找回了说出名字的权利。")
	spacer(v,30)
	v.add_child(label("你走过了五场战役，见证了一个选择留下的全部回声。\n这不是所有人的胜利，但这份历史没有再被涂改。",23))
	spacer(v,20)
	button("制作人员",show_credits,v)
	button("保存这段历史",func() -> void: show_saves(true),v)
	button("返回标题 · 开启另一条路线",show_title,v)
	focus_first()

func toast(text: String, duration: float = 3.0) -> void:
	toast_label.text=text
	toast_label.show()
	get_tree().create_timer(duration).timeout.connect(func() -> void:
		if toast_label.text==text: toast_label.hide())

func _process(delta: float) -> void:
	action_lock=view.action_time_left()
	if is_instance_valid(modal): return
	if screen=="dialogue" and is_instance_valid(dialogue_text):
		dialogue_elapsed+=delta
		shown_chars=minf(float(str(current_line.text).length()),shown_chars+delta*float(settings.text_speed))
		dialogue_text.visible_characters=int(shown_chars)
		if settings.auto_play and dialogue_elapsed>float(str(current_line.text).length())/float(settings.text_speed)+3.0:
			advance_dialogue()
	if screen!="battle" or action_lock>0:
		return
	if not queued_attack.is_empty():
		var qa: Dictionary = queued_attack
		queued_attack = {}
		var q_target: Dictionary = unit_by_id(str(qa.get("target_id", "")))
		var q_actor: Dictionary = active()
		if not q_target.is_empty() and not q_actor.is_empty() and q_actor.team == "player":
			var q_res: Dictionary = C.perform_action(battle, q_actor, q_target, str(qa.get("skill_id", "attack")))
			if q_res.ok:
				facing_target = qa.get("aimed_cell", Vector2i(-1, -1))
				after_action(q_res.events)
				return
			else:
				toast(str(q_res.reason))
	if start_pending_phase_scene(): return
	if trigger_battle_event(): return
	if not str(C.outcome(battle)).is_empty(): resolve_battle(); return
	var u: Dictionary=active()
	if u.is_empty(): return
	if u.team!="player":
		if str(ai_pending_turn.get("id", "")) != str(u.id):
			ai_pending_turn = {"id": str(u.id), "announced": true}
			view.focus_tile(int(u.x), int(u.z))
			view.select_unit(u)
			var prefix: String = "敌方行动" if u.team == "enemy" else "友军行动"
			show_ai_banner("%s · %s 正在观察战局…" % [prefix, str(u.name)])
			ai_wait = maxf(ai_wait, 0.42)
		ai_wait-=delta*float(settings.animation_speed)
		if ai_wait<=0:
			var actor_snapshot: Dictionary = u.duplicate(true)
			var turn_result: Dictionary = C.ai_turn(battle)
			var evs: Array = turn_result.get("events", [])
			var info: Dictionary = summarize_ai_events(actor_snapshot, evs)
			show_ai_banner(str(info.get("text", "")))
			var m_path: Array = info.get("path", [])
			if not m_path.is_empty():
				view.preview_move(actor_snapshot, m_path)
			var t_unit: Dictionary = info.get("target", {})
			if not t_unit.is_empty():
				view.trajectory(actor_snapshot, t_unit, true)
			ai_pending_turn = {}
			ai_wait = 0.65
			after_action(evs)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var direction: int = [KEY_UP, KEY_RIGHT, KEY_DOWN, KEY_LEFT].find(event.keycode)
		if direction >= 0 and player_control():
			facing_override = direction
			update_facing_preview(active())
			get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:
				if is_instance_valid(modal): close_modal()
				else: show_pause()
				get_viewport().set_input_as_handled()
			KEY_SPACE,KEY_ENTER:
				if screen=="dialogue": advance_dialogue(); get_viewport().set_input_as_handled()
			KEY_Q: view.rotate_camera(-1)
			KEY_E: view.rotate_camera(1)
			KEY_R:
				if screen=="battle": show_rewind()
			KEY_TAB:
				if player_control(): cycle_target(); get_viewport().set_input_as_handled()
	if event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_WHEEL_UP: view.zoom_camera(-1)
		if event.button_index==MOUSE_BUTTON_WHEEL_DOWN: view.zoom_camera(1)

func cycle_target() -> void:
	var enemies: Array=battle.units.filter(func(u: Dictionary) -> bool: return u.team=="enemy" and int(u.hp)>0 and not u.removed)
	if enemies.is_empty(): return
	var idx: int=-1
	for i: int in enemies.size():
		if str(enemies[i].id)==target_id: idx=i
	if mode!="action" or chosen_skill!="attack":
		select_skill("attack")
	show_forecast(enemies[(idx+1)%enemies.size()])

func capture(path: String) -> void:
	await RenderingServer.frame_post_draw
	await get_tree().process_frame
	var image: Image=get_viewport().get_texture().get_image()
	image.save_png(path)

func run_visual_test() -> void:
	await get_tree().create_timer(2.0).timeout
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(capture_root))
	await capture(capture_root+"/title.png")
	for i: int in 5:
		campaign=C.new_campaign("easy")
		if i>=2:
			campaign.chapter=2
			C.choose_route(campaign,"order")
		campaign.chapter=i
		battle=C.create_battle(campaign,i)
		view.set_battle(battle)
		screen="battle"
		show_battle_ui()
		set_process(false)
		await get_tree().create_timer(1.5).timeout
		await capture(capture_root+"/level%d.png" % (i+1))
	for preset: int in 4:
		set_crt(preset)
		await get_tree().create_timer(0.25).timeout
		await capture(capture_root+"/crt%d.png" % preset)
	set_crt(0)
	show_camp("成长")
	await get_tree().create_timer(0.3).timeout
	await capture(capture_root+"/camp.png")
	show_settings()
	await get_tree().create_timer(0.3).timeout
	await capture(capture_root+"/settings.png")
	close_modal()
	set_process(false)
	show_world()
	await get_tree().create_timer(0.3).timeout
	await capture(capture_root+"/world.png")
	play_scenes(["pre5"],show_world)
	shown_chars=2000
	dialogue_text.visible_characters=-1
	await get_tree().create_timer(0.4).timeout
	await capture(capture_root+"/dialogue.png")
	print("VISUAL_TEST_COMPLETE")
	audio.shutdown()
	await get_tree().create_timer(0.15).timeout
	get_tree().quit()
