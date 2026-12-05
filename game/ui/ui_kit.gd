extends RefCounted

## UI 基础组件工厂、主题、弹窗管理与通用格式工具。

const INK := Color("111c2c")
const PAPER := Color("ede2c8")
const GOLD := Color("d4b079")
const MUTED := Color("8ca9a3")
const RED := Color("d5714d")

var app: Node

func _init(p_app: Node = null) -> void:
	app = p_app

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
	t.set_stylebox("normal", "Button", box(Color(0.07, 0.11, 0.17, 0.93), Color("405052")))
	t.set_stylebox("hover", "Button", box(Color("28394b"), GOLD))
	t.set_stylebox("pressed", "Button", box(Color("37494e"), GOLD, 2))
	t.set_stylebox("focus", "Button", box(Color(0, 0, 0, 0), GOLD, 2))
	t.set_stylebox("disabled", "Button", box(Color(0.05, 0.07, 0.10, 0.8), Color("28343b")))
	t.set_stylebox("panel", "PanelContainer", box(Color(0.035, 0.06, 0.095, 0.96), Color("687365")))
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
		app.audio.sfx("confirm")
		fn.call())
	b.mouse_entered.connect(func() -> void: app.audio.sfx("cursor"))
	parent.add_child(b)
	return b

func clear_ui() -> void:
	for child: Node in app.ui.get_children():
		app.ui.remove_child(child)
		child.queue_free()
	app.battle_panel = null
	app.forecast_box = null
	app.terrain_label = null
	app.movement_cost_label = null
	app.order_box = null
	app.roster_box = null
	app.command_box = null
	app.end_action_button = null
	app.objective_label = null
	app.ai_banner_label = null

func panel_at(parent: Control, anchor: Rect2, margins: Vector4 = Vector4(24, 24, -24, -24)) -> VBoxContainer:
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
	var path: String = "res://assets/portraits/%s-%s.png" % [char_id, emotion]
	if ResourceLoader.exists(path):
		t.texture = load(path)
	elif ResourceLoader.exists("res://assets/sprites/%s.png" % char_id):
		var atlas := AtlasTexture.new()
		atlas.atlas = load("res://assets/sprites/%s.png" % char_id)
		atlas.region = Rect2(0, 96, 32, 48)
		t.texture = atlas
	t.custom_minimum_size = Vector2(pixels, pixels)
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

func focus_first(parent: Node = null) -> void:
	var target: Node = app.ui if parent == null else parent
	for n: Node in target.find_children("*", "Button", true, false):
		if not n.disabled and n.is_visible_in_tree():
			app.call_deferred("safe_focus", n)
			return

func safe_focus(control: Control) -> void:
	if is_instance_valid(control) and control.is_inside_tree() and control.is_visible_in_tree():
		control.grab_focus()

func clean_children(node: Node) -> void:
	for child: Node in node.get_children():
		node.remove_child(child)
		child.queue_free()

func open_modal(title: String, width: int = 800) -> VBoxContainer:
	close_modal()
	app.previous_focus = app.get_viewport().gui_get_focus_owner()
	for control: Node in app.ui.find_children("*", "Control", true, false):
		control.set_meta("previous_focus_mode", control.focus_mode)
		control.focus_mode = Control.FOCUS_NONE
	var shade := ColorRect.new()
	shade.color = Color(0.01, 0.025, 0.045, 0.83)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	app.modal_root.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	app.modal_root.add_child(center)
	app.modal = PanelContainer.new()
	app.modal.custom_minimum_size = Vector2(width, 0)
	center.add_child(app.modal)
	var v := VBoxContainer.new()
	app.modal.add_child(v)
	app.audio.sfx("menu")
	v.add_child(label(title, 30, GOLD))
	var sep := HSeparator.new()
	v.add_child(sep)
	return v

func close_modal() -> void:
	if not is_instance_valid(app.modal_root):
		return
	if is_instance_valid(app.modal):
		app.audio.sfx("cancel")
	for child: Node in app.modal_root.get_children():
		app.modal_root.remove_child(child)
		child.queue_free()
	app.modal = null
	for control: Node in app.ui.find_children("*", "Control", true, false):
		if control.has_meta("previous_focus_mode"):
			control.focus_mode = control.get_meta("previous_focus_mode")
			control.remove_meta("previous_focus_mode")
	if is_instance_valid(app.previous_focus) and app.previous_focus.is_inside_tree():
		app.previous_focus.grab_focus()

func toast(text: String, duration: float = 3.0) -> void:
	app.toast_label.text = text
	app.toast_label.show()
	app.get_tree().create_timer(duration).timeout.connect(func() -> void:
		if app.toast_label.text == text:
			app.toast_label.hide())

func report_result(result) -> void:
	if result is Dictionary:
		var reason: String = str(result.get("reason", ""))
		toast(reason if not reason.is_empty() else ("完成" if result.get("ok", false) else "条件不足"))
	elif result is bool:
		toast("完成" if result else "条件不足")

func element_name(id: String) -> String:
	return {"none": "无", "wind": "风", "fire": "火", "earth": "地", "water": "水", "light": "光", "dark": "暗"}.get(id, id)

func alignment_name(id: String) -> String:
	return {"order": "秩序", "neutral": "中立", "chaos": "自由"}.get(id, id)

func route_name() -> String:
	return {"": "尚未抉择", "order": "秩序 · 封闸", "chaos": "自由 · 拒令"}.get(app.campaign.get("route", ""), "尚未抉择")
