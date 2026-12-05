class_name Core
extends RefCounted

## 规则层纯静态门面：将战斗规则、回合流程、AI 与战役养成委托至 game/rules/*.gd。

const D = preload("res://game/data.gd")
const R = preload("res://game/rules/combat_rules.gd")
const B = preload("res://game/rules/turn_and_battle.gd")
const AI = preload("res://game/rules/tactical_ai.gd")
const P = preload("res://game/rules/campaign_progression.gd")

const DIRS: Array[Vector2i] = R.DIRS

# --- 单位、基础数值与战斗规则 (CombatRules) ---

static func result(ok: bool, reason: String = "", events: Array = []) -> Dictionary:
	return R.result(ok, reason, events)

static func make_unit(char_id: String, class_id: String = "", level: int = 1, team: String = "player", id: String = "") -> Dictionary:
	return R.make_unit(char_id, class_id, level, team, id)

static func stats(u: Dictionary) -> Dictionary:
	return R.stats(u)

static func roster_unit(c: Dictionary, id: String) -> Dictionary:
	return R.roster_unit(c, id)

static func unit_by_id(b: Dictionary, id: String) -> Dictionary:
	return R.unit_by_id(b, id)

static func tile(b: Dictionary, x: int, z: int) -> Dictionary:
	return R.tile(b, x, z)

static func living(u: Dictionary) -> bool:
	return R.living(u)

static func hostile(a: Dictionary, t: Dictionary) -> bool:
	return R.hostile(a, t)

static func occupant(b: Dictionary, x: int, z: int, except_id: String = "") -> Dictionary:
	return R.occupant(b, x, z, except_id)

static func place(u: Dictionary, x: int, z: int) -> void:
	R.place(u, x, z)

static func wt(u: Dictionary, initial: bool = false) -> int:
	return R.wt(u, initial)

static func reachable(b: Dictionary, u: Dictionary) -> Dictionary:
	return R.reachable(b, u)

static func _paths(b: Dictionary, u: Dictionary, maximum: int) -> Dictionary:
	return R.paths(b, u, maximum)

static func distance(a: Dictionary, t: Dictionary) -> int:
	return R.distance(a, t)

static func direction_bonus(a: Dictionary, t: Dictionary) -> Dictionary:
	return R.direction_bonus(a, t)

static func element_multiplier(attack_element: String, defense_element: String) -> float:
	return R.element_multiplier(attack_element, defense_element)

static func line_of_sight(b: Dictionary, a: Dictionary, t: Dictionary, bow: bool = false) -> bool:
	return R.line_of_sight(b, a, t, bow)

static func preview(b: Dictionary, u: Dictionary, target: Dictionary, skill_id: String = "attack", area_hit: bool = false) -> Dictionary:
	return R.preview(b, u, target, skill_id, area_hit)

static func _area_preview(b: Dictionary, u: Dictionary, victim: Dictionary, center: Dictionary, skill_id: String) -> Dictionary:
	return R.area_preview(b, u, victim, center, skill_id)

static func action_range(b: Dictionary, u: Dictionary, skill_id: String = "attack") -> Dictionary:
	return R.action_range(b, u, skill_id)

static func best_attack_plan(b: Dictionary, u: Dictionary, target: Dictionary, skill_id: String = "attack") -> Dictionary:
	return R.best_attack_plan(b, u, target, skill_id)

static func available_skills(u: Dictionary) -> Array:
	return R.available_skills(u)

static func _facing_toward(u: Dictionary, t: Dictionary) -> int:
	return R.facing_toward(u, t)

static func _random(b: Dictionary, maximum: int = 100) -> int:
	return R.random_roll(b, maximum)

static func _event(type: String, actor: Dictionary, target: Dictionary, amount: int = 0, element: String = "none") -> Dictionary:
	return R.make_event(type, actor, target, amount, element)

static func _record(b: Dictionary, events: Array) -> void:
	R.record_events(b, events)

static func grant_xp(u: Dictionary, amount: int) -> Dictionary:
	return R.grant_xp(u, amount)

# --- 回合、动作结算与胜负判定 (TurnAndBattle) ---

static func create_battle(c: Dictionary, index: int) -> Dictionary:
	return B.create_battle(c, index)

static func active_unit(b: Dictionary) -> Dictionary:
	return B.active_unit(b)

static func turn_order(b: Dictionary, count: int = 8) -> Array:
	return B.turn_order(b, count)

static func move_unit(b: Dictionary, u: Dictionary, x: int, z: int) -> Dictionary:
	return B.move_unit(b, u, x, z)

static func _down(b: Dictionary, u: Dictionary, attacker: Dictionary, events: Array) -> void:
	B.handle_down(b, u, attacker, events)

static func perform_action(b: Dictionary, u: Dictionary, target: Dictionary, skill_id: String = "attack") -> Dictionary:
	return B.perform_action(b, u, target, skill_id)

static func _push(b: Dictionary, u: Dictionary, victim: Dictionary, events: Array) -> void:
	B.push_unit(b, u, victim, events)

static func end_turn(b: Dictionary, facing: int = 0) -> Dictionary:
	return B.end_turn(b, facing)

static func _advance(b: Dictionary) -> void:
	B.advance(b)

static func rewind(b: Dictionary, steps: int = 1) -> Dictionary:
	return B.rewind(b, steps)

static func _check_objectives(b: Dictionary) -> void:
	B.check_objectives(b)

static func outcome(b: Dictionary) -> String:
	return B.outcome(b)

static func lower_difficulty(c: Dictionary, b: Dictionary, difficulty: String) -> Dictionary:
	return B.lower_difficulty(c, b, difficulty)

static func _adjust_difficulty_state(b: Dictionary, old: String, difficulty: String) -> void:
	B.adjust_difficulty_state(b, old, difficulty)

# --- 战术 AI (TacticalAI) ---

static func ai_turn(b: Dictionary) -> Dictionary:
	return AI.ai_turn(b)

# --- 战役养成与营地 (CampaignProgression) ---

static func new_campaign(difficulty: String = "normal") -> Dictionary:
	return P.new_campaign(difficulty)

static func finish_battle(c: Dictionary, b: Dictionary) -> Dictionary:
	return P.finish_battle(c, b)

static func choose_route(c: Dictionary, route: String) -> Dictionary:
	return P.choose_route(c, route)

static func _camp_unit(c: Dictionary, id: String) -> Dictionary:
	return P.camp_unit(c, id)

static func change_class(c: Dictionary, id: String, class_id: String) -> Dictionary:
	return P.change_class(c, id, class_id)

static func _route_companion(b: Dictionary) -> String:
	return P.route_companion(b)

static func apply_fort_promotion(b: Dictionary) -> void:
	P.apply_fort_promotion(b)

static func _promote_route_companion(u: Dictionary, route: String, inventory: Dictionary) -> void:
	P.promote_route_companion(u, route, inventory)

static func _apply_class(u: Dictionary, class_id: String, inventory: Dictionary) -> void:
	P.apply_class(u, class_id, inventory)

static func equip_item(c: Dictionary, id: String, item_id: String) -> Dictionary:
	return P.equip_item(c, id, item_id)

static func learn_skill(c: Dictionary, id: String, skill_id: String) -> Dictionary:
	return P.learn_skill(c, id, skill_id)

static func allocate(c: Dictionary, id: String, stat: String) -> Dictionary:
	return P.allocate(c, id, stat)

static func buy(c: Dictionary, item_id: String) -> Dictionary:
	return P.buy(c, item_id)

static func reset_points(c: Dictionary, id: String) -> Dictionary:
	return P.reset_points(c, id)

static func reset_skills(c: Dictionary, id: String) -> Dictionary:
	return P.reset_skills(c, id)

static func set_deployed(c: Dictionary, id: String, enabled: bool) -> Dictionary:
	return P.set_deployed(c, id, enabled)
