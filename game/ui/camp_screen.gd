extends RefCounted

## 野营全 8 页签界面（队伍、装备、成长、技能、转职、商店、人物志、出战），深度集成全身立绘与武器像素图。

const D = preload("res://game/data.gd")
const C = preload("res://game/core.gd")
const HUD = preload("res://game/battle_hud_art.gd")
const UiKit = preload("res://game/ui/ui_kit.gd")

var app: Node
var kit: UiKit

func _init(p_app: Node = null, p_kit: UiKit = null) -> void:
	app = p_app
	kit = p_kit

func show_camp(tab: String = "队伍") -> void:
	if not app.campaign.is_empty() and int(app.campaign.chapter) >= 5 and tab == "出战":
		return
	kit.close_modal()
	app.screen = "camp"
	app.campaign["phase"] = "camp"
	app.camp_tab = tab
	kit.clear_ui()
	app.audio.music("story")
	app.audio.weather("clear")
	app.audio.duck(false)

	# 外层微暗角遮罩，让野营雕花框更聚焦
	var backdrop := ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.025, 0.02, 0.016, 0.55)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	app.ui.add_child(backdrop)

	var all: VBoxContainer = kit.decorated_panel(app.ui, Rect2(0.025, 0.03, 0.95, 0.94), Vector4.ZERO, "panel", Vector4(24, 18, 24, 18))
	all.add_theme_constant_override("separation", 10)

	# 顶栏：纹章 + 标题 + 军资 & 路线胶囊
	var header: HBoxContainer = kit.row(all)
	header.alignment = BoxContainer.ALIGNMENT_CENTER
	header.add_theme_constant_override("separation", 12)
	kit.crest(header, 34, UiKit.GOLD)
	var h: Label = kit.label("野营　／　未熄的火", 28, UiKit.GOLD_BRIGHT)
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(h)
	header.add_child(kit.pill("军资 %d 金" % int(app.campaign.gold), Color(0.18, 0.14, 0.07, 0.94), UiKit.GOLD, UiKit.GOLD_BRIGHT, 14))
	header.add_child(kit.pill(kit.route_name(), Color(0.12, 0.10, 0.09, 0.92), UiKit.BRASS, UiKit.PAPER, 14))

	# 8 页签导航条
	var tabs: HBoxContainer = kit.row(all)
	tabs.add_theme_constant_override("separation", 6)
	for title: String in ["队伍", "装备", "成长", "技能", "转职", "商店", "人物志", "出战"]:
		var is_cur: bool = title == tab
		var tb := kit.button(title, func() -> void: show_camp(title), tabs, is_cur, "tab_active" if is_cur else "tab")
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	kit.rule(all, UiKit.BRASS, 8)

	# 主体双栏：左侧队友名册 + 右侧核心工作区
	var body: HBoxContainer = kit.row(all)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)

	var left_scroll := ScrollContainer.new()
	left_scroll.custom_minimum_size.x = 238
	left_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(left_scroll)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 7)
	left_scroll.add_child(left)

	for u: Dictionary in app.campaign.roster:
		if u.get("removed", false) or u.get("departed", false) or u.get("dead", false):
			continue
		var selected: bool = str(u.id) == app.camp_selected
		var deployed: bool = app.campaign.get("deployed", []).has(u.id)
		var btn := kit.button("", func() -> void:
			app.camp_selected = str(u.id)
			show_camp(app.camp_tab), left, selected)
		btn.custom_minimum_size = Vector2(228, 72)
		var tile := HUD.new("tile", UiKit.GOLD_BRIGHT if selected else HUD.BRASS)
		tile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		tile.show_behind_parent = true
		btn.add_child(tile)
		for st_name: String in ["normal", "hover", "pressed", "focus", "disabled"]:
			btn.add_theme_stylebox_override(st_name, StyleBoxEmpty.new())
		var row_in := HBoxContainer.new()
		row_in.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row_in.offset_left = 10
		row_in.offset_right = -10
		row_in.offset_top = 5
		row_in.offset_bottom = -11
		row_in.add_theme_constant_override("separation", 9)
		row_in.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(row_in)
		var face := kit.portrait(str(u.char_id), "normal", 44)
		face.custom_minimum_size = Vector2(44, 44)
		face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row_in.add_child(face)
		var meta := VBoxContainer.new()
		meta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		meta.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		meta.add_theme_constant_override("separation", 2)
		meta.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row_in.add_child(meta)
		var top_line := kit.row(meta)
		top_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var n_lbl := kit.label(str(u.name), 16, UiKit.GOLD_BRIGHT if selected else UiKit.PAPER)
		n_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_line.add_child(n_lbl)
		if deployed:
			var mark_lbl := kit.label("◆", 13, UiKit.GOLD)
			mark_lbl.size_flags_horizontal = Control.SIZE_SHRINK_END
			mark_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			top_line.add_child(mark_lbl)
		var sub_lbl := kit.label("Lv.%d · %s" % [u.level, D.CLASSES[u.class_id].name], 13, UiKit.MUTED)
		sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		meta.add_child(sub_lbl)

	var sc := ScrollContainer.new()
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(sc)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 12)
	sc.add_child(content)

	var u: Dictionary = camp_unit()
	if not u.is_empty():
		fill_camp(content, u, tab)

	kit.rule(all, UiKit.BRASS, 8)
	var footer: HBoxContainer = kit.row(all)
	kit.button("存档／读档", func() -> void: app.menus_ui.show_saves(true), footer)
	kit.button("设置", app.show_settings, footer)
	kit.button("返回行军图", app.show_world, footer)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(spacer)
	var next_btn := kit.button("确认编队 · 出战" if tab == "出战" else "前往下一地点", app.start_battle if tab == "出战" else app.show_world, footer, int(app.campaign.chapter) >= 5, "primary")
	next_btn.custom_minimum_size.x = 200
	kit.focus_first()

func camp_unit() -> Dictionary:
	for u: Dictionary in app.campaign.roster:
		if str(u.id) == app.camp_selected and not u.get("departed", false) and not u.get("dead", false):
			return u
	if not app.campaign.roster.is_empty():
		app.camp_selected = str(app.campaign.roster[0].id)
		return app.campaign.roster[0]
	return {}

func _hero_header(v: VBoxContainer, u: Dictionary) -> void:
	var card := kit.card_box(v, UiKit.GOLD, 16, 12)
	var top: HBoxContainer = kit.row(card)
	top.add_theme_constant_override("separation", 14)
	top.add_child(kit.framed_portrait(str(u.char_id), "normal", 82, UiKit.GOLD))
	var intro := VBoxContainer.new()
	intro.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	intro.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	intro.add_theme_constant_override("separation", 5)
	top.add_child(intro)
	var title_r := kit.row(intro)
	title_r.add_theme_constant_override("separation", 10)
	title_r.add_child(kit.label(str(u.name), 26, UiKit.GOLD_BRIGHT))
	title_r.add_child(kit.pill(str(D.CLASSES[u.class_id].name), Color(0.20, 0.15, 0.09, 0.9), UiKit.GOLD, UiKit.GOLD_BRIGHT, 13))
	var el_col: Color = kit.element_color(str(u.element))
	title_r.add_child(kit.pill(kit.element_name(str(u.element)), Color(el_col, 0.16), el_col, el_col.lightened(0.25), 13))
	title_r.add_child(kit.pill(kit.alignment_name(str(u.alignment)), Color(0.14, 0.12, 0.10, 0.85), UiKit.BRASS, UiKit.MUTED, 13))

	var exp_row := kit.row(intro)
	exp_row.alignment = BoxContainer.ALIGNMENT_CENTER
	exp_row.add_child(kit.label("等级 %d   经验 %d / 100" % [u.level, int(u.xp) % 100], 15, UiKit.MUTED))
	var exp_bar := kit.stat_bar(float(int(u.xp) % 100), 100.0, UiKit.GOLD, 8)
	exp_bar.custom_minimum_size.x = 180
	exp_bar.size_flags_horizontal = Control.SIZE_SHRINK_END
	exp_row.add_child(exp_bar)

func _standee_showcase(parent: Node, char_id: String, min_width: int = 260) -> void:
	var tex: Texture2D = kit.standee_texture(char_id)
	if tex == null:
		return
	var box := kit.card_box(parent, UiKit.BRASS, 10, 10)
	box.custom_minimum_size.x = min_width
	box.size_flags_horizontal = Control.SIZE_SHRINK_END
	var fig := TextureRect.new()
	fig.texture = tex
	fig.custom_minimum_size = Vector2(min_width - 24, 340)
	fig.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fig.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	fig.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	fig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(fig)

func fill_camp(v: VBoxContainer, u: Dictionary, tab: String) -> void:
	var st: Dictionary = C.stats(u)
	_hero_header(v, u)

	match tab:
		"队伍":
			var split := kit.row(v)
			split.add_theme_constant_override("separation", 14)
			var col_l := VBoxContainer.new()
			col_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			col_l.add_theme_constant_override("separation", 10)
			split.add_child(col_l)

			var bio_card := kit.card_box(col_l, UiKit.BRASS, 14, 12)
			bio_card.add_child(kit.label(str(D.CHARACTERS.get(u.char_id, {}).get("bio", "旅途中的同行者。")), 18, UiKit.PAPER))
			bio_card.add_child(kit.label("职业被动 · " + str(D.PASSIVE_NAMES.get(D.CLASSES[u.class_id].passive, "")), 15, UiKit.GOLD))

			var stat_grid := GridContainer.new()
			stat_grid.columns = 4
			stat_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			col_l.add_child(stat_grid)
			for pair: Array in [
				["生命", st.hp, HUD.CRIMSON], ["法力", st.mp, HUD.ICE],
				["攻击", st.power, UiKit.GOLD], ["防御", st.defense, UiKit.MUTED],
				["移动", st.move, HUD.EMERALD], ["跳跃", st.jump, HUD.EMERALD],
				["射程", st.range, HUD.ICE], ["负重", st.weight, UiKit.MUTED]
			]:
				var c := kit.card_box(stat_grid, pair[2], 10, 6)
				c.add_child(kit.label(str(pair[0]), 12, UiKit.MUTED))
				c.add_child(kit.label(str(int(pair[1])), 21, pair[2]))

			var attr_card := kit.card_box(col_l, UiKit.BRASS, 14, 10)
			attr_card.add_child(kit.label("基础六维", 15, UiKit.GOLD))
			var attr_grid := GridContainer.new()
			attr_grid.columns = 2
			attr_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			attr_card.add_child(attr_grid)
			var names: Dictionary = {"str": "力量", "vit": "体质", "int": "智力", "spi": "精神", "dex": "灵巧", "agi": "敏捷"}
			for key: String in ["str", "vit", "int", "spi", "dex", "agi"]:
				var r := kit.row(attr_grid)
				r.alignment = BoxContainer.ALIGNMENT_CENTER
				var kl := kit.label(str(names[key]), 14, UiKit.MUTED)
				kl.custom_minimum_size.x = 46
				kl.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
				r.add_child(kl)
				r.add_child(kit.stat_bar(float(st[key]), 35.0, UiKit.GOLD, 8))
				var vl := kit.label(str(int(st[key])), 15, UiKit.PAPER)
				vl.custom_minimum_size.x = 32
				vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				vl.size_flags_horizontal = Control.SIZE_SHRINK_END
				r.add_child(vl)

			_standee_showcase(split, str(u.char_id), 250)

		"出战":
			var count_deployed: int = app.campaign.deployed.size()
			var info_card := kit.card_box(v, UiKit.GOLD, 14, 10)
			var info_r := kit.row(info_card)
			info_r.add_child(kit.label("每战最多 6 人（前两战受剧情队伍限制）。主角必须出战。", 16, UiKit.PAPER))
			info_r.add_child(kit.pill("已编入 %d / 6" % count_deployed, Color(0.18, 0.14, 0.08, 0.9), UiKit.GOLD, UiKit.GOLD_BRIGHT, 14))

			var grid := GridContainer.new()
			grid.columns = 2
			grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			v.add_child(grid)
			for member: Dictionary in app.campaign.roster:
				if member.get("departed", false) or member.get("dead", false):
					continue
				var selected: bool = app.campaign.deployed.has(member.id)
				var card := kit.card_box(grid, UiKit.GOLD if selected else Color("4d3d2f"), 12, 10)
				var r := kit.row(card)
				r.alignment = BoxContainer.ALIGNMENT_CENTER
				r.add_child(kit.framed_portrait(str(member.char_id), "normal", 50, UiKit.GOLD if selected else HUD.BRASS))
				var m_info := VBoxContainer.new()
				m_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				m_info.add_theme_constant_override("separation", 2)
				r.add_child(m_info)
				m_info.add_child(kit.label(str(member.name), 18, UiKit.GOLD_BRIGHT if selected else UiKit.PAPER))
				m_info.add_child(kit.label("Lv.%d · %s" % [member.level, D.CLASSES[member.class_id].name], 13, UiKit.MUTED))
				var tag_txt: String = "必出" if str(member.id) == "shen" else ("◆ 已出战" if selected else "◇ 候补")
				var btn := kit.button(tag_txt, func() -> void:
					if str(member.id) == "shen":
						kit.toast("艾伦必须出战")
						return
					kit.report_result(C.set_deployed(app.campaign, str(member.id), not app.campaign.deployed.has(member.id)))
					show_camp("出战"), r, bool(member.get("removed", false)), "primary" if selected else "default")
				btn.custom_minimum_size.x = 110

		"成长":
			var pts_card := kit.card_box(v, UiKit.GOLD if int(u.points) > 0 else UiKit.BRASS, 14, 10)
			var pts_r := kit.row(pts_card)
			pts_r.alignment = BoxContainer.ALIGNMENT_CENTER
			pts_r.add_child(kit.label("待分配属性点：%d" % int(u.points), 20, UiKit.GOLD_BRIGHT if int(u.points) > 0 else UiKit.PAPER))
			kit.button("推荐加点", func() -> void:
				var key: String = "int" if u.class_id == "mage" else ("spi" if u.class_id == "cleric" else ("dex" if u.class_id in ["archer", "rogue", "star"] else "str"))
				while int(u.points) > 0:
					C.allocate(app.campaign, u.id, key)
				show_camp("成长"), pts_r, int(u.points) <= 0, "primary")
			kit.button("重置加点 · 120金", func() -> void:
				kit.report_result(C.reset_points(app.campaign, u.id))
				show_camp("成长"), pts_r)

			var grid := GridContainer.new()
			grid.columns = 2
			grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			v.add_child(grid)
			var names: Dictionary = {"str": "力量", "vit": "体质", "int": "智力", "spi": "精神", "dex": "灵巧", "agi": "敏捷"}
			var hints: Dictionary = {"str": "物理伤害", "vit": "生命与防御", "int": "法术伤害", "spi": "法力与抗性", "dex": "命中与暴击", "agi": "回避与出手速度"}
			for key: String in ["str", "vit", "int", "spi", "dex", "agi"]:
				var card := kit.card_box(grid, UiKit.BRASS, 14, 10)
				var top_r := kit.row(card)
				top_r.alignment = BoxContainer.ALIGNMENT_CENTER
				var lbl_col := VBoxContainer.new()
				lbl_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				lbl_col.add_theme_constant_override("separation", 1)
				top_r.add_child(lbl_col)
				lbl_col.add_child(kit.label("%s  %d" % [names[key], st[key]], 20, UiKit.GOLD_BRIGHT))
				lbl_col.add_child(kit.label(str(hints[key]), 13, UiKit.MUTED))
				var plus := kit.button("＋", func() -> void:
					C.allocate(app.campaign, u.id, key)
					show_camp("成长"), top_r, int(u.points) <= 0, "primary" if int(u.points) > 0 else "default")
				plus.custom_minimum_size = Vector2(54, 40)
				card.add_child(kit.stat_bar(float(st[key]), 35.0, UiKit.GOLD, 8))

		"技能":
			var sp_card := kit.card_box(v, UiKit.GOLD if int(u.sp) > 0 else UiKit.BRASS, 14, 10)
			var sp_r := kit.row(sp_card)
			sp_r.alignment = BoxContainer.ALIGNMENT_CENTER
			sp_r.add_child(kit.label("可用技能点：%d　／　每个技能最高强化至 Lv.3" % int(u.sp), 18, UiKit.GOLD_BRIGHT))
			kit.button("重置技能 · 120金", func() -> void:
				kit.report_result(C.reset_skills(app.campaign, u.id))
				show_camp("技能"), sp_r)

			var grid := GridContainer.new()
			grid.columns = 2
			grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			v.add_child(grid)
			for id: String in D.CLASSES[u.class_id].skills:
				var sk: Dictionary = D.SKILLS[id]
				var rank: int = int(u.skills.get(id, 0))
				var card := kit.card_box(grid, UiKit.GOLD if rank > 0 else Color("4a3a2c"), 14, 10)
				var top_r := kit.row(card)
				top_r.alignment = BoxContainer.ALIGNMENT_CENTER
				var stars := ""
				for si: int in 3:
					stars += "◆" if si < rank else "◇"
				top_r.add_child(kit.label(str(sk.name), 20, UiKit.GOLD_BRIGHT if rank > 0 else UiKit.PAPER))
				top_r.add_child(kit.pill(stars, Color(0.16, 0.12, 0.08, 0.9), UiKit.GOLD if rank > 0 else UiKit.BRASS, UiKit.GOLD_BRIGHT if rank > 0 else UiKit.MUTED, 13))
				var p_row := kit.row(card)
				p_row.add_child(kit.pill("MP %d" % int(sk.mp), Color(0.08, 0.14, 0.18, 0.9), HUD.ICE, HUD.ICE, 12))
				p_row.add_child(kit.pill("射程 %d" % int(sk.range), Color(0.16, 0.13, 0.10, 0.9), UiKit.BRASS, UiKit.PAPER, 12))
				var btn_txt: String = "已满级" if rank >= 3 else ("强化至 Lv.%d" % (rank + 1) if rank > 0 else "学习技能")
				kit.button(btn_txt, func() -> void:
					kit.report_result(C.learn_skill(app.campaign, u.id, id))
					show_camp("技能"), card, rank >= 3, "primary" if rank < 3 and int(u.sp) > 0 else "default")

		"转职":
			var tip := kit.card_box(v, UiKit.BRASS, 14, 9)
			tip.add_child(kit.label("转职费用 80 金币。进阶条件 — 誓卫骑士：Lv.4、体质 16、秩序；逐星者：Lv.4、灵巧 16、非秩序。", 15, UiKit.MUTED))
			var split := kit.row(v)
			split.add_theme_constant_override("separation", 14)
			var cls_grid := GridContainer.new()
			cls_grid.columns = 2
			cls_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			split.add_child(cls_grid)
			for id: String in D.CLASSES:
				var cls: Dictionary = D.CLASSES[id]
				var is_cur: bool = id == u.class_id
				var card := kit.card_box(cls_grid, UiKit.GOLD if is_cur else Color("4f3e2f"), 12, 10)
				var h_r := kit.row(card)
				h_r.add_child(kit.label(str(cls.name), 19, UiKit.GOLD_BRIGHT if is_cur else UiKit.PAPER))
				if is_cur:
					h_r.add_child(kit.pill("当前", Color(0.22, 0.16, 0.08, 0.94), UiKit.GOLD, UiKit.GOLD_BRIGHT, 12))
				card.add_child(kit.label("移动 %d · 跳跃 %d" % [cls.move, cls.jump], 13, UiKit.MUTED))
				card.add_child(kit.label(str(D.PASSIVE_NAMES.get(cls.passive, "")), 13, UiKit.GOLD))
				kit.button("当前职业" if is_cur else "转职 · 80金", func() -> void:
					kit.report_result(C.change_class(app.campaign, u.id, id))
					show_camp("转职"), card, is_cur, "default" if is_cur else "primary")
			_standee_showcase(split, str(u.char_id), 230)

		"装备":
			var eq_row := kit.row(v)
			eq_row.add_theme_constant_override("separation", 10)
			for slot: String in ["weapon", "armor", "accessory"]:
				var item_id: String = str(u.equipment.get(slot, ""))
				var item: Dictionary = D.ITEMS.get(item_id, {})
				var slot_title: String = {"weapon": "武器", "armor": "防具", "accessory": "饰品"}[slot]
				var card := kit.card_box(eq_row, UiKit.GOLD if not item.is_empty() else Color("4a3b2e"), 12, 10)
				var r := kit.row(card)
				r.alignment = BoxContainer.ALIGNMENT_CENTER
				if slot == "weapon" and not item_id.is_empty():
					r.add_child(kit.weapon_icon(item_id, 42, str(item.get("kind", ""))))
				else:
					var g := HUD.new({"weapon": "sword", "armor": "armor", "accessory": "accessory"}[slot], UiKit.GOLD)
					g.custom_minimum_size = Vector2(30, 30)
					r.add_child(g)
				var info := VBoxContainer.new()
				info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				r.add_child(info)
				info.add_child(kit.label(slot_title, 12, UiKit.MUTED))
				info.add_child(kit.label(str(item.get("name", "未装备")), 17, UiKit.GOLD_BRIGHT))
				if not item.is_empty():
					info.add_child(kit.label("攻+%d 防+%d 负重%d" % [int(item.get("power", 0)), int(item.get("defense", 0)), int(item.get("weight", 0))], 12, UiKit.MUTED))

			var inv_grid := GridContainer.new()
			inv_grid.columns = 2
			inv_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			v.add_child(inv_grid)
			for id: String in app.campaign.inventory:
				var item: Dictionary = D.ITEMS.get(id, {})
				if item.is_empty() or int(app.campaign.inventory[id]) <= 0 or str(item.get("slot", "")) not in ["weapon", "armor", "accessory"]:
					continue
				var card := kit.card_box(inv_grid, UiKit.BRASS, 12, 9)
				var r := kit.row(card)
				r.alignment = BoxContainer.ALIGNMENT_CENTER
				if str(item.get("slot", "")) == "weapon":
					r.add_child(kit.weapon_icon(id, 40, str(item.get("kind", ""))))
				else:
					var g := HUD.new("armor" if str(item.get("slot", "")) == "armor" else "accessory", UiKit.GOLD)
					g.custom_minimum_size = Vector2(28, 28)
					r.add_child(g)
				var mid := VBoxContainer.new()
				mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				r.add_child(mid)
				mid.add_child(kit.label("%s  ×%d" % [item.name, app.campaign.inventory[id]], 16, UiKit.PAPER))
				mid.add_child(kit.label("攻+%d 防+%d 负重%d" % [int(item.get("power", 0)), int(item.get("defense", 0)), int(item.get("weight", 0))], 13, UiKit.MUTED))
				var eb := kit.button("装备", func() -> void:
					kit.report_result(C.equip_item(app.campaign, u.id, id))
					show_camp("装备"), r)
				eb.custom_minimum_size.x = 78

		"商店":
			var tip := kit.card_box(v, UiKit.BRASS, 14, 8)
			tip.add_child(kit.label("随着战役章节推进，军需官将解锁更高阶的武器与护甲。", 15, UiKit.MUTED))
			var grid := GridContainer.new()
			grid.columns = 2
			grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			v.add_child(grid)
			for id: String in D.ITEMS:
				var item: Dictionary = D.ITEMS[id]
				if int(item.get("tier", 1)) > mini(3, 1 + int(app.campaign.chapter) / 2):
					continue
				var can_buy: bool = int(app.campaign.gold) >= int(item.price)
				var card := kit.card_box(grid, UiKit.GOLD if can_buy else Color("4a3b2e"), 12, 9)
				var r := kit.row(card)
				r.alignment = BoxContainer.ALIGNMENT_CENTER
				if str(item.get("slot", "")) == "weapon":
					r.add_child(kit.weapon_icon(id, 40, str(item.get("kind", ""))))
				else:
					var icon_id: String = {"armor": "armor", "accessory": "accessory", "consumable": "item"}.get(str(item.get("slot", "")), "item")
					var g := HUD.new(icon_id, UiKit.GOLD)
					g.custom_minimum_size = Vector2(28, 28)
					r.add_child(g)
				var mid := VBoxContainer.new()
				mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				r.add_child(mid)
				mid.add_child(kit.label("%s  (持有 %d)" % [item.name, int(app.campaign.inventory.get(id, 0))], 16, UiKit.PAPER))
				var spec: String = "攻+%d 防+%d 负重%d" % [int(item.get("power", 0)), int(item.get("defense", 0)), int(item.get("weight", 0))] if str(item.get("slot", "")) != "consumable" else "战场上使用的消耗品"
				mid.add_child(kit.label(spec, 13, UiKit.MUTED))
				var buy_btn := kit.button("%d 金" % int(item.price), func() -> void:
					kit.report_result(C.buy(app.campaign, id))
					show_camp("商店"), r, not can_buy, "primary" if can_buy else "default")
				buy_btn.custom_minimum_size.x = 92

		"人物志":
			var split := kit.row(v)
			split.add_theme_constant_override("separation", 14)
			var col_l := VBoxContainer.new()
			col_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			col_l.add_theme_constant_override("separation", 10)
			split.add_child(col_l)

			var person: Dictionary = D.CHARACTERS.get(u.char_id, {})
			if not person.is_empty():
				var full_name: String = person.full_name if u.char_id != "shen" or int(app.campaign.chapter) >= 2 else person.name
				var p_card := kit.card_box(col_l, UiKit.GOLD, 14, 10)
				p_card.add_child(kit.label(full_name, 22, UiKit.GOLD_BRIGHT))
				p_card.add_child(kit.label(str(person.get("bio", "")), 16, UiKit.PAPER))

			var ch_card := kit.card_box(col_l, UiKit.BRASS, 14, 10)
			ch_card.add_child(kit.label("王国编年史", 20, UiKit.GOLD_BRIGHT))
			ch_card.add_child(kit.label("灰冠历七十三年：国王病逝，继承人未定。石庭议会以军粮维系城市，芦湾同盟以封锁争取自治，圣灯教廷以救济收拢债务。海峡对岸的维萨联邦，把贷款当作介入内战的门票。", 16))
			if int(app.campaign.chapter) >= 2:
				ch_card.add_child(kit.label("◆ 断碑峡之证：税所回执、粮册夹页和收容名录证实，艾伦是前王室监察官埃德蒙·阿什福德的儿子。托马斯·贝克将他抚养成人。", 16, UiKit.GOLD))
			if not str(app.campaign.route).is_empty():
				ch_card.add_child(kit.label("◆ 芦湾之决：" + kit.route_name() + "。一位旧友离开，一位新的同行者加入。没有人能以救下的生命抵销另一边的损失。", 16, UiKit.GOLD))
			if int(app.campaign.chapter) >= 4:
				ch_card.add_child(kit.label("◆ 霜阶堡之证：保税库的誓印与仓门魔纹共用编号。重复抵押的粮食仍在供养奥雷利乌斯掌控的神殿灯阵。", 16, UiKit.GOLD))

			var rec_card := kit.card_box(col_l, UiKit.BRASS, 14, 10)
			var ruan: Dictionary = C.roster_unit(app.campaign, "ruan")
			var recruitment_text: String = "芬恩已在战役中阵亡。" if ruan.get("dead", false) else ("芬恩已自愿解甲，加入队伍。" if app.campaign.flags.get("recruited", false) else "尚未取得芬恩的信任。")
			rec_card.add_child(kit.label("招募记录：" + recruitment_text, 16, UiKit.MUTED))
			var villagers: Variant = app.campaign.flags.get("villagers", {})
			if villagers is Dictionary:
				var v_row := kit.row(rec_card)
				for i: int in range(D.VILLAGER_NAMES.size()):
					var status: String = {"evacuated": "已撤离", "dead": "阵亡", "unrescued": "未撤离"}.get(villagers.get("civilian_%d" % i, ""), "")
					if not status.is_empty():
						v_row.add_child(kit.pill("%s · %s" % [D.VILLAGER_NAMES[i], status], Color(0.14, 0.12, 0.10, 0.9), UiKit.GOLD if status == "已撤离" else UiKit.RED, UiKit.PAPER, 13))

			_standee_showcase(split, str(u.char_id), 240)
