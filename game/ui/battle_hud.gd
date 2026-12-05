extends RefCounted

## 战斗 HUD：回合队列、我方名册、单位状态、技能/道具弹窗、行动预测与悬停更新。

const D = preload("res://game/data.gd")
const C = preload("res://game/core.gd")
const HUD = preload("res://game/battle_hud_art.gd")
const UiKit = preload("res://game/ui/ui_kit.gd")

var app: Node
var kit: UiKit

func _init(p_app: Node = null, p_kit: UiKit = null) -> void:
	app = p_app
	kit = p_kit

func show_battle_ui() -> void:
	kit.clear_ui()
	app.inspected_unit_id = ""
	app.hovered = Vector2i(-1, -1)
	var title: VBoxContainer = hud_frame(Rect2(0, 0, 0, 0), Vector4(18, 15, 347, 105), "shade")
	title.add_child(kit.label(str(D.LEVELS[int(app.battle.level_index)].name), 25, HUD.LIGHT))
	app.objective_label = kit.label("", 16, UiKit.PAPER)
	title.add_child(app.objective_label)

	var order: VBoxContainer = hud_frame(Rect2(0.5, 0, 0, 0), Vector4(-292, 13, 292, 108), "shade")
	app.order_box = kit.row(order)
	app.order_box.alignment = BoxContainer.ALIGNMENT_CENTER
	app.order_box.add_theme_constant_override("separation", 7)

	var ai_banner_panel := PanelContainer.new()
	ai_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ai_banner_panel.add_theme_stylebox_override("panel", kit.box(Color(0.22, 0.09, 0.08, 0.92), Color("e6896b"), 2))
	hud_place(ai_banner_panel, Rect2(0.5, 0, 0, 0), Vector4(-270, 114, 270, 156))
	app.ai_banner_label = kit.label("", 20, Color("ffe8c2"))
	app.ai_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	app.ai_banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ai_banner_panel.add_child(app.ai_banner_label)
	ai_banner_panel.hide()
	app.ai_pending_turn = {}

	var menus := HBoxContainer.new()
	hud_place(menus, Rect2(1, 0, 0, 0), Vector4(-178, 17, -18, 66))
	hud_command("", "log", show_battle_log, menus, false, false, "战斗记录")
	hud_command("", "help", app.show_help, menus, false, false, "操作说明")
	hud_command("", "menu", app.show_pause, menus, false, false, "菜单与设置")

	var roster_scroll := ScrollContainer.new()
	roster_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	roster_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	roster_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	hud_place(roster_scroll, Rect2(0, 0, 0, 1), Vector4(12, 146, 116, -145))
	app.roster_box = VBoxContainer.new()
	app.roster_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	roster_scroll.add_child(app.roster_box)
	app.battle_panel = hud_frame(Rect2(0, 0, 0, 1), Vector4(124, 145, 420, -150))
	app.forecast_box = hud_frame(Rect2(1, 0.23, 0, 0), Vector4(-286, 0, -16, 505 if app.debug_game else 385))

	var dock: VBoxContainer = hud_frame(Rect2(0.5, 1, 0, 0), Vector4(-351, -126, 351, -14), "dock")
	app.command_box = kit.row(dock)
	app.command_box.alignment = BoxContainer.ALIGNMENT_CENTER
	app.command_box.add_theme_constant_override("separation", 10)
	var end := HBoxContainer.new()
	hud_place(end, Rect2(1, 1, 0, 0), Vector4(-219, -99, -18, -31))
	app.end_action_button = hud_command("结束行动", "wait", app.end_player_turn, end, false, false, "默认朝向上次目标，方向键可调整")
	app.end_action_button.add_theme_font_size_override("font_size", 18)
	app.end_action_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	app.refresh_battle()

func hud_place(control: Control, anchor: Rect2, offsets: Vector4) -> void:
	app.ui.add_child(control)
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
	hud_place(panel, anchor, offsets)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var inset := MarginContainer.new()
	panel.add_child(inset)
	inset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inset.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "right", "top", "bottom"]:
		var margin: int = 16 if side in ["left", "right"] else 12
		inset.add_theme_constant_override("margin_" + side, margin)
	var content := VBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 8)
	inset.add_child(content)
	return content

func hud_rule(parent: Node) -> void:
	var rule := HUD.new("rule")
	rule.custom_minimum_size.y = 9
	parent.add_child(rule)

func hud_button(text: String, fn: Callable, parent: Node, disabled: bool = false, icon: String = "") -> Button:
	var b := kit.button(text, fn, parent, disabled)
	b.add_theme_font_size_override("font_size", 17)
	b.add_theme_color_override("font_color", HUD.LIGHT)
	b.add_theme_color_override("font_disabled_color", Color("948579"))
	for state: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		var style := kit.box(Color("241c17"), Color("69513b"))
		style.set_corner_radius_all(6)
		style.content_margin_top = 4
		style.content_margin_bottom = 4
		style.content_margin_left = 37 if not icon.is_empty() else 9
		style.content_margin_right = 9
		match state:
			"hover", "pressed":
				style.bg_color = Color("493224")
				style.border_color = HUD.BRASS
			"focus":
				style.bg_color = Color.TRANSPARENT
				style.border_color = HUD.CYAN
			"disabled":
				style.bg_color = Color("1a1614")
				style.border_color = Color("43362e")
		b.add_theme_stylebox_override(state, style)
	if not icon.is_empty():
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var glyph := HUD.new(icon, HUD.SHADE.lightened(0.25) if disabled else HUD.BRASS)
		b.add_child(glyph)
		glyph.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
		glyph.offset_left = 9
		glyph.offset_right = 30
		glyph.offset_top = -10
		glyph.offset_bottom = 10
	return b

func hud_command(text: String, icon: String, fn: Callable, parent: Node, disabled: bool, selected: bool, hint: String = "") -> Button:
	var b := hud_button(text, fn, parent, disabled)
	var compact: bool = parent != app.command_box
	b.custom_minimum_size = Vector2(44, 44) if compact else Vector2(100, 81)
	b.tooltip_text = hint
	var tint: Color = HUD.CYAN if selected and not disabled else (Color("655347") if disabled else HUD.BRASS)
	var frame := HUD.new("round" if compact else "tile", tint)
	b.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.show_behind_parent = true
	b.add_theme_color_override("font_color", HUD.CYAN if selected and not disabled else HUD.LIGHT)
	for state: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		var style: StyleBoxFlat = b.get_theme_stylebox(state).duplicate()
		style.bg_color = Color.TRANSPARENT
		if state in ["normal", "disabled"]:
			style.border_color = Color.TRANSPARENT
		style.content_margin_top = 46 if not compact else 3
		b.add_theme_stylebox_override(state, style)
	var glyph := HUD.new(icon, HUD.SHADE.lightened(0.25) if disabled else HUD.LIGHT)
	b.add_child(glyph)
	glyph.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	if compact and not text.is_empty():
		b.add_theme_font_size_override("font_size", 23)
		b.add_theme_constant_override("outline_size", 3)
		b.add_theme_color_override("font_outline_color", Color("19120e"))
		for state: String in ["normal", "hover", "pressed", "focus", "disabled"]:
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

func hud_portrait(unit: Dictionary, pixels: int) -> TextureRect:
	var face := kit.portrait(str(unit.char_id), "normal", pixels)
	if face.texture is AtlasTexture:
		var sprite: AtlasTexture = face.texture
		sprite.region = Rect2(3, 100, 24, 24)
	return face

func hud_resource(parent: Node, icon: String, value: String, current: int, maximum: int, color: Color) -> void:
	var line := kit.row(parent)
	line.add_theme_constant_override("separation", 7)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	var glyph := HUD.new(icon, color.lightened(0.18))
	glyph.custom_minimum_size = Vector2(20, 20)
	line.add_child(glyph)
	var count := kit.label(value, 16, color.lightened(0.5))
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
	var track := kit.box(Color("141013"), Color("5b4635"))
	track.set_corner_radius_all(4)
	var fill := kit.box(color.darkened(0.16), color.lightened(0.32))
	fill.set_corner_radius_all(4)
	for style: StyleBoxFlat in [track, fill]:
		style.content_margin_left = 0
		style.content_margin_right = 0
		style.content_margin_top = 0
		style.content_margin_bottom = 0
	bar.add_theme_stylebox_override("background", track)
	bar.add_theme_stylebox_override("fill", fill)
	line.add_child(bar)

func refresh_battle_roster(u: Dictionary) -> void:
	kit.clean_children(app.order_box)
	kit.clean_children(app.roster_box)
	var sorted: Array = app.battle.units.filter(func(unit: Dictionary) -> bool: return not unit.get("removed", false))
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.ready_at) < int(b.ready_at) if int(a.ready_at) != int(b.ready_at) else str(a.id) < str(b.id))
	if not u.is_empty():
		sorted.erase(u)
		sorted.push_front(u)
	for i: int in mini(8, sorted.size()):
		var unit: Dictionary = sorted[i]
		var card := VBoxContainer.new()
		card.add_theme_constant_override("separation", 2)
		app.order_box.add_child(card)
		var tint: Color = HUD.CYAN if i == 0 and unit == u else (Color("be735a") if unit.team == "enemy" else HUD.BRASS)
		var tile := HUD.new("tile", tint)
		tile.custom_minimum_size = Vector2(58, 52)
		tile.tooltip_text = "%s · %s" % [unit.name, D.CLASSES[unit.class_id].name]
		tile.mouse_filter = Control.MOUSE_FILTER_PASS
		card.add_child(tile)
		var face := hud_portrait(unit, 0)
		tile.add_child(face)
		face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		face.offset_left = 3
		face.offset_right = -3
		face.offset_top = 3
		face.offset_bottom = -2
		var timing := kit.label("WT %d" % maxi(0, int(unit.ready_at) - int(app.battle.time)), 13, tint.lightened(0.2))
		timing.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card.add_child(timing)
	for ally: Dictionary in app.battle.units:
		if ally.team != "player" or ally.removed:
			continue
		var selected: bool = str(ally.id) == app.inspected_unit_id if not app.inspected_unit_id.is_empty() else ally == u
		var entry := hud_button("", inspect_battle_unit.bind(str(ally.id)), app.roster_box)
		entry.custom_minimum_size.y = 75
		entry.tooltip_text = "查看%s" % str(ally.name)
		var tile := HUD.new("tile", HUD.CYAN if selected else HUD.BRASS)
		entry.add_child(tile)
		tile.show_behind_parent = true
		tile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		entry.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		var face := kit.portrait(str(ally.char_id), "normal", 0)
		entry.add_child(face)
		face.position = Vector2(1, 5)
		face.size = Vector2(53, 63)
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var info := kit.label("%s\n%d/%d" % [ally.name, ally.hp, C.stats(ally).hp], 14, HUD.LIGHT)
		entry.add_child(info)
		info.position = Vector2(53, 13)
		info.size.x = 47
		info.autowrap_mode = TextServer.AUTOWRAP_OFF
		info.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if int(ally.hp) <= 0:
			face.modulate = Color("958977")
			info.add_theme_color_override("font_color", UiKit.RED)

func inspect_battle_unit(id: String) -> void:
	app.inspected_unit_id = "" if id == str(app.active().get("id", "")) or id == app.inspected_unit_id else id
	refresh_battle_roster(app.active())
	refresh_unit_panel(app.active())

func refresh_unit_panel(current: Dictionary) -> void:
	kit.clean_children(app.battle_panel)
	var u: Dictionary = current if app.inspected_unit_id.is_empty() else app.unit_by_id(app.inspected_unit_id)
	var st: Dictionary = C.stats(u)
	var cls: Dictionary = D.CLASSES[u.class_id]
	var head := kit.row(app.battle_panel)
	head.add_theme_constant_override("separation", 7)
	head.add_child(hud_portrait(u, 106))
	var detail := VBoxContainer.new()
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.alignment = BoxContainer.ALIGNMENT_CENTER
	detail.add_theme_constant_override("separation", 4)
	head.add_child(detail)
	detail.add_child(kit.label(str(u.name), 27, HUD.LIGHT))
	detail.add_child(kit.label("Lv.%d  %s" % [u.level, cls.name], 17))
	detail.add_child(kit.label("%s · %s" % [kit.element_name(u.element), kit.alignment_name(u.alignment)], 15, HUD.BRASS))
	hud_resource(app.battle_panel, "heart", "%d/%d" % [u.hp, st.hp], u.hp, st.hp, Color("c86450"))
	hud_resource(app.battle_panel, "mana", "%d/%d" % [u.mp, st.mp], u.mp, st.mp, Color("65b8d8"))
	hud_rule(app.battle_panel)
	app.battle_panel.add_child(kit.label("防御 %d    移动 %d    跳跃 %d" % [st.defense, st.move, st.jump], 17))
	hud_rule(app.battle_panel)
	app.battle_panel.add_child(kit.label("职业特性", 19, HUD.LIGHT))
	app.battle_panel.add_child(kit.label(str(D.PASSIVE_NAMES.get(cls.passive, "")), 16, HUD.BRASS))
	if int(u.hp) <= 0:
		app.battle_panel.add_child(kit.label("倒地 · 救援倒计时 %d" % int(u.down), 16, UiKit.RED))
	if not app.inspected_unit_id.is_empty():
		hud_button("返回行动单位", inspect_battle_unit.bind(app.inspected_unit_id), app.battle_panel)
	elif u.team == "player":
		hud_rule(app.battle_panel)
		hud_button("普通攻击", app.select_skill.bind("attack"), app.battle_panel, bool(u.acted), "attack")
		hud_button("职业技能", show_skills, app.battle_panel, bool(u.acted), "skill")
		hud_button("道具", show_items, app.battle_panel, bool(u.acted), "item")
		hud_button("说服／招募", app.select_skill.bind("persuade"), app.battle_panel, bool(u.acted), "help")
	else:
		app.battle_panel.add_child(kit.label("敌方正在行动…" if u.team == "enemy" else "乡民正在撤离…", 18, UiKit.RED))
	hud_button("战术回溯 · %d" % int(app.battle.rewinds_left), show_rewind, app.battle_panel, int(app.battle.rewinds_left) <= 0)

func refresh_commands(u: Dictionary) -> void:
	kit.clean_children(app.command_box)
	var mine: bool = u.team == "player"
	var acted: bool = not mine or bool(u.acted)
	hud_command("移动", "move", app.choose_mode.bind("move"), app.command_box, not mine or bool(u.moved), app.mode == "move")
	hud_command("普通攻击", "attack", app.select_skill.bind("attack"), app.command_box, acted, app.mode == "action" and app.chosen_skill == "attack")
	var learned: Array = D.CLASSES[u.class_id].skills.filter(func(id: String) -> bool: return int(u.skills.get(id, 0)) > 0)
	for id: String in learned.slice(0, 2):
		var skill: Dictionary = D.SKILLS[id]
		var icon: String = "bow" if skill.get("bow", false) else {"buff": "shield", "magic": "magic", "heal": "heart", "revive": "heart", "physical": "attack"}.get(skill.type, "skill")
		hud_command(str(skill.name), icon, app.select_skill.bind(id), app.command_box, acted or int(u.mp) < int(skill.mp), app.mode == "action" and app.chosen_skill == id, "法力 %d · 射程 %d" % [skill.mp, skill.range])
	if learned.size() < 2:
		hud_command("职业技能", "skill", show_skills, app.command_box, acted, false)
	hud_command("道具", "item", show_items, app.command_box, acted, app.mode == "action" and app.chosen_skill in ["potion", "revive_item"])
	hud_command("待机", "wait", app.end_player_turn, app.command_box, not mine, false, "按当前预览朝向结束行动")
	app.end_action_button.disabled = not mine

func show_battle_log() -> void:
	var body := kit.open_modal("战斗记录", 660)
	var log := RichTextLabel.new()
	log.custom_minimum_size.y = 290
	log.scroll_following = true
	var lines: PackedStringArray = []
	for entry in app.battle.log:
		lines.append(format_log(entry))
	log.text = "\n".join(lines) if not lines.is_empty() else "暂无战斗记录。"
	body.add_child(log)
	kit.button("返回", app.close_modal, body)
	kit.focus_first(app.modal)

func show_idle_forecast(u: Dictionary) -> void:
	kit.clean_children(app.forecast_box)
	app.view.trajectory({}, {}, false)
	app.terrain_label = null
	app.movement_cost_label = null
	app.forecast_box.add_child(kit.label("行动预测", 24, HUD.LIGHT))
	hud_rule(app.forecast_box)
	if u.team != "player":
		app.forecast_box.add_child(kit.label("敌方行动" if u.team == "enemy" else "乡民撤离", 21, UiKit.PAPER))
	elif app.mode == "move":
		app.forecast_box.add_child(kit.label("移动", 21, UiKit.PAPER))
		app.forecast_box.add_child(kit.label("选择蓝色范围内的地格。", 16, HUD.BRASS))
		hud_rule(app.forecast_box)
		app.forecast_box.add_child(kit.label("移动上限    %d" % int(C.stats(u).move), 17))
		app.movement_cost_label = kit.label("", 17)
		app.forecast_box.add_child(app.movement_cost_label)
	else:
		var skill: Dictionary = D.SKILLS[app.chosen_skill]
		app.forecast_box.add_child(kit.label(str(skill.name), 21, UiKit.PAPER))
		app.forecast_box.add_child(kit.label("选择目标后查看结果。", 16, HUD.BRASS))
		hud_rule(app.forecast_box)
		var reach: int = maxi(int(skill.range), int(C.stats(u).range)) if app.chosen_skill == "attack" else int(skill.range)
		app.forecast_box.add_child(kit.label("基础射程 %d    法力 %d" % [reach, skill.mp], 17))
	hud_rule(app.forecast_box)
	app.terrain_label = kit.label("", 16, HUD.BRASS)
	app.forecast_box.add_child(app.terrain_label)
	update_hover_info(app.hovered.x, app.hovered.y)
	if app.debug_game:
		hud_button("调试：自动执行本行动", func() -> void:
			C.ai_turn(app.battle)
			app.after_action([]), app.forecast_box)
		hud_button("调试：本关胜利", func() -> void:
			app.battle.outcome = "victory"
			app.resolve_battle(), app.forecast_box)
		hud_button("调试：本关失败", func() -> void:
			app.battle.outcome = "defeat"
			app.resolve_battle(), app.forecast_box)

func show_forecast(target: Dictionary) -> void:
	var u: Dictionary = app.active()
	var plan: Dictionary = C.best_attack_plan(app.battle, u, target, app.chosen_skill)
	var p: Dictionary = plan.get("preview", C.preview(app.battle, u, target, app.chosen_skill))
	app.pending_plan = plan
	app.target_id = str(target.id)
	kit.clean_children(app.forecast_box)
	app.terrain_label = null
	app.movement_cost_label = null
	var needs_move: bool = bool(plan.get("needs_move", false))
	app.view.preview_move(u, plan.get("path", []) if needs_move else [])
	app.forecast_box.add_child(kit.label("移动并行动预测" if needs_move else "行动预测", 24, HUD.LIGHT))
	hud_rule(app.forecast_box)
	var head := kit.row(app.forecast_box)
	head.add_child(hud_portrait(target, 62))
	var names := VBoxContainer.new()
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.add_theme_constant_override("separation", 3)
	head.add_child(names)
	names.add_child(kit.label(str(target.name), 22))
	names.add_child(kit.label(str(D.SKILLS[app.chosen_skill].name), 17, HUD.BRASS))
	hud_rule(app.forecast_box)
	if bool(plan.get("valid", false)):
		if needs_move:
			var steps: int = maxi(1, (plan.get("path", []) as Array).size() - 1)
			app.forecast_box.add_child(kit.label("自动移动 %d 格后攻击 · 再次点击目标执行" % steps, 15, HUD.CYAN))
		else:
			app.forecast_box.add_child(kit.label("再次点击目标或点下方确认执行", 15, HUD.BRASS))
		app.forecast_box.add_child(kit.label("成功率　%d%%" % int(p.hit), 26, UiKit.GOLD))
		if int(p.heal) > 0:
			app.forecast_box.add_child(kit.label("恢复生命　%d" % int(p.heal), 22))
		elif D.SKILLS[app.chosen_skill].type in ["physical", "magic"]:
			var damage := "预计伤害　%d" % int(p.damage)
			app.forecast_box.add_child(kit.label(damage + " · 击倒" if p.kill else damage, 22, UiKit.RED if p.kill else UiKit.PAPER))
		var detail := "消耗法力　%d" % int(D.SKILLS[app.chosen_skill].mp)
		if int(p.critical) > 0:
			detail += "     暴击 %d%%" % int(p.critical)
		var metrics := kit.label(detail, 16, HUD.BRASS)
		metrics.tooltip_text = "预计伤害未计入暴击加成。" if int(p.critical) > 0 else ""
		metrics.mouse_filter = Control.MOUSE_FILTER_PASS
		app.forecast_box.add_child(metrics)
		hud_button("确认移攻" if needs_move else "确认执行", app.execute_target, app.forecast_box)
	else:
		app.forecast_box.add_child(kit.label(str(plan.get("reason", p.reason)), 20, UiKit.RED))
	hud_button("取消选择", app.refresh_battle, app.forecast_box)
	var origin: Dictionary = plan.get("move_to", u) if needs_move else u
	app.view.trajectory(origin, target, bool(plan.get("valid", false)))

func update_hover_info(x: int, z: int) -> void:
	app.hovered = Vector2i(x, z)
	if app.screen != "battle" or not is_instance_valid(app.terrain_label):
		return
	var tile: Dictionary = C.tile(app.battle, x, z)
	var path: Dictionary = app.movement_options.get("%d,%d" % [x, z], {})
	if is_instance_valid(app.movement_cost_label):
		var cost: int = int(path.get("cost", 0))
		app.movement_cost_label.text = "移动消耗    %d" % cost if cost > 0 else ("该地格不可达" if not tile.is_empty() and path.is_empty() else "移动消耗    —")
		if bool(app.active().get("moved", false)):
			app.movement_cost_label.text = "本次行动已移动"
		app.view.preview_move(app.active(), path.get("path", []))
	if tile.is_empty():
		app.terrain_label.text = "目标地形    —"
		return
	var terrain: Dictionary = D.TERRAINS[tile.type]
	var detail: String = ""
	for u: Dictionary in app.battle.units:
		if int(u.x) == x and int(u.z) == z and not u.get("removed", false):
			detail = "\n%s · HP %d/%d  MP %d" % [u.name, u.hp, C.stats(u).hp, u.mp]
			if int(u.hp) <= 0:
				detail += " 救援倒计时%d" % int(u.down)
			break
	app.terrain_label.text = "目标地形    %s · 高度 %d\n效果    %s%s" % [terrain.name, tile.h, terrain.effect, detail]

func update_facing_preview(u: Dictionary) -> void:
	if u.team != "player":
		app.end_action_button.text = "结束行动"
		app.view.preview_facing(-1)
		return
	var direction: int = app.end_facing(u)
	var marker: String = app.FACING_NAMES[direction]
	app.end_action_button.text = "结束行动  " + marker
	app.view.preview_facing(direction)

func show_ai_banner(text: String) -> void:
	if not is_instance_valid(app.ai_banner_label):
		return
	var panel: Control = app.ai_banner_label.get_parent() as Control
	if text.is_empty():
		if panel != null:
			panel.hide()
		return
	app.ai_banner_label.text = text
	if panel != null:
		panel.show()

func show_skills() -> void:
	var v: VBoxContainer = kit.open_modal("职业技能", 670)
	var u: Dictionary = app.active()
	for id: String in D.CLASSES[u.class_id].skills:
		var skill: Dictionary = D.SKILLS[id]
		var rank: int = int(u.skills.get(id, 0))
		kit.button("%s　Lv.%d　MP %d　射程%d" % [skill.name, rank, skill.mp, skill.range], func() -> void: app.select_skill(id), v, rank <= 0 or int(u.mp) < int(skill.mp))
	v.add_child(kit.label("灰色技能需要在营地学习，或当前法力不足。", 16, UiKit.MUTED))
	kit.button("返回", app.close_modal, v)
	kit.focus_first(app.modal)

func show_items() -> void:
	var v: VBoxContainer = kit.open_modal("行囊", 560)
	for id: String in ["potion", "revive_item"]:
		var count: int = int(app.battle.get("inventory", {}).get(id, 0))
		kit.button("%s　×%d" % ["治疗药" if id == "potion" else "复苏药", count], func() -> void: app.select_skill(id), v, count <= 0)
	kit.button("返回", app.close_modal, v)
	kit.focus_first(app.modal)

func show_rewind() -> void:
	if app.action_lock > 0.0:
		return
	var v: VBoxContainer = kit.open_modal("战术回溯", 650)
	v.add_child(kit.label("还原行动前的战场与随机状态；已经使用的回溯次数不会返还。", 18, UiKit.MUTED))
	for i: int in mini(8, app.battle.history.size()):
		kit.button("回到 %d 次己方行动之前" % (i + 1), func() -> void: app.apply_rewind(i + 1), v, int(app.battle.rewinds_left) <= 0)
	kit.button("取消", app.close_modal, v)
	kit.focus_first(app.modal)

func format_log(entry) -> String:
	if not entry is Dictionary:
		return str(entry)
	var a: Dictionary = app.unit_by_id(str(entry.get("actor", "")))
	var t: Dictionary = app.unit_by_id(str(entry.get("target", "")))
	var actor: String = str(a.get("name", "战场"))
	var target: String = str(t.get("name", ""))
	var amount: int = int(entry.get("amount", 0))
	match str(entry.get("type", "")):
		"move": return actor + "移动到新的位置。"
		"attack": return actor + "向" + target + "发动攻击。"
		"cast": return actor + "施展技能。"
		"hit": return (target + "闪避了攻击。") if amount == 0 else "%s受到%d点伤害。" % [target, amount]
		"critical": return actor + "打出了暴击。"
		"heal": return "%s恢复%d点生命。" % [target, amount]
		"down": return target + "倒地，救援计时开始。"
		"card": return actor + ("打开物资箱，获得80金币。" if str(entry.get("element", "")) == "gold" else "拾取了增益卡片。")
		"recruit": return target + ("接受了说服，加入我方。" if amount > 0 else "拒绝了说服。")
		"level": return "%s升至%d级。" % [actor, amount]
		"phase": return "奥雷利乌斯折断权杖并反转储灯阵。"
		"retreat": return target + "撤离了战场。"
		"death": return target + "永久阵亡。"
		"chest": return actor + "打开了物资箱。"
	return actor + "完成行动。"

func goal_text() -> String:
	match int(app.battle.level_index):
		2: return "乡民撤离 %d / 2 · 击败收债队长" % int(app.battle.goal.get("rescued", 0))
		3: return "城门占领 %d / 3 · 或击败赫伯特" % int(app.battle.goal.get("gate_count", 0))
		4: return "击败奥雷利乌斯的两个阶段"
		_: return str(D.LEVELS[int(app.battle.level_index)].objective)
