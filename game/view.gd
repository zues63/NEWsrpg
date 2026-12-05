class_name BattleView
extends Node3D

signal tile_clicked(x: int, z: int)
signal tile_hovered(x: int, z: int)
signal event_played(event: Dictionary)

const HEIGHT_STEP: float = 0.38
const FLOOR_BOTTOM: float = -0.6
const TERRAIN_COLORS: Dictionary = {
	"grass": Color("65745a"), "road": Color("ad9473"), "stone": Color("849092"),
	"forest": Color("40594c"), "shallow": Color("3d8285"), "deep": Color("204454"),
	"swamp": Color("4c6357"), "sand": Color("baa17a"), "snow": Color("d0dedc"),
	"wood": Color("8b6849"), "roof": Color("686478")
}
const TEAM_COLORS: Dictionary = {"player": Color("67c6c0"), "enemy": Color("ec785e"), "neutral": Color("e8ca82")}
const ELEMENT_COLORS: Dictionary = {"fire": Color("ff874b"), "water": Color("63c9e0"), "wind": Color("9ee1a1"), "earth": Color("ddba70"), "light": Color("fff0bd"), "dark": Color("b49cfa")}
const STATES: Dictionary = {"idle": 0, "walk": 4, "attack": 8, "cast": 12, "hit": 16, "down": 20}
const ATTACK_BEAT: float = 0.24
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
	"vanguard": "sword",
	"warden": "spear",
}
const NUMBER_STYLES: Dictionary = {
	"hit": [42, Color("fff1d3"), 0.92, 0.48, 0.72],
	"critical": [58, Color("fff4a0"), 1.20, 0.82, 0.46],
	"heal": [46, Color("9ff5bb"), 1.10, 0.75, 1.35],
	"lethal": [64, Color("ff9a70"), 1.30, 0.98, 0.60],
}
const ORIGINAL_CLASSES: Dictionary = {"shen": "swordsman", "lu": "knight", "tang": "archer", "wen": "cleric", "chi": "mage", "ruan": "rogue", "su": "knight", "ye": "archer", "pei": "knight", "qi": "oath"}
const STORY_ACTORS: Dictionary = {"thomas": "civilian", "visa_officer": "civilian", "civilian_0": "civilian", "harbor_captain": "knight", "captain": "knight"}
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

var camera: Camera3D
var _battle: Dictionary = {}
var _terrain_root: Node3D
var _retired_nodes: Array[Node] = []
var _shutting_down: bool = false
var _unit_root: Node3D
var _decor_root: Node3D
var _fx_root: Node3D
var _mark_root: Node3D
var _objective_root: Node3D
var _story_root: Node3D
var _objective_key: String = ""
var _floating_cards: Array[Dictionary] = []
var _world: WorldEnvironment
var _environment: Environment
var _sun: DirectionalLight3D
var _post_layer: CanvasLayer
var _post_rect: ColorRect
var _post_material: ShaderMaterial
var _water_material: ShaderMaterial
var _materials: Dictionary = {}
var _textures: Dictionary = {}
var _models: Dictionary = {}
var _units: Dictionary = {}
var _prop_slots: Array[Dictionary] = []
var _torches: Array[Dictionary] = []
var _particles: Array[CPUParticles3D] = []
var _effects: Array[Dictionary] = []
var _pending_events: Array[Dictionary] = []
var _selection: MeshInstance3D
var _hover: MeshInstance3D
var _trajectory_root: Node3D
var _move_preview: MeshInstance3D
var _range_texture: ImageTexture
var _selected_id: String = ""
var _hover_cell: Vector2i = Vector2i(-1, -1)
var _focus: Vector3 = Vector3.ZERO
var _focus_target: Vector3 = Vector3.ZERO
var _yaw: float = PI * 0.25
var _yaw_target: float = PI * 0.25
var _zoom: float = 16.5
var _zoom_target: float = 16.5
var _clock: float = 0.0
var _action_until: float = 0.0
var _hitstop: float = 0.0
var _speed: float = 1.0
var _settings: Dictionary = {"bloom": true, "dof": true, "particles": true, "brightness": 1.0}
var _font: Font
var _ready_done: bool = false
var _cinematic_until: float = 0.0
var _cinematic_active: bool = false
var _last_speaker: String = ""
var _shake: float = 0.0
var _shake_direction: Vector3 = Vector3.ZERO
var _camera_clock: float = 0.0
var _action_camera_until: float = 0.0
var _action_camera_focus: Vector3
var _action_camera_strength: float = 0.0
var _impact_flashes: Dictionary = {}
var _facing_preview: int = -1

func _ready() -> void:
	_ensure_ready()

func _ensure_ready() -> void:
	if _ready_done:
		return
	_ready_done = true
	_terrain_root = _root("Terrain")
	_decor_root = _root("Diorama")
	_unit_root = _root("Units")
	_mark_root = _root("TacticalOverlays")
	_objective_root = _root("Objectives")
	_story_root = _root("StoryProps")
	_fx_root = _root("Effects")
	_trajectory_root = _root("Trajectory")
	_move_preview = MeshInstance3D.new()
	_move_preview.material_override = _material("move_preview", Color("fff0c9"), true)
	_move_preview.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED
	add_child(_move_preview)
	camera = Camera3D.new()
	camera.name = "BattleCamera"
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = _zoom
	camera.near = 0.1
	camera.far = 180.0
	camera.current = true
	add_child(camera)
	_world = WorldEnvironment.new()
	_environment = Environment.new()
	_world.environment = _environment
	add_child(_world)
	_environment.background_mode = Environment.BG_COLOR
	_environment.background_color = Color("172a39")
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_environment.ambient_light_color = Color("b4c6cd")
	_environment.ambient_light_energy = 0.6
	_environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_environment.glow_enabled = true
	_environment.glow_intensity = 0.65
	_environment.glow_bloom = 0.08
	_environment.glow_hdr_threshold = 1.2
	_environment.ssao_enabled = true
	_environment.ssao_radius = 1.2
	_environment.ssao_intensity = 1.3
	_environment.ssr_enabled = true
	_environment.ssr_max_steps = 48
	_environment.volumetric_fog_enabled = true
	_environment.volumetric_fog_density = 0.009
	_environment.volumetric_fog_length = 75.0
	_environment.volumetric_fog_albedo = Color("adc1cb")
	_environment.fog_enabled = true
	_environment.fog_density = 0.0015
	_environment.fog_light_color = Color("9aadb8")
	_environment.adjustment_enabled = true
	_environment.adjustment_contrast = 1.04
	_environment.adjustment_saturation = 0.94
	_sun = DirectionalLight3D.new()
	_sun.name = "KeyLight"
	_sun.rotation_degrees = Vector3(-48.0, -32.0, 0.0)
	_sun.light_color = Color("ffe2b4")
	_sun.light_energy = 1.6
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 65.0
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	_sun.light_volumetric_fog_energy = 1.4
	add_child(_sun)
	_water_material = ShaderMaterial.new()
	var water_shader: Shader = load("res://shaders/water.gdshader") as Shader
	_water_material.shader = water_shader
	water_shader.get_shader_uniform_list()
	_post_layer = CanvasLayer.new()
	_post_layer.layer = 1
	add_child(_post_layer)
	_post_rect = ColorRect.new()
	_post_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_post_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_post_material = ShaderMaterial.new()
	var post_shader: Shader = load("res://shaders/tilt_shift.gdshader") as Shader
	_post_material.shader = post_shader
	post_shader.get_shader_uniform_list()
	_post_rect.material = _post_material
	_post_layer.add_child(_post_rect)
	_selection = _ring(_mark_root, 0.47, Color("ffe2a1"), 0.045)
	_selection.visible = false
	_hover = _plane(_mark_root, Vector2(0.96, 0.96), _material("hover", Color(0.94, 0.86, 0.61, 0.18), true))
	_hover.visible = false
	_reload_resources()
	apply_settings(_settings)
	_update_camera(1.0)

func _root(node_name: String) -> Node3D:
	var node: Node3D = Node3D.new()
	node.name = node_name
	add_child(node)
	return node

func set_battle(b: Dictionary) -> void:
	_ensure_ready()
	_battle = b
	_move_preview.mesh = null
	for root_node: Node3D in [_terrain_root, _decor_root, _unit_root, _fx_root, _trajectory_root, _objective_root, _story_root]:
		_clear(root_node)
	for child: Node in _mark_root.get_children():
		if child != _selection and child != _hover:
			_retire(child)
	_units.clear()
	_objective_key = ""
	_floating_cards.clear()
	_prop_slots.clear()
	_torches.clear()
	_particles.clear()
	_effects.clear()
	_pending_events.clear()
	_action_until = _clock
	_hitstop = 0.0
	_shake = 0.0
	_shake_direction = Vector3.ZERO
	_action_camera_until = 0.0
	_impact_flashes.clear()
	_facing_preview = -1
	_cinematic_active = false
	_last_speaker = ""
	_cinematic_until = 0.0
	_selected_id = ""
	_selection.visible = false
	_hover.visible = false
	_hover_cell = Vector2i(-1, -1)
	_reload_resources()
	var map: Dictionary = b.get("map", {})
	var w: int = int(map.get("width", 12))
	var d: int = int(map.get("height", 12))
	var tiles: Array = map.get("tiles", [])
	_apply_theme(map, int(b.get("level_index", 0)))
	for i: int in range(tiles.size()):
		var tile: Dictionary = tiles[i]
		var x: int = int(tile.get("x", i % w))
		var z: int = int(tile.get("z", i / w))
		var top: float = float(tile.get("h", 0)) * HEIGHT_STEP
		var kind: String = str(tile.get("type", "grass"))
		var color: Color = TERRAIN_COLORS.get(kind, Color("849092"))
		var side: StandardMaterial3D = _material("side_" + kind, color.darkened(0.32))
		var block: MeshInstance3D = _box(_terrain_root, Vector3(0.995, top - FLOOR_BOTTOM, 0.995), side)
		block.position = Vector3(x, (top + FLOOR_BOTTOM) * 0.5, z)
		var top_mat: Material = _terrain_material(kind)
		var surface: MeshInstance3D = _plane(_terrain_root, Vector2(0.99, 0.99), top_mat)
		surface.position = Vector3(x, top + 0.005, z)
		if kind == "deep" or kind == "shallow":
			surface.material_override = _water_material
		if bool(tile.get("obstacle", false)):
			_obstacle(tile, Vector3(x, top, z), i)
	_build_border(w, d, str(map.get("theme", "harbor")), int(b.get("level_index", 0)))
	_build_weather(map, w, d)
	_focus = Vector3((w - 1) * 0.5, 0.6, (d - 1) * 0.5)
	_focus_target = _focus
	_zoom_target = clampf(float(maxi(w, d)) * 1.17, 12.0, 21.0)
	_zoom = _zoom_target
	sync(b)
	_update_camera(1.0)

func sync(b: Dictionary) -> void:
	_ensure_ready()
	_battle = b
	_reload_resources()
	_sync_objectives()
	# A rules refresh returns every actor to its real tile after story staging.
	_cinematic_active = false
	_cinematic_until = 0.0
	for raw_entry: Variant in _units.values():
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
		if not _units.has(id):
			_units[id] = _make_unit(u)
		var entry: Dictionary = _units[id]
		entry["data"] = u.duplicate(true)
		entry["target"] = _unit_position(u)
		_refresh_unit(entry, u)
	for raw_id: Variant in _units.keys():
		var id: String = str(raw_id)
		if not live.has(id):
			var old: Dictionary = _units[id]
			var node: Node3D = old["node"]
			_retire(node)
			_units.erase(id)
	if _units.has(_selected_id):
		var entry: Dictionary = _units[_selected_id]
		_selection.position = entry["target"] + Vector3(0, 0.04, 0)
		if _clock > _cinematic_until:
			_focus_target = entry["target"]
	else:
		_selection.visible = false

func highlight(cells: Dictionary, action: bool = false) -> void:
	_ensure_ready()
	for child: Node in _mark_root.get_children():
		if child != _selection and child != _hover:
			_retire(child)
	for key: Variant in cells:
		var value: Variant = cells[key]
		var x: int = -1
		var z: int = -1
		if value is Dictionary:
			x = int(value.get("x", -1))
			z = int(value.get("z", -1))
		if x < 0:
			var parts: PackedStringArray = str(key).split(",")
			if parts.size() == 2:
				x = int(parts[0])
				z = int(parts[1])
		if not _inside(x, z):
			continue
		var tint := Color(0.86,0.42,0.30,0.55) if action else Color(0.28,0.81,0.96,0.86)
		if value is Dictionary and value.has("color") and value["color"] is Color:
			tint = value["color"]
		if _range_texture == null:
			var mask := Image.create_empty(32,32,false,Image.FORMAT_RGBA8)
			mask.fill(Color(1,1,1,0.24))
			for edge: Rect2i in [Rect2i(0,0,32,1),Rect2i(0,31,32,1),Rect2i(0,1,1,30),Rect2i(31,1,1,30)]:
				mask.fill_rect(edge,Color(1,1,1,0.82))
			_range_texture = ImageTexture.create_from_image(mask)
		var material := _material("range_" + tint.to_html(),tint,true)
		material.albedo_texture = _range_texture
		var plane: MeshInstance3D = _plane(_mark_root, Vector2(0.97, 0.97), material)
		plane.position = Vector3(x, _height(x, z) + 0.022, z)

func preview_move(unit: Dictionary, steps: Array) -> void:
	_move_preview.mesh = null
	if steps.is_empty():
		return
	var route := ImmediateMesh.new()
	route.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var start: Vector3 = _unit_position(unit) + Vector3.UP * 0.055
	for step: Dictionary in steps:
		var finish := Vector3(step.x,_height(step.x,step.z)+0.055,step.z)
		var side: Vector3 = (finish-start).cross(Vector3.UP).normalized() * 0.026
		for vertex: Vector3 in [start-side,finish-side,finish+side,start-side,finish+side,start+side]:
			route.surface_add_vertex(vertex)
		start = finish
	var tip: Vector3 = start + Vector3.UP * 0.01
	for vertex: Vector3 in [tip+Vector3.FORWARD*0.16,tip+Vector3.RIGHT*0.16,tip+Vector3.BACK*0.16,tip+Vector3.FORWARD*0.16,tip+Vector3.BACK*0.16,tip+Vector3.LEFT*0.16]:
		route.surface_add_vertex(vertex)
	route.surface_end()
	_move_preview.mesh = route

func select_unit(u: Dictionary) -> void:
	_ensure_ready()
	if _selected_id != str(u.get("id", "")):
		_facing_preview = -1
	_selected_id = str(u.get("id", ""))
	_selection.visible = not u.is_empty() and not bool(u.get("removed", false))
	if _selection.visible:
		_selection.position = _unit_position(u) + Vector3(0, 0.04, 0)
		focus_tile(int(u.get("x", 0)), int(u.get("z", 0)))

func preview_facing(facing: int) -> void:
	_facing_preview = facing

func trajectory(a: Dictionary, t: Dictionary, valid: bool) -> void:
	_ensure_ready()
	_clear(_trajectory_root)
	if a.is_empty() or t.is_empty():
		return
	var start: Vector3 = _unit_position(a) + Vector3.UP * 0.7
	var finish: Vector3 = _unit_position(t) + Vector3.UP * 0.35
	var tint: Color = Color("ffe2a1") if valid else Color("ec6b61")
	var mat: StandardMaterial3D = _material("arc_" + str(valid), tint, true)
	var rise: float = maxf(0.8, start.distance_to(finish) * 0.23)
	for i: int in range(25):
		var fraction: float = float(i) / 24.0
		var position_on_arc: Vector3 = start.lerp(finish, fraction) + Vector3.UP * sin(fraction * PI) * rise
		var dot: MeshInstance3D = _sphere(_trajectory_root, 0.035, mat)
		dot.position = position_on_arc

func effect(events: Array) -> float:
	_ensure_ready()
	var at: float = maxf(_clock, _action_until)
	var caster: String = ""
	var area_targets: Dictionary = {}
	for i: int in range(events.size()):
		var event: Dictionary = events[i].duplicate(true)
		var kind: String = str(event.get("type", ""))
		# The rules emit critical immediately before the damage and down after it.
		if kind == "critical":
			continue
		if kind == "hit" and int(event.get("amount", 0)) > 0:
			event["critical"] = i > 0 and _matches_impact(events[i - 1], event, "critical")
			event["lethal"] = i + 1 < events.size() and _matches_impact(events[i + 1], event, "down")
		elif kind == "down":
			event["paired_hit"] = i > 0 and _matches_impact(events[i - 1], event, "hit")
		if kind == "down" and _units.has(event.get("target", "")):
			_units[event["target"]]["awaiting_down"] = true
		if kind == "cast" and int(event.get("amount", 0)) == 0:
			caster = str(event.get("actor", ""))
		elif kind in ["hit", "heal", "cast"] and not caster.is_empty() and event.get("actor", "") == caster:
			area_targets[event.get("target", "")] = true
		if kind == "move":
			if event.has("path"):
				event["travel_time"] = _queue_movement(event)
			elif _units.has(event.get("target", "")):
				_units[event["target"]]["hold_position"] = true
		if kind in ["attack", "cast"] and int(event.get("amount", 0)) == 0:
			var windup: Dictionary = event.duplicate()
			windup["type"] = "windup"
			windup["pose"] = kind
			windup["duration"] = 0.09 if kind == "attack" else 0.11
			_pending_events.append({"at": at, "event": windup})
			at += float(windup["duration"])
		_pending_events.append({"at": at, "event": event})
		at += _event_beat(event)
	_action_until = at + (0.14 if area_targets.size() > 1 else 0.0)
	return action_time_left()

func _matches_impact(marker: Dictionary, hit: Dictionary, kind: String) -> bool:
	return marker.get("type", "") == kind and marker.get("actor") == hit.get("actor") and marker.get("target") == hit.get("target")

func _event_beat(event: Dictionary) -> float:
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

func action_time_left() -> float:
	return maxf(0.0, _action_until - _clock) / _speed + _hitstop

func rotate_camera(dir: int) -> void:
	_yaw_target += float(dir) * PI * 0.5

func zoom_camera(delta: float) -> void:
	_zoom_target = clampf(_zoom_target + delta, 6.5, 27.0)

func focus_tile(x: int, z: int) -> void:
	_focus_target = Vector3(x, _height(x, z) + 0.35, z)

func apply_settings(s: Dictionary) -> void:
	_settings.merge(s, true)
	_speed = clampf(float(_settings.get("animation_speed", 1.0)), 0.25, 4.0)
	if not _ready_done:
		return
	_environment.glow_enabled = bool(_settings.get("bloom", true))
	_environment.adjustment_brightness = clampf(float(_settings.get("brightness", 1.0)), 0.5, 1.6)
	_post_rect.visible = bool(_settings.get("dof", true))
	for particle: CPUParticles3D in _particles:
		particle.emitting = bool(_settings.get("particles", true))

func set_settings(s: Dictionary) -> void:
	apply_settings(s)

func begin_story_scene(scene_id: String) -> void:
	_ensure_ready()
	_clear(_story_root)
	_cinematic_active = true
	_cinematic_until = _clock + 3600.0
	_action_camera_until = 0.0
	if not STORY_CUES.has(scene_id):
		return
	var cue: Array = STORY_CUES[scene_id]
	var cell: Vector2i = cue[0]
	if not _inside(cell.x,cell.y):
		return
	var stage := Node3D.new()
	_story_root.add_child(stage)
	stage.position = Vector3(cell.x, _height(cell.x,cell.y), cell.y)
	var paper: StandardMaterial3D = _material("story_paper",Color("ebd4a1"))
	var wax: StandardMaterial3D = _material("story_wax",Color("b34837"))
	var light: StandardMaterial3D = _material("story_seal",Color("79d4d9"),true,0.5)
	match str(cue[2]):
		"ledger":
			_box(stage,Vector3(0.76,0.47,0.55),_material("story_desk",Color("5d3e2d"))).position.y = 0.24
			_box(stage,Vector3(0.53,0.045,0.38),paper).position.y = 0.49
			_box(stage,Vector3(0.10,0.024,0.10),wax).position = Vector3(0.16,0.526,0.08)
		"seals":
			_box(stage,Vector3(0.64,0.48,0.54),paper).position.y = 0.24
			_box(stage,Vector3(0.13,0.03,0.13),wax).position = Vector3(-0.17,0.50,0.06)
			_box(stage,Vector3(0.13,0.03,0.13),light).position = Vector3(0.17,0.50,0.06)
		"ward":
			_ring(stage,0.46,Color("f3a05e"),0.04).position.y = 0.09
			_box(stage,Vector3(0.42,0.66,0.42),wax).position.y = 0.33
			_sphere(stage,0.15,light).position.y = 0.72
	var caption := Label3D.new()
	caption.text = cue[1]
	caption.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	caption.font = _font
	caption.font_size = 33
	caption.pixel_size = 0.008
	caption.outline_size = 8
	caption.modulate = Color("ffe2a1")
	caption.position.y = 1.18
	stage.add_child(caption)
	focus_tile(cell.x,cell.y)
	_zoom_target = 9.2

func cinematic(char_id: String, emotion: String, index: int, stage_movement: bool = true) -> void:
	_ensure_ready()
	if char_id.is_empty() or _battle.is_empty():
		return
	_cinematic_active = true
	_action_camera_until = 0.0
	_cinematic_until = _clock + 3600.0
	var speaker_id: String = ""
	for raw_id: Variant in _units:
		var entry: Dictionary = _units[raw_id]
		var data: Dictionary = entry["data"]
		if str(data.get("char_id", "")) == char_id or str(data.get("id", "")) == char_id:
			speaker_id = str(raw_id)
			break
	if speaker_id.is_empty():
		speaker_id = _add_story_actor(char_id, index)
	if speaker_id.is_empty():
		return
	var speaker: Dictionary = _units[speaker_id]
	var node: Node3D = speaker["node"]
	if not stage_movement:
		_focus_target = node.position + Vector3.UP * 0.35
		_zoom_target = 10.5
		_last_speaker = speaker_id
		return
	var partner_id: String = _last_speaker if _last_speaker != speaker_id and _units.has(_last_speaker) else ""
	if partner_id.is_empty():
		for raw_id: Variant in _units:
			if str(raw_id) != speaker_id and not bool(_units[raw_id]["data"].get("removed", false)):
				partner_id = str(raw_id)
				break
	var partner_pos: Vector3 = node.position + Vector3(1, 0, 0)
	if not partner_id.is_empty():
		var partner: Dictionary = _units[partner_id]
		var partner_node: Node3D = partner["node"]
		partner_pos = partner_node.position
		partner["stage_facing"] = _direction_facing(node.position - partner_pos)
	var step_direction: Vector3 = partner_pos - node.position
	step_direction.y = 0.0
	if step_direction.length() < 0.1:
		step_direction = Vector3(1, 0, 0)
	step_direction = step_direction.normalized()
	var stage_target: Vector3 = node.position + step_direction * (0.30 if emotion == "angry" else 0.18)
	# Short acting steps stay on a walkable surface and never alter battle coordinates.
	var stage_x: int = int(round(stage_target.x))
	var stage_z: int = int(round(stage_target.z))
	if _inside(stage_x, stage_z):
		stage_target.y = _height(stage_x, stage_z) + 0.018
	else:
		stage_target = node.position
	var waypoints: Array[Vector3] = [node.position.lerp(stage_target, 0.5), stage_target]
	speaker["waypoints"] = waypoints
	speaker["stage_target"] = stage_target
	speaker["stage_facing"] = _direction_facing(partner_pos - stage_target)
	speaker["state"] = "cast" if emotion == "angry" else "idle"
	speaker["anim_until"] = _clock + 0.9
	_focus_target = stage_target + Vector3.UP * 0.35
	_zoom_target = 8.5 if index % 3 != 0 else 10.5
	_last_speaker = speaker_id

func _add_story_actor(char_id: String, index: int) -> String:
	if not ORIGINAL_CLASSES.has(char_id) and not STORY_ACTORS.has(char_id):
		return ""
	var map: Dictionary = _battle.get("map", {})
	var w: int = int(map.get("width", 12))
	var d: int = int(map.get("height", 12))
	var best: Vector2i = Vector2i(-1, -1)
	var best_score: float = INF
	var anchor: Vector3 = _focus_target
	if _units.has(_last_speaker):
		anchor = _units[_last_speaker]["target"]
	var prop_cell := Vector2i(-1,-1)
	if _story_root.get_child_count()>0:
		var prop: Node3D = _story_root.get_child(0)
		prop_cell = Vector2i(roundi(prop.position.x),roundi(prop.position.z))
	for z: int in range(d):
		for x: int in range(w):
			if Vector2i(x,z)==prop_cell:
				continue
			var tile: Dictionary = map.tiles[x + z * w]
			if bool(tile.get("obstacle", false)) or str(tile.get("type", "")) == "deep":
				continue
			var occupied: bool = false
			for raw: Variant in _units.values():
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
	var appearance: String = STORY_ACTORS.get(char_id,char_id)
	var class_id: String = ORIGINAL_CLASSES.get(char_id,"cleric" if appearance=="civilian" else "knight")
	var actor: Dictionary = {"id": id, "char_id": char_id, "sprite_id": appearance, "class_id": class_id, "team": "neutral", "x": best.x, "z": best.y, "facing": posmod(index, 4), "hp": 1, "max_hp": 1, "down": 0}
	var entry: Dictionary = _make_unit(actor)
	entry["temporary"] = true
	_units[id] = entry
	_refresh_unit(entry, actor)
	var health: Node3D = entry["health"]
	health.visible = false
	return id

func end_cinematic() -> void:
	_clear(_story_root)
	_cinematic_active = false
	_cinematic_until = 0.0
	_last_speaker = ""
	_zoom_target = 16.0
	sync(_battle)

func _process(delta: float) -> void:
	if not _ready_done:
		return
	_update_camera(minf(delta, 0.1))
	for material: StandardMaterial3D in _impact_flashes.keys():
		if _camera_clock >= float(_impact_flashes[material]):
			material.emission_energy_multiplier = 0.0
			_impact_flashes.erase(material)
	if not _battle.is_empty():
		_update_hover()
	var stopped: float = minf(delta, _hitstop)
	_hitstop -= stopped
	var dt: float = minf(delta - stopped, 0.1)
	if dt <= 0.0:
		return
	_play_due_events()
	if _hitstop > 0.0:
		return
	if not _pending_events.is_empty():
		dt = minf(dt, (float(_pending_events[0]["at"]) - _clock) / _speed)
	_clock += dt * _speed
	_water_material.set_shader_parameter("water_time", _clock)
	_process_units(dt)
	_process_effects(dt)
	for card: Dictionary in _floating_cards:
		var card_node: Node3D = card["node"]
		card_node.position.y = float(card["height"]) + sin(_clock * 2.2) * 0.08
		card_node.rotation.y = _clock * 0.6
	for torch: Dictionary in _torches:
		var light: OmniLight3D = torch["light"]
		var phase: float = float(torch["phase"])
		light.light_energy = 1.4 + sin(_clock * 9.1 + phase) * 0.12 + sin(_clock * 14.7 + phase) * 0.07
	_selection.rotation.y = _clock * 0.35
	_selection.scale = Vector3.ONE * (1.0 + sin(_clock * 3.0) * 0.035)
	_play_due_events()

func _play_due_events() -> void:
	while not _pending_events.is_empty() and float(_pending_events[0]["at"]) <= _clock + 0.000001:
		var queued: Dictionary = _pending_events.pop_front()
		_play_event(queued["event"])
		if queued["event"].type != "windup":
			event_played.emit(queued["event"])
		if _hitstop > 0.0:
			break

func _update_camera(dt: float) -> void:
	_camera_clock += dt
	var remaining: float = _action_camera_until - _camera_clock
	var emphasis: float = smoothstep(0.0, 0.15, remaining) * _action_camera_strength
	var blend: float = 1.0 - exp(-dt * (10.0 if remaining > 0.0 else 7.0))
	_focus = _focus.lerp(_focus_target.lerp(_action_camera_focus, emphasis), blend)
	_yaw = lerpf(_yaw, _yaw_target, blend)
	_zoom = lerpf(_zoom, maxf(6.5, _zoom_target * (1.0 - emphasis * 0.22)), blend)
	camera.size = _zoom
	var distance: float = 24.0
	var offset: Vector3 = Vector3(sin(_yaw) * distance, distance, cos(_yaw) * distance)
	var jitter: Vector3 = (Vector3(sin(_camera_clock * 71.0), cos(_camera_clock * 57.0), 0.0) * 0.38 + _shake_direction) * _shake
	camera.position = _focus + offset + jitter
	camera.look_at(_focus + jitter, Vector3.UP)
	_shake = move_toward(_shake, 0.0, dt * 1.25)

func _process_units(dt: float) -> void:
	var step: float = dt * _speed
	for raw: Variant in _units.values():
		var entry: Dictionary = raw
		var node: Node3D = entry["node"]
		var walking: bool = _step_unit(entry, node, step)
		var data: Dictionary = entry["data"]
		var state: String = str(entry.get("state", "idle"))
		var acting: bool = float(entry.get("anim_until", 0.0)) > _clock and not walking
		if not acting:
			state = "walk" if walking else "idle"
		var down: bool = int(data.get("hp", 1)) <= 0 and not bool(entry.get("awaiting_down", false))
		if down:
			state = "down"
		var facing: int = int(entry.get("stage_facing", data.get("facing", 2)))
		if _facing_preview >= 0 and str(data.get("id", "")) == _selected_id:
			facing = _facing_preview
		if walking:
			facing = int(entry.get("walk_facing", facing))
		elif acting and state in ["attack", "cast"]:
			facing = int(entry.get("action_facing", facing))
		var angle: float = rotate_toward(float(entry["facing_angle"]), facing * PI * 0.5, step * 21.0)
		entry["facing_angle"] = angle
		var frame_index: int = int(floor(_clock * (9.0 if state == "walk" else 6.0))) % 4
		if acting and state in ["attack", "cast"] and entry.has("windup_end"):
			var since_release: float = _clock - float(entry["windup_end"])
			frame_index = mini(1 + floori(since_release * 9.0), 3) if since_release >= 0.0 else 0
		_set_actor_frame(entry, state, roundi(angle / (PI * 0.5)), frame_index)
		_apply_actor_pose(entry, walking)
		var health: Node3D = entry["health"]
		health.rotation = camera.rotation
		var tag: Label3D = entry["tag"]
		tag.visible = down
		if str(data.get("id", "")) == _selected_id:
			_selection.position = node.position + Vector3.UP * 0.04

func _step_unit(entry: Dictionary, node: Node3D, dt: float) -> bool:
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
			entry["walk_facing"] = _direction_facing(segment)
		node.position = node.position.move_toward(target, travel)
		travel -= segment.length()
		if travel < 0.0 or waypoints.is_empty():
			break
		waypoints.pop_front()
		target = destination if waypoints.is_empty() else waypoints[0]
	if node.position.is_equal_approx(destination) and (waypoints.is_empty() or waypoints.size() == 1):
		entry["land_at"] = _clock
		entry["walk_speed"] = 0.0
	return true

func _set_actor_frame(entry: Dictionary, state: String, facing: int, frame: int) -> void:
	var row: int = posmod(facing + int(round((_yaw - PI * 0.25) / (PI * 0.5))), 4)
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

func _apply_actor_pose(entry: Dictionary, walking: bool = false) -> void:
	var progress: float = clampf((_clock - float(entry.get("reaction_at", -1.0))) / REACTION_TIME, 0.0, 1.0)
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
			var breath: float = sin(_clock * 3.8 + float(entry.get("anim_phase", 0.0)))
			sprite.scale.x *= 1.0 - breath * 0.028
			sprite.scale.y *= 1.0 + breath * 0.036
		else:
			sprite.scale = Vector3(1.08, 0.72, 1.0)
	else:
		sprite.scale.x *= 1.0 - absf(sin(angle * 2.0)) * 0.14
	var land: float = clampf((_clock - float(entry.get("land_at", -1.0))) / 0.14, 0.0, 1.0)
	var offset := Vector3.DOWN * sin(land * PI) * 0.065
	if chibi and walking and not down:
		var hop: float = absf(sin(_clock * 12.5))
		offset.y += hop * 0.14
		sprite.scale.y *= 1.0 + hop * 0.08
		sprite.scale.x *= 1.0 - hop * 0.05
	if dodge and intensity > 0.0:
		var sidestep: Vector3 = entry["dodge_offset"]
		offset += sidestep * intensity
	if entry.has("windup_end"):
		var end: float = float(entry["windup_end"])
		var direction: Vector3 = entry["action_direction"]
		if _clock < end:
			var pull: float = smoothstep(float(entry["windup_start"]), end, _clock)
			offset -= direction * pull * 0.15
			sprite.scale.y *= 1.0 - pull * 0.06
		else:
			var release: float = clampf((_clock - end) / 0.16, 0.0, 1.0)
			offset += direction * lerpf(-0.15, float(entry["lunge"]), smoothstep(0.0, 0.35, release)) * (1.0 - release)
			if release >= 1.0:
				entry.erase("windup_end")
	var half_h: float = (CHIBI_SIZE.y * 0.5) if chibi else ACTOR_HALF_HEIGHT
	sprite.position = Vector3.UP * half_h * sprite.scale.y + offset
	_apply_weapon_pose(entry, walking, down, offset)
	var fallback: Node3D = entry["fallback"]
	fallback.rotation.y = -angle
	fallback.position = offset + Vector3.UP * (absf(sin(_clock * 9.0)) * 0.04 if walking else 0.0)
	if progress >= 1.0:
		entry.erase("reaction_at")

func _apply_weapon_pose(entry: Dictionary, walking: bool, down: bool, body_offset: Vector3) -> void:
	var pivot: Node3D = entry.get("weapon_pivot")
	var w_sprite: MeshInstance3D = entry.get("weapon_sprite")
	if pivot == null or w_sprite == null:
		return
	var has_weapon_tex: bool = bool(entry.get("has_weapon_tex", false))
	var chibi: bool = bool(entry.get("chibi_mode", false))
	pivot.visible = chibi and has_weapon_tex and not down
	if not pivot.visible:
		return
	pivot.rotation = camera.rotation
	var row: int = int(entry.get("screen_row", 2))
	var side_sign: float = -1.0 if (row == 2 or row == 3) else 1.0
	var is_back: bool = (row == 0 or row == 3)
	var attacking: bool = (str(entry.get("state", "idle")) == "attack" or str(entry.get("state", "idle")) == "cast") and float(entry.get("anim_until", 0.0)) > _clock
	var depth_bias: float = 0.22 if attacking else (-0.08 if is_back else 0.12)
	var bob: float = sin(_clock * (12.5 if walking else 3.8) + float(entry.get("anim_phase", 0.0))) * (0.045 if walking else 0.02)
	var local_offset := Vector3((0.24 if is_back else 0.27) * side_sign, 0.22 + bob, depth_bias)
	var weapon_kind: String = str(entry.get("weapon_kind", "sword"))
	var swing_z: float = (-0.18 if weapon_kind == "bow" else -0.36) * side_sign
	var state: String = str(entry.get("state", "idle"))
	var w_mat: StandardMaterial3D = w_sprite.material_override
	w_mat.uv1_scale = Vector3(-1.0 if side_sign < 0.0 else 1.0, 1.0, 1.0)
	w_mat.uv1_offset = Vector3(1.0 if side_sign < 0.0 else 0.0, 0.0, 0.0)
	if attacking:
		var t_start: float = float(entry.get("weapon_anim_start", _clock - 0.1))
		var t_hit: float = float(entry.get("weapon_anim_hit", t_start + 0.18))
		var t_end: float = maxf(t_hit + 0.22, float(entry.get("anim_until", t_hit + 0.22)))
		if _clock < t_hit:
			var p: float = clampf((_clock - t_start) / maxf(0.01, t_hit - t_start), 0.0, 1.0)
			if weapon_kind == "spear":
				local_offset += Vector3(-0.18 * side_sign * p, 0.06 * p, 0.05)
				swing_z = -PI * 0.45 * side_sign
			elif weapon_kind == "bow":
				local_offset += Vector3(0.10 * side_sign * p, 0.10 * p, 0.08)
				swing_z = (-0.12 + sin(_clock * 45.0) * 0.03) * side_sign
			elif weapon_kind == "staff" or state == "cast":
				local_offset += Vector3(0.0, 0.28 * p, 0.08)
				swing_z = sin(p * PI) * 0.35 * side_sign
			else:
				local_offset += Vector3(-0.08 * side_sign * p, 0.18 * p, 0.08)
				swing_z = lerpf(-0.22, 1.15, p) * side_sign
		else:
			var r: float = clampf((_clock - t_hit) / maxf(0.01, t_end - t_hit), 0.0, 1.0)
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
	pivot.position = body_offset + camera.basis * local_offset
	w_sprite.rotation.z = swing_z

func _make_unit(u: Dictionary) -> Dictionary:
	var node: Node3D = Node3D.new()
	node.name = "Unit_" + str(u.get("id", "unit"))
	_unit_root.add_child(node)
	node.position = _unit_position(u)
	var tint: Color = TEAM_COLORS.get(str(u.get("team", "enemy")), Color.WHITE)
	var ring: MeshInstance3D = _ring(node, 0.31, tint, 0.027)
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
	var body: MeshInstance3D = _box(fallback, Vector3(0.27, 0.47, 0.2), _material("coat_" + str(u.get("team", "enemy")), tint.darkened(0.3)))
	body.position.y = 0.43
	var head: MeshInstance3D = _box(fallback, Vector3(0.23, 0.25, 0.23), _material("skin", Color("d7b18c")))
	head.position.y = 0.79
	var hair: MeshInstance3D = _box(fallback, Vector3(0.25, 0.09, 0.25), _material("hair", Color("283444")))
	hair.position.y = 0.94
	var health: Node3D = Node3D.new()
	health.position.y = 1.24
	node.add_child(health)
	var bg: MeshInstance3D = _quad(health, Vector2(0.63, 0.075), _material("hp_bg", Color("17232c"), true))
	var fill: MeshInstance3D = _quad(health, Vector2(0.57, 0.037), _material("hp_" + str(u.get("team", "enemy")), tint, true))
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
	if _font != null:
		tag.font = _font
	node.add_child(tag)
	return {"node": node, "sprite": sprite, "weapon_pivot": weapon_pivot, "weapon_sprite": weapon_sprite, "fallback": fallback, "health": health, "fill": fill, "ring": ring, "tag": tag, "data": u.duplicate(true), "target": node.position, "state": "idle", "anim_until": 0.0, "texture_path": "", "weapon_texture_path": "", "chibi_mode": false, "chibi_cols": 4, "chibi_dir_textures": {}, "has_weapon_tex": false, "weapon_kind": "sword", "screen_row": 2, "anim_phase": float(hash(str(u.get("id", ""))) % 100) * 0.0628, "facing_angle": int(u.get("facing", 2)) * PI * 0.5}

func _resolve_weapon_kind(u: Dictionary) -> String:
	var equip: Dictionary = u.get("equipment", {})
	var weapon_id: String = str(equip.get("weapon", ""))
	if not weapon_id.is_empty() and GameData.ITEMS.has(weapon_id):
		var kind: String = str(GameData.ITEMS[weapon_id].get("kind", ""))
		if not kind.is_empty():
			return kind
	return str(CLASS_DEFAULT_WEAPON.get(str(u.get("class_id", "swordsman")), "sword"))

func _refresh_unit(entry: Dictionary, u: Dictionary) -> void:
	var sprite: MeshInstance3D = entry["sprite"]
	var char_id: String = str(u.get("char_id", ""))
	var class_id: String = str(u.get("class_id", "swordsman"))
	var use_character: bool = not char_id.is_empty() and str(ORIGINAL_CLASSES.get(char_id, class_id)) == class_id
	var appearance: String = str(u.get("sprite_id",char_id if use_character else class_id))
	var chibi_dir_textures: Dictionary = {}
	for d: String in ["n", "e", "s", "w"]:
		var dpath: String = "res://assets/chibi/%s_%s.png" % [appearance, d]
		var dtex: Texture2D = _texture(dpath)
		if dtex != null:
			chibi_dir_textures[d] = dtex
	var chibi_sheet_path: String = "res://assets/chibi/%s.png" % appearance
	var chibi_sheet: Texture2D = _texture(chibi_sheet_path) if chibi_dir_textures.is_empty() else null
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
		tex = _texture(path)
		if tex == null:
			path = "res://assets/sprites/" + class_id + ".png"
			tex = _texture(path)
		var actor_mat: StandardMaterial3D = sprite.material_override
		actor_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	if tex != null and str(entry["texture_path"]) != path:
		var actor_material: StandardMaterial3D = sprite.material_override
		actor_material.albedo_texture = tex
		entry["texture_path"] = path
	var weapon_kind: String = _resolve_weapon_kind(u)
	entry["weapon_kind"] = weapon_kind
	var equip: Dictionary = u.get("equipment", {})
	var weapon_id: String = str(equip.get("weapon", ""))
	var w_path: String = "res://assets/weapons/%s.png" % weapon_id if not weapon_id.is_empty() else ""
	var w_tex: Texture2D = _texture(w_path) if not w_path.is_empty() else null
	if w_tex == null:
		w_path = "res://assets/weapons/%s.png" % weapon_kind
		w_tex = _texture(w_path)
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
	var max_hp: float = float(u.get("max_hp", Core.stats(u).hp))
	entry["max_hp"] = max_hp
	var ratio: float = clampf(float(u.get("hp", 1)) / maxf(1.0, max_hp), 0.001, 1.0)
	var fill: MeshInstance3D = entry["fill"]
	fill.scale.x = ratio
	fill.position.x = -(1.0 - ratio) * 0.285
	var tint: Color = TEAM_COLORS.get(str(u.get("team", "enemy")), Color.WHITE)
	fill.material_override = _material("hp_" + str(u.get("team", "enemy")), tint, true)
	var ring: MeshInstance3D = entry["ring"]
	ring.material_override = _material("ring_" + tint.to_html(), tint, true)
	var tag: Label3D = entry["tag"]
	tag.text = str(maxi(0, int(u.get("down", 3))))
	if _font != null:
		tag.font = _font
	var health: Node3D = entry["health"]
	health.visible = int(u.get("hp", 1)) > 0

func _apply_theme(map: Dictionary, index: int) -> void:
	var theme: String = str(map.get("theme", "harbor"))
	var colors: Array[Color] = [Color("779bc5"), Color("ffd49a"), Color("9fbbb8"), Color("c4d7eb"), Color("f4d7b3")]
	var backgrounds: Array[Color] = [Color("152938"), Color("3e4140"), Color("233c40"), Color("344555"), Color("242433")]
	var idx: int = clampi(index, 0, 4)
	_sun.light_color = colors[idx]
	_sun.light_energy = 0.95 if idx == 0 else 1.6
	_sun.rotation_degrees = Vector3(-40.0 - idx * 4.0, -32.0 + idx * 17.0, 0)
	_environment.background_color = backgrounds[idx]
	_environment.ambient_light_color = colors[idx].lerp(Color.WHITE, 0.3)
	_environment.ambient_light_energy = 0.54 if idx == 0 else 0.68
	_environment.volumetric_fog_density = 0.014 if idx == 2 else 0.008
	_environment.volumetric_fog_albedo = colors[idx]
	_environment.fog_light_color = backgrounds[idx].lightened(0.2)
	var gradient: Gradient = Gradient.new()
	gradient.set_color(0, Color(0.01 + idx * 0.002, 0.014, 0.022, 1))
	gradient.set_color(1, colors[idx].lerp(Color.WHITE, 0.86))
	gradient.add_point(0.4, Color(0.39, 0.40, 0.42, 1))
	var lut: GradientTexture1D = GradientTexture1D.new()
	lut.gradient = gradient
	lut.width = 256
	_environment.adjustment_color_correction = lut
	_water_material.set_shader_parameter("deep_color", Color("152e43") if idx == 0 else Color("225b65"))
	_water_material.set_shader_parameter("crest_color", Color("759ba7") if idx == 0 else Color("8cb8ae"))
	_decor_root.set_meta("theme", theme)

func _obstacle(tile: Dictionary, pos: Vector3, seed_id: int) -> void:
	var kind: String = str(tile.get("type", "stone"))
	var model: String = "tree" if kind == "forest" or kind == "grass" else "pillar"
	if kind == "snow":
		model = "pine"
	elif kind == "wood" or kind == "roof":
		model = "crate"
	var prop: Node3D = _prop(model, pos, 0.45 if model == "tree" or model == "pine" else 0.55)
	prop.rotation.y = float(seed_id % 4) * PI * 0.5

func _build_border(w: int, d: int, theme: String, index: int) -> void:
	var stone: StandardMaterial3D = _material("foundation", Color("263745"))
	var plinth: MeshInstance3D = _box(_decor_root, Vector3(w + 1.0, 0.45, d + 1.0), stone)
	plinth.position = Vector3((w - 1) * 0.5, -0.84, (d - 1) * 0.5)
	var trim: MeshInstance3D = _box(_decor_root, Vector3(w + 1.15, 0.09, d + 1.15), _material("plinth_trim", Color("7b7969")))
	trim.position = plinth.position + Vector3(0, -0.24, 0)
	var ground: MeshInstance3D = _plane(_decor_root, Vector2(180, 180), _material("backdrop_" + str(index), _environment.background_color.lightened(0.025)))
	ground.position = Vector3(w * 0.5, -1.15, d * 0.5)
	for i: int in range(5):
		var x: float = 1.0 + float(i) * float(w - 2) / 4.0
		var prop_name: String = "pine" if index == 3 else "tree"
		if index == 0 or theme.contains("harbor"):
			prop_name = "house" if i % 2 == 0 else "crate"
		elif index == 1:
			prop_name = "pillar"
		elif index == 4:
			prop_name = "pillar" if i % 2 == 0 else "banner"
		_prop(prop_name, Vector3(x, -0.6, -1.35), 0.9 if prop_name == "house" else 0.75)
		if i % 2 == 0:
			_add_torch(Vector3(x, 0.0, -0.65), float(i))
	for j: int in range(3):
		var z: float = 1.5 + float(j) * float(d - 3) * 0.5
		_prop("banner" if j == 1 else "pillar", Vector3(-1.1, -0.55, z), 0.65)
		_add_torch(Vector3(-0.65, -0.1, z), float(j + 5))
	if index == 0:
		_prop("boat", Vector3(w + 0.8, -0.3, d * 0.6), 0.85)
		for i: int in range(4):
			_prop("crate", Vector3(w + 0.1, -0.55, i * 1.3), 0.45)
	if index == 3:
		for i: int in range(w + 1):
			var wall: MeshInstance3D = _box(_decor_root, Vector3(0.9, 1.15 + (i % 2) * 0.25, 0.5), _material("wall", Color("7a8a98")))
			wall.position = Vector3(i - 0.5, 0.0, -1.05)
		_prop("gate", Vector3(w * 0.5, 0.0, -1.7), 1.1)
	for i: int in range(2):
		var beam: SpotLight3D = SpotLight3D.new()
		beam.position = Vector3(float(w) * (0.25 + i * 0.5), 9.0, -2.0)
		beam.rotation_degrees = Vector3(-56, -20 + i * 35, 0)
		beam.light_color = Color("b7d5ec") if index == 0 else Color("ffe5b7")
		beam.light_energy = 2.0
		beam.spot_range = 22.0
		beam.spot_angle = 13.0
		beam.light_volumetric_fog_energy = 6.0
		_decor_root.add_child(beam)

func _prop(kind: String, pos: Vector3, size: float) -> Node3D:
	var holder: Node3D = Node3D.new()
	holder.position = pos
	holder.scale = Vector3.ONE * size
	_decor_root.add_child(holder)
	var slot: Dictionary = {"node": holder, "kind": kind, "loaded": false}
	_prop_slots.append(slot)
	var model: PackedScene = _model(kind)
	if model != null:
		holder.add_child(_instantiate_model(model))
		slot["loaded"] = true
	else:
		_prop_fallback(holder, kind)
	return holder

func _prop_fallback(parent: Node3D, kind: String) -> void:
	var wood: StandardMaterial3D = _material("prop_wood", Color("69513c"))
	var stone: StandardMaterial3D = _material("prop_stone", Color("8c9690"))
	if kind == "tree" or kind == "pine":
		var trunk: MeshInstance3D = _box(parent, Vector3(0.17, 1.0, 0.17), wood)
		trunk.position.y = 0.5
		for i: int in range(3):
			var mesh: CylinderMesh = CylinderMesh.new()
			mesh.top_radius = 0.04
			mesh.bottom_radius = 0.68 - float(i) * 0.12
			mesh.height = 0.85
			mesh.radial_segments = 7
			var leaves: MeshInstance3D = MeshInstance3D.new()
			leaves.mesh = mesh
			leaves.material_override = _material("leaves_" + str(i), Color("3f5f55").lightened(i * 0.055))
			leaves.position.y = 0.9 + i * 0.45
			parent.add_child(leaves)
	elif kind == "house" or kind == "gate":
		var house: MeshInstance3D = _box(parent, Vector3(1.5, 1.5, 1.25), _material("plaster", Color("c2b296")))
		house.position.y = 0.75
		var roof: MeshInstance3D = _box(parent, Vector3(1.8, 0.16, 1.55), _material("roof_fallback", Color("4e6271")))
		roof.position.y = 1.65
		roof.rotation.z = -0.12
		var door: MeshInstance3D = _box(parent, Vector3(0.44, 0.9, 0.04), wood)
		door.position = Vector3(0, 0.45, 0.65)
	elif kind == "banner":
		var pole: MeshInstance3D = _box(parent, Vector3(0.06, 2.0, 0.06), wood)
		pole.position.y = 1.0
		var flag: MeshInstance3D = _box(parent, Vector3(0.65, 0.85, 0.03), _material("banner_cloth", Color("a55d4d")))
		flag.position = Vector3(0.3, 1.45, 0)
	elif kind == "boat":
		var hull: MeshInstance3D = _box(parent, Vector3(1, 0.42, 2.6), wood)
		hull.position.y = 0.15
		var mast: MeshInstance3D = _box(parent, Vector3(0.07, 2.0, 0.07), wood)
		mast.position.y = 1.1
		var sail: MeshInstance3D = _box(parent, Vector3(0.9, 1.3, 0.025), _material("sail", Color("d8ccac")))
		sail.position = Vector3(0.45, 1.4, 0)
	elif kind == "pillar":
		var pillar: MeshInstance3D = _box(parent, Vector3(0.38, 1.7, 0.38), stone)
		pillar.position.y = 0.85
		var cap: MeshInstance3D = _box(parent, Vector3(0.62, 0.16, 0.62), stone)
		cap.position.y = 1.75
	else:
		var crate: MeshInstance3D = _box(parent, Vector3(0.7, 0.65, 0.7), wood)
		crate.position.y = 0.325

func _add_torch(pos: Vector3, phase: float) -> void:
	_prop("torch", pos, 0.65)
	var flame: MeshInstance3D = _sphere(_decor_root, 0.085, _material("flame", Color(1.0, 0.48, 0.13), true, 4.0))
	flame.position = pos + Vector3.UP * 0.9
	var light: OmniLight3D = OmniLight3D.new()
	light.position = flame.position + Vector3.UP * 0.12
	light.light_color = Color("ffae61")
	light.light_energy = 1.4
	light.omni_range = 3.8
	light.omni_attenuation = 1.5
	light.light_volumetric_fog_energy = 2.0
	_decor_root.add_child(light)
	_torches.append({"light": light, "phase": phase})

func _build_weather(map: Dictionary, w: int, d: int) -> void:
	var weather: String = str(map.get("weather", "clear"))
	var theme: String = str(map.get("theme", ""))
	var particle: CPUParticles3D = CPUParticles3D.new()
	particle.name = "Weather_" + weather
	particle.amount = 120 if weather == "rain" else 64
	particle.lifetime = 4.0
	particle.preprocess = 3.0
	particle.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	particle.emission_box_extents = Vector3(w * 0.55, 1.0, d * 0.55)
	particle.position = Vector3(w * 0.5, 6.0, d * 0.5)
	particle.direction = Vector3(0.15, -1, 0.08)
	particle.spread = 12.0
	particle.gravity = Vector3(0, -0.15, 0)
	particle.initial_velocity_min = 0.4
	particle.initial_velocity_max = 0.9
	particle.scale_amount_min = 0.7
	particle.scale_amount_max = 1.3
	var mesh: QuadMesh = QuadMesh.new()
	mesh.size = Vector2(0.035, 0.035)
	var color: Color = Color(0.93, 0.88, 0.69, 0.55)
	if weather == "rain":
		mesh.size = Vector2(0.012, 0.24)
		particle.initial_velocity_min = 4.0
		particle.initial_velocity_max = 6.0
		color = Color(0.68, 0.83, 0.9, 0.42)
	elif weather == "snow":
		mesh.size = Vector2(0.045, 0.045)
		particle.spread = 35.0
		color = Color(0.9, 0.96, 1, 0.8)
	elif theme.contains("forest") or theme.contains("canyon"):
		mesh.size = Vector2(0.06, 0.03)
		color = Color(0.76, 0.58, 0.28, 0.75)
	else:
		particle.position.y = 2.0
		particle.emission_box_extents.y = 1.5
		particle.direction = Vector3.UP
		particle.gravity = Vector3.ZERO
		particle.initial_velocity_min = 0.04
		particle.initial_velocity_max = 0.12
	var mat: StandardMaterial3D = _material("weather_" + weather + theme, color, true, 0.4)
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mesh.material = mat
	particle.mesh = mesh
	_decor_root.add_child(particle)
	_particles.append(particle)
	particle.emitting = bool(_settings.get("particles", true))

func _sync_objectives() -> void:
	var signature: String = JSON.stringify([_battle.get("cards", []), _battle.get("chest", {}), _battle.get("flags", {}).get("chest", false), _battle.get("flags", {}).get("chest_open", false), _battle.get("level_index", 0), _battle.get("goal", {})])
	if signature == _objective_key:
		return
	_objective_key = signature
	_clear(_objective_root)
	_floating_cards.clear()
	var map: Dictionary = _battle.get("map", {})
	var cards: Array = _battle.get("cards", [])
	for raw: Variant in cards:
		if raw is Dictionary:
			var card: Dictionary = raw
			var x: int = int(card.get("x", -1))
			var z: int = int(card.get("z", -1))
			if _inside(x, z):
				var color: Color = ELEMENT_COLORS.get("light", Color("ffe2a1"))
				var type: String = str(card.get("type", "power"))
				if type == "magic":
					color = ELEMENT_COLORS["water"]
				elif type == "speed":
					color = ELEMENT_COLORS["wind"]
				var diamond: MeshInstance3D = _diamond(_objective_root, color)
				diamond.position = Vector3(x, _height(x, z) + 0.6, z)
				_floating_cards.append({"node": diamond, "height": diamond.position.y})
	var chest: Dictionary = _battle.get("chest", {})
	var chest_open: bool = bool(_battle.get("flags", {}).get("chest_open", false)) or bool(_battle.get("flags", {}).get("chest", false))
	if not chest_open and not chest.is_empty():
		_add_objective_model("chest", int(chest.get("x", -1)), int(chest.get("z", -1)), Color("e4b866"))
	var goal: Dictionary = _battle.get("goal", {})
	var gate: Dictionary = goal.get("gate", {}) if goal.get("gate", {}) is Dictionary else {}
	if not gate.is_empty():
		_add_objective_model("gate", int(gate.get("x", 12)), int(gate.get("z", 7)), Color("f3c86e"))
	elif int(_battle.get("level_index", 0)) == 3:
		_add_objective_model("gate", 12, 7, Color("f3c86e"))
	elif int(_battle.get("level_index", 0)) == 2:
		var width: int = int(map.get("width", 1))
		var depth: int = int(map.get("height", 1))
		_add_objective_model("exit", width / 2, depth - 2, Color("99e6c0"))

func _add_objective_model(kind: String, x: int, z: int, color: Color) -> void:
	if not _inside(x, z):
		return
	var holder: Node3D = Node3D.new()
	holder.position = Vector3(x, _height(x, z), z)
	_objective_root.add_child(holder)
	var model: PackedScene = _model(kind)
	if model != null:
		holder.add_child(_instantiate_model(model))
	else:
		if kind == "chest":
			var box: MeshInstance3D = _box(holder, Vector3(0.55, 0.35, 0.42), _material("chest_marker", color))
			box.position.y = 0.18
			var lid: MeshInstance3D = _box(holder, Vector3(0.59, 0.08, 0.46), _material("chest_lid", color.lightened(0.18)))
			lid.position.y = 0.4
		else:
			var ring: MeshInstance3D = _ring(holder, 0.38, color, 0.045)
			ring.position.y = 0.04
			var beam: MeshInstance3D = _box(holder, Vector3(0.04, 1.2, 0.04), _material("goal_beam", color, true, 2.0))
			beam.position.y = 0.6
	var label: Label3D = Label3D.new()
	label.text = "宝箱" if kind == "chest" else ("城门" if kind == "gate" else "出口")
	label.position.y = 1.25
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 26
	label.pixel_size = 0.007
	label.modulate = color
	label.outline_size = 6
	label.outline_modulate = Color("182431")
	if _font != null:
		label.font = _font
	holder.add_child(label)

func _diamond(parent: Node3D, color: Color) -> MeshInstance3D:
	var mesh: PrismMesh = PrismMesh.new()
	mesh.size = Vector3(0.25, 0.5, 0.25)
	mesh.left_to_right = 0.18
	return _mesh(parent, mesh, _material("card_" + color.to_html(), color, true, 1.2))


func _queue_movement(event: Dictionary) -> float:
	var id: String = str(event.get("actor", ""))
	if not _units.has(id):
		return 0.0
	var entry: Dictionary = _units[id]
	var node: Node3D = entry["node"]
	var cursor: Vector3 = node.position
	var path: Array = event.get("path", [])
	var waypoints: Array[Vector3] = []
	var distance: float = 0.0
	for raw: Variant in path:
		if raw is Dictionary:
			var finish: Vector3 = _unit_position(raw)
			waypoints.append(finish)
			distance += cursor.distance_to(finish)
			cursor = finish
	entry["waypoints"] = waypoints
	return distance / WALK_SPEED + WALK_SPEED / WALK_ACCEL + 0.06

func _begin_windup(event: Dictionary, actor: Dictionary, target: Dictionary) -> void:
	if actor.is_empty():
		return
	var from: Vector3 = actor["node"].position
	var to: Vector3 = target["node"].position if not target.is_empty() else from
	var direction := Vector3(to.x - from.x, 0.0, to.z - from.z).normalized()
	if direction.is_zero_approx():
		var forward: Vector2i = Core.DIRS[int(actor["data"].get("facing", 2))]
		direction = Vector3(forward.x, 0.0, forward.y)
	var pose: String = event["pose"]
	actor["action_facing"] = _direction_facing(direction)
	actor["action_direction"] = direction
	actor["windup_start"] = _clock
	actor["windup_end"] = _clock + float(event["duration"])
	actor["weapon_anim_start"] = _clock
	actor["weapon_anim_hit"] = actor["windup_end"]
	actor["lunge"] = 0.20 if pose == "attack" and int(Core.stats(actor["data"]).range) == 1 else 0.06
	actor["state"] = pose
	actor["anim_until"] = actor["windup_end"] + 0.28

func _play_event(event: Dictionary) -> void:
	var kind: String = str(event.get("type", "hit"))
	var actor_id: String = str(event.get("actor", ""))
	var target_id: String = str(event.get("target", actor_id))
	var entry: Dictionary = _units.get(actor_id, {})
	var target: Dictionary = _units.get(target_id, {})
	var color: Color = ELEMENT_COLORS.get(str(event.get("element", "")), Color("ffe2a1"))
	var amount: int = int(event.get("amount", 0))
	if kind == "windup":
		_begin_windup(event, entry, target)
		return
	if not entry.is_empty() and (kind == "attack" or (kind == "cast" and amount == 0)):
		entry["state"] = kind
		entry["anim_until"] = _clock + 0.36
	if target.is_empty():
		return
	var pos: Vector3 = target["node"].position
	if kind == "move":
		if not event.has("path"):
			target.erase("hold_position")
		return
	if kind == "hit":
		_play_impact(event, entry, target)
		if amount == 0:
			color = Color("bec1c6")
		elif bool(event.get("critical", false)):
			color = Color("ffd076")
		if bool(event.get("lethal", false)):
			color = Color("ff9a70")
			_spawn_fragments(pos, _shake_direction)
	if kind == "heal" or kind == "recruit":
		color = Color("a4edba")
	if kind == "down":
		target.erase("awaiting_down")
		color = Color("d4878b")
	var ring: MeshInstance3D = _ring(_fx_root, 0.2, color, 0.04)
	ring.position = pos + Vector3.UP * 0.09
	_effects.append({"node": ring, "age": 0.0, "life": 0.7, "mode": "ring"})
	if kind == "attack" and not entry.is_empty() and Core.stats(entry["data"]).range > 1:
		var start: Vector3 = entry["sprite"].global_position + Vector3.UP * 0.18
		var projectile: MeshInstance3D = _sphere(_fx_root, 0.055, _material("projectile_" + color.to_html(), color, true, 2.0))
		projectile.position = start
		_effects.append({"node": projectile, "age": 0.0, "life": ATTACK_BEAT, "mode": "projectile", "from": start, "to": pos + Vector3.UP * 0.6})
	elif kind == "cast" or kind == "phase":
		for i: int in range(8):
			var orb: MeshInstance3D = _sphere(_fx_root, 0.04, _material("spell_" + color.to_html(), color, true, 2.5))
			orb.position = pos + Vector3(sin(i * TAU / 8.0) * 0.45, 0.1, cos(i * TAU / 8.0) * 0.45)
			_effects.append({"node": orb, "age": 0.0, "life": 0.9, "mode": "rise"})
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
		_spawn_number(text, pos, style, color)

func _spawn_number(text: String, pos: Vector3, style: String, tint: Color) -> void:
	var settings: Array = NUMBER_STYLES.get(style, [40, tint, 0.92, 0.55, 0.9])
	var base: Vector3 = pos + Vector3.UP * 1.5
	var occupied: Dictionary = {}
	for effect: Dictionary in _effects:
		if effect["mode"] != "number":
			continue
		var gap: Vector3 = effect["anchor"] - base
		if absf(gap.dot(camera.basis.x)) < 1.65 and absf(gap.dot(camera.basis.y)) < 0.92:
			occupied[effect["lane"]] = true
	var lane: int = 0
	while occupied.has(lane):
		lane += 1
	var side: float = (1.0 if lane % 2 == 1 else -1.0) * ceilf(lane * 0.5)
	var origin: Vector3 = base + camera.basis.x * side * 0.42 + camera.basis.y * lane * 0.58
	var label := Label3D.new()
	label.text = text
	label.position = origin
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = int(settings[0])
	label.pixel_size = 0.009
	label.modulate = settings[1]
	label.outline_size = 9
	label.outline_modulate = Color("162332")
	if _font != null:
		label.font = _font
	_fx_root.add_child(label)
	_effects.append({"node": label, "age": 0.0, "life": settings[2], "mode": "number", "from": origin, "anchor": base, "lane": lane, "rise": settings[3], "curve": settings[4]})

func _spawn_fragments(pos: Vector3, direction: Vector3) -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.09, 0.065, 0.045)
	var warm: StandardMaterial3D = _material("impact_ember", Color("ffb45e"), true, 0.5)
	var dark: StandardMaterial3D = _material("impact_fragment", Color("cc5745"), true)
	for i: int in range(12):
		var angle: float = TAU * float(i) / 12.0
		var ray := Vector3(cos(angle), 0.0, sin(angle))
		var shard: MeshInstance3D = _mesh(_fx_root, mesh, warm if i % 3 == 0 else dark)
		shard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shard.position = pos + ray * 0.21 + Vector3.UP * (0.64 + 0.07 * (i % 4))
		shard.rotation.z = angle
		var velocity: Vector3 = ray * (1.0 + 0.45 * (i % 3)) + direction + Vector3.UP * (1.1 + 0.28 * (i % 4))
		_effects.append({"node": shard, "age": 0.0, "life": 0.44 + 0.035 * (i % 4), "mode": "fragment", "from": shard.position, "velocity": velocity})

func _play_impact(event: Dictionary, actor: Dictionary, target: Dictionary) -> void:
	var pos: Vector3 = target["node"].position
	var origin: Vector3 = actor["node"].position if not actor.is_empty() else pos
	var direction := Vector3(pos.x - origin.x, 0.0, pos.z - origin.z).normalized()
	var amount: int = int(event.get("amount", 0))
	target["reaction_at"] = _clock
	target["dodging"] = amount == 0
	if amount == 0:
		target["dodge_offset"] = (camera.basis.x if direction.is_zero_approx() else direction.cross(Vector3.UP)) * 0.17
	else:
		var critical: bool = bool(event.get("critical", false))
		var lethal: bool = bool(event.get("lethal", false))
		_hitstop = 0.13 if lethal else (0.09 if critical else 0.04)
		var ratio: float = clampf(float(amount) / maxf(1.0, float(target["max_hp"])), 0.0, 1.0)
		event["damage_ratio"] = ratio
		var emphasis: float = (0.08 if critical else 0.0) + (0.12 if lethal else 0.0)
		_shake = maxf(_shake, minf(0.035 + ratio * 0.28 + emphasis, 0.43))
		_shake_direction = direction * 0.65
		if critical or lethal:
			var sprite: MeshInstance3D = target["sprite"]
			var material: StandardMaterial3D = sprite.material_override
			material.emission_energy_multiplier = 1.65 if critical else 1.0
			_impact_flashes[material] = _camera_clock + 0.045
		if not _cinematic_active and (lethal or bool(target["data"].get("boss", false))):
			_action_camera_focus = pos + Vector3.UP * 0.45
			_action_camera_strength = 0.88 if lethal else 0.66
			_action_camera_until = _camera_clock + (0.36 if lethal else 0.27)
		target["state"] = "hit"
		target["anim_until"] = _clock + 0.32
		_set_actor_frame(target, "hit", roundi(float(target["facing_angle"]) / (PI * 0.5)), 0)
	_apply_actor_pose(target)

func _process_effects(dt: float) -> void:
	for i: int in range(_effects.size() - 1, -1, -1):
		var entry: Dictionary = _effects[i]
		var node: Node3D = entry["node"]
		var age: float = float(entry["age"]) + dt * _speed
		entry["age"] = age
		var life: float = float(entry["life"])
		if age >= life:
			_retire(node)
			_effects.remove_at(i)
			continue
		var fraction: float = age / life
		match str(entry["mode"]):
			"ring":
				node.scale = Vector3.ONE * (1.0 + fraction * 3.2)
				var mesh: GeometryInstance3D = node as GeometryInstance3D
				mesh.transparency = fraction
			"rise":
				node.position.y += dt * _speed * 0.65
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

func _update_hover() -> void:
	var cell: Vector2i = pick_tile(get_viewport().get_mouse_position())
	if cell != _hover_cell:
		_hover_cell = cell
		tile_hovered.emit(cell.x, cell.y)
	_hover.visible = cell.x >= 0
	if _hover.visible:
		_hover.position = Vector3(cell.x, _height(cell.x, cell.y) + 0.035, cell.y)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mouse: InputEventMouseButton = event as InputEventMouseButton
		if mouse.button_index == MOUSE_BUTTON_LEFT and mouse.pressed and visible:
			var cell: Vector2i = pick_tile(mouse.position)
			if cell.x >= 0:
				tile_clicked.emit(cell.x, cell.y)
				get_viewport().set_input_as_handled()

func pick_tile(screen_position: Vector2) -> Vector2i:
	if camera == null or _battle.is_empty():
		return Vector2i(-1, -1)
	var origin: Vector3 = camera.project_ray_origin(screen_position)
	var direction: Vector3 = camera.project_ray_normal(screen_position)
	if absf(direction.y) < 0.0001:
		return Vector2i(-1, -1)
	var map: Dictionary = _battle.get("map", {})
	var tiles: Array = map.get("tiles", [])
	var w: int = int(map.get("width", 1))
	var best_distance: float = INF
	var best: Vector2i = Vector2i(-1, -1)
	for i: int in range(tiles.size()):
		var tile: Dictionary = tiles[i]
		var y: float = float(tile.get("h", 0)) * HEIGHT_STEP
		var distance: float = (y - origin.y) / direction.y
		if distance < 0 or distance >= best_distance:
			continue
		var point: Vector3 = origin + direction * distance
		var x: int = int(tile.get("x", i % w))
		var z: int = int(tile.get("z", i / w))
		if absf(point.x - x) <= 0.5 and absf(point.z - z) <= 0.5:
			best_distance = distance
			best = Vector2i(x, z)
	return best

func _inside(x: int, z: int) -> bool:
	var map: Dictionary = _battle.get("map", {})
	return x >= 0 and z >= 0 and x < int(map.get("width", 0)) and z < int(map.get("height", 0))

func _height(x: int, z: int) -> float:
	if not _inside(x, z):
		return 0.0
	var map: Dictionary = _battle.get("map", {})
	var tiles: Array = map.get("tiles", [])
	var idx: int = x + z * int(map.get("width", 1))
	if idx >= tiles.size():
		return 0.0
	var tile: Dictionary = tiles[idx]
	return float(tile.get("h", 0)) * HEIGHT_STEP

func _unit_position(u: Dictionary) -> Vector3:
	var x: int = int(u.get("x", 0))
	var z: int = int(u.get("z", 0))
	return Vector3(x, _height(x, z) + 0.018, z)

func _direction_facing(direction: Vector3) -> int:
	if absf(direction.x) > absf(direction.z):
		return 1 if direction.x > 0 else 3
	return 2 if direction.z > 0 else 0

func _reload_resources() -> void:
	if _font == null and ResourceLoader.exists("res://assets/fonts/grey-crown.otf"):
		_font = load("res://assets/fonts/grey-crown.otf") as Font
	for kind: Variant in TERRAIN_COLORS:
		var material_key: String = "terrain_" + str(kind)
		if _materials.has(material_key):
			var mat: StandardMaterial3D = _materials[material_key]
			if mat.albedo_texture == null:
				mat.albedo_texture = _texture("res://assets/tiles/" + str(kind) + ".png")
	for slot: Dictionary in _prop_slots:
		if bool(slot["loaded"]):
			continue
		var model: PackedScene = _model(str(slot["kind"]))
		if model != null:
			var holder: Node3D = slot["node"]
			_clear(holder)
			holder.add_child(_instantiate_model(model))
			slot["loaded"] = true

func _texture(path: String) -> Texture2D:
	if _textures.has(path):
		return _textures[path] as Texture2D
	if not ResourceLoader.exists(path):
		return null
	var tex: Texture2D = load(path) as Texture2D
	if tex != null:
		_textures[path] = tex
	return tex

func _model(kind: String) -> PackedScene:
	if _models.has(kind):
		return _models[kind] as PackedScene
	var path: String = "res://assets/models/" + kind + ".glb"
	if not ResourceLoader.exists(path):
		return null
	var scene: PackedScene = load(path) as PackedScene
	if scene != null:
		_models[kind] = scene
	return scene

func _instantiate_model(scene: PackedScene) -> Node:
	return scene.instantiate()

func _terrain_material(kind: String) -> StandardMaterial3D:
	var color: Color = TERRAIN_COLORS.get(kind, Color.WHITE)
	var mat: StandardMaterial3D = _material("terrain_" + kind, color)
	var tex: Texture2D = _texture("res://assets/tiles/" + kind + ".png")
	if tex != null:
		mat.albedo_texture = tex
		mat.albedo_color = Color.WHITE
	return mat

func _material(key: String, color: Color, unshaded: bool = false, glow: float = 0.0) -> StandardMaterial3D:
	if _materials.has(key):
		return _materials[key] as StandardMaterial3D
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.88
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	if color.a < 1.0:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if unshaded:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if glow > 0.0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = glow
	_materials[key] = mat
	return mat

func _box(parent: Node3D, size: Vector3, mat: Material) -> MeshInstance3D:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	return _mesh(parent, mesh, mat)

func _plane(parent: Node3D, size: Vector2, mat: Material) -> MeshInstance3D:
	var mesh: PlaneMesh = PlaneMesh.new()
	mesh.size = size
	var node: MeshInstance3D = _mesh(parent, mesh, mat)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

func _quad(parent: Node3D, size: Vector2, mat: Material) -> MeshInstance3D:
	var mesh: QuadMesh = QuadMesh.new()
	mesh.size = size
	var node: MeshInstance3D = _mesh(parent, mesh, mat)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

func _sphere(parent: Node3D, radius: float, mat: Material) -> MeshInstance3D:
	var mesh: SphereMesh = SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 8
	mesh.rings = 4
	return _mesh(parent, mesh, mat)

func _ring(parent: Node3D, radius: float, color: Color, thickness: float) -> MeshInstance3D:
	var mesh: TorusMesh = TorusMesh.new()
	mesh.inner_radius = radius - thickness
	mesh.outer_radius = radius + thickness
	mesh.rings = 24
	mesh.ring_segments = 6
	var node: MeshInstance3D = _mesh(parent, mesh, _material("ring_" + color.to_html(), color, true))
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

func _mesh(parent: Node3D, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var node: MeshInstance3D = MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	parent.add_child(node)
	return node

func _clear(node: Node) -> void:
	for child: Node in node.get_children():
		_retire(child)

func _retire(node: Node) -> void:
	if node is Node3D:
		(node as Node3D).hide()
	var parent: Node = node.get_parent()
	if parent != null:
		parent.remove_child(node)
	_retired_nodes.append(node)
	_dispose_after_render(node)

func _dispose_after_render(node: Node) -> void:
	for frame: int in range(3):
		await get_tree().process_frame
	if is_instance_valid(node) and _retired_nodes.has(node):
		_retired_nodes.erase(node)
		node.queue_free()

func shutdown() -> void:
	if _shutting_down:
		return
	_shutting_down = true
	set_process(false)
	set_process_unhandled_input(false)
	for node: Node in _retired_nodes:
		if is_instance_valid(node):
			node.free()
	_retired_nodes.clear()

func _exit_tree() -> void:
	shutdown()
