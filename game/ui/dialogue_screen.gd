extends RefCounted

## 剧情播放、剧场立绘/雕花名牌对白显示、打字机推进与对话记录面板。

const C = preload("res://game/core.gd")
const HUD = preload("res://game/battle_hud_art.gd")
const UiKit = preload("res://game/ui/ui_kit.gd")

var app: Node
var kit: UiKit

func _init(p_app: Node = null, p_kit: UiKit = null) -> void:
	app = p_app
	kit = p_kit

func play_scenes(ids: Array, done: Callable) -> void:
	kit.close_modal()
	app.scene_queue = ids.duplicate()
	app.dialogue_done = done
	app.screen = "dialogue"
	app.audio.duck(true)
	next_scene()

func next_scene() -> void:
	if app.scene_queue.is_empty():
		app.audio.duck(false)
		if app.view.has_method("end_cinematic"):
			app.view.end_cinematic()
		app.dialogue_done.call()
		return
	app.dialogue_scene = str(app.scene_queue.pop_front())
	var recruit: Dictionary = C.roster_unit(app.campaign, "ruan")
	var recruited: bool = bool(app.campaign.get("flags", {}).get("recruited", false)) and not recruit.get("dead", false)
	if app.dialogue_scene == "event3" and not recruited:
		next_scene()
		return
	var scene: Dictionary = app.stories[app.dialogue_scene]
	app.view.begin_story_scene(app.dialogue_scene)
	app.dialogue_lines = []
	for line: Dictionary in scene.lines:
		var cond: String = str(line.get("condition", "always"))
		if cond == "recruited" and not recruited:
			continue
		if cond == "not_recruited" and recruited:
			continue
		if app.dialogue_scene == "event3" and line.speaker_id == "captain":
			var captain: Dictionary = app.unit_by_id(str(app.battle.goal.get("boss_id", "")))
			if captain.is_empty() or int(captain.hp) <= 0:
				continue
		app.dialogue_lines.append(line)
	app.dialogue_index = 0
	app.audio.music("tension" if app.dialogue_scene.contains("event") or app.dialogue_scene == "choice" or app.dialogue_scene.begins_with("ending") else "story")
	show_line()

func show_line() -> void:
	if app.dialogue_index >= app.dialogue_lines.size():
		next_scene()
		return
	kit.clear_ui()
	app.current_line = app.dialogue_lines[app.dialogue_index]
	var was_read: bool = app.campaign.read.has(app.current_line.id)
	if app.settings.skip_read and was_read:
		app.dialogue_index += 1
		show_line()
		return
	if not was_read:
		app.campaign.read.append(app.current_line.id)
	app.campaign.log.append({"speaker": app.current_line.speaker, "text": app.current_line.text})
	if app.campaign.log.size() > 600:
		app.campaign.log.pop_front()
	var emotion: String = app.current_line.emotion
	var speaker_id: String = app.current_line.speaker_id
	var portrait_id: String = app.current_line.portrait_id
	if speaker_id != "narrator":
		app.view.cinematic(speaker_id, emotion, app.dialogue_index, not app.dialogue_scene.begins_with("event"))

	# 1. 顶部地点渐隐横幅
	var top: VBoxContainer = kit.decorated_panel(app.ui, Rect2(0.02, 0.025, 0.36, 0.0), Vector4(0, 0, 0, 56), "banner", Vector4(24, 10, 20, 10), UiKit.GOLD)
	top.add_child(kit.label(str(app.stories[app.dialogue_scene].location), 18, UiKit.GOLD_BRIGHT))

	# 2. 剧场级全身立绘
	var standee_tex: Texture2D = kit.standee_texture(speaker_id)
	if standee_tex == null:
		standee_tex = kit.standee_texture(portrait_id)
	if standee_tex != null:
		var figure := TextureRect.new()
		figure.texture = standee_tex
		figure.mouse_filter = Control.MOUSE_FILTER_IGNORE
		figure.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		figure.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		figure.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		figure.anchor_left = 0.02
		figure.anchor_top = 0.08
		figure.anchor_right = 0.33
		figure.anchor_bottom = 0.72
		if emotion == "angry":
			figure.modulate = Color(1.06, 0.94, 0.90, 1.0)
		elif emotion == "sad":
			figure.modulate = Color(0.84, 0.90, 1.0, 1.0)
		app.ui.add_child(figure)
		kit.animate_in(figure, 0.16)

	# 3. 底部宽幅雕花对话框
	var v: VBoxContainer = kit.decorated_panel(app.ui, Rect2(0.05, 0.66, 0.90, 0.31), Vector4.ZERO, "panel", Vector4(28, 18, 28, 14), UiKit.GOLD)
	v.add_theme_constant_override("separation", 8)

	var r: HBoxContainer = kit.row(v)
	r.size_flags_vertical = Control.SIZE_EXPAND_FILL
	r.add_theme_constant_override("separation", 18)
	var portrait_key: String = speaker_id if (not speaker_id.is_empty() and ResourceLoader.exists("res://assets/portraits/%s-normal.png" % speaker_id)) else portrait_id
	if not portrait_key.is_empty() and standee_tex == null:
		r.add_child(kit.framed_portrait(portrait_key, emotion, 122, UiKit.GOLD))

	var text_col := VBoxContainer.new()
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text_col.add_theme_constant_override("separation", 6)
	r.add_child(text_col)

	var speaker_name: String = str(app.current_line.speaker)
	var is_narrator: bool = speaker_id == "narrator"
	var sp_row := kit.row(text_col)
	sp_row.add_child(kit.pill(speaker_name, Color(0.18, 0.13, 0.08, 0.94) if not is_narrator else Color(0.10, 0.09, 0.08, 0.9), UiKit.GOLD if not is_narrator else UiKit.BRASS, UiKit.GOLD_BRIGHT if not is_narrator else UiKit.MUTED, 18))

	app.dialogue_text = RichTextLabel.new()
	app.dialogue_text.text = str(app.current_line.text)
	app.dialogue_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	app.dialogue_text.add_theme_font_size_override("normal_font_size", 22)
	app.dialogue_text.add_theme_constant_override("line_separation", 8)
	app.dialogue_text.visible_characters = 0
	app.dialogue_text.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			advance_dialogue())
	text_col.add_child(app.dialogue_text)

	var controls: HBoxContainer = kit.row(v)
	controls.alignment = BoxContainer.ALIGNMENT_CENTER
	var hist_btn := kit.button("记录", show_history, controls)
	hist_btn.custom_minimum_size.y = 36
	var auto_btn: Button
	auto_btn = kit.button("自动：" + ("开" if app.settings.auto_play else "关"), func() -> void:
		app.settings.auto_play = not app.settings.auto_play
		app.persist_settings()
		auto_btn.text = "自动：" + ("开" if app.settings.auto_play else "关")
		show_line_controls(), controls)
	auto_btn.custom_minimum_size.y = 36
	var next_btn := kit.button("继续　[空格] ◆", advance_dialogue, controls, false, "primary")
	next_btn.custom_minimum_size.y = 36
	var info: Label = kit.label("%d / %d　·　%s" % [app.dialogue_index + 1, app.dialogue_lines.size(), "已读" if was_read else "初次阅读"], 14, UiKit.MUTED)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	controls.add_child(info)
	app.dialogue_elapsed = 0.0
	app.shown_chars = 0.0
	app.audio.sfx("page")

func show_line_controls() -> void:
	kit.toast("自动播放已" + ("开启" if app.settings.auto_play else "关闭"))

func advance_dialogue() -> void:
	if app.screen != "dialogue" or is_instance_valid(app.modal):
		return
	if app.dialogue_text.visible_characters >= 0 and app.dialogue_text.visible_characters < str(app.current_line.text).length():
		app.dialogue_text.visible_characters = -1
		app.shown_chars = float(str(app.current_line.text).length())
		return
	app.dialogue_index += 1
	show_line()

func show_history() -> void:
	var v: VBoxContainer = kit.open_modal("对话记录", 960)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size.y = 440
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	var lines := VBoxContainer.new()
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lines.add_theme_constant_override("separation", 8)
	sc.add_child(lines)
	for line: Dictionary in app.campaign.get("log", []).slice(maxi(0, app.campaign.get("log", []).size() - 40)):
		var card := kit.card_box(lines, UiKit.BRASS, 14, 9)
		card.add_child(kit.label(str(line.speaker), 17, UiKit.GOLD_BRIGHT))
		card.add_child(kit.label(str(line.text), 17, UiKit.PAPER))
	kit.button("返回", app.close_modal, v, false, "primary")
	kit.focus_first(app.modal)

func tick(delta: float) -> void:
	if app.screen == "dialogue" and is_instance_valid(app.dialogue_text):
		app.dialogue_elapsed += delta
		app.shown_chars = minf(float(str(app.current_line.text).length()), app.shown_chars + delta * float(app.settings.text_speed))
		app.dialogue_text.visible_characters = int(app.shown_chars)
		if app.settings.auto_play and app.dialogue_elapsed > float(str(app.current_line.text).length()) / float(app.settings.text_speed) + 3.0:
			advance_dialogue()
