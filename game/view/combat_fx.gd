extends RefCounted

## 战斗演出编排、受击顿帧震屏、飘字碎片与剧情过场演绎。

const C = preload("res://game/rules/combat_rules.gd")

const ATTACK_BEAT: float = 0.24
const ELEMENT_COLORS: Dictionary = {"fire": Color("ff874b"), "water": Color("63c9e0"), "wind": Color("9ee1a1"), "earth": Color("ddba70"), "light": Color("fff0bd"), "dark": Color("b49cfa")}
const NUMBER_STYLES: Dictionary = {
	"hit": [42, Color("fff1d3"), 0.92, 0.48, 0.72],
	"critical": [58, Color("fff4a0"), 1.20, 0.82, 0.46],
	"heal": [46, Color("9ff5bb"), 1.10, 0.75, 1.35],
	"lethal": [64, Color("ff9a70"), 1.30, 0.98, 0.60],
}
const ORIGINAL_CLASSES: Dictionary = {"shen": "swordsman", "lu": "knight", "tang": "archer", "wen": "cleric", "chi": "mage", "ruan": "rogue", "su": "knight", "ye": "archer", "pei": "knight", "qi": "oath", "captain": "knight", "harbor_captain": "knight", "thomas": "cleric", "visa_officer": "cleric", "civilian_0": "cleric", "civilian_1": "cleric", "civilian_2": "cleric"}
const STORY_ACTORS: Dictionary = {"thomas": "thomas", "visa_officer": "visa_officer", "civilian_0": "civilian_0", "civilian_1": "civilian_1", "civilian_2": "civilian_2", "harbor_captain": "harbor_captain", "captain": "captain"}
const STORY_CUES: Dictionary = {
	"prologue": [Vector2i(3, 8), "粮册原件", "ledger"],
	"pre1": [Vector2i(8, 4), "盐仓", "seals"],
	"event1": [Vector2i(8, 4), "救济誓印　·　王室军粮印", "seals"],
	"post1": [Vector2i(3, 8), "粮册夹页", "ledger"],
	"event2": [Vector2i(10, 3), "税所回执", "ledger"],
	"choice": [Vector2i(7, 9), "芦湾分洪闸", "ward"],
	"post4": [Vector2i(10, 5), "保税库原件", "ledger"],
	"pre5": [Vector2i(8, 2), "储灯阵", "ward"],
	"event5": [Vector2i(8, 3), "焚档闸", "ward"],
	"post5": [Vector2i(8, 3), "原账与印信", "ledger"],
}

var view: Node3D

func _init(p_view: Node3D = null) -> void:
	view = p_view

func effect(events: Array) -> float:
	var at: float = maxf(view._clock, view._action_until)
	var caster: String = ""
	var area_targets: Dictionary = {}
	var primary_actor: String = ""
	for i: int in range(events.size()):
		var event: Dictionary = events[i].duplicate(true)
		var kind: String = str(event.get("type", ""))
		if primary_actor.is_empty() and kind in ["move", "attack", "cast"]:
			primary_actor = str(event.get("actor", ""))
		if kind == "critical":
			continue
		if kind == "hit" and int(event.get("amount", 0)) > 0:
			event["critical"] = i > 0 and matches_impact(events[i - 1], event, "critical")
			event["lethal"] = i + 1 < events.size() and matches_impact(events[i + 1], event, "down")
		elif kind == "down":
			event["paired_hit"] = i > 0 and matches_impact(events[i - 1], event, "hit")
		if kind == "down" and view._units.has(event.get("target", "")):
			view._units[event["target"]]["awaiting_down"] = true
		if kind == "cast" and int(event.get("amount", 0)) == 0:
			caster = str(event.get("actor", ""))
		elif kind in ["hit", "heal", "cast"] and not caster.is_empty() and event.get("actor", "") == caster:
			area_targets[event.get("target", "")] = true
		if kind == "move":
			if event.has("path"):
				event["travel_time"] = view.unit_rig.queue_movement(event)
			elif view._units.has(event.get("target", "")):
				view._units[event["target"]]["hold_position"] = true
		if kind in ["attack", "cast"] and int(event.get("amount", 0)) == 0:
			var windup: Dictionary = event.duplicate()
			windup["type"] = "windup"
			windup["pose"] = kind
			windup["duration"] = 0.09 if kind == "attack" else 0.11
			view._pending_events.append({"at": at, "event": windup})
			at += float(windup["duration"])
		view._pending_events.append({"at": at, "event": event})
		at += event_beat(event)
	view._action_until = at + (0.14 if area_targets.size() > 1 else 0.0)
	if not primary_actor.is_empty():
		view._follow_actor_id = primary_actor
		view._follow_target_id = ""
		view._follow_until = view._action_until + 0.18
	return view.action_time_left()

func matches_impact(marker: Dictionary, hit: Dictionary, kind: String) -> bool:
	return marker.get("type", "") == kind and marker.get("actor") == hit.get("actor") and marker.get("target") == hit.get("target")

func event_beat(event: Dictionary) -> float:
	match str(event.get("type", "")):
		"move":
			return float(event.get("travel_time", 0.27))
		"attack":
			return ATTACK_BEAT
		"cast":
			return 0.25 if int(event.get("amount", 0)) == 0 else 0.10
		"hit":
			if bool(event.get("lethal", false)) or bool(event.get("critical", false)):
				return 0.16
			return 0.12 if int(event.get("amount", 0)) > 0 else 0.10
		"down":
			return 0.22
		"phase":
			return 0.24
	return 0.12

func play_due_events() -> void:
	while not view._pending_events.is_empty() and float(view._pending_events[0]["at"]) <= view._clock + 0.000001:
		var queued: Dictionary = view._pending_events.pop_front()
		play_event(queued["event"])
		if queued["event"].type != "windup":
			view.event_played.emit(queued["event"])
		if view._hitstop > 0.0:
			break

func begin_windup(event: Dictionary, actor: Dictionary, target: Dictionary) -> void:
	if actor.is_empty():
		return
	var from: Vector3 = actor["node"].position
	var to: Vector3 = target["node"].position if not target.is_empty() else from
	var direction := Vector3(to.x - from.x, 0.0, to.z - from.z).normalized()
	if direction.is_zero_approx():
		var forward: Vector2i = C.DIRS[int(actor["data"].get("facing", 2))]
		direction = Vector3(forward.x, 0.0, forward.y)
	var pose: String = event["pose"]
	actor["action_facing"] = view._direction_facing(direction)
	actor["action_direction"] = direction
	actor["windup_start"] = view._clock
	actor["windup_end"] = view._clock + float(event["duration"])
	actor["weapon_anim_start"] = view._clock
	actor["weapon_anim_hit"] = actor["windup_end"]
	actor["lunge"] = 0.20 if pose == "attack" and int(C.stats(actor["data"]).range) == 1 else 0.06
	actor["state"] = pose
	actor["anim_until"] = actor["windup_end"] + 0.28

func play_event(event: Dictionary) -> void:
	var kind: String = str(event.get("type", "hit"))
	var actor_id: String = str(event.get("actor", ""))
	var target_id: String = str(event.get("target", actor_id))
	var entry: Dictionary = view._units.get(actor_id, {})
	var target: Dictionary = view._units.get(target_id, {})
	var color: Color = ELEMENT_COLORS.get(str(event.get("element", "")), Color("ffe2a1"))
	var amount: int = int(event.get("amount", 0))
	if kind == "move" and event.has("path") and not actor_id.is_empty():
		view._follow_actor_id = actor_id
		view._follow_target_id = ""
		view._follow_until = maxf(view._follow_until, view._action_until + 0.18)
	elif kind in ["windup", "attack", "cast"] and not actor_id.is_empty():
		view._follow_actor_id = actor_id
		view._follow_target_id = target_id
	elif kind in ["hit", "heal", "down"] and not target_id.is_empty():
		view._follow_target_id = target_id
	if kind == "windup":
		begin_windup(event, entry, target)
		return
	if not entry.is_empty() and (kind == "attack" or (kind == "cast" and amount == 0)):
		entry["state"] = kind
		entry["anim_until"] = view._clock + 0.36
	if target.is_empty():
		return
	var pos: Vector3 = target["node"].position
	if kind == "move":
		if not event.has("path"):
			target.erase("hold_position")
		return
	if kind == "hit":
		play_impact(event, entry, target)
		if amount == 0:
			color = Color("bec1c6")
		elif bool(event.get("critical", false)):
			color = Color("ffd076")
		if bool(event.get("lethal", false)):
			color = Color("ff9a70")
			spawn_fragments(pos, view._shake_direction)
	if kind == "heal" or kind == "recruit":
		color = Color("a4edba")
	if kind == "down":
		target.erase("awaiting_down")
		color = Color("d4878b")
	var ring: MeshInstance3D = view._ring(view._fx_root, 0.2, color, 0.04)
	ring.position = pos + Vector3.UP * 0.09
	view._effects.append({"node": ring, "age": 0.0, "life": 0.7, "mode": "ring"})
	if kind == "attack" and not entry.is_empty() and C.stats(entry["data"]).range > 1:
		var start: Vector3 = entry["sprite"].global_position + Vector3.UP * 0.18
		var projectile: MeshInstance3D = view._sphere(view._fx_root, 0.055, view._material("projectile_" + color.to_html(), color, true, 2.0))
		projectile.position = start
		view._effects.append({"node": projectile, "age": 0.0, "life": ATTACK_BEAT, "mode": "projectile", "from": start, "to": pos + Vector3.UP * 0.6})
	elif kind == "cast" or kind == "phase":
		for i: int in range(8):
			var orb: MeshInstance3D = view._sphere(view._fx_root, 0.04, view._material("spell_" + color.to_html(), color, true, 2.5))
			orb.position = pos + Vector3(sin(i * TAU / 8.0) * 0.45, 0.1, cos(i * TAU / 8.0) * 0.45)
			view._effects.append({"node": orb, "age": 0.0, "life": 0.9, "mode": "rise"})
	var text: String = str(amount) if amount != 0 else ""
	if kind == "hit" and amount == 0:
		text = "闪避"
	elif kind == "hit" and bool(event.get("critical", false)):
		text = "暴击 %d" % amount
	elif kind == "heal":
		text = "+" + str(amount)
	elif kind == "down":
		text = "" if bool(event.get("paired_hit", false)) else "倒地"
	elif kind == "card":
		text = "战意"
	elif kind == "recruit":
		text = "加入"
	elif kind == "level":
		text = "升级"
	var style: String = kind
	if kind == "hit" and bool(event.get("lethal", false)):
		style = "lethal"
		text = "击倒 %d" % amount
	elif kind == "hit" and bool(event.get("critical", false)):
		style = "critical"
	elif kind == "hit" and amount == 0:
		style = "dodge"
	if not text.is_empty():
		spawn_number(text, pos, style, color)

func spawn_number(text: String, pos: Vector3, style: String, tint: Color) -> void:
	var settings: Array = NUMBER_STYLES.get(style, [40, tint, 0.92, 0.55, 0.9])
	var base: Vector3 = pos + Vector3.UP * 1.5
	var occupied: Dictionary = {}
	for effect_entry: Dictionary in view._effects:
		if effect_entry["mode"] != "number":
			continue
		var gap: Vector3 = effect_entry["anchor"] - base
		if absf(gap.dot(view.camera.basis.x)) < 1.65 and absf(gap.dot(view.camera.basis.y)) < 0.92:
			occupied[effect_entry["lane"]] = true
	var lane: int = 0
	while occupied.has(lane):
		lane += 1
	var side: float = (1.0 if lane % 2 == 1 else -1.0) * ceilf(lane * 0.5)
	var origin: Vector3 = base + view.camera.basis.x * side * 0.42 + view.camera.basis.y * lane * 0.58
	var label := Label3D.new()
	label.text = text
	label.position = origin
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = int(settings[0])
	label.pixel_size = 0.009
	label.modulate = settings[1]
	label.outline_size = 9
	label.outline_modulate = Color("162332")
	if view._font != null:
		label.font = view._font
	view._fx_root.add_child(label)
	view._effects.append({"node": label, "age": 0.0, "life": settings[2], "mode": "number", "from": origin, "anchor": base, "lane": lane, "rise": settings[3], "curve": settings[4]})

func spawn_fragments(pos: Vector3, direction: Vector3) -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.09, 0.065, 0.045)
	var warm: StandardMaterial3D = view._material("impact_ember", Color("ffb45e"), true, 0.5)
	var dark: StandardMaterial3D = view._material("impact_fragment", Color("cc5745"), true)
	for i: int in range(12):
		var angle: float = TAU * float(i) / 12.0
		var ray := Vector3(cos(angle), 0.0, sin(angle))
		var shard: MeshInstance3D = view._mesh(view._fx_root, mesh, warm if i % 3 == 0 else dark)
		shard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shard.position = pos + ray * 0.21 + Vector3.UP * (0.64 + 0.07 * (i % 4))
		shard.rotation.z = angle
		var velocity: Vector3 = ray * (1.0 + 0.45 * (i % 3)) + direction + Vector3.UP * (1.1 + 0.28 * (i % 4))
		view._effects.append({"node": shard, "age": 0.0, "life": 0.44 + 0.035 * (i % 4), "mode": "fragment", "from": shard.position, "velocity": velocity})

func play_impact(event: Dictionary, actor: Dictionary, target: Dictionary) -> void:
	var pos: Vector3 = target["node"].position
	var origin: Vector3 = actor["node"].position if not actor.is_empty() else pos
	var direction := Vector3(pos.x - origin.x, 0.0, pos.z - origin.z).normalized()
	var amount: int = int(event.get("amount", 0))
	target["reaction_at"] = view._clock
	target["dodging"] = amount == 0
	if amount == 0:
		target["dodge_offset"] = (view.camera.basis.x if direction.is_zero_approx() else direction.cross(Vector3.UP)) * 0.17
	else:
		var critical: bool = bool(event.get("critical", false))
		var lethal: bool = bool(event.get("lethal", false))
		view._hitstop = 0.13 if lethal else (0.09 if critical else 0.04)
		var ratio: float = clampf(float(amount) / maxf(1.0, float(target["max_hp"])), 0.0, 1.0)
		event["damage_ratio"] = ratio
		var emphasis: float = (0.08 if critical else 0.0) + (0.12 if lethal else 0.0)
		view._shake = maxf(view._shake, minf(0.035 + ratio * 0.28 + emphasis, 0.43))
		view._shake_direction = direction * 0.65
		if critical or lethal:
			var sprite: MeshInstance3D = target["sprite"]
			var material: StandardMaterial3D = sprite.material_override
			material.emission_energy_multiplier = 1.65 if critical else 1.0
			view._impact_flashes[material] = view._camera_clock + 0.045
		if not view._cinematic_active and (lethal or bool(target["data"].get("boss", false))):
			view._action_camera_focus = pos + Vector3.UP * 0.45
			view._action_camera_strength = 0.88 if lethal else 0.66
			view._action_camera_until = view._camera_clock + (0.36 if lethal else 0.27)
		target["state"] = "hit"
		target["anim_until"] = view._clock + 0.32
		view.unit_rig.set_actor_frame(target, "hit", roundi(float(target["facing_angle"]) / (PI * 0.5)), 0)
	view.unit_rig.apply_actor_pose(target)

func process_effects(dt: float) -> void:
	for i: int in range(view._effects.size() - 1, -1, -1):
		var entry: Dictionary = view._effects[i]
		var node: Node3D = entry["node"]
		var age: float = float(entry["age"]) + dt * view._speed
		entry["age"] = age
		var life: float = float(entry["life"])
		if age >= life:
			view._retire(node)
			view._effects.remove_at(i)
			continue
		var fraction: float = age / life
		match str(entry["mode"]):
			"ring":
				node.scale = Vector3.ONE * (1.0 + fraction * 3.2)
				var mesh: GeometryInstance3D = node as GeometryInstance3D
				mesh.transparency = fraction
			"rise":
				node.position.y += dt * view._speed * 0.65
				if node is GeometryInstance3D:
					(node as GeometryInstance3D).transparency = maxf(0.0, (fraction - 0.5) * 2.0)
			"number":
				var label: Label3D = node as Label3D
				var origin: Vector3 = entry["from"]
				label.position = origin + Vector3.UP * float(entry["rise"]) * pow(fraction, float(entry["curve"]))
				label.modulate.a = 1.0 - smoothstep(0.56, 1.0, fraction)
				label.outline_modulate.a = label.modulate.a
			"fragment":
				var origin: Vector3 = entry["from"]
				var velocity: Vector3 = entry["velocity"]
				node.position = origin + velocity * age + Vector3.DOWN * 3.6 * age * age
				node.rotation.x = age * 13.0
				node.scale = Vector3.ONE * (1.0 - smoothstep(0.35, 1.0, fraction))
			"projectile":
				var start: Vector3 = entry["from"]
				var finish: Vector3 = entry["to"]
				node.position = start.lerp(finish, fraction) + Vector3.UP * sin(fraction * PI) * 0.5

func begin_story_scene(scene_id: String) -> void:
	view._clear(view._story_root)
	view._cinematic_active = true
	view._cinematic_until = view._clock + 3600.0
	view._action_camera_until = 0.0
	if not STORY_CUES.has(scene_id):
		return
	var cue: Array = STORY_CUES[scene_id]
	var cell: Vector2i = cue[0]
	if not view._inside(cell.x, cell.y):
		return
	var stage := Node3D.new()
	view._story_root.add_child(stage)
	stage.position = Vector3(cell.x, view._height(cell.x, cell.y), cell.y)
	var paper: StandardMaterial3D = view._material("story_paper", Color("ebd4a1"))
	var wax: StandardMaterial3D = view._material("story_wax", Color("b34837"))
	var light: StandardMaterial3D = view._material("story_seal", Color("79d4d9"), true, 0.5)
	match str(cue[2]):
		"ledger":
			view._box(stage, Vector3(0.76, 0.47, 0.55), view._material("story_desk", Color("5d3e2d"))).position.y = 0.24
			view._box(stage, Vector3(0.53, 0.045, 0.38), paper).position.y = 0.49
			view._box(stage, Vector3(0.10, 0.024, 0.10), wax).position = Vector3(0.16, 0.526, 0.08)
		"seals":
			view._box(stage, Vector3(0.64, 0.48, 0.54), paper).position.y = 0.24
			view._box(stage, Vector3(0.13, 0.03, 0.13), wax).position = Vector3(-0.17, 0.50, 0.06)
			view._box(stage, Vector3(0.13, 0.03, 0.13), light).position = Vector3(0.17, 0.50, 0.06)
		"ward":
			view._ring(stage, 0.46, Color("f3a05e"), 0.04).position.y = 0.09
			view._box(stage, Vector3(0.42, 0.66, 0.42), wax).position.y = 0.33
			view._sphere(stage, 0.15, light).position.y = 0.72
	var caption := Label3D.new()
	caption.text = cue[1]
	caption.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	caption.font = view._font
	caption.font_size = 33
	caption.pixel_size = 0.008
	caption.outline_size = 8
	caption.modulate = Color("ffe2a1")
	caption.position.y = 1.18
	stage.add_child(caption)
	view.focus_tile(cell.x, cell.y)
	view._zoom_target = 9.2

func cinematic(char_id: String, emotion: String, index: int, stage_movement: bool = true) -> void:
	if char_id.is_empty() or view._battle.is_empty():
		return
	view._cinematic_active = true
	view._action_camera_until = 0.0
	view._cinematic_until = view._clock + 3600.0
	var speaker_id: String = ""
	for raw_id: Variant in view._units:
		var entry: Dictionary = view._units[raw_id]
		var data: Dictionary = entry["data"]
		if str(data.get("char_id", "")) == char_id or str(data.get("id", "")) == char_id:
			speaker_id = str(raw_id)
			break
	if speaker_id.is_empty():
		speaker_id = add_story_actor(char_id, index)
	if speaker_id.is_empty():
		return
	var speaker: Dictionary = view._units[speaker_id]
	var node: Node3D = speaker["node"]
	if not stage_movement:
		view._focus_target = node.position + Vector3.UP * 0.35
		view._zoom_target = 10.5
		view._last_speaker = speaker_id
		return
	var partner_id: String = view._last_speaker if view._last_speaker != speaker_id and view._units.has(view._last_speaker) else ""
	if partner_id.is_empty():
		for raw_id: Variant in view._units:
			if str(raw_id) != speaker_id and not bool(view._units[raw_id]["data"].get("removed", false)):
				partner_id = str(raw_id)
				break
	var partner_pos: Vector3 = node.position + Vector3(1, 0, 0)
	if not partner_id.is_empty():
		var partner: Dictionary = view._units[partner_id]
		var partner_node: Node3D = partner["node"]
		partner_pos = partner_node.position
		partner["stage_facing"] = view._direction_facing(node.position - partner_pos)
	var step_direction: Vector3 = partner_pos - node.position
	step_direction.y = 0.0
	if step_direction.length() < 0.1:
		step_direction = Vector3(1, 0, 0)
	step_direction = step_direction.normalized()
	var stage_target: Vector3 = node.position + step_direction * (0.30 if emotion == "angry" else 0.18)
	var stage_x: int = int(round(stage_target.x))
	var stage_z: int = int(round(stage_target.z))
	if view._inside(stage_x, stage_z):
		stage_target.y = view._height(stage_x, stage_z) + 0.018
	else:
		stage_target = node.position
	var waypoints: Array[Vector3] = [node.position.lerp(stage_target, 0.5), stage_target]
	speaker["waypoints"] = waypoints
	speaker["stage_target"] = stage_target
	speaker["stage_facing"] = view._direction_facing(partner_pos - stage_target)
	speaker["state"] = "cast" if emotion == "angry" else "idle"
	speaker["anim_until"] = view._clock + 0.9
	view._focus_target = stage_target + Vector3.UP * 0.35
	view._zoom_target = 8.5 if index % 3 != 0 else 10.5
	view._last_speaker = speaker_id

func add_story_actor(char_id: String, index: int) -> String:
	if not ORIGINAL_CLASSES.has(char_id) and not STORY_ACTORS.has(char_id):
		return ""
	var map: Dictionary = view._battle.get("map", {})
	var w: int = int(map.get("width", 12))
	var d: int = int(map.get("height", 12))
	var best: Vector2i = Vector2i(-1, -1)
	var best_score: float = INF
	var anchor: Vector3 = view._focus_target
	if view._units.has(view._last_speaker):
		anchor = view._units[view._last_speaker]["target"]
	var prop_cell := Vector2i(-1, -1)
	if view._story_root.get_child_count() > 0:
		var prop_node: Node3D = view._story_root.get_child(0)
		prop_cell = Vector2i(roundi(prop_node.position.x), roundi(prop_node.position.z))
	for z: int in range(d):
		for x: int in range(w):
			if Vector2i(x, z) == prop_cell:
				continue
			var tile: Dictionary = map.tiles[x + z * w]
			if bool(tile.get("obstacle", false)) or str(tile.get("type", "")) == "deep":
				continue
			var occupied: bool = false
			for raw: Variant in view._units.values():
				var other: Dictionary = raw
				var pos: Vector3 = other["target"]
				if int(round(pos.x)) == x and int(round(pos.z)) == z:
					occupied = true
					break
			if occupied:
				continue
			var score: float = Vector2(x - anchor.x, z - anchor.z).length_squared()
			if score < best_score:
				best_score = score
				best = Vector2i(x, z)
	if best.x < 0:
		return ""
	var id: String = "story_" + char_id
	var appearance: String = STORY_ACTORS.get(char_id, char_id)
	var class_id: String = ORIGINAL_CLASSES.get(char_id, "cleric" if appearance == "civilian" else "knight")
	var actor: Dictionary = {"id": id, "char_id": char_id, "sprite_id": appearance, "class_id": class_id, "team": "neutral", "x": best.x, "z": best.y, "facing": posmod(index, 4), "hp": 1, "max_hp": 1, "down": 0}
	var entry: Dictionary = view.unit_rig.make_unit(actor)
	entry["temporary"] = true
	view._units[id] = entry
	view.unit_rig.refresh_unit(entry, actor)
	var health: Node3D = entry["health"]
	health.visible = false
	return id

func end_cinematic() -> void:
	view._clear(view._story_root)
	view._cinematic_active = false
	view._cinematic_until = 0.0
	view._last_speaker = ""
	view._zoom_target = 16.0
	view.sync(view._battle)
