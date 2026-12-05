class_name BattleView
extends Node3D

signal tile_clicked(x: int, z: int)
signal tile_hovered(x: int, z: int)
signal event_played(event: Dictionary)

const MapBuilder = preload("res://game/view/map_builder.gd")
const UnitRig = preload("res://game/view/unit_rig.gd")
const CombatFx = preload("res://game/view/combat_fx.gd")
const CameraRig = preload("res://game/view/camera_rig.gd")

const HEIGHT_STEP: float = MapBuilder.HEIGHT_STEP
const FLOOR_BOTTOM: float = MapBuilder.FLOOR_BOTTOM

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
var _occluders: Array[Dictionary] = []
var _follow_actor_id: String = ""
var _follow_target_id: String = ""
var _follow_until: float = 0.0

var map_builder: MapBuilder
var unit_rig: UnitRig
var combat_fx: CombatFx
var camera_rig: CameraRig

func _ready() -> void:
	_ensure_ready()

func _ensure_ready() -> void:
	if _ready_done:
		return
	_ready_done = true
	map_builder = MapBuilder.new(self)
	unit_rig = UnitRig.new(self)
	combat_fx = CombatFx.new(self)
	camera_rig = CameraRig.new(self)

	_terrain_root = _root("Terrain")
	_decor_root = _root("Diorama")
	_unit_root = _root("Units")
	_mark_root = _root("TacticalOverlays")
	_objective_root = _root("Objectives")
	_story_root = _root("StoryProps")
	_fx_root = _root("Effects")
	_trajectory_root = _root("Trajectory")
	map_builder.setup_environment()
	camera_rig.setup_camera_and_markers()
	map_builder.reload_resources()
	apply_settings(_settings)
	camera_rig.update_camera(1.0)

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
	_occluders.clear()
	_follow_actor_id = ""
	_follow_target_id = ""
	_follow_until = 0.0
	_cinematic_active = false
	_last_speaker = ""
	_cinematic_until = 0.0
	_selected_id = ""
	_selection.visible = false
	_hover.visible = false
	_hover_cell = Vector2i(-1, -1)
	map_builder.reload_resources()
	map_builder.build_map(b)
	sync(b)
	camera_rig.update_camera(1.0)

func sync(b: Dictionary) -> void:
	_ensure_ready()
	_battle = b
	map_builder.reload_resources()
	map_builder.sync_objectives()
	_cinematic_active = false
	_cinematic_until = 0.0
	unit_rig.sync_units(b)

func highlight(cells: Dictionary, action: bool = false) -> void:
	_ensure_ready()
	camera_rig.highlight(cells, action)

func preview_move(unit: Dictionary, steps: Array) -> void:
	camera_rig.preview_move(unit, steps)

func select_unit(u: Dictionary) -> void:
	_ensure_ready()
	camera_rig.select_unit(u)

func preview_facing(facing: int) -> void:
	_facing_preview = facing

func trajectory(a: Dictionary, t: Dictionary, valid: bool) -> void:
	_ensure_ready()
	camera_rig.trajectory(a, t, valid)

func effect(events: Array) -> float:
	_ensure_ready()
	return combat_fx.effect(events)

func action_time_left() -> float:
	return maxf(0.0, _action_until - _clock) / _speed + _hitstop

func is_following_action() -> bool:
	return not _cinematic_active and not _follow_actor_id.is_empty() and (_clock < _follow_until or not _pending_events.is_empty())

func rotate_camera(dir: int) -> void:
	camera_rig.rotate_camera(dir)

func zoom_camera(delta: float) -> void:
	camera_rig.zoom_camera(delta)

func focus_tile(x: int, z: int) -> void:
	camera_rig.focus_tile(x, z)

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
	combat_fx.begin_story_scene(scene_id)

func cinematic(char_id: String, emotion: String, index: int, stage_movement: bool = true) -> void:
	_ensure_ready()
	combat_fx.cinematic(char_id, emotion, index, stage_movement)

func end_cinematic() -> void:
	combat_fx.end_cinematic()

func _process(delta: float) -> void:
	if not _ready_done:
		return
	camera_rig.update_camera(minf(delta, 0.1))
	for material: StandardMaterial3D in _impact_flashes.keys():
		if _camera_clock >= float(_impact_flashes[material]):
			material.emission_energy_multiplier = 0.0
			_impact_flashes.erase(material)
	if not _battle.is_empty():
		camera_rig.update_hover()
		camera_rig.update_occlusion(minf(delta, 0.1))
	var stopped: float = minf(delta, _hitstop)
	_hitstop -= stopped
	var dt: float = minf(delta - stopped, 0.1)
	if dt <= 0.0:
		return
	combat_fx.play_due_events()
	if _hitstop > 0.0:
		return
	if not _pending_events.is_empty():
		dt = minf(dt, (float(_pending_events[0]["at"]) - _clock) / _speed)
	_clock += dt * _speed
	_water_material.set_shader_parameter("water_time", _clock)
	unit_rig.process_units(dt)
	combat_fx.process_effects(dt)
	map_builder.tick_ambient(_clock)
	_selection.rotation.y = _clock * 0.35
	_selection.scale = Vector3.ONE * (1.0 + sin(_clock * 3.0) * 0.035)
	combat_fx.play_due_events()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mouse: InputEventMouseButton = event as InputEventMouseButton
		if mouse.button_index == MOUSE_BUTTON_LEFT and mouse.pressed and visible:
			var cell: Vector2i = pick_tile(mouse.position)
			if cell.x >= 0:
				tile_clicked.emit(cell.x, cell.y)
				get_viewport().set_input_as_handled()

func pick_tile(screen_position: Vector2) -> Vector2i:
	return camera_rig.pick_tile(screen_position)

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
