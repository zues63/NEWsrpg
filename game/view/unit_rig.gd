extends RefCounted

## 战棋角色节点装配、等距四向精灵帧选择、呼吸/跳跃姿态与独立武器挂件动画。

const D = preload("res://game/data.gd")
const C = preload("res://game/rules/combat_rules.gd")

const TEAM_COLORS: Dictionary = {"player": Color("67c6c0"), "enemy": Color("ec785e"), "neutral": Color("e8ca82")}
const STATES: Dictionary = {"idle": 0, "walk": 4, "attack": 8, "cast": 12, "hit": 16, "down": 20}
const WALK_SPEED: float = 4.5
const WALK_ACCEL: float = 28.0
const REACTION_TIME: float = 0.20
const ACTOR_HALF_HEIGHT: float = 24.0 * 0.027
const CHIBI_SIZE: Vector2 = Vector2(32.0, 48.0) * 0.027
const WEAPON_SIZE: Vector2 = Vector2(24.0, 40.0) * 0.027 * 0.78
const WEAPON_PIVOT_OFFSET_Y: float = 14.0 * 0.027 * 0.78
const CLASS_DEFAULT_WEAPON: Dictionary = {
	"swordsman": "sword",
	"knight": "spear",
	"archer": "bow",
	"mage": "staff",
	"cleric": "staff",
	"rogue": "dagger",
	"oath": "sword",
	"star": "bow",
	"vanguard": "sword",
	"warden": "spear",
}
const ORIGINAL_CLASSES: Dictionary = {"shen": "swordsman", "lu": "knight", "tang": "archer", "wen": "cleric", "chi": "mage", "ruan": "rogue", "su": "knight", "ye": "archer", "pei": "knight", "qi": "oath", "captain": "knight", "harbor_captain": "knight", "thomas": "cleric", "visa_officer": "cleric", "civilian_0": "cleric", "civilian_1": "cleric", "civilian_2": "cleric"}
const UNARMED_APPEARANCES: Array[String] = ["civilian", "civilian_0", "civilian_1", "civilian_2", "thomas", "visa_officer"]

var view: Node3D

func _init(p_view: Node3D = null) -> void:
	view = p_view

func sync_units(b: Dictionary) -> void:
	for raw_entry: Variant in view._units.values():
		var staged: Dictionary = raw_entry
		staged.erase("stage_facing")
		if staged.has("stage_target"):
			staged.erase("stage_target")
			staged["waypoints"] = []
	var live: Dictionary = {}
	var units: Array = b.get("units", [])
	for raw: Variant in units:
		var u: Dictionary = raw
		var id: String = str(u.get("id", ""))
		if id.is_empty() or bool(u.get("removed", false)):
			continue
		live[id] = true
		if not view._units.has(id):
			view._units[id] = make_unit(u)
		var entry: Dictionary = view._units[id]
		entry["data"] = u.duplicate(true)
		entry["target"] = view._unit_position(u)
		refresh_unit(entry, u)
	for raw_id: Variant in view._units.keys():
		var id: String = str(raw_id)
		if not live.has(id):
			var old: Dictionary = view._units[id]
			var node: Node3D = old["node"]
			view._retire(node)
			view._units.erase(id)
	if view._units.has(view._selected_id):
		var entry: Dictionary = view._units[view._selected_id]
		view._selection.position = entry["target"] + Vector3(0, 0.04, 0)
		if view._clock > view._cinematic_until and not view.is_following_action():
			view._focus_target = entry["target"]
	else:
		view._selection.visible = false

func process_units(dt: float) -> void:
	var step: float = dt * view._speed
	for raw: Variant in view._units.values():
		var entry: Dictionary = raw
		var node: Node3D = entry["node"]
		var walking: bool = step_unit(entry, node, step)
		var data: Dictionary = entry["data"]
		var state: String = str(entry.get("state", "idle"))
		var acting: bool = float(entry.get("anim_until", 0.0)) > view._clock and not walking
		if not acting:
			state = "walk" if walking else "idle"
		var down: bool = int(data.get("hp", 1)) <= 0 and not bool(entry.get("awaiting_down", false))
		if down:
			state = "down"
		var facing: int = int(entry.get("stage_facing", data.get("facing", 2)))
		if view._facing_preview >= 0 and str(data.get("id", "")) == view._selected_id:
			facing = view._facing_preview
		if walking:
			facing = int(entry.get("walk_facing", facing))
		elif acting and state in ["attack", "cast"]:
			facing = int(entry.get("action_facing", facing))
		var angle: float = rotate_toward(float(entry["facing_angle"]), facing * PI * 0.5, step * 21.0)
		entry["facing_angle"] = angle
		var frame_index: int = int(floor(view._clock * (9.0 if state == "walk" else 6.0))) % 4
		if acting and state in ["attack", "cast"] and entry.has("windup_end"):
			var since_release: float = view._clock - float(entry["windup_end"])
			frame_index = mini(1 + floori(since_release * 9.0), 3) if since_release >= 0.0 else 0
		set_actor_frame(entry, state, roundi(angle / (PI * 0.5)), frame_index)
		apply_actor_pose(entry, walking)
		var health: Node3D = entry["health"]
		health.rotation = view.camera.rotation
		var tag: Label3D = entry["tag"]
		tag.visible = down
		if str(data.get("id", "")) == view._selected_id:
			view._selection.position = node.position + Vector3.UP * 0.04

func step_unit(entry: Dictionary, node: Node3D, dt: float) -> bool:
	if bool(entry.get("hold_position", false)):
		return false
	var destination: Vector3 = entry.get("stage_target", entry["target"])
	var waypoints: Array = entry.get("waypoints", [])
	while not waypoints.is_empty() and node.position.distance_squared_to(waypoints[0]) < 0.000001:
		waypoints.pop_front()
	var target: Vector3 = destination if waypoints.is_empty() else waypoints[0]
	var remaining: float = node.position.distance_to(target)
	if remaining < 0.001:
		node.position = target
		entry["walk_speed"] = 0.0
		return false
	if not waypoints.is_empty():
		var last: Vector3 = waypoints[0]
		for i: int in range(1, waypoints.size()):
			var next: Vector3 = waypoints[i]
			remaining += last.distance_to(next)
			last = next
		remaining += last.distance_to(destination)
	var speed: float = minf(WALK_SPEED, float(entry.get("walk_speed", 0.0)) + WALK_ACCEL * dt)
	speed = minf(speed, maxf(0.65, sqrt(2.0 * WALK_ACCEL * remaining)))
	entry["walk_speed"] = speed
	var travel: float = speed * dt
	while travel > 0.0:
		var segment: Vector3 = target - node.position
		if segment.length_squared() > 0.000001:
			entry["walk_facing"] = view._direction_facing(segment)
		node.position = node.position.move_toward(target, travel)
		travel -= segment.length()
		if travel < 0.0 or waypoints.is_empty():
			break
		waypoints.pop_front()
		target = destination if waypoints.is_empty() else waypoints[0]
	if node.position.is_equal_approx(destination) and (waypoints.is_empty() or waypoints.size() == 1):
		entry["land_at"] = view._clock
		entry["walk_speed"] = 0.0
	return true

func set_actor_frame(entry: Dictionary, state: String, facing: int, frame: int) -> void:
	var row: int = posmod(facing + int(round((view._yaw - PI * 0.25) / (PI * 0.5))), 4)
	entry["screen_row"] = row
	var sprite: MeshInstance3D = entry["sprite"]
	var material: StandardMaterial3D = sprite.material_override
	if bool(entry.get("chibi_mode", false)):
		var cols: int = int(entry.get("chibi_cols", 4))
		var dir_textures: Dictionary = entry.get("chibi_dir_textures", {})
		if not dir_textures.is_empty():
			var dir_keys: Array[String] = ["n", "e", "s", "w"]
			var key: String = dir_keys[row]
			var tex: Texture2D = dir_textures.get(key, dir_textures.get("s", null))
			var flip_x: bool = false
			if tex == null and key == "w" and dir_textures.has("e"):
				tex = dir_textures["e"]
				flip_x = true
			if tex != null and material.albedo_texture != tex:
				material.albedo_texture = tex
			material.uv1_scale = Vector3(-1.0 if flip_x else 1.0, 1.0, 1.0)
			material.uv1_offset = Vector3(1.0 if flip_x else 0.0, 0.0, 0.0)
		else:
			var col: int = row
			var flip_x: bool = false
			if cols == 3 and row == 3:
				col = 1
				flip_x = true
			elif cols == 1:
				col = 0
			var step_u: float = 1.0 / float(maxi(1, cols))
			material.uv1_scale = Vector3(-step_u if flip_x else step_u, 1.0, 1.0)
			material.uv1_offset = Vector3((float(col) + (1.0 if flip_x else 0.0)) * step_u, 0.0, 0.0)
		return
	material.uv1_scale = Vector3(1.0 / 24.0, 1.0 / 4.0, 1.0)
	material.uv1_offset = Vector3(float(int(STATES.get(state, 0)) + frame) / 24.0, float(row) / 4.0, 0.0)

func apply_actor_pose(entry: Dictionary, walking: bool = false) -> void:
	var progress: float = clampf((view._clock - float(entry.get("reaction_at", -1.0))) / REACTION_TIME, 0.0, 1.0)
	var dodge: bool = bool(entry.get("dodging", false))
	var intensity: float = 1.0 - progress
	var rebound: float = cos(progress * TAU) * intensity * intensity
	var sprite: MeshInstance3D = entry["sprite"]
	var material: StandardMaterial3D = sprite.material_override
	var chibi: bool = bool(entry.get("chibi_mode", false))
	var down: bool = int(entry["data"].get("hp", 1)) <= 0 and not bool(entry.get("awaiting_down", false))
	var tint := Color("a8a8a8") if dodge else Color("ff7777")
	var base_color := Color(0.55, 0.55, 0.62, 1.0) if (chibi and down) else Color.WHITE
	material.albedo_color = base_color.lerp(tint, maxf(0.0, 1.0 - progress * 4.0))
	sprite.scale = Vector3.ONE if dodge else Vector3(1.0 + rebound * 0.12, 1.0 - rebound * 0.13, 1.0)
	var angle: float = float(entry["facing_angle"])
	if chibi:
		if not down:
			var breath: float = sin(view._clock * 3.8 + float(entry.get("anim_phase", 0.0)))
			sprite.scale.x *= 1.0 - breath * 0.028
			sprite.scale.y *= 1.0 + breath * 0.036
		else:
			sprite.scale = Vector3(1.08, 0.72, 1.0)
	else:
		sprite.scale.x *= 1.0 - absf(sin(angle * 2.0)) * 0.14
	var land: float = clampf((view._clock - float(entry.get("land_at", -1.0))) / 0.14, 0.0, 1.0)
	var offset := Vector3.DOWN * sin(land * PI) * 0.065
	if chibi and walking and not down:
		var hop: float = absf(sin(view._clock * 12.5))
		offset.y += hop * 0.14
		sprite.scale.y *= 1.0 + hop * 0.08
		sprite.scale.x *= 1.0 - hop * 0.05
	if dodge and intensity > 0.0:
		var sidestep: Vector3 = entry["dodge_offset"]
		offset += sidestep * intensity
	if entry.has("windup_end"):
		var end: float = float(entry["windup_end"])
		var direction: Vector3 = entry["action_direction"]
		if view._clock < end:
			var pull: float = smoothstep(float(entry["windup_start"]), end, view._clock)
			offset -= direction * pull * 0.15
			sprite.scale.y *= 1.0 - pull * 0.06
		else:
			var release: float = clampf((view._clock - end) / 0.16, 0.0, 1.0)
			offset += direction * lerpf(-0.15, float(entry["lunge"]), smoothstep(0.0, 0.35, release)) * (1.0 - release)
			if release >= 1.0:
				entry.erase("windup_end")
	var half_h: float = (CHIBI_SIZE.y * 0.5) if chibi else ACTOR_HALF_HEIGHT
	sprite.position = Vector3.UP * half_h * sprite.scale.y + offset
	apply_weapon_pose(entry, walking, down, offset)
	var fallback: Node3D = entry["fallback"]
	fallback.rotation.y = -angle
	fallback.position = offset + Vector3.UP * (absf(sin(view._clock * 9.0)) * 0.04 if walking else 0.0)
	if progress >= 1.0:
		entry.erase("reaction_at")

func apply_weapon_pose(entry: Dictionary, walking: bool, down: bool, body_offset: Vector3) -> void:
	var pivot: Node3D = entry.get("weapon_pivot")
	var w_sprite: MeshInstance3D = entry.get("weapon_sprite")
	if pivot == null or w_sprite == null:
		return
	var has_weapon_tex: bool = bool(entry.get("has_weapon_tex", false))
	var chibi: bool = bool(entry.get("chibi_mode", false))
	pivot.visible = chibi and has_weapon_tex and not down
	if not pivot.visible:
		return
	pivot.rotation = view.camera.rotation
	var row: int = int(entry.get("screen_row", 2))
	var side_sign: float = -1.0 if (row == 2 or row == 3) else 1.0
	var is_back: bool = (row == 0 or row == 3)
	var attacking: bool = (str(entry.get("state", "idle")) == "attack" or str(entry.get("state", "idle")) == "cast") and float(entry.get("anim_until", 0.0)) > view._clock
	var depth_bias: float = 0.22 if attacking else (-0.08 if is_back else 0.12)
	var bob: float = sin(view._clock * (12.5 if walking else 3.8) + float(entry.get("anim_phase", 0.0))) * (0.045 if walking else 0.02)
	var local_offset := Vector3((0.24 if is_back else 0.27) * side_sign, 0.22 + bob, depth_bias)
	var weapon_kind: String = str(entry.get("weapon_kind", "sword"))
	var swing_z: float = (-0.18 if weapon_kind == "bow" else -0.36) * side_sign
	var state: String = str(entry.get("state", "idle"))
	var w_mat: StandardMaterial3D = w_sprite.material_override
	w_mat.uv1_scale = Vector3(-1.0 if side_sign < 0.0 else 1.0, 1.0, 1.0)
	w_mat.uv1_offset = Vector3(1.0 if side_sign < 0.0 else 0.0, 0.0, 0.0)
	if attacking:
		var t_start: float = float(entry.get("weapon_anim_start", view._clock - 0.1))
		var t_hit: float = float(entry.get("weapon_anim_hit", t_start + 0.18))
		var t_end: float = maxf(t_hit + 0.22, float(entry.get("anim_until", t_hit + 0.22)))
		if view._clock < t_hit:
			var p: float = clampf((view._clock - t_start) / maxf(0.01, t_hit - t_start), 0.0, 1.0)
			if weapon_kind == "spear":
				local_offset += Vector3(-0.18 * side_sign * p, 0.06 * p, 0.05)
				swing_z = -PI * 0.45 * side_sign
			elif weapon_kind == "bow":
				local_offset += Vector3(0.10 * side_sign * p, 0.10 * p, 0.08)
				swing_z = (-0.12 + sin(view._clock * 45.0) * 0.03) * side_sign
			elif weapon_kind == "staff" or state == "cast":
				local_offset += Vector3(0.0, 0.28 * p, 0.08)
				swing_z = sin(p * PI) * 0.35 * side_sign
			else:
				local_offset += Vector3(-0.08 * side_sign * p, 0.18 * p, 0.08)
				swing_z = lerpf(-0.22, 1.15, p) * side_sign
		else:
			var r: float = clampf((view._clock - t_hit) / maxf(0.01, t_end - t_hit), 0.0, 1.0)
			var snap: float = smoothstep(0.0, 0.32, r)
			var recover: float = smoothstep(0.55, 1.0, r)
			if weapon_kind == "spear":
				var thrust: float = lerpf(-0.18, 0.56, snap) * (1.0 - recover)
				local_offset += Vector3(thrust * side_sign, 0.04, 0.12)
				swing_z = -PI * 0.48 * side_sign
			elif weapon_kind == "bow":
				local_offset += Vector3(lerpf(0.10, -0.05, snap) * side_sign, 0.08 * (1.0 - recover), 0.10)
				swing_z = lerpf(-0.12, 0.24, snap) * (1.0 - recover) * side_sign
			elif weapon_kind == "staff" or state == "cast":
				local_offset += Vector3(0.0, 0.28 * (1.0 - recover), 0.10)
				swing_z = lerpf(0.35, -0.45, snap) * (1.0 - recover) * side_sign
			else:
				swing_z = lerpf(1.15, -1.75, snap) * (1.0 - recover * 0.75) * side_sign
				local_offset += Vector3(0.18 * side_sign * sin(snap * PI), 0.06, 0.14)
	pivot.position = body_offset + view.camera.basis * local_offset
	w_sprite.rotation.z = swing_z

func make_unit(u: Dictionary) -> Dictionary:
	var node: Node3D = Node3D.new()
	node.name = "Unit_" + str(u.get("id", "unit"))
	view._unit_root.add_child(node)
	node.position = view._unit_position(u)
	var tint: Color = TEAM_COLORS.get(str(u.get("team", "enemy")), Color.WHITE)
	var ring: MeshInstance3D = view._ring(node, 0.31, tint, 0.027)
	ring.position.y = 0.027
	var sprite := MeshInstance3D.new()
	sprite.name = "PixelActor"
	var actor_mesh := QuadMesh.new()
	actor_mesh.size = Vector2(32, 48) * 0.027
	sprite.mesh = actor_mesh
	sprite.position.y = ACTOR_HALF_HEIGHT
	var actor_material := StandardMaterial3D.new()
	actor_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	actor_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	actor_material.billboard_keep_scale = true
	actor_material.emission_enabled = true
	actor_material.emission = Color.WHITE
	actor_material.emission_energy_multiplier = 0.0
	actor_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	actor_material.alpha_scissor_threshold = 0.45
	actor_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	actor_material.uv1_scale = Vector3(1.0 / 24.0, 1.0 / 4.0, 1.0)
	sprite.material_override = actor_material
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	node.add_child(sprite)
	var weapon_pivot := Node3D.new()
	weapon_pivot.name = "WeaponPivot"
	weapon_pivot.visible = false
	node.add_child(weapon_pivot)
	var weapon_sprite := MeshInstance3D.new()
	weapon_sprite.name = "WeaponSprite"
	var weapon_mesh := QuadMesh.new()
	weapon_mesh.size = WEAPON_SIZE
	weapon_mesh.center_offset = Vector3(0.0, WEAPON_PIVOT_OFFSET_Y, 0.0)
	weapon_sprite.mesh = weapon_mesh
	var weapon_mat := StandardMaterial3D.new()
	weapon_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	weapon_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	weapon_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	weapon_mat.alpha_scissor_threshold = 0.45
	weapon_sprite.material_override = weapon_mat
	weapon_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	weapon_pivot.add_child(weapon_sprite)
	var fallback: Node3D = Node3D.new()
	node.add_child(fallback)
	var body: MeshInstance3D = view._box(fallback, Vector3(0.27, 0.47, 0.2), view._material("coat_" + str(u.get("team", "enemy")), tint.darkened(0.3)))
	body.position.y = 0.43
	var head: MeshInstance3D = view._box(fallback, Vector3(0.23, 0.25, 0.23), view._material("skin", Color("d7b18c")))
	head.position.y = 0.79
	var hair: MeshInstance3D = view._box(fallback, Vector3(0.25, 0.09, 0.25), view._material("hair", Color("283444")))
	hair.position.y = 0.94
	var health: Node3D = Node3D.new()
	health.position.y = 1.24
	node.add_child(health)
	var bg: MeshInstance3D = view._quad(health, Vector2(0.63, 0.075), view._material("hp_bg", Color("17232c"), true))
	var fill: MeshInstance3D = view._quad(health, Vector2(0.57, 0.037), view._material("hp_" + str(u.get("team", "enemy")), tint, true))
	fill.position.z = 0.004
	bg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tag: Label3D = Label3D.new()
	tag.position.y = 1.05
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.font_size = 34
	tag.pixel_size = 0.008
	tag.modulate = Color("ffcf91")
	tag.outline_modulate = Color("182431")
	tag.outline_size = 8
	if view._font != null:
		tag.font = view._font
	node.add_child(tag)
	return {"node": node, "sprite": sprite, "weapon_pivot": weapon_pivot, "weapon_sprite": weapon_sprite, "fallback": fallback, "health": health, "fill": fill, "ring": ring, "tag": tag, "data": u.duplicate(true), "target": node.position, "state": "idle", "anim_until": 0.0, "texture_path": "", "weapon_texture_path": "", "chibi_mode": false, "chibi_cols": 4, "chibi_dir_textures": {}, "has_weapon_tex": false, "weapon_kind": "sword", "screen_row": 2, "anim_phase": float(hash(str(u.get("id", ""))) % 100) * 0.0628, "facing_angle": int(u.get("facing", 2)) * PI * 0.5}

func resolve_weapon_kind(u: Dictionary) -> String:
	var equip: Dictionary = u.get("equipment", {})
	var weapon_id: String = str(equip.get("weapon", ""))
	if not weapon_id.is_empty() and D.ITEMS.has(weapon_id):
		var kind: String = str(D.ITEMS[weapon_id].get("kind", ""))
		if not kind.is_empty():
			return kind
	return str(CLASS_DEFAULT_WEAPON.get(str(u.get("class_id", "swordsman")), "sword"))

func refresh_unit(entry: Dictionary, u: Dictionary) -> void:
	var sprite: MeshInstance3D = entry["sprite"]
	var unit_id: String = str(u.get("id", ""))
	var char_id: String = str(u.get("char_id", ""))
	var class_id: String = str(u.get("class_id", "swordsman"))
	var explicit_sprite: String = str(u.get("sprite_id", ""))
	var has_unit_chibi: bool = false
	if explicit_sprite.is_empty() and not unit_id.is_empty():
		if view._texture("res://assets/chibi/%s.png" % unit_id) != null:
			has_unit_chibi = true
		else:
			for d: String in ["n", "e", "s", "w"]:
				if view._texture("res://assets/chibi/%s_%s.png" % [unit_id, d]) != null:
					has_unit_chibi = true
					break
	var has_char_chibi: bool = false
	if explicit_sprite.is_empty() and not has_unit_chibi and not char_id.is_empty():
		if view._texture("res://assets/chibi/%s.png" % char_id) != null:
			has_char_chibi = true
		else:
			for d: String in ["n", "e", "s", "w"]:
				if view._texture("res://assets/chibi/%s_%s.png" % [char_id, d]) != null:
					has_char_chibi = true
					break
	var use_character: bool = not char_id.is_empty() and (has_char_chibi or str(ORIGINAL_CLASSES.get(char_id, class_id)) == class_id)
	var appearance: String = explicit_sprite if not explicit_sprite.is_empty() else (unit_id if has_unit_chibi else (char_id if use_character else class_id))
	var chibi_dir_textures: Dictionary = {}
	for d: String in ["n", "e", "s", "w"]:
		var dpath: String = "res://assets/chibi/%s_%s.png" % [appearance, d]
		var dtex: Texture2D = view._texture(dpath)
		if dtex != null:
			chibi_dir_textures[d] = dtex
	var chibi_sheet_path: String = "res://assets/chibi/%s.png" % appearance
	var chibi_sheet: Texture2D = view._texture(chibi_sheet_path) if chibi_dir_textures.is_empty() else null
	var use_chibi: bool = not chibi_dir_textures.is_empty() or chibi_sheet != null
	var path: String = ""
	var tex: Texture2D = null
	if use_chibi:
		entry["chibi_mode"] = true
		entry["chibi_dir_textures"] = chibi_dir_textures
		var actor_mesh: QuadMesh = sprite.mesh
		if actor_mesh.size != CHIBI_SIZE:
			actor_mesh.size = CHIBI_SIZE
		if chibi_sheet != null:
			path = chibi_sheet_path
			tex = chibi_sheet
			var w: int = tex.get_width()
			var h: int = maxi(1, tex.get_height())
			entry["chibi_cols"] = 4 if (w % 4 == 0 and w >= h * 2) else (3 if (w % 3 == 0 and w >= h * 2) else 1)
		else:
			path = "chibi_dir:" + appearance
			tex = chibi_dir_textures.get("s", chibi_dir_textures.values()[0])
		var actor_mat: StandardMaterial3D = sprite.material_override
		actor_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	else:
		entry["chibi_mode"] = false
		entry["chibi_dir_textures"] = {}
		var actor_mesh: QuadMesh = sprite.mesh
		var legacy_size := Vector2(32, 48) * 0.027
		if actor_mesh.size != legacy_size:
			actor_mesh.size = legacy_size
		path = "res://assets/sprites/" + appearance + ".png"
		tex = view._texture(path)
		if tex == null:
			path = "res://assets/sprites/" + class_id + ".png"
			tex = view._texture(path)
		var actor_mat: StandardMaterial3D = sprite.material_override
		actor_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	if tex != null and str(entry["texture_path"]) != path:
		var actor_material: StandardMaterial3D = sprite.material_override
		actor_material.albedo_texture = tex
		entry["texture_path"] = path
	var weapon_kind: String = resolve_weapon_kind(u)
	entry["weapon_kind"] = weapon_kind
	var equip: Dictionary = u.get("equipment", {})
	var weapon_id: String = str(equip.get("weapon", ""))
	var w_path: String = "res://assets/weapons/%s.png" % weapon_id if not weapon_id.is_empty() else ""
	var w_tex: Texture2D = view._texture(w_path) if not w_path.is_empty() else null
	var suppress_weapon: bool = weapon_id.is_empty() and (UNARMED_APPEARANCES.has(appearance) or char_id == "civilian")
	if w_tex == null and not suppress_weapon:
		w_path = "res://assets/weapons/%s.png" % weapon_kind
		w_tex = view._texture(w_path)
	entry["has_weapon_tex"] = w_tex != null
	if w_tex != null and str(entry.get("weapon_texture_path", "")) != w_path:
		var w_sprite: MeshInstance3D = entry["weapon_sprite"]
		var w_mat: StandardMaterial3D = w_sprite.material_override
		w_mat.albedo_texture = w_tex
		w_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		entry["weapon_texture_path"] = w_path
	sprite.visible = tex != null
	var fallback: Node3D = entry["fallback"]
	fallback.visible = tex == null
	var max_hp: float = float(u.get("max_hp", C.stats(u).hp))
	entry["max_hp"] = max_hp
	var ratio: float = clampf(float(u.get("hp", 1)) / maxf(1.0, max_hp), 0.001, 1.0)
	var fill: MeshInstance3D = entry["fill"]
	fill.scale.x = ratio
	fill.position.x = -(1.0 - ratio) * 0.285
	var tint: Color = TEAM_COLORS.get(str(u.get("team", "enemy")), Color.WHITE)
	fill.material_override = view._material("hp_" + str(u.get("team", "enemy")), tint, true)
	var ring: MeshInstance3D = entry["ring"]
	ring.material_override = view._material("ring_" + tint.to_html(), tint, true)
	var tag: Label3D = entry["tag"]
	tag.text = str(maxi(0, int(u.get("down", 3))))
	if view._font != null:
		tag.font = view._font
	var health: Node3D = entry["health"]
	health.visible = int(u.get("hp", 1)) > 0

func queue_movement(event: Dictionary) -> float:
	var id: String = str(event.get("actor", ""))
	if not view._units.has(id):
		return 0.0
	var entry: Dictionary = view._units[id]
	var node: Node3D = entry["node"]
	var cursor: Vector3 = node.position
	var path: Array = event.get("path", [])
	var waypoints: Array[Vector3] = []
	var distance: float = 0.0
	for raw: Variant in path:
		if raw is Dictionary:
			var finish: Vector3 = view._unit_position(raw)
			waypoints.append(finish)
			distance += cursor.distance_to(finish)
			cursor = finish
	entry["waypoints"] = waypoints
	return distance / WALK_SPEED + WALK_SPEED / WALK_ACCEL + 0.06
