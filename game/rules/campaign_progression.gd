extends RefCounted

## 战役状态初始化、战后结算与营地养成（转职、装备、技能、加点、商店、出战编队）。

const D = preload("res://game/data.gd")
const R = preload("res://game/rules/combat_rules.gd")
const B = preload("res://game/rules/turn_and_battle.gd")

static func new_campaign(difficulty: String = "normal") -> Dictionary:
	if not ["easy", "normal", "hard"].has(difficulty):
		difficulty = "normal"
	var roster: Array = []
	for id: String in ["shen", "lu", "tang", "wen"]:
		roster.append(R.make_unit(id))
	return {"version": 1, "chapter": 0, "route": "", "difficulty": difficulty, "roster": roster, "deployed": ["shen", "lu", "tang", "wen"], "inventory": {"potion": 6, "revive_item": 2}, "gold": 360, "flags": {}, "read": [], "log": [], "phase": "world"}

static func finish_battle(c: Dictionary, b: Dictionary) -> Dictionary:
	if B.outcome(b) != "victory" or int(c.chapter) != int(b.level_index) or b.flags.get("finished", false):
		return R.result(false, "未取得胜利或奖励已领取")
	b.flags.finished = true
	var participating: Dictionary = {}
	for u: Dictionary in b.units:
		if u.team != "player":
			continue
		participating[u.id] = true
		var persistent: Dictionary = u.duplicate(true)
		persistent.status = {}
		persistent.removed = false
		persistent.down = 0
		persistent.moved = false
		persistent.acted = false
		persistent.retreated = false
		R.grant_xp(persistent, 60 + int(b.level_index) * 15)
		persistent.hp = 0 if persistent.dead else R.stats(persistent).hp
		persistent.mp = R.stats(persistent).mp
		var old: Dictionary = R.roster_unit(c, persistent.id)
		if old.is_empty():
			c.roster.append(persistent)
			if c.deployed.size() < 6:
				c.deployed.append(persistent.id)
		else:
			old.clear()
			old.merge(persistent)
	for member: Dictionary in c.roster:
		if member.get("dead", false):
			c.deployed.erase(member.id)
	for u: Dictionary in c.roster:
		if not u.get("departed", false) and not u.get("dead", false):
			if not participating.has(u.id):
				R.grant_xp(u, 60 + int(b.level_index) * 15)
			u.hp = R.stats(u).hp
			u.mp = R.stats(u).mp
	c.inventory = b.inventory.duplicate(true)
	c.gold += 180 + int(b.level_index) * 100 + int(b.gold)
	for key: String in b.flags:
		if key != "finished":
			c.flags[key] = b.flags[key]
	c.flags["won_%d" % int(b.level_index)] = true
	if int(b.level_index) == 2:
		c.flags.rescued = b.goal.rescued
		c.flags.villagers = {}
		for i: int in range(D.VILLAGER_NAMES.size()):
			var id: String = "civilian_%d" % i
			var civilian: Dictionary = R.unit_by_id(b, id)
			if not civilian.is_empty():
				c.flags.villagers[id] = "evacuated" if civilian.get("escaped", false) else ("dead" if civilian.get("dead", false) else "unrescued")
		c.flags.ruan_regret = not b.flags.get("recruited_ruan", false)
		c.flags.recruited = bool(b.flags.get("recruited_ruan", false))
	if int(b.level_index) == 3 and b.flags.get("event4", false):
		promote_route_companion(R.roster_unit(c, route_companion(b)), b.route, c.inventory)
	if int(b.level_index) == 1 and R.roster_unit(c, "chi").is_empty():
		var joined: Dictionary = R.make_unit("chi", "", 3)
		c.roster.append(joined)
		c.deployed.append("chi")
		c.flags.chi_joined = true
	c.chapter += 1
	c.phase = "ending" if int(c.chapter) >= 5 else "camp"
	if int(c.chapter) >= 5:
		c.flags.ending = c.route
	return R.result(true)

static func choose_route(c: Dictionary, route: String) -> Dictionary:
	if int(c.chapter) != 2 or not c.route.is_empty() or not ["order", "chaos"].has(route) or c.phase == "battle":
		return R.result(false, "当前不能选择路线")
	c.route = route
	var hero: Dictionary = R.roster_unit(c, "shen")
	if not hero.is_empty():
		hero.alignment = route
	var leaving: String = "tang" if route == "order" else "lu"
	var joining: String = "su" if route == "order" else "ye"
	var old: Dictionary = R.roster_unit(c, leaving)
	if not old.is_empty():
		old.departed = true
	c.deployed.erase(leaving)
	var u: Dictionary = R.make_unit(joining, "", 3)
	c.roster.append(u)
	c.deployed.append(joining)
	c.flags.route_chosen = true
	return R.result(true)

static func camp_unit(c: Dictionary, id: String) -> Dictionary:
	if c.phase == "battle":
		return {}
	var u: Dictionary = R.roster_unit(c, id)
	if u.get("dead", false) or u.get("departed", false):
		return {}
	return u

static func change_class(c: Dictionary, id: String, class_id: String) -> Dictionary:
	var u: Dictionary = camp_unit(c, id)
	if u.is_empty() or not D.CLASSES.has(class_id) or class_id == u.class_id:
		return R.result(false, "无法转职")
	var s: Dictionary = R.stats(u)
	if class_id == "oath" and (int(u.level) < 4 or int(s.vit) < 16 or u.alignment != "order"):
		return R.result(false, "誓卫骑士需要等级4、体质16与秩序倾向")
	if class_id == "star" and (int(u.level) < 4 or int(s.dex) < 16 or u.alignment == "order"):
		return R.result(false, "逐星者需要等级4、灵巧16与自由或中立倾向")
	if int(c.gold) < 80:
		return R.result(false, "金币不足")
	c.gold -= 80
	apply_class(u, class_id, c.inventory)
	return R.result(true)

static func route_companion(b: Dictionary) -> String:
	return "su" if b.route == "order" else "ye"

static func apply_fort_promotion(b: Dictionary) -> void:
	if int(b.level_index) == 3 and b.flags.get("event4", false):
		promote_route_companion(R.unit_by_id(b, route_companion(b)), b.route, b.inventory)

static func promote_route_companion(u: Dictionary, route: String, inventory: Dictionary) -> void:
	var class_id: String = "oath" if route == "order" else "star"
	if not u.is_empty() and not u.get("dead", false) and u.class_id != class_id:
		apply_class(u, class_id, inventory)

static func apply_class(u: Dictionary, class_id: String, inventory: Dictionary) -> void:
	var previous: Dictionary = D.CLASSES[u.class_id]
	var next: Dictionary = D.CLASSES[class_id]
	for attr: String in D.ATTRIBUTES:
		u.base[attr] += int(next.base[attr]) - int(previous.base[attr])
	u.class_id = class_id
	if not u.skills.has(next.skills[0]):
		u.skills[next.skills[0]] = 1
	for slot: String in ["weapon", "armor"]:
		var item_id: String = u.equipment[slot]
		if not item_id.is_empty():
			var allowed: Array = next.weapons if slot == "weapon" else next.armors
			if not allowed.has(D.ITEMS[item_id].kind):
				inventory[item_id] = int(inventory.get(item_id, 0)) + 1
				u.equipment[slot] = ""
	u.hp = mini(int(u.hp), int(R.stats(u).hp))
	u.mp = mini(int(u.mp), int(R.stats(u).mp))

static func equip_item(c: Dictionary, id: String, item_id: String) -> Dictionary:
	var u: Dictionary = camp_unit(c, id)
	if u.is_empty() or not D.ITEMS.has(item_id) or int(c.inventory.get(item_id, 0)) <= 0:
		return R.result(false, "无法装备此物品")
	var item: Dictionary = D.ITEMS[item_id]
	if item.slot == "consumable":
		return R.result(false, "药品应在战斗中使用")
	var template: Dictionary = D.CLASSES[u.class_id]
	if item.slot == "weapon" and not template.weapons.has(item.kind) or item.slot == "armor" and not template.armors.has(item.kind):
		return R.result(false, "职业不能使用该装备")
	var previous: String = u.equipment.get(item.slot, "")
	c.inventory[item_id] -= 1
	if not previous.is_empty():
		c.inventory[previous] = int(c.inventory.get(previous, 0)) + 1
	u.equipment[item.slot] = item_id
	u.hp = mini(int(u.hp), int(R.stats(u).hp))
	u.mp = mini(int(u.mp), int(R.stats(u).mp))
	return R.result(true)

static func learn_skill(c: Dictionary, id: String, skill_id: String) -> Dictionary:
	var u: Dictionary = camp_unit(c, id)
	if u.is_empty() or not D.CLASSES[u.class_id].skills.has(skill_id):
		return R.result(false, "当前职业无法学习此技能")
	var index: int = D.CLASSES[u.class_id].skills.find(skill_id)
	var rank: int = int(u.skills.get(skill_id, 0))
	var cost: int = 1 if rank > 0 else maxi(1, index)
	if rank >= 3 or int(u.level) < index + 1 or int(u.sp) < cost:
		return R.result(false, "等级、技能点不足或已达三级")
	u.sp -= cost
	u.skills[skill_id] = rank + 1
	u.skill_spent[skill_id] = int(u.skill_spent.get(skill_id, 0)) + cost
	return R.result(true)

static func allocate(c: Dictionary, id: String, stat: String) -> Dictionary:
	var u: Dictionary = camp_unit(c, id)
	if u.is_empty() or not D.ATTRIBUTES.has(stat) or int(u.points) <= 0:
		return R.result(false, "没有可分配属性点")
	u.points -= 1
	u.allocated[stat] += 1
	return R.result(true)

static func buy(c: Dictionary, item_id: String) -> Dictionary:
	if c.phase == "battle" or not D.ITEMS.has(item_id):
		return R.result(false, "当前不能购买")
	var item: Dictionary = D.ITEMS[item_id]
	var tier: int = mini(3, 1 + int(c.chapter) / 2)
	if int(item.tier) > tier:
		return R.result(false, "当前章节尚未解锁")
	if int(c.gold) < int(item.price):
		return R.result(false, "金币不足")
	c.gold -= int(item.price)
	c.inventory[item_id] = int(c.inventory.get(item_id, 0)) + 1
	return R.result(true)

static func reset_points(c: Dictionary, id: String) -> Dictionary:
	var u: Dictionary = camp_unit(c, id)
	if u.is_empty() or int(c.gold) < 120:
		return R.result(false, "无法重置属性点")
	c.gold -= 120
	for attr: String in D.ATTRIBUTES:
		u.points += int(u.allocated[attr])
		u.allocated[attr] = 0
	u.hp = mini(int(u.hp), int(R.stats(u).hp))
	u.mp = mini(int(u.mp), int(R.stats(u).mp))
	return R.result(true)

static func reset_skills(c: Dictionary, id: String) -> Dictionary:
	var u: Dictionary = camp_unit(c, id)
	if u.is_empty() or int(c.gold) < 120:
		return R.result(false, "无法重置技能点")
	c.gold -= 120
	for spent: int in u.skill_spent.values():
		u.sp += spent
	u.skill_spent = {}
	u.skills = {str(D.CLASSES[u.class_id].skills[0]): 1}
	return R.result(true)

static func set_deployed(c: Dictionary, id: String, enabled: bool) -> Dictionary:
	if camp_unit(c, id).is_empty() or id == "shen" and not enabled:
		return R.result(false, "主角必须出战且不能选择阵亡者")
	if enabled:
		if c.deployed.has(id):
			return R.result(true)
		if c.deployed.size() >= mini(6, 4 + int(c.chapter)):
			return R.result(false, "出战人数已满")
		c.deployed.append(id)
	else:
		c.deployed.erase(id)
	return R.result(true)
