extends RefCounted

## 战斗 HUD：通透层次布局、WT 队列、流线名册卡、紧凑单位状态、数据核心行动预测与底部指令 Dock。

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

	# 1. 左上角：通透渐隐战局横幅
	var title: VBoxContainer = hud_frame(Rect2(0, 0, 0, 0), Vector4(16, 12, 344, 92), "banner", Vector4(24, 10, 20, 10))
	title.add_theme_constant_override("separation", 3)
	var lvl: Dictionary = D.LEVELS[int(app.battle.level_index)]
	title.add_child(kit.label(str(lvl.name), 23, HUD.GOLD_BRIGHT))
	app.objective_label = kit.label("", 14, UiKit.PAPER)
	title.add_child(app.objective_label)

	# 2. 顶部中央：WT 行动顺序底座
	var order: VBoxContainer = hud_frame(Rect2(0.5, 0, 0, 0), Vector4(-316, 10, 316, 98), "dock", Vector4(14, 8, 14, 8))
	app.order_box = kit.row(order)
	app.order_box.alignment = BoxContainer.ALIGNMENT_CENTER
	app.order_box.add_theme_constant_override("separation", 7)

	# 3. 敌方/友军 AI 行动提示横幅
	var ai_banner_panel := PanelContainer.new()
	ai_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ai_sb := kit.box(Color(0.20, 0.08, 0.06, 0.94), Color("e6896b"), 2, 6, 16, 6)
	ai_sb.shadow_color = Color(0, 0, 0, 0.45)
	ai_sb.shadow_size = 8
	ai_banner_panel.add_theme_stylebox_override("panel", ai_sb)
	hud_place(ai_banner_panel, Rect2(0.5, 0, 0, 0), Vector4(-260, 106, 260, 146))
	app.ai_banner_label = kit.label("", 18, Color("ffe8c2"))
	app.ai_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	app.ai_banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ai_banner_panel.add_child(app.ai_banner_label)
	ai_banner_panel.hide()
	app.ai_pending_turn = {}

	# 4. 右上角：紧凑精致工具按钮组
	var menus := HBoxContainer.new()
	menus.add_theme_constant_override("separation", 8)
	hud_place(menus, Rect2(1, 0, 0, 0), Vector4(-218, 14, -14, 60))
	hud_command("", "log", show_battle_log, menus, false, false, "战斗记录")
	hud_command("", "rewind", show_rewind, menus, false, false, "战术回溯 [R]")
	hud_command("", "help", app.show_help, menus, false, false, "操作说明")
	hud_command("", "menu", app.show_pause, menus, false, false, "菜单与设置 [Esc]")

	# 5. 左侧上部：我方队伍快览名册（完全使用 Container 排版，零溢出）
	var roster_scroll := ScrollContainer.new()
	roster_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	roster_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	roster_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	hud_place(roster_scroll, Rect2(0, 0, 0, 1), Vector4(14, 106, 164, -278))
	app.roster_box = VBoxContainer.new()
	app.roster_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	app.roster_box.add_theme_constant_override("separation", 6)
	roster_scroll.add_child(app.roster_box)

	# 6. 左下角：紧凑精致当前单位状态卡（彻底释放左侧战场视野）
	app.battle_panel = hud_frame(Rect2(0, 1, 0, 0), Vector4(14, -268, 344, -14), "panel", Vector4(16, 14, 16, 14))
	app.battle_panel.add_theme_constant_override("separation", 6)

	# 7. 右侧：行动预测与地形信息卡
	app.forecast_box = hud_frame(Rect2(1, 0.14, 0, 0), Vector4(-288, 0, -14, 486 if app.debug_game else 396), "panel", Vector4(16, 14, 16, 14))
	app.forecast_box.add_theme_constant_override("separation", 6)

	# 8. 底部中央：旗舰指令 Dock（居中略右移，在 1440px 下左缘 414 > 344，右缘 1026 < 1216，绝不碰撞）
	var dock: VBoxContainer = hud_frame(Rect2(0.5, 1, 0, 0), Vector4(-306, -108, 306, -14), "dock", Vector4(14, 9, 14, 9))
	app.command_box = kit.row(dock)
	app.command_box.alignment = BoxContainer.ALIGNMENT_CENTER
	app.command_box.add_theme_constant_override("separation", 8)

	# 9. 右下角：鎏金「结束行动」主按钮
	var end := HBoxContainer.new()
	hud_place(end, Rect2(1, 1, 0, 0), Vector4(-214, -92, -14, -22))
	app.end_action_button = hud_command("结束行动", "wait", app.end_player_turn, end, false, true, "默认朝向上次目标，方向键可调整")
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

func hud_frame(anchor: Rect2, offsets: Vector4, kind: String = "panel", padding: Vector4 = Vector4(16, 12, 16, 12)) -> VBoxContainer:
	var panel := HUD.new(kind)
	hud_place(panel, anchor, offsets)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var inset := MarginContainer.new()
	panel.add_child(inset)
	inset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inset.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inset.add_theme_constant_override("margin_left", int(padding.x))
	inset.add_theme_constant_override("margin_top", int(padding.y))
	inset.add_theme_constant_override("margin_right", int(padding.z))
	inset.add_theme_constant_override("margin_bottom", int(padding.w))
	var content := VBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 6)
	inset.add_child(content)
	return content

func hud_rule(parent: Node) -> void:
	kit.rule(parent, HUD.BRASS, 8)

func hud_button(text: String, fn: Callable, parent: Node, disabled: bool = false, icon: String = "", primary: bool = false) -> Button:
	var b := kit.button(text, fn, parent, disabled, "primary" if primary else "default")
	b.custom_minimum_size.y = 36
	b.add_theme_font_size_override("font_size", 16)
	if not primary:
		b.add_theme_color_override("font_color", HUD.LIGHT)
		b.add_theme_color_override("font_disabled_color", Color("8a7c6d"))
		for state: String in ["normal", "hover", "pressed", "focus", "disabled"]:
			var style := kit.box(Color("1c1612"), Color("634d36"), 1, 5, 10, 4)
			style.content_margin_left = 36 if not icon.is_empty() else 10
			match state:
				"hover", "pressed":
					style.bg_color = Color("362519")
					style.border_color = HUD.GOLD
				"focus":
					style.bg_color = Color.TRANSPARENT
					style.border_color = HUD.CYAN
					style.set_border_width_all(2)
				"disabled":
					style.bg_color = Color("13100e")
					style.border_color = Color("392e25")
			b.add_theme_stylebox_override(state, style)
	if not icon.is_empty():
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var glyph := HUD.new(icon, HUD.SHADE.lightened(0.2) if disabled else HUD.GOLD)
		b.add_child(glyph)
		glyph.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
		glyph.offset_left = 9
		glyph.offset_right = 29
		glyph.offset_top = -10
		glyph.offset_bottom = 10
	return b

func hud_command(text: String, icon: String, fn: Callable, parent: Node, disabled: bool, selected: bool, hint: String = "", mp_cost: int = 0) -> Button:
	var b := hud_button(text, fn, parent, disabled)
	var compact: bool = parent != app.command_box
	b.custom_minimum_size = Vector2(44, 44) if compact else Vector2(82, 74)
	b.tooltip_text = hint
	var tint: Color
	if disabled:
		tint = Color("554539")
	elif selected:
		tint = HUD.GOLD_BRIGHT if compact and not text.is_empty() else HUD.CYAN
	else:
		tint = HUD.BRASS
	var frame := HUD.new("round" if compact else "tile", tint)
	b.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.show_behind_parent = true
	if selected and not disabled:
		var mat := kit.sheen_material()
		if mat != null:
			frame.material = mat
	var font_col: Color = (HUD.GOLD_BRIGHT if compact and not text.is_empty() else HUD.CYAN) if (selected and not disabled) else (Color("7d6f61") if disabled else HUD.LIGHT)
	b.add_theme_color_override("font_color", font_col)
	b.add_theme_font_size_override("font_size", 14 if not compact else 20)
	for state: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		var style: StyleBoxFlat = b.get_theme_stylebox(state).duplicate()
		style.bg_color = Color.TRANSPARENT
		if state in ["normal", "disabled"]:
			style.border_color = Color.TRANSPARENT
		style.content_margin_top = 42 if not compact else 3
		style.content_margin_left = 4
		style.content_margin_right = 4
		style.content_margin_bottom = 4
		b.add_theme_stylebox_override(state, style)
	var glyph := HUD.new(icon, Color("6b5c4e") if disabled else (HUD.GOLD_BRIGHT if selected else HUD.LIGHT))
	b.add_child(glyph)
	glyph.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	if compact and not text.is_empty():
		b.add_theme_font_size_override("font_size", 21)
		b.add_theme_constant_override("outline_size", 3)
		b.add_theme_color_override("font_outline_color", Color("140f0c"))
		for state: String in ["normal", "hover", "pressed", "focus", "disabled"]:
			var style: StyleBoxFlat = b.get_theme_stylebox(state)
			style.content_margin_left = 46
			style.content_margin_top = 4
		glyph.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
		glyph.offset_left = 15
		glyph.offset_right = 41
		glyph.offset_top = -13
		glyph.offset_bottom = 13
	else:
		var radius: float = 11.0 if compact else 15.0
		var top_y: float = 11.0 if compact else 8.0
		glyph.offset_left = -radius
		glyph.offset_right = radius
		glyph.offset_top = top_y
		glyph.offset_bottom = top_y + radius * 2.0
	if mp_cost > 0 and not compact:
		var mp_badge := Label.new()
		mp_badge.text = str(mp_cost)
		mp_badge.add_theme_font_size_override("font_size", 11)
		mp_badge.add_theme_color_override("font_color", HUD.ICE if not disabled else Color("6c767c"))
		mp_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mp_badge.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		mp_badge.offset_left = -22
		mp_badge.offset_right = -5
		mp_badge.offset_top = 3
		mp_badge.offset_bottom = 18
		mp_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		b.add_child(mp_badge)
	return b

func hud_portrait(unit: Dictionary, pixels: int) -> TextureRect:
	var unit_id: String = str(unit.get("id", ""))
	var portrait_id: String = unit_id if (not unit_id.is_empty() and ResourceLoader.exists("res://assets/portraits/%s-normal.png" % unit_id)) else str(unit.get("char_id", ""))
	var face := kit.portrait(portrait_id, "normal", pixels)
	if face.texture is AtlasTexture:
		var sprite: AtlasTexture = face.texture
		sprite.region = Rect2(3, 100, 24, 24)
	return face

func hud_resource(parent: Node, icon: String, label_prefix: String, value: String, current: int, maximum: int, color: Color) -> void:
	var line := kit.row(parent)
	line.add_theme_constant_override("separation", 6)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	var glyph := HUD.new(icon, color.lightened(0.22))
	glyph.custom_minimum_size = Vector2(16, 16)
	line.add_child(glyph)
	var tag := kit.label(label_prefix, 12, color.lightened(0.45))
	tag.custom_minimum_size.x = 24
	tag.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	line.add_child(tag)
	var bar := kit.stat_bar(float(current), float(maximum), color, 10)
	line.add_child(bar)
	var count := kit.label(value, 13, UiKit.PAPER)
	count.custom_minimum_size.x = 64
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	count.size_flags_horizontal = Control.SIZE_SHRINK_END
	line.add_child(count)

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
		var is_current: bool = i == 0 and unit == u
		var card := VBoxContainer.new()
		card.add_theme_constant_override("separation", 2)
		card.alignment = BoxContainer.ALIGNMENT_CENTER
		app.order_box.add_child(card)
		var tint: Color = (HUD.CYAN if unit.team == "player" else HUD.CRIMSON) if is_current else (Color("be6b52") if unit.team == "enemy" else (Color("8ec28d") if unit.team == "neutral" else HUD.BRASS))
		var tile_btn := Button.new()
		tile_btn.custom_minimum_size = Vector2(60, 52) if is_current else Vector2(52, 46)
		tile_btn.tooltip_text = "%s · %s (点击查看)" % [unit.name, D.CLASSES[unit.class_id].name]
		tile_btn.focus_mode = Control.FOCUS_NONE
		tile_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for st_name: String in ["normal", "hover", "pressed", "focus", "disabled"]:
			tile_btn.add_theme_stylebox_override(st_name, StyleBoxEmpty.new())
		tile_btn.pressed.connect(func() -> void: inspect_battle_unit(str(unit.id)))
		card.add_child(tile_btn)
		var tile := HUD.new("tile", tint)
		tile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		tile.show_behind_parent = true
		tile_btn.add_child(tile)
		var face := hud_portrait(unit, 0)
		tile_btn.add_child(face)
		face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		face.offset_left = 4
		face.offset_right = -4
		face.offset_top = 4
		face.offset_bottom = -5
		var max_hp: int = maxi(1, int(C.stats(unit).hp))
		var hp_strip := kit.stat_bar(float(unit.hp), float(max_hp), HUD.EMERALD if unit.team == "player" else HUD.CRIMSON, 4)
		hp_strip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		hp_strip.offset_left = 6
		hp_strip.offset_right = -6
		hp_strip.offset_top = -6
		hp_strip.offset_bottom = -2
		tile_btn.add_child(hp_strip)
		var wt_str: String = "▶ 当前" if is_current else ("WT %d" % maxi(0, int(unit.ready_at) - int(app.battle.time)))
		var timing := kit.label(wt_str, 12, tint.lightened(0.25))
		timing.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card.add_child(timing)

	for ally: Dictionary in app.battle.units:
		if ally.team != "player" or ally.removed:
			continue
		var selected: bool = str(ally.id) == app.inspected_unit_id if not app.inspected_unit_id.is_empty() else ally == u
		var entry := hud_button("", inspect_battle_unit.bind(str(ally.id)), app.roster_box)
		entry.custom_minimum_size = Vector2(144, 58)
		entry.tooltip_text = "查看 %s 状态" % str(ally.name)
		var tile := HUD.new("tile", HUD.CYAN if selected else HUD.BRASS)
		entry.add_child(tile)
		tile.show_behind_parent = true
		tile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		for st_name: String in ["normal", "hover", "pressed", "focus"]:
			var empty := StyleBoxEmpty.new()
			empty.content_margin_left = 7
			empty.content_margin_right = 8
			empty.content_margin_top = 6
			empty.content_margin_bottom = 6
			entry.add_theme_stylebox_override(st_name, empty)

		var hbox := HBoxContainer.new()
		hbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		hbox.offset_left = 7
		hbox.offset_right = -8
		hbox.offset_top = 6
		hbox.offset_bottom = -6
		hbox.add_theme_constant_override("separation", 7)
		hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		entry.add_child(hbox)

		var face := hud_portrait(ally, 44)
		face.custom_minimum_size = Vector2(44, 44)
		face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_child(face)

		var meta := VBoxContainer.new()
		meta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		meta.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		meta.add_theme_constant_override("separation", 2)
		meta.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_child(meta)

		var name_lbl := kit.label(str(ally.name), 14, HUD.GOLD_BRIGHT if selected else HUD.LIGHT)
		name_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		meta.add_child(name_lbl)

		var max_hp: int = maxi(1, int(C.stats(ally).hp))
		var ratio: float = float(ally.hp) / float(max_hp)
		var hp_col: Color = HUD.CRIMSON if ratio <= 0.3 else (HUD.GOLD if ratio <= 0.6 else HUD.EMERALD)
		var hp_lbl := kit.label("%d/%d" % [ally.hp, max_hp], 12, UiKit.RED if int(ally.hp) <= 0 else UiKit.MUTED)
		hp_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		hp_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		meta.add_child(hp_lbl)
		meta.add_child(kit.stat_bar(float(ally.hp), float(max_hp), hp_col, 5))

		if int(ally.hp) <= 0:
			face.modulate = Color("8a7c70")

func inspect_battle_unit(id: String) -> void:
	app.inspected_unit_id = "" if id == str(app.active().get("id", "")) or id == app.inspected_unit_id else id
	refresh_battle_roster(app.active())
	refresh_unit_panel(app.active())

func refresh_unit_panel(current: Dictionary) -> void:
	kit.clean_children(app.battle_panel)
	var u: Dictionary = current if app.inspected_unit_id.is_empty() else app.unit_by_id(app.inspected_unit_id)
	if u.is_empty():
		return
	var st: Dictionary = C.stats(u)
	var cls: Dictionary = D.CLASSES[u.class_id]

	# 顶部：镶金头像 + 姓名/职业/元素标签
	var head := kit.row(app.battle_panel)
	head.add_theme_constant_override("separation", 10)
	var frame_tint: Color = HUD.CRIMSON if u.team == "enemy" else (HUD.CYAN if app.inspected_unit_id.is_empty() else HUD.GOLD)
	head.add_child(kit.framed_portrait(str(u.char_id), "normal", 76, frame_tint))

	var detail := VBoxContainer.new()
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.alignment = BoxContainer.ALIGNMENT_CENTER
	detail.add_theme_constant_override("separation", 4)
	head.add_child(detail)

	detail.add_child(kit.label(str(u.name), 23, HUD.GOLD_BRIGHT))
	detail.add_child(kit.label("Lv.%d  %s" % [u.level, cls.name], 15, UiKit.PAPER))
	var badges := kit.row(detail)
	badges.add_theme_constant_override("separation", 6)
	var el_col: Color = kit.element_color(str(u.element))
	badges.add_child(kit.pill(kit.element_name(str(u.element)), Color(el_col, 0.16), el_col, el_col.lightened(0.25), 12))
	badges.add_child(kit.pill(kit.alignment_name(str(u.alignment)), Color(0.16, 0.14, 0.12, 0.8), HUD.BRASS, UiKit.MUTED, 12))

	# HP / MP 资源条
	hud_resource(app.battle_panel, "heart", "HP", "%d/%d" % [u.hp, st.hp], u.hp, st.hp, Color("c85c48"))
	hud_resource(app.battle_panel, "mana", "MP", "%d/%d" % [u.mp, st.mp], u.mp, st.mp, Color("5bb2d6"))

	# 四格属性速览胶囊
	var stat_row := kit.row(app.battle_panel)
	stat_row.add_theme_constant_override("separation", 6)
	for pair: Array in [["攻", st.power], ["防", st.defense], ["移", st.move], ["跳", st.jump]]:
		var cell := kit.card_panel(stat_row, Color(0.10, 0.085, 0.072, 0.9), Color("4f3d2c"), 6, 4)
		var lbl := kit.label("%s %d" % [pair[0], int(pair[1])], 14, HUD.LIGHT)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell.add_child(lbl)

	# 职业特性或状态警告
	var passive_lbl := kit.label("特性 · %s" % str(D.PASSIVE_NAMES.get(cls.passive, "")), 13, UiKit.MUTED)
	passive_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	app.battle_panel.add_child(passive_lbl)

	if int(u.hp) <= 0:
		var down_pill := kit.pill("倒地 · 救援倒计时 %d" % int(u.down), Color(0.32, 0.09, 0.08, 0.92), UiKit.RED, Color("ffd7ce"), 13)
		app.battle_panel.add_child(down_pill)

	if not app.inspected_unit_id.is_empty():
		hud_button("返回行动单位", inspect_battle_unit.bind(app.inspected_unit_id), app.battle_panel, false, "rewind")
	elif u.team != "player":
		app.battle_panel.add_child(kit.label("敌方正在行动…" if u.team == "enemy" else "乡民正在撤离…", 15, UiKit.RED))

func refresh_commands(u: Dictionary) -> void:
	kit.clean_children(app.command_box)
	var mine: bool = u.team == "player"
	var acted: bool = not mine or bool(u.acted)
	hud_command("移动", "move", app.choose_mode.bind("move"), app.command_box, not mine or bool(u.moved), app.mode == "move", "选择蓝色可达地格移动")
	hud_command("普通攻击", "attack", app.select_skill.bind("attack"), app.command_box, acted, app.mode == "action" and app.chosen_skill == "attack", "使用武器攻击目标")
	var learned: Array = D.CLASSES[u.class_id].skills.filter(func(id: String) -> bool: return int(u.skills.get(id, 0)) > 0)
	for id: String in learned.slice(0, 2):
		var skill: Dictionary = D.SKILLS[id]
		var icon: String = "bow" if skill.get("bow", false) else {"buff": "shield", "magic": "magic", "heal": "heart", "revive": "heart", "physical": "attack"}.get(skill.type, "skill")
		hud_command(str(skill.name), icon, app.select_skill.bind(id), app.command_box, acted or int(u.mp) < int(skill.mp), app.mode == "action" and app.chosen_skill == id, "法力 %d · 射程 %d" % [skill.mp, skill.range], int(skill.mp))
	if learned.size() < 2:
		hud_command("职业技能", "skill", show_skills, app.command_box, acted, false, "查看已学与职业技能")
	hud_command("道具", "item", show_items, app.command_box, acted, app.mode == "action" and app.chosen_skill in ["potion", "revive_item"], "使用行囊补给")
	hud_command("说服", "persuade", app.select_skill.bind("persuade"), app.command_box, acted, app.mode == "action" and app.chosen_skill == "persuade", "靠近并说服可招募单位")
	app.end_action_button.disabled = not mine

func show_battle_log() -> void:
	var body := kit.open_modal("战斗记录", 680)
	var log := RichTextLabel.new()
	log.custom_minimum_size.y = 320
	log.scroll_following = true
	log.add_theme_font_size_override("normal_font_size", 18)
	log.add_theme_constant_override("line_separation", 6)
	var lines: PackedStringArray = []
	for entry in app.battle.log:
		lines.append("◆ " + format_log(entry))
	log.text = "\n".join(lines) if not lines.is_empty() else "暂无战斗记录。"
	body.add_child(log)
	kit.button("返回", app.close_modal, body, false, "primary")
	kit.focus_first(app.modal)

func show_idle_forecast(u: Dictionary) -> void:
	kit.clean_children(app.forecast_box)
	app.view.trajectory({}, {}, false)
	app.terrain_label = null
	app.movement_cost_label = null
	app.forecast_box.add_child(kit.label("行动预测", 21, HUD.GOLD_BRIGHT))
	hud_rule(app.forecast_box)
	if u.team != "player":
		app.forecast_box.add_child(kit.label("敌方行动" if u.team == "enemy" else "乡民撤离", 19, UiKit.PAPER))
	elif app.mode == "move":
		var mode_card := kit.card_box(app.forecast_box, HUD.CYAN, 12, 8)
		mode_card.add_child(kit.label("移动模式", 18, HUD.CYAN))
		mode_card.add_child(kit.label("点选蓝色范围内的地格移动，或直接点敌方快捷攻防。", 14, UiKit.MUTED))
		var mv_row := kit.row(mode_card)
		mv_row.add_child(kit.pill("移动力 %d" % int(C.stats(u).move), Color(0.11, 0.16, 0.19, 0.9), HUD.CYAN, HUD.CYAN, 13))
		app.movement_cost_label = kit.label("移动消耗  —", 14, UiKit.PAPER)
		app.movement_cost_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		mv_row.add_child(app.movement_cost_label)
	else:
		var skill: Dictionary = D.SKILLS[app.chosen_skill]
		var sk_card := kit.card_box(app.forecast_box, HUD.GOLD, 12, 8)
		sk_card.add_child(kit.label(str(skill.name), 19, HUD.GOLD_BRIGHT))
		sk_card.add_child(kit.label("点选目标格查看命中与预期结果。", 14, UiKit.MUTED))
		var reach: int = maxi(int(skill.range), int(C.stats(u).range)) if app.chosen_skill == "attack" else int(skill.range)
		var pills := kit.row(sk_card)
		pills.add_child(kit.pill("射程 %d" % reach, Color(0.16, 0.13, 0.10, 0.9), HUD.BRASS, HUD.LIGHT, 13))
		pills.add_child(kit.pill("法力 %d" % int(skill.mp), Color(0.08, 0.14, 0.18, 0.9), HUD.ICE, HUD.ICE, 13))

	var terrain_card := kit.card_box(app.forecast_box, Color("5a4836"), 12, 8)
	app.terrain_label = kit.label("地形  —", 14, UiKit.PAPER)
	terrain_card.add_child(app.terrain_label)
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
	app.forecast_box.add_child(kit.label("移动并行动预测" if needs_move else "行动预测", 21, HUD.GOLD_BRIGHT))
	hud_rule(app.forecast_box)

	var head := kit.row(app.forecast_box)
	head.add_theme_constant_override("separation", 9)
	head.add_child(kit.framed_portrait(str(target.char_id), "normal", 56, HUD.CRIMSON if target.team == "enemy" else HUD.BRASS))
	var names := VBoxContainer.new()
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.add_theme_constant_override("separation", 2)
	head.add_child(names)
	names.add_child(kit.label(str(target.name), 20, UiKit.PAPER))
	names.add_child(kit.label(str(D.SKILLS[app.chosen_skill].name), 15, HUD.GOLD))

	if bool(plan.get("valid", false)):
		if needs_move:
			var steps: int = maxi(1, (plan.get("path", []) as Array).size() - 1)
			app.forecast_box.add_child(kit.label("将先移动 %d 格再出手 · 再次点击确认" % steps, 13, HUD.CYAN))
		else:
			app.forecast_box.add_child(kit.label("再次点击目标或点下方确认执行", 13, UiKit.MUTED))

		# 核心结果双格卡片（左命中，右伤害/治疗）
		var metrics_row := kit.row(app.forecast_box)
		metrics_row.add_theme_constant_override("separation", 8)
		var hit_card := kit.card_box(metrics_row, HUD.GOLD, 10, 7)
		var hit_t := kit.label("命中率", 12, UiKit.MUTED)
		hit_t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hit_card.add_child(hit_t)
		var hit_v := kit.label("%d%%" % int(p.hit), 25, HUD.GOLD_BRIGHT)
		hit_v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hit_card.add_child(hit_v)

		if int(p.heal) > 0:
			var heal_card := kit.card_box(metrics_row, HUD.EMERALD, 10, 7)
			var ht := kit.label("预计恢复", 12, UiKit.MUTED)
			ht.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			heal_card.add_child(ht)
			var hv := kit.label("+%d" % int(p.heal), 25, HUD.EMERALD)
			hv.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			heal_card.add_child(hv)
		elif D.SKILLS[app.chosen_skill].type in ["physical", "magic"]:
			var dmg_card := kit.card_box(metrics_row, HUD.CRIMSON if p.kill else HUD.BRASS, 10, 7)
			var dt := kit.label("预计伤害", 12, UiKit.MUTED)
			dt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			dmg_card.add_child(dt)
			var dv := kit.label(str(int(p.damage)), 25, UiKit.RED if p.kill else UiKit.PAPER)
			dv.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			dmg_card.add_child(dv)

		if p.kill:
			app.forecast_box.add_child(kit.pill("★ 致命一击 · 可击倒目标", Color(0.32, 0.08, 0.07, 0.94), UiKit.RED, Color("ffd9cf"), 13))

		var sub_detail := "消耗法力 %d" % int(D.SKILLS[app.chosen_skill].mp)
		if int(p.critical) > 0:
			sub_detail += "  ·  暴击 %d%%" % int(p.critical)
		var metrics := kit.label(sub_detail, 14, UiKit.MUTED)
		metrics.tooltip_text = "预计伤害未计入暴击加成。" if int(p.critical) > 0 else ""
		metrics.mouse_filter = Control.MOUSE_FILTER_PASS
		app.forecast_box.add_child(metrics)
		hud_button("确认移攻" if needs_move else "确认执行", app.execute_target, app.forecast_box, false, "attack", true)
	else:
		var err_card := kit.card_box(app.forecast_box, HUD.CRIMSON, 12, 8)
		err_card.add_child(kit.label(str(plan.get("reason", p.reason)), 17, UiKit.RED))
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
		app.movement_cost_label.text = "移动消耗 %d" % cost if cost > 0 else ("不可达" if not tile.is_empty() and path.is_empty() else "移动消耗  —")
		if bool(app.active().get("moved", false)):
			app.movement_cost_label.text = "本轮已移动"
		app.view.preview_move(app.active(), path.get("path", []))
	if tile.is_empty():
		app.terrain_label.text = "悬停地形  —\n移动鼠标查看地格高度与单位"
		return
	var terrain: Dictionary = D.TERRAINS[tile.type]
	var detail: String = ""
	for u: Dictionary in app.battle.units:
		if int(u.x) == x and int(u.z) == z and not u.get("removed", false):
			detail = "\n◆ %s · HP %d/%d  MP %d" % [u.name, u.hp, C.stats(u).hp, u.mp]
			if int(u.hp) <= 0:
				detail += " (倒地 %d)" % int(u.down)
			break
	app.terrain_label.text = "%s · 高度 %d\n效果：%s%s" % [terrain.name, tile.h, terrain.effect, detail]

func update_facing_preview(u: Dictionary) -> void:
	if u.team != "player":
		app.end_action_button.text = "结束行动"
		app.view.preview_facing(-1)
		return
	var direction: int = app.end_facing(u)
	var marker: String = app.FACING_NAMES[direction]
	app.end_action_button.text = "结束行动 " + marker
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
	var v: VBoxContainer = kit.open_modal("职业技能", 680)
	var u: Dictionary = app.active()
	for id: String in D.CLASSES[u.class_id].skills:
		var skill: Dictionary = D.SKILLS[id]
		var rank: int = int(u.skills.get(id, 0))
		kit.button("%s　Lv.%d　MP %d　射程%d" % [skill.name, rank, skill.mp, skill.range], func() -> void: app.select_skill(id), v, rank <= 0 or int(u.mp) < int(skill.mp))
	v.add_child(kit.label("灰色技能需要在营地学习，或当前法力不足。", 15, UiKit.MUTED))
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
	var v: VBoxContainer = kit.open_modal("战术回溯 · 剩余 %d 次" % int(app.battle.rewinds_left), 640)
	v.add_child(kit.label("还原行动前的战场与随机状态；已经使用的回溯次数不会返还。", 17, UiKit.MUTED))
	for i: int in mini(8, app.battle.history.size()):
		kit.button("回到 %d 次己方行动之前" % (i + 1), func() -> void: app.apply_rewind(i + 1), v, int(app.battle.rewinds_left) <= 0)
	if app.battle.history.is_empty():
		v.add_child(kit.label("尚无可供回溯的己方行动记录。", 17, HUD.BRASS))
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
		2: return "◆ 乡民撤离 %d / 2 · 击败收债队长" % int(app.battle.goal.get("rescued", 0))
		3: return "◆ 城门占领 %d / 3 · 或击败赫伯特" % int(app.battle.goal.get("gate_count", 0))
		4: return "◆ 击败奥雷利乌斯的两个阶段"
		_: return "◆ " + str(D.LEVELS[int(app.battle.level_index)].objective)
