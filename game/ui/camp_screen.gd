extends RefCounted

## 野营全 8 页签界面（队伍、装备、成长、技能、转职、商店、人物志、出战）。

const D = preload("res://game/data.gd")
const C = preload("res://game/core.gd")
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
	var all: VBoxContainer = kit.panel_at(app.ui, Rect2(0.035, 0.035, 0.93, 0.93), Vector4(0, 0, 0, 0))
	var header: HBoxContainer = kit.row(all)
	var h: Label = kit.label("野营　／　未熄的火", 32, UiKit.GOLD)
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(h)
	header.add_child(kit.label("军资 %d　｜　%s" % [int(app.campaign.gold), kit.route_name()], 18, UiKit.MUTED))
	var tabs: HBoxContainer = kit.row(all)
	for title: String in ["队伍", "装备", "成长", "技能", "转职", "商店", "人物志", "出战"]:
		kit.button(title, func() -> void: show_camp(title), tabs, title == tab)
	var body: HBoxContainer = kit.row(all)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 245
	body.add_child(left)
	for u: Dictionary in app.campaign.roster:
		if u.get("removed", false) or u.get("departed", false) or u.get("dead", false):
			continue
		kit.button("%s　Lv.%d\n%s" % [u.name, u.level, D.CLASSES[u.class_id].name], func() -> void:
			app.camp_selected = str(u.id)
			show_camp(app.camp_tab), left, str(u.id) == app.camp_selected)
	var sc := ScrollContainer.new()
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(sc)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(content)
	var u: Dictionary = camp_unit()
	if not u.is_empty():
		fill_camp(content, u, tab)
	var footer: HBoxContainer = kit.row(all)
	kit.button("存档／读档", func() -> void: app.menus_ui.show_saves(true), footer)
	kit.button("设置", app.show_settings, footer)
	kit.button("返回行军图", app.show_world, footer)
	kit.button("确认编队 · 出战" if tab == "出战" else "前往下一地点", app.start_battle if tab == "出战" else app.show_world, footer, int(app.campaign.chapter) >= 5)
	kit.focus_first()

func camp_unit() -> Dictionary:
	for u: Dictionary in app.campaign.roster:
		if str(u.id) == app.camp_selected and not u.get("departed", false) and not u.get("dead", false):
			return u
	if not app.campaign.roster.is_empty():
		app.camp_selected = str(app.campaign.roster[0].id)
		return app.campaign.roster[0]
	return {}

func fill_camp(v: VBoxContainer, u: Dictionary, tab: String) -> void:
	var st: Dictionary = C.stats(u)
	var top: HBoxContainer = kit.row(v)
	top.add_child(kit.portrait(str(u.char_id), "normal", 100))
	var intro := VBoxContainer.new()
	intro.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(intro)
	intro.add_child(kit.label(str(u.name) + "　·　" + str(D.CLASSES[u.class_id].name), 27, UiKit.GOLD))
	intro.add_child(kit.label("等级%d　经验%d　%s / %s" % [u.level, u.xp, kit.element_name(u.element), kit.alignment_name(u.alignment)], 18, UiKit.MUTED))
	match tab:
		"队伍":
			v.add_child(kit.label(str(D.CHARACTERS.get(u.char_id, {}).get("bio", "旅途中的同行者。")), 21))
			v.add_child(kit.label("生命 %d　法力 %d　移动 %d　跳跃 %d\n攻击 %d　防御 %d　负重 %d" % [st.hp, st.mp, st.move, st.jump, st.power, st.defense, st.weight], 21))
			v.add_child(kit.label("职业被动：" + str(D.PASSIVE_NAMES.get(D.CLASSES[u.class_id].passive, "")), 18, UiKit.MUTED))
		"出战":
			v.add_child(kit.label("每战最多6人（前两战受剧情队伍限制）。主角必须出战。", 20))
			for member: Dictionary in app.campaign.roster:
				if member.get("departed", false) or member.get("dead", false):
					continue
				var selected: bool = app.campaign.deployed.has(member.id)
				kit.button(("◆ " if selected else "◇ ") + str(member.name), func() -> void:
					if str(member.id) == "shen":
						kit.toast("艾伦必须出战")
						return
					kit.report_result(C.set_deployed(app.campaign, str(member.id), not app.campaign.deployed.has(member.id)))
					show_camp("出战"), v, bool(member.get("removed", false)))
		"成长":
			v.add_child(kit.label("待分配属性点：%d" % int(u.points), 22))
			for key: String in ["str", "vit", "int", "spi", "dex", "agi"]:
				var names: Dictionary = {"str": "力量", "vit": "体质", "int": "智力", "spi": "精神", "dex": "灵巧", "agi": "敏捷"}
				kit.button("%s　%d　＋" % [names[key], st[key]], func() -> void:
					C.allocate(app.campaign, u.id, key)
					show_camp("成长"), v, int(u.points) <= 0)
			var rr: HBoxContainer = kit.row(v)
			kit.button("推荐加点", func() -> void:
				var key: String = "int" if u.class_id == "mage" else ("spi" if u.class_id == "cleric" else ("dex" if u.class_id in ["archer", "rogue", "star"] else "str"))
				while int(u.points) > 0:
					C.allocate(app.campaign, u.id, key)
				show_camp("成长"), rr, int(u.points) <= 0)
			kit.button("重置加点 · 120金", func() -> void:
				kit.report_result(C.reset_points(app.campaign, u.id))
				show_camp("成长"), rr)
		"技能":
			v.add_child(kit.label("技能点：%d　／　每个技能可强化至3级" % int(u.sp), 21))
			for id: String in D.CLASSES[u.class_id].skills:
				var sk: Dictionary = D.SKILLS[id]
				kit.button("%s　Lv.%d　MP%d　射程%d　学习/强化" % [sk.name, int(u.skills.get(id, 0)), sk.mp, sk.range], func() -> void:
					kit.report_result(C.learn_skill(app.campaign, u.id, id))
					show_camp("技能"), v)
			kit.button("重置技能 · 120金", func() -> void:
				kit.report_result(C.reset_skills(app.campaign, u.id))
				show_camp("技能"), v)
		"转职":
			v.add_child(kit.label("转职80金币。誓卫：Lv4、体质16、秩序；逐星者：Lv4、灵巧16、非秩序。", 18, UiKit.MUTED))
			for id: String in D.CLASSES:
				var cls: Dictionary = D.CLASSES[id]
				kit.button("%s　移动%d / 跳跃%d　｜　%s" % [cls.name, cls.move, cls.jump, D.PASSIVE_NAMES.get(cls.passive, "")], func() -> void:
					kit.report_result(C.change_class(app.campaign, u.id, id))
					show_camp("转职"), v, id == u.class_id)
		"装备":
			for slot: String in ["weapon", "armor", "accessory"]:
				var item_id: String = str(u.equipment.get(slot, ""))
				v.add_child(kit.label({"weapon": "武器", "armor": "防具", "accessory": "饰品"}[slot] + "：" + str(D.ITEMS.get(item_id, {"name": "未装备"}).name), 20, UiKit.GOLD))
			for id: String in app.campaign.inventory:
				var item: Dictionary = D.ITEMS.get(id, {})
				if item.is_empty() or int(app.campaign.inventory[id]) <= 0 or str(item.get("slot", "")) not in ["weapon", "armor", "accessory"]:
					continue
				kit.button("装备 %s　×%d　负重%d" % [item.name, app.campaign.inventory[id], item.weight], func() -> void:
					kit.report_result(C.equip_item(app.campaign, u.id, id))
					show_camp("装备"), v)
		"商店":
			v.add_child(kit.label("随着章节推进，军需官将带来更好的装备。", 19, UiKit.MUTED))
			for id: String in D.ITEMS:
				var item: Dictionary = D.ITEMS[id]
				if int(item.get("tier", 1)) > mini(3, 1 + int(app.campaign.chapter) / 2):
					continue
				kit.button("%s　%d金　（持有%d）" % [item.name, item.price, int(app.campaign.inventory.get(id, 0))], func() -> void:
					kit.report_result(C.buy(app.campaign, id))
					show_camp("商店"), v, int(app.campaign.gold) < int(item.price))
		"人物志":
			var person: Dictionary = D.CHARACTERS.get(u.char_id, {})
			if not person.is_empty():
				var full_name: String = person.full_name if u.char_id != "shen" or int(app.campaign.chapter) >= 2 else person.name
				v.add_child(kit.label(full_name, 24, UiKit.GOLD))
			v.add_child(kit.label("王国编年史", 24, UiKit.GOLD))
			v.add_child(kit.label("灰冠历七十三年：国王病逝，继承人未定。石庭议会以军粮维系城市，芦湾同盟以封锁争取自治，圣灯教廷以救济收拢债务。海峡对岸的维萨联邦，把贷款当作介入内战的门票。", 21))
			if int(app.campaign.chapter) >= 2:
				v.add_child(kit.label("断碑峡之证：税所回执、粮册夹页和收容名录证实，艾伦是前王室监察官埃德蒙·阿什福德的儿子。托马斯·贝克将他抚养成人。", 20))
			if not str(app.campaign.route).is_empty():
				v.add_child(kit.label("芦湾之决：" + kit.route_name() + "。一位旧友离开，一位新的同行者加入。没有人能以救下的生命抵销另一边的损失。", 20))
			if int(app.campaign.chapter) >= 4:
				v.add_child(kit.label("霜阶堡之证：保税库的誓印与仓门魔纹共用编号。重复抵押的粮食仍在供养奥雷利乌斯掌控的神殿灯阵。", 20))
			var ruan: Dictionary = C.roster_unit(app.campaign, "ruan")
			var recruitment_text: String = "芬恩已在战役中阵亡。" if ruan.get("dead", false) else ("芬恩已自愿解甲，加入队伍。" if app.campaign.flags.get("recruited", false) else "尚未取得芬恩的信任。")
			v.add_child(kit.label("招募记录：" + recruitment_text, 20, UiKit.MUTED))
			var villagers: Variant = app.campaign.flags.get("villagers", {})
			if villagers is Dictionary:
				for i: int in range(D.VILLAGER_NAMES.size()):
					var status: String = {"evacuated": "已撤离", "dead": "阵亡", "unrescued": "未撤离"}.get(villagers.get("civilian_%d" % i, ""), "")
					if not status.is_empty():
						v.add_child(kit.label("%s · %s" % [D.VILLAGER_NAMES[i], status], 18, UiKit.MUTED))
