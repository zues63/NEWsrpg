extends RefCounted

## UI 基础组件工厂、统一主题、弹窗管理、雕花背板、武器图标与通用格式工具。

const HUD = preload("res://game/battle_hud_art.gd")

const INK := Color("120f0d")
const PAPER := Color("f3ead7")
const GOLD := Color("e2bc7b")
const GOLD_BRIGHT := Color("fff0cf")
const MUTED := Color("afa18b")
const RED := Color("db624c")
const BRASS := Color("9a794b")
const CYAN := Color("8be3fa")
const GREEN := Color("69c184")
const CARD_BG := Color(0.105, 0.088, 0.074, 0.92)
const SURFACE := Color(0.068, 0.056, 0.048, 0.95)

var app: Node
static var _tex_cache: Dictionary = {}
static var _sheen_mat: ShaderMaterial

func _init(p_app: Node = null) -> void:
	app = p_app

func sheen_material() -> ShaderMaterial:
	if _sheen_mat == null and ResourceLoader.exists("res://shaders/ui_sheen.gdshader"):
		_sheen_mat = ShaderMaterial.new()
		_sheen_mat.shader = load("res://shaders/ui_sheen.gdshader")
	return _sheen_mat

func box(color: Color, border: Color = Color.TRANSPARENT, width: int = 1, radius: int = 5, pad_x: int = 16, pad_y: int = 10) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = color
	b.border_color = border
	b.set_border_width_all(width)
	b.set_corner_radius_all(radius)
	b.content_margin_left = pad_x
	b.content_margin_right = pad_x
	b.content_margin_top = pad_y
	b.content_margin_bottom = pad_y
	return b

func _build_toggle_texture(checked: bool) -> ImageTexture:
	var key := "toggle_%s" % str(checked)
	if _tex_cache.has(key):
		return _tex_cache[key]
	var w := 46
	var h := 24
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	var track_bg := Color("3b2b1d") if checked else Color("1c1612")
	var track_border := GOLD if checked else Color("5f4b37")
	var r: float = float(h) * 0.5 - 1.5
	for y: int in h:
		for x: int in w:
			var cx: float = clampf(float(x), r + 1.5, float(w) - r - 2.5)
			var cy: float = float(h) * 0.5 - 0.5
			var dist: float = Vector2(float(x) - cx, float(y) - cy).length()
			if dist <= r + 0.5:
				var alpha := clampf(r + 0.5 - dist, 0.0, 1.0)
				var col := track_border if dist >= r - 1.4 else track_bg
				if checked and dist < r - 1.4:
					col = col.lightened(0.08 * (1.0 - float(y) / float(h)))
				img.set_pixel(x, y, Color(col.r, col.g, col.b, alpha))
	var knob_cx: float = float(w) - r - 2.0 if checked else r + 2.0
	var knob_cy: float = float(h) * 0.5 - 0.5
	var kr: float = r - 3.2
	for y: int in h:
		for x: int in w:
			var d: float = Vector2(float(x) - knob_cx, float(y) - knob_cy).length()
			if d <= kr + 0.6:
				var a := clampf(kr + 0.6 - d, 0.0, 1.0)
				var base := GOLD_BRIGHT if checked else Color("b8a892")
				var shade := 1.0 - (float(y) - (knob_cy - kr)) / (2.0 * kr) * 0.25
				var c := Color(base.r * shade, base.g * shade, base.b * shade, a)
				var prev := img.get_pixel(x, y)
				img.set_pixel(x, y, prev.blend(c))
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex

func _build_grabber_texture(highlight: bool) -> ImageTexture:
	var key := "grabber_%s" % str(highlight)
	if _tex_cache.has(key):
		return _tex_cache[key]
	var sz := 18
	var img := Image.create_empty(sz, sz, false, Image.FORMAT_RGBA8)
	var center := Vector2(float(sz - 1) * 0.5, float(sz - 1) * 0.5)
	var radius := 7.2
	for y: int in sz:
		for x: int in sz:
			var d: float = Vector2(float(x), float(y)).distance_to(center)
			if d <= radius + 0.8:
				var a := clampf(radius + 0.8 - d, 0.0, 1.0)
				var col: Color
				if d >= radius - 1.4:
					col = GOLD_BRIGHT if highlight else GOLD
				else:
					var fill := GOLD if highlight else Color("b48c55")
					var lit := 1.08 - (float(y) / float(sz)) * 0.24
					col = Color(fill.r * lit, fill.g * lit, fill.b * lit, 1.0)
				img.set_pixel(x, y, Color(col.r, col.g, col.b, a))
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex

func make_theme() -> Theme:
	var t := Theme.new()
	t.default_font = load("res://assets/fonts/grey-crown.otf")
	t.default_font_size = 18

	t.set_color("font_color", "Label", PAPER)
	t.set_color("default_color", "RichTextLabel", PAPER)

	t.set_color("font_color", "Button", PAPER)
	t.set_color("font_hover_color", "Button", GOLD_BRIGHT)
	t.set_color("font_pressed_color", "Button", Color.WHITE)
	t.set_color("font_focus_color", "Button", GOLD_BRIGHT)
	t.set_color("font_disabled_color", "Button", Color("73685a"))

	var btn_norm := box(Color(0.115, 0.094, 0.078, 0.94), Color("675038"), 1, 5, 16, 9)
	var btn_hover := box(Color(0.21, 0.155, 0.105, 0.98), GOLD, 1, 5, 16, 9)
	var btn_press := box(Color(0.26, 0.19, 0.12, 1.0), GOLD_BRIGHT, 2, 5, 16, 9)
	var btn_focus := box(Color(0, 0, 0, 0), CYAN, 2, 5, 16, 9)
	var btn_dis := box(Color(0.065, 0.056, 0.049, 0.78), Color("362c24"), 1, 5, 16, 9)
	t.set_stylebox("normal", "Button", btn_norm)
	t.set_stylebox("hover", "Button", btn_hover)
	t.set_stylebox("pressed", "Button", btn_press)
	t.set_stylebox("focus", "Button", btn_focus)
	t.set_stylebox("disabled", "Button", btn_dis)

	var panel_sb := box(SURFACE, Color("72583d"), 2, 7, 18, 14)
	panel_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.48)
	panel_sb.shadow_size = 10
	panel_sb.shadow_offset = Vector2(0, 4)
	t.set_stylebox("panel", "PanelContainer", panel_sb)

	# CheckButton
	t.set_color("font_color", "CheckButton", PAPER)
	t.set_color("font_hover_color", "CheckButton", GOLD_BRIGHT)
	t.set_color("font_pressed_color", "CheckButton", GOLD_BRIGHT)
	t.set_icon("checked", "CheckButton", _build_toggle_texture(true))
	t.set_icon("unchecked", "CheckButton", _build_toggle_texture(false))
	t.set_icon("checked_disabled", "CheckButton", _build_toggle_texture(true))
	t.set_icon("unchecked_disabled", "CheckButton", _build_toggle_texture(false))
	t.set_stylebox("normal", "CheckButton", box(Color(0.095, 0.080, 0.068, 0.75), Color("463729"), 1, 5, 12, 7))
	t.set_stylebox("hover", "CheckButton", box(Color(0.15, 0.118, 0.09, 0.90), BRASS, 1, 5, 12, 7))
	t.set_stylebox("pressed", "CheckButton", box(Color(0.15, 0.118, 0.09, 0.90), GOLD, 1, 5, 12, 7))
	t.set_stylebox("focus", "CheckButton", box(Color(0.12, 0.10, 0.08, 0.85), CYAN, 1, 5, 12, 7))

	# HSlider
	var slider_bg := box(Color("19130f"), Color("513e2c"), 1, 4, 0, 0)
	slider_bg.content_margin_top = 4
	slider_bg.content_margin_bottom = 4
	var slider_fill := box(Color("9f7b48"), GOLD, 1, 4, 0, 0)
	var slider_hl := box(GOLD, GOLD_BRIGHT, 1, 4, 0, 0)
	t.set_stylebox("slider", "HSlider", slider_bg)
	t.set_stylebox("grabber_area", "HSlider", slider_fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", slider_hl)
	t.set_icon("grabber", "HSlider", _build_grabber_texture(false))
	t.set_icon("grabber_highlight", "HSlider", _build_grabber_texture(true))

	# OptionButton & PopupMenu
	t.set_stylebox("normal", "OptionButton", btn_norm)
	t.set_stylebox("hover", "OptionButton", btn_hover)
	t.set_stylebox("pressed", "OptionButton", btn_press)
	t.set_stylebox("focus", "OptionButton", btn_focus)
	t.set_color("font_color", "OptionButton", PAPER)
	t.set_color("font_hover_color", "OptionButton", GOLD_BRIGHT)

	t.set_stylebox("panel", "PopupMenu", box(Color(0.075, 0.062, 0.052, 0.98), GOLD, 1, 5, 8, 8))
	t.set_stylebox("hover", "PopupMenu", box(Color(0.24, 0.175, 0.115, 0.95), GOLD, 1, 4, 8, 6))
	t.set_color("font_color", "PopupMenu", PAPER)
	t.set_color("font_hover_color", "PopupMenu", GOLD_BRIGHT)

	# ScrollBar
	var grab := box(Color("6c5439"), Color("9d7c4f"), 1, 4, 0, 0)
	var grab_hl := box(Color("9d7c4f"), GOLD, 1, 4, 0, 0)
	var scroll_bg := box(Color(0.05, 0.04, 0.035, 0.6), Color.TRANSPARENT, 0, 4, 0, 0)
	scroll_bg.content_margin_left = 4
	scroll_bg.content_margin_right = 4
	t.set_stylebox("grabber", "VScrollBar", grab)
	t.set_stylebox("grabber_highlight", "VScrollBar", grab_hl)
	t.set_stylebox("grabber_pressed", "VScrollBar", grab_hl)
	t.set_stylebox("scroll", "VScrollBar", scroll_bg)

	# TooltipPanel & HSeparator
	t.set_stylebox("panel", "TooltipPanel", box(Color(0.065, 0.054, 0.046, 0.97), GOLD, 1, 4, 12, 8))
	t.set_color("font_color", "TooltipLabel", PAPER)
	t.set_stylebox("separator", "HSeparator", box(Color(0.72, 0.58, 0.38, 0.35), Color.TRANSPARENT, 0, 0, 0, 0))
	t.set_constant("separation", "HSeparator", 8)

	t.set_constant("separation", "VBoxContainer", 10)
	t.set_constant("separation", "HBoxContainer", 10)
	t.set_constant("h_separation", "GridContainer", 12)
	t.set_constant("v_separation", "GridContainer", 10)
	return t

func label(text: String, size: int = 18, color: Color = PAPER, shadow: bool = true) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if shadow:
		l.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.62))
		l.add_theme_constant_override("shadow_offset_x", 0)
		l.add_theme_constant_override("shadow_offset_y", 1)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

func button(text: String, fn: Callable, parent: Node, disabled: bool = false, variant: String = "default") -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = 40
	b.disabled = disabled
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not disabled else Control.CURSOR_ARROW
	match variant:
		"primary":
			b.add_theme_color_override("font_color", GOLD_BRIGHT)
			b.add_theme_color_override("font_hover_color", Color.WHITE)
			b.add_theme_stylebox_override("normal", box(Color(0.24, 0.165, 0.095, 0.96), GOLD, 2, 6, 18, 9))
			b.add_theme_stylebox_override("hover", box(Color(0.32, 0.225, 0.125, 1.0), GOLD_BRIGHT, 2, 6, 18, 9))
			b.add_theme_stylebox_override("pressed", box(Color(0.38, 0.27, 0.15, 1.0), Color.WHITE, 2, 6, 18, 9))
			b.add_theme_stylebox_override("disabled", box(Color(0.09, 0.08, 0.07, 0.8), Color("43372c"), 1, 6, 18, 9))
		"ghost":
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.add_theme_color_override("font_color", PAPER)
			b.add_theme_color_override("font_hover_color", GOLD_BRIGHT)
			b.add_theme_stylebox_override("normal", box(Color(0.08, 0.066, 0.055, 0.56), Color(0.68, 0.54, 0.35, 0.28), 1, 4, 18, 9))
			b.add_theme_stylebox_override("hover", box(Color(0.20, 0.145, 0.095, 0.88), GOLD, 1, 4, 22, 9))
			b.add_theme_stylebox_override("pressed", box(Color(0.26, 0.19, 0.12, 0.96), GOLD_BRIGHT, 2, 4, 22, 9))
			b.add_theme_stylebox_override("disabled", box(Color(0.05, 0.045, 0.04, 0.40), Color(0.3, 0.26, 0.22, 0.18), 1, 4, 18, 9))
		"tab":
			b.custom_minimum_size.y = 38
			b.add_theme_color_override("font_color", MUTED)
			b.add_theme_color_override("font_hover_color", GOLD_BRIGHT)
			b.add_theme_stylebox_override("normal", box(Color(0.085, 0.072, 0.062, 0.85), Color("4f3d2c"), 1, 4, 14, 6))
			b.add_theme_stylebox_override("hover", box(Color(0.17, 0.13, 0.095, 0.94), BRASS, 1, 4, 14, 6))
		"tab_active":
			b.custom_minimum_size.y = 38
			b.add_theme_color_override("font_color", GOLD_BRIGHT)
			b.add_theme_color_override("font_disabled_color", GOLD_BRIGHT)
			var active_sb := box(Color(0.23, 0.17, 0.105, 0.98), GOLD, 2, 4, 14, 6)
			b.add_theme_stylebox_override("normal", active_sb)
			b.add_theme_stylebox_override("disabled", active_sb)
		"danger":
			b.add_theme_color_override("font_color", Color("ffd4ca"))
			b.add_theme_stylebox_override("normal", box(Color(0.22, 0.085, 0.075, 0.94), RED, 1, 5, 16, 9))
			b.add_theme_stylebox_override("hover", box(Color(0.32, 0.12, 0.10, 0.98), Color("f59580"), 2, 5, 16, 9))
	b.pressed.connect(func() -> void:
		if app != null and is_instance_valid(app.audio):
			app.audio.sfx("confirm")
		fn.call())
	b.mouse_entered.connect(func() -> void:
		if not b.disabled and app != null and is_instance_valid(app.audio):
			app.audio.sfx("cursor"))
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

func decorated_panel(parent: Control, anchor: Rect2, margins: Vector4 = Vector4(24, 24, -24, -24), kind: String = "panel", padding: Vector4 = Vector4(22, 18, 22, 18), tint: Color = HUD.BRASS) -> VBoxContainer:
	var frame := HUD.new(kind, tint)
	frame.anchor_left = anchor.position.x
	frame.anchor_top = anchor.position.y
	frame.anchor_right = anchor.end.x
	frame.anchor_bottom = anchor.end.y
	frame.offset_left = margins.x
	frame.offset_top = margins.y
	frame.offset_right = margins.z
	frame.offset_bottom = margins.w
	frame.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(frame)
	var inset := MarginContainer.new()
	inset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inset.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inset.add_theme_constant_override("margin_left", int(padding.x))
	inset.add_theme_constant_override("margin_top", int(padding.y))
	inset.add_theme_constant_override("margin_right", int(padding.z))
	inset.add_theme_constant_override("margin_bottom", int(padding.w))
	frame.add_child(inset)
	var content := VBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 10)
	inset.add_child(content)
	return content

func panel_at(parent: Control, anchor: Rect2, margins: Vector4 = Vector4(24, 24, -24, -24)) -> VBoxContainer:
	return decorated_panel(parent, anchor, margins, "panel", Vector4(24, 20, 24, 20), HUD.BRASS)

func card_box(parent: Node, tint: Color = HUD.BRASS, pad_x: int = 14, pad_y: int = 10) -> VBoxContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	var sb := StyleBoxEmpty.new()
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	p.add_theme_stylebox_override("panel", sb)
	parent.add_child(p)
	var frame := HUD.new("card", tint)
	frame.show_behind_parent = true
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	p.add_child(frame)
	var content := VBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 6)
	p.add_child(content)
	return content

func card_panel(parent: Node, bg: Color = CARD_BG, border: Color = Color("6b5339"), pad_x: int = 14, pad_y: int = 10) -> PanelContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := box(bg, border, 1, 6, pad_x, pad_y)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.30)
	sb.shadow_size = 5
	sb.shadow_offset = Vector2(0, 2)
	p.add_theme_stylebox_override("panel", sb)
	parent.add_child(p)
	return p

func pill(text: String, bg: Color, border: Color, text_color: Color = PAPER, font_size: int = 13) -> PanelContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", box(bg, border, 1, 10, 10, 3))
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", text_color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(l)
	return p

func stat_bar(current: float, maximum: float, fill_color: Color, height: int = 10) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.max_value = maxf(1.0, maximum)
	bar.value = clampf(current, 0.0, bar.max_value)
	bar.show_percentage = false
	bar.custom_minimum_size.y = height
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var track := box(Color("14100d"), Color("4f3d2d"), 1, 4, 0, 0)
	var fill := box(fill_color.darkened(0.08), fill_color.lightened(0.32), 1, 4, 0, 0)
	bar.add_theme_stylebox_override("background", track)
	bar.add_theme_stylebox_override("fill", fill)
	return bar

func rule(parent: Node, tint: Color = HUD.BRASS, height: int = 10) -> void:
	var r := HUD.new("rule", tint)
	r.custom_minimum_size.y = height
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(r)

func crest(parent: Node, pixels: int = 44, tint: Color = GOLD) -> Control:
	var c := HUD.new("crest", tint)
	c.custom_minimum_size = Vector2(pixels, pixels)
	c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	parent.add_child(c)
	return c

func heading(parent: Node, kicker: String, title: String, subtitle: String = "") -> void:
	if not kicker.is_empty():
		parent.add_child(label(kicker, 14, GOLD))
	parent.add_child(label(title, 36, GOLD_BRIGHT))
	if not subtitle.is_empty():
		parent.add_child(label(subtitle, 17, MUTED))

func row(parent: Node) -> HBoxContainer:
	var r := HBoxContainer.new()
	parent.add_child(r)
	return r

func spacer(parent: Node, height: float = 12) -> void:
	var s := Control.new()
	s.custom_minimum_size.y = height
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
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

func framed_portrait(char_id: String, emotion: String = "normal", pixels: int = 84, tint: Color = HUD.BRASS) -> Control:
	var frame := HUD.new("tile", tint)
	frame.custom_minimum_size = Vector2(pixels, pixels)
	frame.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var face := portrait(char_id, emotion, 0)
	face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	face.offset_left = 4
	face.offset_top = 4
	face.offset_right = -4
	face.offset_bottom = -4
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(face)
	return frame

func weapon_icon(item_id: String, pixels: int = 44, fallback_kind: String = "") -> TextureRect:
	var t := TextureRect.new()
	var path: String = "res://assets/weapons/%s.png" % item_id
	if ResourceLoader.exists(path):
		t.texture = load(path)
	elif not fallback_kind.is_empty() and ResourceLoader.exists("res://assets/weapons/%s.png" % fallback_kind):
		t.texture = load("res://assets/weapons/%s.png" % fallback_kind)
	t.custom_minimum_size = Vector2(pixels, pixels)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t

func standee_texture(char_id: String) -> Texture2D:
	var path: String = "res://assets/standees/%s.png" % char_id
	if not char_id.is_empty() and ResourceLoader.exists(path):
		return load(path)
	return null

func animate_in(ctrl: Control, duration: float = 0.18) -> void:
	if not is_instance_valid(ctrl) or app == null or app.auto_test:
		return
	ctrl.modulate.a = 0.0
	var tw := ctrl.create_tween()
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(ctrl, "modulate:a", 1.0, duration)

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
	shade.color = Color(0.02, 0.015, 0.012, 0.78)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	app.modal_root.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	app.modal_root.add_child(center)
	var vp_w: float = app.get_viewport().get_visible_rect().size.x
	var safe_w: int = mini(width, maxi(420, int(vp_w * 0.90)))
	app.modal = PanelContainer.new()
	app.modal.custom_minimum_size = Vector2(safe_w, 0)
	var empty_sb := StyleBoxEmpty.new()
	empty_sb.content_margin_left = 26
	empty_sb.content_margin_right = 26
	empty_sb.content_margin_top = 22
	empty_sb.content_margin_bottom = 22
	app.modal.add_theme_stylebox_override("panel", empty_sb)
	center.add_child(app.modal)
	var back := HUD.new("panel", HUD.BRASS)
	back.show_behind_parent = true
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	app.modal.add_child(back)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	app.modal.add_child(v)
	app.audio.sfx("menu")
	var title_lbl := label(title, 28, GOLD_BRIGHT)
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title_lbl)
	rule(v, GOLD, 10)
	animate_in(app.modal, 0.16)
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

func element_color(id: String) -> Color:
	return {
		"wind": Color("76c79a"),
		"fire": Color("e27b56"),
		"earth": Color("c79e63"),
		"water": Color("6bb6dc"),
		"light": Color("efd58b"),
		"dark": Color("a782cc"),
	}.get(id, MUTED)

func alignment_name(id: String) -> String:
	return {"order": "秩序", "neutral": "中立", "chaos": "自由"}.get(id, id)

func route_name() -> String:
	return {"": "尚未抉择", "order": "秩序 · 封闸", "chaos": "自由 · 拒令"}.get(app.campaign.get("route", ""), "尚未抉择")
