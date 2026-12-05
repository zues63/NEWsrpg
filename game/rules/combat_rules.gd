extends RefCounted

## 战斗基础规则：单位属性计算、寻路、视线、伤害/命中预览与移动攻击规划。

const D = preload("res://game/data.gd")
const DIRS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]

static func result(ok: bool, reason: String = "", events: Array = []) -> Dictionary:
	return {"ok": ok, "reason": reason, "events": events}

static func make_unit(char_id: String, class_id: String = "", level: int = 1, team: String = "player", id: String = "") -> Dictionary:
	var person: Dictionary = D.CHARACTERS.get(char_id, {})
	if class_id.is_empty():
		class_id = person.get("class_id", "swordsman")
	var template: Dictionary = D.CLASSES[class_id]
	var base: Dictionary = template.base.duplicate(true)
	var growth: Dictionary = {}
	var allocated: Dictionary = {}
	for attribute: String in D.ATTRIBUTES:
		base[attribute] += int(person.get("bonus", {}).get(attribute, 0))
		growth[attribute] = int(template.growth[attribute]) * (level - 1)
		allocated[attribute] = 0
	var weapon: String = {"swordsman": "iron_sword", "knight": "long_spear", "archer": "hunter_bow", "mage": "wood_staff", "cleric": "wood_staff", "rogue": "short_dagger", "oath": "long_spear", "star": "hunter_bow"}[class_id]
	var armor: String = str(template.armors[0]) + "_armor"
	var skills: Dictionary = {str(template.skills[0]): 1}
	if team == "enemy":
		for i in range(mini(4, level)):
			skills[template.skills[i]] = 1
	var u: Dictionary = {"id": id if not id.is_empty() else char_id, "char_id": char_id, "name": person.get("name", template.name), "class_id": class_id, "team": team, "x": 0, "z": 0, "facing": 0, "level": level, "base": base, "growth": growth, "allocated": allocated, "hp": 1, "mp": 0, "xp": 0, "points": 0, "sp": maxi(0, level - 1), "skills": skills, "skill_spent": {}, "equipment": {"weapon": weapon, "armor": armor, "accessory": ""}, "ready_at": 0, "status": {}, "down": 0, "removed": false, "moved": false, "acted": false, "element": person.get("element", "earth"), "alignment": person.get("alignment", "neutral"), "ai": "attack", "boss": false, "recruitable": false, "dead": false, "retreated": false, "affinity": 0}
	var s: Dictionary = stats(u)
	u.hp = s.hp
	u.mp = s.mp
	return u

static func stats(u: Dictionary) -> Dictionary:
	var template: Dictionary = D.CLASSES.get(u.get("class_id", "swordsman"), D.CLASSES.swordsman)
	var s: Dictionary = {}
	for attribute: String in D.ATTRIBUTES:
		s[attribute] = int(u.get("base", template.base).get(attribute, 0)) + int(u.get("growth", {}).get(attribute, 0)) + int(u.get("allocated", {}).get(attribute, 0))
	s.power = 0
	s.defense = 0
	s.weight = 0
	s.range = 1
	for item_id: String in u.get("equipment", {}).values():
		if not D.ITEMS.has(item_id):
			continue
		var item: Dictionary = D.ITEMS[item_id]
		s.power += int(item.power)
		s.defense += int(item.defense)
		s.weight += int(item.weight)
		if item.kind == "bow":
			s.range = 5
		for key: String in item.bonus:
			s[key] += int(item.bonus[key])
	var status: Dictionary = u.get("status", {})
	s.str += int(status.get("power_card", 0)) * 3
	s.int += int(status.get("magic_card", 0)) * 3
	s.agi += int(status.get("speed_card", 0)) * 3
	if status.get("swamp", false):
		s.agi -= 2
	for attribute: String in D.ATTRIBUTES:
		s[attribute] = maxi(1, int(s[attribute]))
	s.hp = 70 + int(s.vit) * 5 + int(u.get("level", 1)) * 5
	s.mp = 18 + int(s.spi) * 3
	s.move = int(template.move)
	s.jump = int(template.jump)
	if int(status.get("root", 0)) > 0:
		s.move = 0
	if int(status.get("slow", 0)) > 0:
		s.move = maxi(1, int(s.move) - 1)
	if template.passive == "eagle_eye" and s.range > 1:
		s.range += 1
	return s

static func roster_unit(c: Dictionary, id: String) -> Dictionary:
	for u: Dictionary in c.get("roster", []):
		if u.id == id:
			return u
	return {}

static func unit_by_id(b: Dictionary, id: String) -> Dictionary:
	for u: Dictionary in b.get("units", []):
		if u.id == id:
			return u
	return {}

static func tile(b: Dictionary, x: int, z: int) -> Dictionary:
	var map: Dictionary = b.map
	if x < 0 or z < 0 or x >= int(map.width) or z >= int(map.height):
		return {}
	return map.tiles[z * int(map.width) + x]

static func living(u: Dictionary) -> bool:
	return not u.is_empty() and not u.get("removed", false) and int(u.get("hp", 0)) > 0

static func hostile(a: Dictionary, t: Dictionary) -> bool:
	return (a.team == "enemy") != (t.team == "enemy")

static func occupant(b: Dictionary, x: int, z: int, except_id: String = "") -> Dictionary:
	for u: Dictionary in b.units:
		if living(u) and u.id != except_id and int(u.x) == x and int(u.z) == z:
			return u
	return {}

static func place(u: Dictionary, x: int, z: int) -> void:
	u.x = x
	u.z = z
	u.start_x = x
	u.start_z = z
	u.facing = 2 if u.team == "enemy" else 0

static func wt(u: Dictionary, initial: bool = false) -> int:
	var s: Dictionary = stats(u)
	return maxi(35, (110 if initial else 100) - int(s.agi) * 2 + int(s.weight) * 2 + int(D.CLASSES[u.class_id].delay))

static func reachable(b: Dictionary, u: Dictionary) -> Dictionary:
	if not living(u):
		return {}
	var s: Dictionary = stats(u)
	var maximum: int = 0 if u.moved else int(s.move)
	return paths(b, u, maximum)

static func paths(b: Dictionary, u: Dictionary, maximum: int) -> Dictionary:
	var start: String = "%d,%d" % [u.x, u.z]
	var distances: Dictionary = {start: 0}
	var nodes: Dictionary = {start: {"x": int(u.x), "z": int(u.z), "cost": 0, "path": []}}
	var frontier: Array = [start]
	var closed: Dictionary = {}
	var jump: int = stats(u).jump
	while not frontier.is_empty():
		var best_i: int = 0
		for i in range(1, frontier.size()):
			if int(distances[frontier[i]]) < int(distances[frontier[best_i]]):
				best_i = i
		var key: String = frontier.pop_at(best_i)
		if closed.has(key):
			continue
		closed[key] = true
		var node: Dictionary = nodes[key]
		var from: Dictionary = tile(b, node.x, node.z)
		for dir: Vector2i in DIRS:
			var x: int = int(node.x) + dir.x
			var z: int = int(node.z) + dir.y
			var t: Dictionary = tile(b, x, z)
			if t.is_empty() or t.type == "deep" or int(t.obstacle) > 0 or absi(int(from.h) - int(t.h)) > jump:
				continue
			var block: Dictionary = occupant(b, x, z, u.id)
			if not block.is_empty() and hostile(u, block):
				continue
			var cost: int = int(node.cost) + int(D.TERRAINS[t.type].cost)
			var next_key: String = "%d,%d" % [x, z]
			if cost > maximum or cost >= int(distances.get(next_key, 999999)):
				continue
			var path: Array = node.path.duplicate(true)
			path.append({"x": x, "z": z})
			distances[next_key] = cost
			nodes[next_key] = {"x": x, "z": z, "cost": cost, "path": path}
			frontier.append(next_key)
	for key: String in nodes.keys():
		var node: Dictionary = nodes[key]
		if key != start and not occupant(b, node.x, node.z, u.id).is_empty():
			nodes.erase(key)
	return nodes

static func distance(a: Dictionary, t: Dictionary) -> int:
	return absi(int(a.x) - int(t.x)) + absi(int(a.z) - int(t.z))

static func direction_bonus(a: Dictionary, t: Dictionary) -> Dictionary:
	var dx: int = int(a.x) - int(t.x)
	var dz: int = int(a.z) - int(t.z)
	var facing_vector: Vector2i = DIRS[int(t.facing) % 4]
	var dot: int = dx * facing_vector.x + dz * facing_vector.y
	if dot < 0:
		return {"hit": 15, "damage": 1.25, "side": "back"}
	if dot == 0:
		return {"hit": 8, "damage": 1.1, "side": "side"}
	return {"hit": 0, "damage": 1.0, "side": "front"}

static func element_multiplier(attack_element: String, defense_element: String) -> float:
	var defeats: Dictionary = {"wind": "earth", "earth": "water", "water": "fire", "fire": "wind", "light": "dark", "dark": "light"}
	if defeats.get(attack_element, "") == defense_element:
		return 1.25
	if defeats.get(defense_element, "") == attack_element:
		return 0.8
	return 1.0

static func line_of_sight(b: Dictionary, a: Dictionary, t: Dictionary, bow: bool = false) -> bool:
	var from: Dictionary = tile(b, a.x, a.z)
	var to: Dictionary = tile(b, t.x, t.z)
	if from.is_empty() or to.is_empty():
		return false
	var steps: int = maxi(absi(int(a.x) - int(t.x)), absi(int(a.z) - int(t.z))) * 8
	for i in range(1, steps):
		var fraction: float = float(i) / float(steps)
		var x: int = roundi(lerpf(float(a.x), float(t.x), fraction))
		var z: int = roundi(lerpf(float(a.z), float(t.z), fraction))
		if x == int(a.x) and z == int(a.z) or x == int(t.x) and z == int(t.z):
			continue
		var cell: Dictionary = tile(b, x, z)
		var ray_h: float = lerpf(float(from.h) + 1.2, float(to.h) + 1.2, fraction)
		if bow:
			ray_h += 4.0 * fraction * (1.0 - fraction) * 2.0
		if bool(cell.get("gate_arch", false)):
			var straight_through_gate: bool = not bow and int(a.x) == x and int(t.x) == x and ray_h <= float(cell.h) + 1.5
			if not straight_through_gate:
				return false
		if float(cell.h) + float(cell.obstacle) > ray_h:
			return false
	return true

static func preview(b: Dictionary, u: Dictionary, target: Dictionary, skill_id: String = "attack", area_hit: bool = false) -> Dictionary:
	var p: Dictionary = {"valid": false, "reason": "", "hit": 0, "damage": 0, "heal": 0, "kill": false, "range": 0, "critical": 5, "element": "none"}
	if not D.SKILLS.has(skill_id) or target.is_empty() or not living(u) or target.get("removed", false):
		p.reason = "无效单位或技能"
		return p
	var skill: Dictionary = D.SKILLS[skill_id]
	if not ["attack", "persuade", "potion", "revive_item"].has(skill_id) and not u.skills.has(skill_id):
		p.reason = "尚未学习此技能"
		return p
	if not area_hit and int(u.mp) < int(skill.mp):
		p.reason = "MP不足"
		return p
	var item_id: String = "potion" if skill_id == "potion" else str(skill.get("item", ""))
	if not item_id.is_empty() and (u.team != "player" or int(b.inventory.get(item_id, 0)) <= 0):
		p.reason = "背包药品不足"
		return p
	var kind: String = skill.type
	var offensive: bool = kind == "physical" or kind == "magic" or kind == "persuade"
	if offensive != hostile(u, target):
		p.reason = "目标阵营不符"
		return p
	if kind == "revive":
		if int(target.hp) > 0 or int(target.down) <= 0 or not occupant(b, target.x, target.z).is_empty():
			p.reason = "目标不可复苏或格子被占用"
			return p
	elif int(target.hp) <= 0:
		p.reason = "目标已倒地"
		return p
	if kind == "persuade" and (not target.get("recruitable", false) or u.team != "player"):
		p.reason = "此人不能被说服"
		return p
	var us: Dictionary = stats(u)
	var ts: Dictionary = stats(target)
	var from: Dictionary = tile(b, u.x, u.z)
	var to: Dictionary = tile(b, target.x, target.z)
	if from.is_empty() or to.is_empty():
		p.reason = "目标不在地图中"
		return p
	var height_delta: int = int(from.h) - int(to.h)
	var bow: bool = bool(skill.get("bow", false)) or skill_id == "attack" and int(us.range) > 1
	var range_max: int = int(us.range) if skill_id == "attack" else int(skill.range)
	if bow:
		if skill_id != "attack" and D.CLASSES[u.class_id].passive == "eagle_eye":
			range_max += 1
		range_max += int(height_delta / 2) if height_delta >= 0 else maxi(-2, int(floor(float(height_delta) / 2.0)))
		range_max = maxi(1, range_max)
	p.range = range_max
	if not area_hit and distance(u, target) > range_max:
		p.reason = "超出射程"
		return p
	if not area_hit and kind == "physical" and range_max == 1 and absi(height_delta) > 2:
		p.reason = "近战高度差过大"
		return p
	if not area_hit and (bow or skill.get("los", false)) and not line_of_sight(b, u, target, bow):
		p.reason = "射线被地形或障碍遮挡"
		return p
	p.valid = true
	p.hit = 100
	p.critical = 0 if not offensive or kind == "persuade" else 5
	p.element = str(u.element) if skill.element == "weapon" else str(skill.element)
	var rank: int = int(u.skills.get(skill_id, 1))
	var rank_scale: float = 1.0 + float(rank - 1) * 0.15
	if kind == "persuade":
		p.hit = clampi(roundi(20.0 + (1.0 - float(target.hp) / float(ts.hp)) * 60.0 + (15.0 if u.alignment == target.alignment else 0.0) + float(target.get("affinity", 0)) * 5.0), 15, 95)
		if b.difficulty == "easy" and float(target.hp) / float(ts.hp) <= 0.4:
			p.hit = 100
		return p
	if kind == "revive":
		p.heal = roundi(float(ts.hp) * float(skill.power))
		return p
	if kind == "heal" or kind == "item_heal":
		var heal_amount: float = float(skill.power)
		if kind == "heal":
			heal_amount = (heal_amount + float(us.spi) * 1.5) * rank_scale
			if D.CLASSES[u.class_id].passive == "mercy":
				heal_amount *= 1.15
		p.heal = mini(int(ts.hp) - int(target.hp), roundi(heal_amount))
		if int(p.heal) <= 0:
			p.valid = false
			p.reason = "目标生命已满"
		return p
	if kind == "buff":
		if int(target.status.get(skill.effect, 0)) > 0:
			p.valid = false
			p.reason = "目标已有该状态"
		return p
	var direction: Dictionary = direction_bonus(u, target)
	var evade: float = float(D.TERRAINS[to.type].evade)
	if to.type == "forest" and D.CLASSES[u.class_id].passive == "star_sight":
		evade *= 0.5
	var weather_hit: int = (-8 if b.map.weather == "rain" else -5 if b.map.weather == "snow" else 0) if bow else 0
	p.hit = clampi(roundi(90.0 + (float(us.dex) - float(ts.agi)) * 1.1 - evade + float(height_delta) * 3.0 + float(direction.hit) + float(weather_hit) + float(skill.get("accuracy", 0))), 30, 100)
	var raw: float = float(skill.power) + float(us.int) * 1.8 if kind == "magic" else (18.0 + float(us.str) * 1.8 + float(us.power)) * float(skill.power)
	var damage: float = raw * 40.0 / (40.0 + float(ts.vit) * 1.2 + float(ts.defense)) * rank_scale
	damage *= float(direction.damage) * clampf(1.0 + float(height_delta) * 0.05, 0.85, 1.25) * element_multiplier(p.element, target.element)
	if direction.side == "back" and D.CLASSES[u.class_id].passive == "shadow":
		damage *= 1.15
	if b.map.weather == "rain":
		damage *= 0.85 if p.element == "fire" else 1.15 if p.element == "water" else 1.0
	if b.map.weather == "snow" and p.element == "fire":
		damage *= 1.1
	if to.type == "shallow" and p.element == "water":
		damage *= 1.15
	if to.type == "snow" and p.element == "fire":
		damage *= 1.1
	if D.CLASSES[target.class_id].passive == "armor":
		damage *= 0.9
	if D.CLASSES[target.class_id].passive == "unyielding" and float(target.hp) < float(ts.hp) * 0.3:
		damage *= 0.8
	if int(target.status.get("shield", 0)) > 0:
		damage *= 0.7
	if b.difficulty == "easy":
		damage *= 0.5 if u.team == "enemy" else 1.4
	elif b.difficulty == "normal":
		damage *= 0.8 if u.team == "enemy" else 1.15
	elif b.difficulty == "hard" and u.team == "enemy":
		damage *= 1.1
	p.damage = maxi(1, roundi(damage))
	p.kill = int(p.damage) >= int(target.hp)
	return p

static func area_preview(b: Dictionary, u: Dictionary, victim: Dictionary, _center: Dictionary, skill_id: String) -> Dictionary:
	return preview(b, u, victim, skill_id, true)

static func action_range(b: Dictionary, u: Dictionary, skill_id: String = "attack") -> Dictionary:
	var cells: Dictionary = {}
	if not living(u) or u.get("acted", false) or not D.SKILLS.has(skill_id):
		return cells
	var skill: Dictionary = D.SKILLS[skill_id]
	var target: Dictionary = u.duplicate(true)
	target.id = "range_preview_target"
	target.team = ("player" if u.team == "enemy" else "enemy") if skill.type in ["physical", "magic", "persuade"] else u.team
	target.recruitable = true
	target.hp = 1
	target.down = 0
	target.status = {}
	if skill.type == "revive":
		target.hp = 0
		target.down = 3
	for cell: Dictionary in b.map.tiles:
		target.x = cell.x
		target.z = cell.z
		var p: Dictionary = preview(b, u, target, skill_id)
		if p.valid:
			cells["%d,%d" % [cell.x, cell.z]] = {"x": int(cell.x), "z": int(cell.z)}
	return cells

static func best_attack_plan(b: Dictionary, u: Dictionary, target: Dictionary, skill_id: String = "attack") -> Dictionary:
	var direct: Dictionary = preview(b, u, target, skill_id)
	if bool(direct.get("valid", false)):
		return {"valid": true, "needs_move": false, "move_to": {"x": int(u.x), "z": int(u.z)}, "path": [], "cost": 0, "preview": direct, "reason": ""}
	if bool(u.get("moved", false)) or bool(u.get("acted", false)) or not living(u):
		return {"valid": false, "needs_move": false, "move_to": {}, "path": [], "cost": 0, "preview": direct, "reason": str(direct.get("reason", "目标不在范围内"))}
	var reaches: Dictionary = reachable(b, u)
	var orig_x: int = int(u.x)
	var orig_z: int = int(u.z)
	var best_score: float = -1e18
	var best_plan: Dictionary = {}
	for cell_var: Variant in reaches.values():
		var cell: Dictionary = cell_var
		var cx: int = int(cell.x)
		var cz: int = int(cell.z)
		if cx == orig_x and cz == orig_z:
			continue
		if not occupant(b, cx, cz, str(u.id)).is_empty():
			continue
		u.x = cx
		u.z = cz
		var p: Dictionary = preview(b, u, target, skill_id)
		if bool(p.get("valid", false)):
			var score: float = (10000.0 if bool(p.get("kill", false)) else 0.0) + float(int(p.get("damage", 0))) * 10.0 + float(int(p.get("heal", 0))) * 10.0 + float(int(p.get("hit", 0))) * 3.0 - float(int(cell.get("cost", 0))) * 15.0
			if score > best_score:
				best_score = score
				best_plan = {"valid": true, "needs_move": true, "move_to": {"x": cx, "z": cz}, "path": cell.get("path", []), "cost": int(cell.get("cost", 0)), "preview": p, "reason": ""}
	u.x = orig_x
	u.z = orig_z
	if not best_plan.is_empty():
		return best_plan
	return {"valid": false, "needs_move": false, "move_to": {}, "path": [], "cost": 0, "preview": direct, "reason": str(direct.get("reason", "移动后仍无法触及目标"))}

static func available_skills(u: Dictionary) -> Array:
	var list: Array = ["attack"]
	list.append_array(u.skills.keys())
	if u.team == "player":
		list.append_array(["persuade", "potion", "revive_item"])
	return list

static func facing_toward(u: Dictionary, t: Dictionary) -> int:
	var dx: int = int(t.x) - int(u.x)
	var dz: int = int(t.z) - int(u.z)
	if absi(dx) > absi(dz):
		return 1 if dx > 0 else 3
	return 2 if dz > 0 else 0

static func random_roll(b: Dictionary, maximum: int = 100) -> int:
	b.rng = (int(b.rng) * 48271) % 2147483647
	return int(b.rng) % maximum

static func make_event(type: String, actor: Dictionary, target: Dictionary, amount: int = 0, element: String = "none") -> Dictionary:
	return {"type": type, "actor": actor.get("id", ""), "target": target.get("id", ""), "amount": amount, "element": element}

static func record_events(b: Dictionary, events: Array) -> void:
	b.events.append_array(events)
	for event: Dictionary in events:
		b.log.append(event.duplicate(true))
	if b.log.size() > 300:
		b.log = b.log.slice(b.log.size() - 300)

static func grant_xp(u: Dictionary, amount: int) -> Dictionary:
	u.xp += maxi(0, amount)
	var levels: int = 0
	while int(u.level) < 12 and int(u.xp) >= 80 + int(u.level) * 25:
		u.xp -= 80 + int(u.level) * 25
		u.level += 1
		levels += 1
		u.points += 3
		u.sp += 1
		for attribute: String in D.ATTRIBUTES:
			u.growth[attribute] += int(D.CLASSES[u.class_id].growth[attribute])
	if int(u.level) >= 12:
		u.xp = 0
	return {"levels": levels, "level": u.level}
