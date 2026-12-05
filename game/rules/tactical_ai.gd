extends RefCounted

## 战术 AI：敌军攻击/守卫策略、中立乡民撤离逻辑及全图 Dijkstra 追击路径评估。

const D = preload("res://game/data.gd")
const R = preload("res://game/rules/combat_rules.gd")
const B = preload("res://game/rules/turn_and_battle.gd")

static func ai_turn(b: Dictionary) -> Dictionary:
	var u: Dictionary = B.active_unit(b)
	if not R.living(u) or not b.outcome.is_empty():
		return R.result(false, "没有可行动单位")
	var begin_events: int = b.events.size()
	if u.team == "neutral":
		var choices: Dictionary = R.reachable(b, u)
		var best: Dictionary = {"x": u.x, "z": u.z}
		var best_score: float = -9999.0
		for cell: Dictionary in choices.values():
			var score: float = float(cell.z) * 10.0 - float(absi(int(cell.x) - 3))
			for enemy: Dictionary in b.units:
				if R.living(enemy) and enemy.team == "enemy" and R.distance(cell, enemy) <= 2:
					score -= 12.0
			if score > best_score:
				best = cell
				best_score = score
		if int(best.x) != int(u.x) or int(best.z) != int(u.z):
			B.move_unit(b, u, best.x, best.z)
		if int(u.z) >= int(b.map.height) - 2:
			u.removed = true
			u.escaped = true
			b.goal.rescued += 1
		B.end_turn(b, 2)
		return R.result(true, "", b.events.slice(begin_events))
	var targets: Array = []
	for t: Dictionary in b.units:
		if not t.removed:
			targets.append(t)
	var cells: Dictionary = R.reachable(b, u)
	var best_action: Dictionary = {}
	var best_value: float = -1.0
	var original_x: int = u.x
	var original_z: int = u.z
	var skills: Array = R.available_skills(u)
	var boss: Dictionary = R.unit_by_id(b, str(b.goal.get("boss_id", "")))
	var guard_anchor: Dictionary = {"x": u.start_x, "z": u.start_z} if u.boss or not R.living(boss) else {"x": boss.x, "z": boss.z}
	var cautious: bool = u.team == "player" and (int(R.stats(u).range) > 1 or u.class_id in ["mage", "cleric", "star"])
	var gate_mode: bool = u.team == "player" and str(b.goal.get("type", "")) == "gate"
	var gate_occupant: Dictionary = R.occupant(b, 12, 7) if gate_mode else {}
	var on_gate: bool = gate_mode and int(original_x) == 12 and int(original_z) == 7
	var gate_free: bool = gate_mode and gate_occupant.is_empty()
	var hold_gate: bool = on_gate and int(u.hp) * 2 >= int(R.stats(u).hp)
	var can_seize_gate: bool = gate_free and not cautious and cells.has("12,7") and int(u.hp) * 2 >= int(R.stats(u).hp)
	for cell: Dictionary in cells.values():
		if hold_gate and (int(cell.x) != 12 or int(cell.z) != 7):
			continue
		if u.team == "enemy" and u.ai == "defend" and R.distance(cell, {"x": u.start_x, "z": u.start_z}) > 2:
			continue
		if u.team == "enemy" and u.ai == "guard" and R.distance(cell, guard_anchor) > (2 if u.boss else 4):
			continue
		u.x = cell.x
		u.z = cell.z
		for skill_id: String in skills:
			if u.acted:
				break
			for t: Dictionary in targets:
				var p: Dictionary = R.preview(b, u, t, skill_id)
				if not p.valid:
					continue
				var skill: Dictionary = D.SKILLS[skill_id]
				var value: float = 0.0
				if skill.type == "persuade":
					value = 180.0 if int(p.hit) >= 75 else 5.0
				elif skill.type == "revive":
					value = float(p.heal) * 1.4 + 80.0
				elif skill.type == "heal" or skill.type == "item_heal":
					value = float(p.heal) * 1.25
					if float(t.hp) / float(R.stats(t).hp) < 0.4:
						value += 45.0
					if skill_id == "potion":
						value -= 20.0
				elif skill.type == "buff":
					value = 6.0
				else:
					value = float(mini(int(p.damage), int(t.hp))) * float(p.hit) / 100.0
					if p.kill:
						value += 45.0
					value += (1.0 - float(t.hp) / float(R.stats(t).hp)) * 8.0
					if t.boss:
						value += 8.0
					if t.team == "neutral":
						value *= 0.55
					if u.team == "enemy" and u.ai == "guard" and R.living(boss) and R.distance(t, boss) <= 4:
						value += 12.0
					if t.recruitable and u.team == "player":
						if int(p.damage) * 1.5 >= int(t.hp):
							value = -100.0
						else:
							value += 12.0
					if int(skill.get("aoe", 0)) > 0:
						for other: Dictionary in targets:
							if other.id != t.id and R.living(other) and R.hostile(u, other) and R.distance(other, t) <= int(skill.aoe):
								value += float(p.damage) * 0.5
					if skill.get("effect", "") == "stun":
						value += 12.0
					if str(u.status.get("taunt", "")) == str(t.id):
						value += 65.0
					if u.team == "enemy" and b.difficulty == "hard":
						value *= 1.15
				value -= float(skill.mp) * 0.35 + float(cell.get("cost", 0)) * 0.25
				value += float(R.tile(b, u.x, u.z).h) * 0.25
				if cautious:
					for threat: Dictionary in targets:
						if R.living(threat) and R.hostile(u, threat):
							value -= float(maxi(0, 4 - R.distance(u, threat))) * 9.0
				if gate_mode and not cautious and int(u.x) == 12 and int(u.z) == 7:
					value += 65.0
				if value > best_value:
					best_value = value
					best_action = {"x": int(u.x), "z": int(u.z), "target": t.id, "skill": skill_id}
	u.x = original_x
	u.z = original_z
	if not best_action.is_empty() and best_value > (55.0 if can_seize_gate else 8.0):
		if int(best_action.x) != original_x or int(best_action.z) != original_z:
			B.move_unit(b, u, best_action.x, best_action.z)
		B.perform_action(b, u, R.unit_by_id(b, best_action.target), best_action.skill)
	else:
		if hold_gate:
			pass
		elif can_seize_gate:
			B.move_unit(b, u, 12, 7)
		else:
			var paths: Dictionary = R.paths(b, u, 9999)
			var destination: Dictionary = {}
			if gate_free and not cautious and paths.has("12,7"):
				destination = paths["12,7"]
			else:
				var minimum: int = 999999
				var attack_distance: int = int(R.stats(u).range)
				if u.class_id in ["mage", "cleric", "star"]:
					attack_distance = maxi(4, attack_distance)
				for t: Dictionary in targets:
					if not R.living(t) or not R.hostile(u, t):
						continue
					for candidate: Dictionary in paths.values():
						if R.distance(candidate, t) > attack_distance or R.distance(candidate, t) < mini(3, attack_distance):
							continue
						if int(candidate.cost) < minimum and R.line_of_sight(b, candidate, t, attack_distance > 4):
							minimum = int(candidate.cost)
							destination = candidate
			if not destination.is_empty():
				var last: Dictionary = {}
				for step: Dictionary in destination.path:
					var key: String = "%d,%d" % [step.x, step.z]
					if cells.has(key):
						if u.team == "enemy" and u.ai == "defend" and R.distance(step, {"x": u.start_x, "z": u.start_z}) > 2:
							continue
						if u.team == "enemy" and u.ai == "guard" and R.distance(step, guard_anchor) > (2 if u.boss else 4):
							continue
						last = step
				if not last.is_empty() and (int(last.x) != original_x or int(last.z) != original_z):
					B.move_unit(b, u, last.x, last.z)
		if not u.acted:
			for skill_id: String in skills:
				if D.SKILLS[skill_id].type == "buff" and R.preview(b, u, u, skill_id).valid:
					B.perform_action(b, u, u, skill_id)
					break
	var nearest: Dictionary = {}
	var nearest_distance: int = 9999
	for t: Dictionary in b.units:
		if R.living(t) and R.hostile(u, t) and R.distance(u, t) < nearest_distance:
			nearest = t
			nearest_distance = R.distance(u, t)
	if b.outcome.is_empty():
		B.end_turn(b, R.facing_toward(u, nearest) if not nearest.is_empty() else int(u.facing))
	return R.result(true, "", b.events.slice(begin_events))
