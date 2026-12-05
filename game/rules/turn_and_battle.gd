extends RefCounted

## 战斗初始化、回合与 WT 队列推进、移动/技能结算、战术回溯与胜负判定。

const D = preload("res://game/data.gd")
const R = preload("res://game/rules/combat_rules.gd")

static func create_battle(c: Dictionary, index: int) -> Dictionary:
	if index < 0 or index >= D.LEVELS.size() or index != int(c.chapter):
		return {}
	if index >= 2 and not ["order", "chaos"].has(c.route):
		return {}
	var roster: Array = []
	var limit: int = mini(6, 4 + index)
	for id: String in c.deployed:
		var u: Dictionary = R.roster_unit(c, id)
		if not u.is_empty() and not u.get("dead", false) and not u.get("departed", false) and roster.size() < limit:
			roster.append(u.duplicate(true))
	var found_hero: bool = false
	for u: Dictionary in roster:
		found_hero = found_hero or u.id == "shen"
	if roster.is_empty() or not found_hero:
		return {}
	var level: Dictionary = D.LEVELS[index]
	var b: Dictionary = {"level_index": index, "map": D.make_map(index), "units": roster, "active_id": "", "time": 0, "turn": 0, "player_turns": 0, "rng": 7919 + index * 7919, "history": [], "rewinds_left": {"easy": 8, "normal": 3, "hard": 1}[c.difficulty], "cards": [], "log": [], "events": [], "flags": {}, "goal": {"type": level.type, "rescued": 0, "gate_count": 0, "boss_id": ""}, "outcome": "", "difficulty": c.difficulty, "route": c.route, "inventory": c.inventory.duplicate(true), "gold": 0, "chest": level.chest.duplicate(true), "campaign_flags": c.flags.duplicate(true)}
	var spawn: Array = [[4, 10], [5, 10], [3, 10], [4, 11], [5, 11], [3, 11]] if index == 0 else [[4, int(level.height) - 3], [5, int(level.height) - 3], [3, int(level.height) - 3], [4, int(level.height) - 2], [5, int(level.height) - 2], [3, int(level.height) - 2]]
	if index == 3:
		spawn = [[11, 13], [12, 13], [10, 13], [11, 14], [12, 14], [10, 14]]
	for i in range(roster.size()):
		var u: Dictionary = roster[i]
		R.place(u, spawn[i][0], spawn[i][1])
		u.status = {}
		u.removed = false
		u.retreated = false
		u.down = 0
		u.hp = R.stats(u).hp
		u.mp = R.stats(u).mp
	var enemies: Array = []
	match index:
		0:
			enemies = [["swordsman", 1, 4, 5, "attack"], ["swordsman", 1, 6, 4, "attack"], ["swordsman", 1, 8, 5, "defend"], ["swordsman", 1, 9, 3, "defend"], ["archer", 1, 8, 2, "defend"], ["archer", 1, 10, 5, "defend"]]
		1:
			enemies = [["knight", 3, 7, 2, "guard", "pei"], ["archer", 2, 4, 3, "defend"], ["archer", 2, 9, 3, "defend"], ["archer", 2, 11, 5, "defend"], ["swordsman", 2, 6, 6, "attack"], ["swordsman", 2, 8, 7, "attack"], ["cleric", 2, 7, 1, "guard"]]
		2:
			enemies = [["knight", 3, 9, 4, "guard", "captain"], ["swordsman", 3, 4, 5, "attack"], ["swordsman", 3, 9, 7, "attack"], ["archer", 3, 11, 3, "defend"], ["rogue", 3, 5, 7, "attack", "ruan"]]
		3:
			var old_friend: String = "tang" if c.route == "order" else "lu"
			enemies = [["knight", 5, 12, 3, "guard", "pei"], ["knight", 4, 10, 5, "guard"], ["knight", 4, 13, 6, "guard"], ["knight", 4, 5, 5, "defend"], ["archer", 4, 4, 3, "defend"], ["archer", 4, 10, 2, "defend"], ["cleric", 4, 12, 2, "guard"]]
			if c.route == "order":
				enemies[4] = ["archer", 5, 4, 3, "defend", old_friend]
				enemies[1] = ["swordsman", 4, 10, 5, "defend"]
				enemies[2] = ["knight", 4, 13, 3, "guard"]
			else:
				enemies[1] = ["knight", 5, 10, 5, "guard", old_friend]
		4:
			enemies = [["oath", 6, 8, 1, "guard", "qi"], ["oath", 5, 6, 5, "guard"], ["oath", 5, 9, 5, "guard"], ["mage", 5, 4, 4, "defend"], ["mage", 5, 11, 4, "defend"], ["cleric", 5, 8, 3, "guard"]]
			if roster.size() <= 5 and c.difficulty != "hard":
				enemies.remove_at(4)
	for i in range(enemies.size()):
		var row: Array = enemies[i]
		var char_id: String = str(row[5]) if row.size() > 5 else str(row[0])
		var id: String = char_id if row.size() > 5 else "enemy_%d_%d" % [index, i]
		var enemy: Dictionary = R.make_unit(char_id, str(row[0]), int(row[1]), "enemy", id)
		R.place(enemy, row[2], row[3])
		enemy.ai = row[4]
		if c.difficulty == "hard":
			enemy.hard_bonus = true
			for attr: String in D.ATTRIBUTES:
				enemy.base[attr] += 2
		if i == 0 and index > 0:
			enemy.boss = true
			b.goal.boss_id = id
			enemy.name = "收债队长" if char_id == "captain" else enemy.name
		if id == "qi":
			enemy.status.shield = 1
		if id == "ruan":
			enemy.recruitable = true
			enemy.affinity = 2
		enemy.hp = R.stats(enemy).hp
		enemy.mp = R.stats(enemy).mp
		b.units.append(enemy)
	if index == 2:
		for i in range(D.VILLAGER_NAMES.size()):
			var civilian: Dictionary = R.make_unit("civilian", "cleric", 1, "neutral", "civilian_%d" % i)
			civilian.name = D.VILLAGER_NAMES[i]
			civilian.skills = {}
			civilian.equipment = {"weapon": "", "armor": "cloth_armor", "accessory": ""}
			R.place(civilian, 2 + i, 6)
			b.units.append(civilian)
	for u: Dictionary in b.units:
		u.ready_at = R.wt(u, true)
	c.phase = "battle"
	advance(b)
	return b

static func active_unit(b: Dictionary) -> Dictionary:
	return R.unit_by_id(b, str(b.get("active_id", "")))

static func turn_order(b: Dictionary, count: int = 8) -> Array:
	var candidates: Array = []
	for u: Dictionary in b.units:
		if not u.removed:
			candidates.append({"id": u.id, "ready_at": int(u.ready_at)})
	var queue: Array = []
	for i in range(count):
		candidates.sort_custom(func(a: Dictionary, t: Dictionary) -> bool: return a.ready_at < t.ready_at or a.ready_at == t.ready_at and str(a.id) < str(t.id))
		if candidates.is_empty():
			break
		var chosen: Dictionary = candidates[0]
		queue.append(chosen.duplicate())
		chosen.ready_at += R.wt(R.unit_by_id(b, chosen.id))
	return queue

static func move_unit(b: Dictionary, u: Dictionary, x: int, z: int) -> Dictionary:
	if not b.outcome.is_empty() or u.id != b.active_id or u.moved or not R.living(u):
		return R.result(false, "当前不能移动")
	var options: Dictionary = R.reachable(b, u)
	var key: String = "%d,%d" % [x, z]
	if not options.has(key) or (int(u.x) == x and int(u.z) == z):
		return R.result(false, "目的格不可达")
	var path: Array = options[key].path
	u.x = x
	u.z = z
	u.moved = true
	u.status.swamp = R.tile(b, x, z).type == "swamp"
	var events: Array = [R.make_event("move", u, u, 0, "none")]
	events[0].path = path
	for card: Dictionary in b.cards.duplicate():
		if int(card.x) == x and int(card.z) == z:
			var status_key: String = str(card.type) + "_card"
			u.status[status_key] = int(u.status.get(status_key, 0)) + 1
			b.cards.erase(card)
			events.append(R.make_event("card", u, u, 1, card.type))
	if u.team == "player" and not b.flags.get("chest", false) and int(b.chest.x) == x and int(b.chest.z) == z:
		b.flags.chest = true
		b.gold += 80
		if int(b.level_index) == 2:
			b.inventory.potion = int(b.inventory.get("potion", 0)) + 2
		events.append(R.make_event("card", u, u, 80, "gold"))
	R.record_events(b, events)
	check_objectives(b)
	return R.result(true, "", events)

static func handle_down(b: Dictionary, u: Dictionary, attacker: Dictionary, events: Array) -> void:
	if u.get("id", "") == b.goal.get("boss_id", ""):
		if int(b.level_index) == 1 and int(u.hp) * 2 <= int(R.stats(u).hp):
			b.flags.event2 = true
		if int(b.level_index) == 3:
			b.flags.event4 = true
	if int(u.hp) > 0 or u.removed:
		return
	if u.id == "qi" and not b.flags.get("boss_phase2", false):
		b.flags.boss_phase2 = true
		b.flags.event5 = true
		u.hp = roundi(float(R.stats(u).hp) * 0.75)
		u.element = "dark"
		u.status = {}
		u.skills.grey_judgment = 1
		u.mp = R.stats(u).mp
		events.append(R.make_event("phase", u, u, 2, "fire"))
		return
	u.hp = 0
	u.down = 3
	events.append(R.make_event("down", attacker, u, 3))
	if attacker.team == "player":
		R.grant_xp(attacker, 25)
	if u.team == "enemy" and R.random_roll(b) < 30:
		var card_type: String = ["power", "magic", "speed"][R.random_roll(b, 3)]
		b.cards.append({"x": int(u.x), "z": int(u.z), "type": card_type})

static func perform_action(b: Dictionary, u: Dictionary, target: Dictionary, skill_id: String = "attack") -> Dictionary:
	if not b.outcome.is_empty() or u.id != b.active_id or u.acted or not R.living(u):
		return R.result(false, "当前不能行动")
	var p: Dictionary = R.preview(b, u, target, skill_id)
	if not p.valid:
		return R.result(false, p.reason)
	var skill: Dictionary = D.SKILLS[skill_id]
	var kind: String = skill.type
	var events: Array = [R.make_event("attack" if skill_id == "attack" else "cast", u, target, 0, p.element)]
	u.acted = true
	u.mp -= int(skill.mp)
	if skill_id == "potion" or skill_id == "revive_item":
		b.inventory[skill_id] -= 1
	if kind == "persuade":
		if R.random_roll(b) < int(p.hit):
			target.team = "player"
			target.recruitable = false
			target.status = {}
			b.flags.recruited_ruan = true
			b.flags.event3 = true
			events.append(R.make_event("recruit", u, target, 1))
		else:
			events.append(R.make_event("recruit", u, target, 0))
		R.record_events(b, events)
		return R.result(true, "", events)
	var targets: Array = [target]
	if int(skill.get("aoe", 0)) > 0:
		for other: Dictionary in b.units:
			if other.id != target.id and R.living(other) and R.hostile(u, other) == R.hostile(u, target) and R.distance(other, target) <= int(skill.aoe):
				targets.append(other)
	var earned: bool = false
	for victim: Dictionary in targets:
		var prediction: Dictionary = p if victim.id == target.id else R.area_preview(b, u, victim, target, skill_id)
		if not prediction.valid:
			continue
		if kind == "heal" or kind == "item_heal" or kind == "revive":
			victim.hp = mini(int(R.stats(victim).hp), int(victim.hp) + int(prediction.heal))
			victim.down = 0
			if kind == "revive":
				events.append(R.make_event("revive", u, victim, prediction.heal, prediction.element))
			events.append(R.make_event("heal", u, victim, prediction.heal, prediction.element))
			earned = true
		elif kind == "buff":
			victim.status[skill.effect] = 1
			events.append(R.make_event("cast", u, victim, 1, prediction.element))
			earned = true
		elif R.random_roll(b) < int(prediction.hit):
			var amount: int = int(prediction.damage)
			if R.random_roll(b) < int(prediction.critical):
				amount = roundi(float(amount) * 1.5)
				events.append(R.make_event("critical", u, victim, amount, prediction.element))
			victim.status.erase("shield")
			victim.hp = maxi(0, int(victim.hp) - amount)
			events.append(R.make_event("hit", u, victim, amount, prediction.element))
			earned = true
			var effect: String = skill.get("effect", "")
			if R.living(victim) and not effect.is_empty():
				if effect == "push":
					push_unit(b, u, victim, events)
				elif effect == "taunt":
					victim.status.taunt = u.id
				else:
					victim.status[effect] = 3 if effect == "poison" else 1
			handle_down(b, victim, u, events)
			if R.living(victim) and D.CLASSES[victim.class_id].passive == "counter" and kind == "physical" and R.distance(u, victim) == 1:
				var counter_damage: int = maxi(1, roundi(float(amount) * 0.2))
				u.hp = maxi(0, int(u.hp) - counter_damage)
				events.append(R.make_event("hit", victim, u, counter_damage, "none"))
				handle_down(b, u, victim, events)
		else:
			events.append(R.make_event("hit", u, victim, 0, prediction.element))
	if earned and u.team == "player":
		var before_level: int = u.level
		R.grant_xp(u, 12)
		if int(u.level) > before_level:
			events.append(R.make_event("level", u, u, u.level))
	if int(b.level_index) == 0 and not b.flags.get("tutorial_attack", false):
		b.flags.tutorial_attack = true
	R.record_events(b, events)
	check_objectives(b)
	return R.result(true, "", events)

static func push_unit(b: Dictionary, u: Dictionary, victim: Dictionary, events: Array) -> void:
	var dx: int = int(signi(int(victim.x) - int(u.x)))
	var dz: int = int(signi(int(victim.z) - int(u.z)))
	if dx != 0:
		dz = 0
	var destination: Dictionary = R.tile(b, int(victim.x) + dx, int(victim.z) + dz)
	if destination.is_empty() or destination.type == "deep" or int(destination.obstacle) > 0 or not R.occupant(b, destination.x, destination.z).is_empty():
		return
	if absi(int(destination.h) - int(R.tile(b, victim.x, victim.z).h)) > 2:
		return
	victim.x = destination.x
	victim.z = destination.z
	events.append(R.make_event("move", u, victim, 1))

static func end_turn(b: Dictionary, facing: int = 0) -> Dictionary:
	var u: Dictionary = active_unit(b)
	if u.is_empty() or not b.outcome.is_empty():
		return R.result(false, "战斗已经结束")
	var begin_events: int = b.events.size()
	u.facing = clampi(facing, 0, 3)
	var delay: int = R.wt(u)
	if u.moved and u.acted:
		delay += 25
	elif not u.moved and not u.acted:
		delay = roundi(float(delay) * 0.7)
	if int(u.status.get("haste", 0)) > 0:
		delay = roundi(float(delay) * 0.8)
		u.status.erase("haste")
	for key: String in ["root", "slow"]:
		if int(u.status.get(key, 0)) > 0:
			u.status.erase(key)
	u.status.erase("taunt")
	u.ready_at = int(b.time) + maxi(1, delay)
	b.turn += 1
	if u.team == "player":
		b.player_turns += 1
		if int(b.level_index) == 0 and int(b.player_turns) >= 2:
			b.flags.event1 = true
		if int(b.level_index) == 3:
			var guard: Dictionary = R.occupant(b, 12, 7)
			if not guard.is_empty() and guard.team == "player":
				b.goal.gate_count += 1
				b.flags.gate_contested = true
				b.flags.event4 = true
				for enemy: Dictionary in b.units:
					if enemy.team == "enemy":
						enemy.ai = "attack"
			else:
				b.goal.gate_count = 0
	if int(b.level_index) == 3 and int(b.turn) >= 12 and not b.flags.get("reinforced", false):
		b.flags.reinforced = true
		for i in range(2):
			var reinforcement: Dictionary = R.make_unit("swordsman", "swordsman", 4, "enemy", "reinforcement_%d" % i)
			var found: bool = false
			for z in range(2, 6):
				for x in range(6, 10):
					if not found and R.occupant(b, x, z).is_empty() and int(R.tile(b, x, z).obstacle) == 0:
						R.place(reinforcement, x, z)
						found = true
			if found:
				reinforcement.ready_at = int(b.time) + R.wt(reinforcement, true)
				b.units.append(reinforcement)
	check_objectives(b)
	if b.outcome.is_empty():
		advance(b)
	return R.result(true, "", b.events.slice(begin_events))

static func advance(b: Dictionary) -> void:
	for iteration in range(200):
		check_objectives(b)
		if not b.outcome.is_empty():
			return
		var queue: Array = []
		for u: Dictionary in b.units:
			if not u.removed:
				queue.append(u)
		queue.sort_custom(func(a: Dictionary, t: Dictionary) -> bool: return int(a.ready_at) < int(t.ready_at) or int(a.ready_at) == int(t.ready_at) and str(a.id) < str(t.id))
		if queue.is_empty():
			return
		var u: Dictionary = queue[0]
		b.time = int(u.ready_at)
		b.active_id = u.id
		if int(u.hp) <= 0:
			u.down = maxi(0, int(u.down) - 1)
			u.ready_at += R.wt(u)
			if int(u.down) == 0:
				u.removed = true
				u.retreated = u.team != "neutral" and (b.difficulty == "easy" or (D.CHARACTERS.has(u.char_id) and u.char_id != "ruan"))
				u.dead = not u.retreated
			continue
		u.moved = false
		u.acted = false
		u.mp = mini(int(R.stats(u).mp), int(u.mp) + 3 + (2 if D.CLASSES[u.class_id].passive == "focus" else 0))
		if int(u.status.get("poison", 0)) > 0:
			var poison_damage: int = maxi(1, roundi(float(R.stats(u).hp) * 0.08))
			u.hp = maxi(0, int(u.hp) - poison_damage)
			u.status.poison -= 1
			var poison_events: Array = [R.make_event("hit", u, u, poison_damage, "poison")]
			handle_down(b, u, u, poison_events)
			R.record_events(b, poison_events)
			if int(u.hp) == 0:
				u.ready_at += R.wt(u)
				continue
		if int(u.status.get("stun", 0)) > 0:
			u.status.erase("stun")
			u.ready_at += R.wt(u)
			b.turn += 1
			continue
		if u.team == "player":
			var snap: Dictionary = b.duplicate(true)
			snap.erase("history")
			snap.erase("rewinds_left")
			b.history.append(snap)
			if b.history.size() > 20:
				b.history.pop_front()
		return

static func rewind(b: Dictionary, steps: int = 1) -> Dictionary:
	if int(b.rewinds_left) <= 0 or steps < 1 or steps > b.history.size():
		return R.result(false, "没有可用回溯")
	var left: int = int(b.rewinds_left) - 1
	var history: Array = b.history
	var index: int = history.size() - steps
	var state: Dictionary = history[index].duplicate(true)
	var retained: Array = history.slice(0, index + 1)
	b.clear()
	b.merge(state)
	b.history = retained
	b.rewinds_left = left
	b.events = []
	return R.result(true)

static func check_objectives(b: Dictionary) -> void:
	if not b.outcome.is_empty():
		return
	var players: int = 0
	var enemies: int = 0
	var possible_civilians: int = int(b.goal.get("rescued", 0))
	for u: Dictionary in b.units:
		if u.team == "neutral" and not u.removed and not u.get("escaped", false):
			possible_civilians += 1
		if R.living(u):
			if u.team == "player":
				players += 1
			elif u.team == "enemy":
				enemies += 1
	if b.goal.type == "gate":
		var gate_occupant: Dictionary = R.occupant(b, 12, 7)
		if gate_occupant.is_empty() or gate_occupant.team != "player":
			b.goal.gate_count = 0
	if players == 0 or b.goal.type == "escort" and possible_civilians < 2:
		b.outcome = "defeat"
		return
	var boss: Dictionary = R.unit_by_id(b, str(b.goal.get("boss_id", "")))
	var boss_defeated: bool = not boss.is_empty() and not R.living(boss)
	match b.goal.type:
		"rout":
			if enemies == 0:
				b.outcome = "victory"
		"boss":
			if boss_defeated:
				b.outcome = "victory"
		"escort":
			if boss_defeated and int(b.goal.rescued) >= 2:
				b.outcome = "victory"
		"gate":
			if boss_defeated or int(b.goal.gate_count) >= 3:
				b.outcome = "victory"
		"final":
			if boss_defeated and b.flags.get("boss_phase2", false):
				b.outcome = "victory"

static func outcome(b: Dictionary) -> String:
	check_objectives(b)
	return str(b.outcome)

static func lower_difficulty(c: Dictionary, b: Dictionary, difficulty: String) -> Dictionary:
	var ranks: Dictionary = {"easy": 0, "normal": 1, "hard": 2}
	var old: String = str(b.get("difficulty", c.get("difficulty", "normal")))
	if not ranks.has(difficulty) or not ranks.has(old) or int(ranks[difficulty]) >= int(ranks[old]):
		return R.result(false, "只能降低难度")
	c.difficulty = difficulty
	if b.is_empty():
		return R.result(true)
	var budgets: Dictionary = {"easy": 8, "normal": 3, "hard": 1}
	b.rewinds_left += int(budgets[difficulty]) - int(budgets[old])
	adjust_difficulty_state(b, old, difficulty)
	for snapshot: Dictionary in b.history:
		adjust_difficulty_state(snapshot, old, difficulty)
	return R.result(true)

static func adjust_difficulty_state(b: Dictionary, old: String, difficulty: String) -> void:
	b.difficulty = difficulty
	if old != "hard":
		return
	for u: Dictionary in b.units:
		if u.get("hard_bonus", false):
			for attribute: String in D.ATTRIBUTES:
				u.base[attribute] -= 2
			u.hard_bonus = false
			u.hp = mini(int(u.hp), int(R.stats(u).hp))
			u.mp = mini(int(u.mp), int(R.stats(u).mp))
