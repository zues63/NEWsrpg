extends Node

const D = preload("res://game/data.gd")
const C = preload("res://game/core.gd")
const S = preload("res://game/save.gd")
const V = preload("res://game/view.gd")
const A = preload("res://game/audio.gd")
const UiKit = preload("res://game/ui/ui_kit.gd")
const MenusModal = preload("res://game/ui/menus_modal.gd")
const CampScreen = preload("res://game/ui/camp_screen.gd")
const DialogueScreen = preload("res://game/ui/dialogue_screen.gd")
const BattleHud = preload("res://game/ui/battle_hud.gd")

const INK := UiKit.INK
const PAPER := UiKit.PAPER
const GOLD := UiKit.GOLD
const MUTED := UiKit.MUTED
const RED := UiKit.RED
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
var hovered: Vector2i = Vector2i(-1, -1)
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
var _pending_turn_refresh: bool = false
var _turn_handover_wait: float = 0.0
var debug_game: bool = false
var auto_test: bool = false
var capture_root: String = "res://tests/screenshots"
var previous_focus: Control

var ui_kit: UiKit
var menus_ui: MenusModal
var camp_ui: CampScreen
var dialogue_ui: DialogueScreen
var battle_hud: BattleHud

func _ready() -> void:
	ui_kit = UiKit.new(self)
	menus_ui = MenusModal.new(self, ui_kit)
	camp_ui = CampScreen.new(self, ui_kit)
	dialogue_ui = DialogueScreen.new(self, ui_kit)
	battle_hud = BattleHud.new(self, ui_kit)

	debug_game = OS.get_cmdline_user_args().has("--debug-game")
	auto_test = OS.get_cmdline_user_args().has("--autotest")
	if not OS.has_feature("editor"):
		capture_root = "user://verification"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			capture_root = arg.trim_prefix("--capture-dir=")
	settings.merge(S.load_settings(), true)
	sanitize_settings()
	if auto_test:
		settings["fullscreen"] = false
	stories = JSON.parse_string(FileAccess.get_file_as_string("res://assets/story.json"))
	theme = ui_kit.make_theme()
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
	toast_label.offset_left = -330
	toast_label.offset_top = 104
	toast_label.offset_right = 330
	toast_label.offset_bottom = 148
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	toast_label.add_theme_font_size_override("font_size", 18)
	toast_label.add_theme_color_override("font_color", UiKit.GOLD_BRIGHT)
	toast_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	toast_label.add_theme_constant_override("shadow_offset_y", 1)
	var toast_sb := ui_kit.box(Color(0.075, 0.060, 0.050, 0.96), GOLD, 2, 6, 18, 8)
	toast_sb.shadow_color = Color(0, 0, 0, 0.5)
	toast_sb.shadow_size = 8
	toast_label.add_theme_stylebox_override("normal", toast_sb)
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
		var expected: int = typeof(DEFAULTS[key])
		var actual: int = typeof(settings.get(key))
		if expected in [TYPE_INT, TYPE_FLOAT]:
			if actual not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(settings[key])):
				settings[key] = DEFAULTS[key]
		elif actual != expected:
			settings[key] = DEFAULTS[key]
	settings.resolution = clampi(int(settings.resolution), 0, 2)
	settings.crt = clampi(int(settings.crt), 0, 3)
	settings.text_speed = clampf(float(settings.text_speed), 10, 180)
	settings.animation_speed = clampf(float(settings.animation_speed), 0.5, 3)
	settings.brightness = clampf(float(settings.brightness), 0.65, 1.5)
	for key: String in ["master", "music", "sfx", "scanline", "curvature", "vignette", "aberration", "mask_strength", "flicker", "noise"]:
		settings[key] = clampf(float(settings[key]), 0, 1)

# --- UI 模块门面委托 ---

func safe_focus(control: Control) -> void:
	ui_kit.safe_focus(control)

func close_modal() -> void:
	ui_kit.close_modal()

func toast(text: String, duration: float = 3.0) -> void:
	ui_kit.toast(text, duration)

func show_title() -> void:
	menus_ui.show_title()

func show_world() -> void:
	menus_ui.show_world()

func chapter_intro(index: int) -> void:
	menus_ui.chapter_intro(index)

func show_choice() -> void:
	menus_ui.show_choice()

func show_pause() -> void:
	menus_ui.show_pause()

func show_settings() -> void:
	menus_ui.show_settings()

func show_help() -> void:
	menus_ui.show_help()

func show_ending() -> void:
	menus_ui.show_ending()

func show_battle_ui() -> void:
	battle_hud.show_battle_ui()

func show_forecast(target: Dictionary) -> void:
	battle_hud.show_forecast(target)

func on_hover(x: int, z: int) -> void:
	battle_hud.update_hover_info(x, z)

func update_facing_preview(u: Dictionary) -> void:
	battle_hud.update_facing_preview(u)

func show_ai_banner(text: String) -> void:
	battle_hud.show_ai_banner(text)

func show_rewind() -> void:
	battle_hud.show_rewind()

func play_scenes(ids: Array, done: Callable) -> void:
	dialogue_ui.play_scenes(ids, done)

func advance_dialogue() -> void:
	dialogue_ui.advance_dialogue()

func show_history() -> void:
	dialogue_ui.show_history()

func show_camp(tab: String = "队伍") -> void:
	camp_ui.show_camp(tab)

# --- 存档、流程与章节控制 ---

func has_save() -> bool:
	for slot: String in ["auto", "1", "2", "3"]:
		if not S.load_slot(slot).is_empty():
			return true
	return false

func continue_game() -> void:
	var order: Array = ["1", "2", "3", "auto"]
	var latest: Dictionary = {}
	var latest_time: float = -1
	for slot: String in order:
		var saved: Dictionary = S.load_slot(slot)
		if not saved.is_empty():
			var timestamp: float = float(saved.get("saved_at", saved.get("timestamp", 0)))
			if timestamp >= latest_time:
				latest = saved
				latest_time = timestamp
	if not latest.is_empty():
		load_campaign(latest)
		return
	toast("尚无可读取的存档")

func start_game(difficulty: String) -> void:
	close_modal()
	_pending_turn_refresh = false
	_turn_handover_wait = 0.0
	campaign = C.new_campaign(difficulty)
	used_events = {}
	battle = C.create_battle(campaign, 0)
	view.set_battle(battle)
	play_scenes(["prologue"], show_world)

func stage_preview(index: int) -> Dictionary:
	var copy: Dictionary = campaign.duplicate(true)
	copy.chapter = index
	copy.phase = "world"
	if index >= 2 and str(copy.route).is_empty():
		C.choose_route(copy, "order")
	var preview: Dictionary = C.create_battle(copy, index)
	return preview

func begin_chapter(index: int) -> void:
	battle = stage_preview(index)
	view.set_battle(battle)
	var key: String = "pre%d" % (index + 1)
	if index == 3:
		key += str(campaign.route)
	var seq: Array = [key]
	if index == 2 and str(campaign.route).is_empty():
		seq.append("choice")
		play_scenes(seq, show_choice)
	else:
		play_scenes(seq, show_deployment)

func select_route(route: String) -> void:
	campaign.phase = "world"
	C.choose_route(campaign, route)
	battle = C.create_battle(campaign, 2)
	view.set_battle(battle)
	play_scenes([route + "3"], show_deployment)

func show_deployment() -> void:
	campaign.flags["briefed_%d" % int(campaign.chapter)] = true
	show_camp("出战")

func start_battle() -> void:
	close_modal()
	if not auto_test and not campaign.flags.get("briefed_%d" % int(campaign.chapter), false):
		begin_chapter(int(campaign.chapter))
		return
	campaign["phase"] = "world"
	if not auto_test and not S.save_slot("auto", campaign):
		toast("战前自动存档失败，请检查存储空间")
	if campaign.is_empty() or int(campaign.chapter) >= 5:
		return
	battle = C.create_battle(campaign, int(campaign.chapter))
	if battle.is_empty():
		toast("当前编队无法出战，请确认主角在队且路线已选择")
		show_camp("出战")
		return
	used_events = {}
	view.set_battle(battle)
	screen = "battle"
	action_lock = 0.0
	_pending_turn_refresh = false
	_turn_handover_wait = 0.0
	facing_target = Vector2i(-1, -1)
	facing_override = -1
	phase_scene_pending = false
	audio.music("boss" if int(campaign.chapter) == 4 else "battle")
	audio.weather(str(battle.map.weather))
	audio.duck(false)
	mode = "move"
	chosen_skill = "attack"
	ai_wait = 0.7
	show_battle_ui()
	if int(campaign.chapter) == 0:
		toast("点蓝格移动，点敌人查看攻击预测。结束行动时自动朝向上次目标，方向键可调整。", 7.0)

func load_campaign(saved: Dictionary) -> void:
	if saved.is_empty():
		toast("存档不存在或已损坏")
		return
	var restored: bool = S.used_backup
	var load_notice: String = S.last_error
	campaign = saved
	for member: Dictionary in campaign.roster:
		var person: Dictionary = D.CHARACTERS.get(member.char_id, {})
		if not person.is_empty():
			member.name = person.name
	close_modal()
	if restored:
		toast("主档损坏，已读取备份。" + load_notice, 6.0)
	if int(campaign.chapter) >= 5:
		show_ending()
		return
	battle = stage_preview(int(campaign.chapter))
	view.set_battle(battle)
	show_world()

# --- 战斗控制与事件结算 ---

func active() -> Dictionary:
	return C.active_unit(battle)

func unit_by_id(id: String) -> Dictionary:
	for u: Dictionary in battle.get("units", []):
		if str(u.id) == id:
			return u
	return {}

func player_control() -> bool:
	var u: Dictionary = active()
	return screen == "battle" and not u.is_empty() and u.team == "player" and not is_instance_valid(modal) and action_lock <= 0.0

func refresh_battle() -> void:
	if screen != "battle" or not is_instance_valid(battle_panel):
		return
	for unit: Dictionary in battle.units:
		unit["max_hp"] = C.stats(unit).hp
	view.sync(battle)
	var u: Dictionary = active()
	objective_label.text = battle_hud.goal_text()
	battle_hud.refresh_battle_roster(u)
	if u.is_empty():
		return
	if inspected_unit_id == str(u.id) or unit_by_id(inspected_unit_id).get("removed", true):
		inspected_unit_id = ""
	battle_hud.refresh_unit_panel(u)
	battle_hud.refresh_commands(u)
	if u.team == "player":
		if is_instance_valid(ai_banner_label) and is_instance_valid(ai_banner_label.get_parent()):
			ai_banner_label.get_parent().hide()
		ai_pending_turn = {}
	view.select_unit(u)
	update_facing_preview(u)
	movement_options = C.reachable(battle, u) if u.team == "player" and mode == "move" and not u.moved else {}
	pending_plan = {}
	target_id = ""
	var range_cells: Dictionary = C.action_range(battle, u, chosen_skill) if u.team == "player" and mode == "action" else movement_options
	if u.team == "player" and mode == "action" and not u.moved and not u.acted:
		for candidate: Dictionary in battle.units:
			if candidate.get("removed", false) or str(candidate.id) == str(u.id):
				continue
			var key: String = "%d,%d" % [int(candidate.x), int(candidate.z)]
			if range_cells.has(key):
				continue
			var plan: Dictionary = C.best_attack_plan(battle, u, candidate, chosen_skill)
			if bool(plan.get("valid", false)):
				range_cells[key] = {"x": int(candidate.x), "z": int(candidate.z)}
	view.highlight(range_cells, mode == "action")
	target_id = ""
	battle_hud.show_idle_forecast(u)

func choose_mode(new_mode: String) -> void:
	mode = new_mode
	refresh_battle()

func select_skill(id: String) -> void:
	close_modal()
	chosen_skill = id
	mode = "action"
	refresh_battle()

func on_tile(x: int, z: int) -> void:
	if not player_control():
		return
	var u: Dictionary = active()
	if mode == "move":
		var occupant: Dictionary = C.occupant(battle, x, z, str(u.id))
		if not occupant.is_empty() and occupant.team == "enemy":
			select_skill("attack")
			show_forecast(occupant)
			return
		var result: Dictionary = C.move_unit(battle, u, x, z)
		if result.ok:
			after_action(result.events)
		else:
			toast(str(result.reason))
		return
	var choices: Array = battle.units.filter(func(candidate: Dictionary) -> bool: return int(candidate.x) == x and int(candidate.z) == z and not candidate.get("removed", false))
	choices.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var revive: bool = chosen_skill == "revive_item" or str(D.SKILLS.get(chosen_skill, {}).get("type", "")) == "revive"
		return int(a.hp) < int(b.hp) if revive else int(a.hp) > int(b.hp))
	for target: Dictionary in choices:
		if target_id == str(target.id) and bool(pending_plan.get("valid", false)):
			execute_target()
			return
		show_forecast(target)
		return
	toast("请选中一个单位")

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
	var result: Dictionary = C.perform_action(battle, u, target, chosen_skill)
	if not result.ok:
		toast(str(result.reason))
		return
	pending_plan = {}
	facing_target = aimed_cell
	after_action(result.events)

func play_event_sound(event: Dictionary) -> void:
	var kind: String = str(event.get("type", ""))
	var sound: String = ""
	match kind:
		"move":
			var actor: Dictionary = unit_by_id(str(event.get("actor", "")))
			if not actor.is_empty():
				var terrain: String = str(C.tile(battle, int(actor.x), int(actor.z)).type)
				sound = "stepWater" if terrain in ["shallow", "swamp"] else ("stepGrass" if terrain in ["grass", "forest", "snow"] else "stepStone")
		"attack":
			var actor: Dictionary = unit_by_id(str(event.get("actor", "")))
			sound = "arrow" if not actor.is_empty() and int(C.stats(actor).range) > 1 else "sword"
		"cast":
			sound = str(event.get("element", "light"))
			if sound == "none":
				sound = "shield"
		"hit":
			if int(event.get("amount", 0)) == 0:
				sound = "dodge"
			else:
				audio.impact(float(event.get("damage_ratio", 0.0)), bool(event.get("critical", false)), bool(event.get("lethal", false)))
		"heal": sound = "heal"
		"down":
			if not event.get("paired_hit", false):
				sound = "down"
		"card": sound = "coin" if str(event.get("element", "")) == "gold" else "card"
		"recruit": sound = "persuadeOk" if int(event.get("amount", 0)) > 0 else "persuadeNo"
		"level": sound = "level"
		"dodge": sound = "dodge"
		"revive": sound = "revive"
		"shield": sound = "shield"
		"phase": sound = "bell"
		"persuade_fail": sound = "persuadeNo"
	if not sound.is_empty():
		audio.sfx(sound)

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

func after_action(events: Array, defer_turn_handover: bool = false) -> void:
	action_lock = view.effect(events)
	if defer_turn_handover:
		view.sync(battle)
	else:
		refresh_battle()
	for event: Dictionary in events:
		if event.get("type", "") == "recruit" and int(event.get("amount", 0)) > 0:
			_pending_turn_refresh = false
			_turn_handover_wait = 0.0
			campaign.flags["recruited"] = true
			used_events["event3"] = true
			play_scenes(["event3"], func() -> void: screen = "battle"; show_battle_ui())
			return
		if event.get("type", "") == "phase" and not used_events.has("event5"):
			_pending_turn_refresh = false
			_turn_handover_wait = 0.0
			phase_scene_pending = true
			return
	if defer_turn_handover:
		_pending_turn_refresh = true
		_turn_handover_wait = 0.38
		return
	if action_lock <= 0.0:
		if trigger_battle_event():
			return
		if not str(C.outcome(battle)).is_empty():
			resolve_battle()

func start_pending_phase_scene() -> bool:
	if not phase_scene_pending:
		return false
	phase_scene_pending = false
	used_events["event5"] = true
	play_scenes(["event5"], func() -> void: screen = "battle"; show_battle_ui())
	return true

func trigger_battle_event() -> bool:
	var index: int = int(battle.get("level_index", 0))
	if index not in [0, 1, 3]:
		return false
	var base: String = "event%d" % (index + 1)
	var key: String = base + str(campaign.route) if index == 3 else base
	if bool(battle.flags.get(base, false)) and not used_events.has(key):
		used_events[key] = true
		play_scenes([key], func() -> void:
			if index == 3:
				C.apply_fort_promotion(battle)
			screen = "battle"
			show_battle_ui())
		return true
	return false

func end_facing(u: Dictionary) -> int:
	if facing_override >= 0:
		return facing_override
	if facing_target.x >= 0 and facing_target != Vector2i(int(u.x), int(u.z)):
		return C._facing_toward(u, {"x": facing_target.x, "z": facing_target.y})
	return int(u.facing)

func end_player_turn() -> void:
	if not player_control():
		return
	var ended: Dictionary = C.end_turn(battle, end_facing(active()))
	if not ended.ok:
		return
	facing_target = Vector2i(-1, -1)
	facing_override = -1
	mode = "move"
	ai_wait = 0.55
	after_action(ended.get("events", []))

func apply_rewind(steps: int) -> void:
	var result: Variant = C.rewind(battle, steps)
	_pending_turn_refresh = false
	_turn_handover_wait = 0.0
	facing_target = Vector2i(-1, -1)
	facing_override = -1
	phase_scene_pending = false
	campaign.flags["recruited"] = bool(battle.flags.get("recruited_ruan", campaign.flags.get("recruited", false))) if int(battle.level_index) != 2 else bool(battle.flags.get("recruited_ruan", false))
	used_events = {}
	for event_key: String in battle.flags:
		if event_key.begins_with("event") and battle.flags[event_key]:
			used_events[event_key + str(campaign.route) if event_key == "event4" else event_key] = true
	C.apply_fort_promotion(battle)
	close_modal()
	view.sync(battle)
	mode = "move"
	ai_wait = 0.7
	refresh_battle()
	toast(str(result.get("reason", "战场已经回溯")) if result is Dictionary else "战场已经回溯")

func resolve_battle() -> void:
	var result: String = str(battle.get("outcome", ""))
	if result.is_empty():
		result = str(C.outcome(battle))
	if result.is_empty():
		return
	menus_ui.show_battle_result(result)

func finish_victory() -> void:
	var index: int = int(battle.level_index)
	C.finish_battle(campaign, battle)
	var scene_id: String = "post%d" % (index + 1)
	if index == 2:
		scene_id += str(campaign.route)
	if index == 4:
		play_scenes([scene_id, "ending" + str(campaign.route).capitalize()], show_ending)
	else:
		play_scenes([scene_id], func() -> void: show_camp("队伍"))

# --- 设置与渲染同步 ---

func set_crt(preset: int) -> void:
	settings.crt = preset
	var params: Array = [[], [0.12, 0.015, 0.15, 0.0005, 0.07, 0.008, 0.005], [0.24, 0.04, 0.3, 0.001, 0.16, 0.018, 0.012], [0.4, 0.075, 0.45, 0.002, 0.32, 0.04, 0.035]]
	if preset > 0:
		var keys: Array = ["scanline", "curvature", "vignette", "aberration", "mask_strength", "flicker", "noise"]
		for i: int in keys.size():
			settings[keys[i]] = params[preset][i]
	apply_settings()
	persist_settings()

func apply_settings() -> void:
	if is_instance_valid(crt):
		crt.set_shader_parameter("enabled", 0.0 if int(settings.crt) == 0 else 1.0)
		crt.set_shader_parameter("gamma", float(settings.brightness))
		for key: String in ["scanline", "curvature", "vignette", "aberration", "mask_strength", "flicker", "noise"]:
			crt.set_shader_parameter(key, float(settings[key]))
	if is_instance_valid(view):
		view.apply_settings(settings)
	if is_instance_valid(audio):
		audio.apply_settings(settings)
	if DisplayServer.get_name() != "headless" and not auto_test:
		var desired: int = DisplayServer.WINDOW_MODE_FULLSCREEN if settings.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != desired:
			DisplayServer.window_set_mode(desired)
		if not settings.fullscreen:
			var sizes: Array = [Vector2i(1280, 800), Vector2i(1440, 900), Vector2i(1920, 1080)]
			if DisplayServer.window_get_size() != sizes[int(settings.resolution)]:
				DisplayServer.window_set_size(sizes[int(settings.resolution)])
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if settings.vsync else DisplayServer.VSYNC_DISABLED)

func persist_settings() -> void:
	if not auto_test:
		S.save_settings(settings)

# --- 主循环与输入 ---

func _process(delta: float) -> void:
	action_lock = view.action_time_left()
	if is_instance_valid(modal):
		return
	dialogue_ui.tick(delta)
	if screen != "battle" or action_lock > 0:
		return
	if _pending_turn_refresh:
		_turn_handover_wait -= delta * float(settings.animation_speed)
		if _turn_handover_wait > 0.0:
			return
		_pending_turn_refresh = false
		view.preview_move({}, [])
		view.trajectory({}, {}, false)
		refresh_battle()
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
	if start_pending_phase_scene():
		return
	if trigger_battle_event():
		return
	if not str(C.outcome(battle)).is_empty():
		resolve_battle()
		return
	var u: Dictionary = active()
	if u.is_empty():
		return
	if u.team != "player":
		if str(ai_pending_turn.get("id", "")) != str(u.id):
			ai_pending_turn = {"id": str(u.id), "announced": true}
			view.focus_tile(int(u.x), int(u.z))
			view.select_unit(u)
			var prefix: String = "敌方行动" if u.team == "enemy" else "友军行动"
			show_ai_banner("%s · %s 正在观察战局…" % [prefix, str(u.name)])
			ai_wait = maxf(ai_wait, 0.42)
		ai_wait -= delta * float(settings.animation_speed)
		if ai_wait <= 0:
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
				var attack_origin: Dictionary = actor_snapshot
				if not m_path.is_empty() and m_path.back() is Dictionary:
					attack_origin = m_path.back()
				else:
					var current_actor: Dictionary = unit_by_id(str(actor_snapshot.get("id", "")))
					if not current_actor.is_empty():
						attack_origin = current_actor
				view.trajectory(attack_origin, t_unit, true)
			ai_pending_turn = {}
			ai_wait = 0.45
			after_action(evs, true)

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
				if is_instance_valid(modal):
					close_modal()
				else:
					show_pause()
				get_viewport().set_input_as_handled()
			KEY_SPACE, KEY_ENTER:
				if screen == "dialogue":
					advance_dialogue()
					get_viewport().set_input_as_handled()
			KEY_Q: view.rotate_camera(-1)
			KEY_E: view.rotate_camera(1)
			KEY_R:
				if screen == "battle":
					show_rewind()
			KEY_TAB:
				if player_control():
					cycle_target()
					get_viewport().set_input_as_handled()
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			view.zoom_camera(-1)
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			view.zoom_camera(1)

func cycle_target() -> void:
	var enemies: Array = battle.units.filter(func(u: Dictionary) -> bool: return u.team == "enemy" and int(u.hp) > 0 and not u.removed)
	if enemies.is_empty():
		return
	var idx: int = -1
	for i: int in enemies.size():
		if str(enemies[i].id) == target_id:
			idx = i
	if mode != "action" or chosen_skill != "attack":
		select_skill("attack")
	show_forecast(enemies[(idx + 1) % enemies.size()])

func capture(path: String) -> void:
	await RenderingServer.frame_post_draw
	await get_tree().process_frame
	var image: Image = get_viewport().get_texture().get_image()
	image.save_png(path)

func run_visual_test() -> void:
	await get_tree().create_timer(2.0).timeout
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(capture_root))
	await capture(capture_root + "/title.png")
	for i: int in 5:
		campaign = C.new_campaign("easy")
		if i >= 2:
			campaign.chapter = 2
			C.choose_route(campaign, "order")
		campaign.chapter = i
		battle = C.create_battle(campaign, i)
		view.set_battle(battle)
		screen = "battle"
		show_battle_ui()
		set_process(false)
		await get_tree().create_timer(1.5).timeout
		await capture(capture_root + "/level%d.png" % (i + 1))
	for preset: int in 4:
		set_crt(preset)
		await get_tree().create_timer(0.25).timeout
		await capture(capture_root + "/crt%d.png" % preset)
	set_crt(0)
	show_camp("成长")
	await get_tree().create_timer(0.3).timeout
	await capture(capture_root + "/camp.png")
	show_settings()
	await get_tree().create_timer(0.3).timeout
	await capture(capture_root + "/settings.png")
	close_modal()
	set_process(false)
	show_world()
	await get_tree().create_timer(0.3).timeout
	await capture(capture_root + "/world.png")
	play_scenes(["pre5"], show_world)
	shown_chars = 2000
	dialogue_text.visible_characters = -1
	await get_tree().create_timer(0.4).timeout
	await capture(capture_root + "/dialogue.png")
	print("VISUAL_TEST_COMPLETE")
	audio.shutdown()
	await get_tree().create_timer(0.15).timeout
	get_tree().quit()
