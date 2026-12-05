extends RefCounted

## 战场地图构建、光照后处理环境、边界装饰、天气粒子与目标物渲染。

const HEIGHT_STEP: float = 0.38
const FLOOR_BOTTOM: float = -0.6
const TERRAIN_COLORS: Dictionary = {
	"grass": Color("65745a"), "road": Color("ad9473"), "stone": Color("849092"),
	"forest": Color("40594c"), "shallow": Color("3d8285"), "deep": Color("204454"),
	"swamp": Color("4c6357"), "sand": Color("baa17a"), "snow": Color("d0dedc"),
	"wood": Color("8b6849"), "roof": Color("686478")
}
const ELEMENT_COLORS: Dictionary = {
	"fire": Color("ff874b"), "water": Color("63c9e0"), "wind": Color("9ee1a1"),
	"earth": Color("ddba70"), "light": Color("fff0bd"), "dark": Color("b49cfa")
}

var view: Node3D

func _init(p_view: Node3D = null) -> void:
	view = p_view

func setup_environment() -> void:
	view._world = WorldEnvironment.new()
	view._environment = Environment.new()
	view._world.environment = view._environment
	view.add_child(view._world)
	view._environment.background_mode = Environment.BG_COLOR
	view._environment.background_color = Color("172a39")
	view._environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	view._environment.ambient_light_color = Color("b4c6cd")
	view._environment.ambient_light_energy = 0.6
	view._environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	view._environment.glow_enabled = true
	view._environment.glow_intensity = 0.65
	view._environment.glow_bloom = 0.08
	view._environment.glow_hdr_threshold = 1.2
	view._environment.ssao_enabled = true
	view._environment.ssao_radius = 1.2
	view._environment.ssao_intensity = 1.3
	view._environment.ssr_enabled = true
	view._environment.ssr_max_steps = 48
	view._environment.volumetric_fog_enabled = true
	view._environment.volumetric_fog_density = 0.009
	view._environment.volumetric_fog_length = 75.0
	view._environment.volumetric_fog_albedo = Color("adc1cb")
	view._environment.fog_enabled = true
	view._environment.fog_density = 0.0015
	view._environment.fog_light_color = Color("9aadb8")
	view._environment.adjustment_enabled = true
	view._environment.adjustment_contrast = 1.04
	view._environment.adjustment_saturation = 0.94
	view._sun = DirectionalLight3D.new()
	view._sun.name = "KeyLight"
	view._sun.rotation_degrees = Vector3(-48.0, -32.0, 0.0)
	view._sun.light_color = Color("ffe2b4")
	view._sun.light_energy = 1.6
	view._sun.shadow_enabled = true
	view._sun.directional_shadow_max_distance = 65.0
	view._sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	view._sun.light_volumetric_fog_energy = 1.4
	view.add_child(view._sun)
	view._water_material = ShaderMaterial.new()
	var water_shader: Shader = load("res://shaders/water.gdshader") as Shader
	view._water_material.shader = water_shader
	water_shader.get_shader_uniform_list()
	view._post_layer = CanvasLayer.new()
	view._post_layer.layer = 1
	view.add_child(view._post_layer)
	view._post_rect = ColorRect.new()
	view._post_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view._post_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view._post_material = ShaderMaterial.new()
	var post_shader: Shader = load("res://shaders/tilt_shift.gdshader") as Shader
	view._post_material.shader = post_shader
	post_shader.get_shader_uniform_list()
	view._post_rect.material = view._post_material
	view._post_layer.add_child(view._post_rect)

func build_map(b: Dictionary) -> void:
	var map: Dictionary = b.get("map", {})
	var w: int = int(map.get("width", 12))
	var d: int = int(map.get("height", 12))
	var tiles: Array = map.get("tiles", [])
	apply_theme(map, int(b.get("level_index", 0)))
	for i: int in range(tiles.size()):
		var tile: Dictionary = tiles[i]
		var x: int = int(tile.get("x", i % w))
		var z: int = int(tile.get("z", i / w))
		var top: float = float(tile.get("h", 0)) * HEIGHT_STEP
		var kind: String = str(tile.get("type", "grass"))
		var color: Color = TERRAIN_COLORS.get(kind, Color("849092"))
		var side: StandardMaterial3D = view._material("side_" + kind, color.darkened(0.32))
		var block: MeshInstance3D = view._box(view._terrain_root, Vector3(0.995, top - FLOOR_BOTTOM, 0.995), side)
		block.position = Vector3(x, (top + FLOOR_BOTTOM) * 0.5, z)
		var top_mat: Material = terrain_material(kind)
		var surface: MeshInstance3D = view._plane(view._terrain_root, Vector2(0.99, 0.99), top_mat)
		surface.position = Vector3(x, top + 0.005, z)
		if kind == "deep" or kind == "shallow":
			surface.material_override = view._water_material
		if bool(tile.get("obstacle", false)):
			obstacle(tile, Vector3(x, top, z), i)
	build_border(w, d, str(map.get("theme", "harbor")), int(b.get("level_index", 0)))
	build_weather(map, w, d)
	view._focus = Vector3((w - 1) * 0.5, 0.6, (d - 1) * 0.5)
	view._focus_target = view._focus
	view._zoom_target = clampf(float(maxi(w, d)) * 1.17, 12.0, 21.0)
	view._zoom = view._zoom_target

func apply_theme(map: Dictionary, index: int) -> void:
	var theme: String = str(map.get("theme", "harbor"))
	var colors: Array[Color] = [Color("779bc5"), Color("ffd49a"), Color("9fbbb8"), Color("c4d7eb"), Color("f4d7b3")]
	var backgrounds: Array[Color] = [Color("152938"), Color("3e4140"), Color("233c40"), Color("344555"), Color("242433")]
	var idx: int = clampi(index, 0, 4)
	view._sun.light_color = colors[idx]
	view._sun.light_energy = 0.95 if idx == 0 else 1.6
	view._sun.rotation_degrees = Vector3(-40.0 - idx * 4.0, -32.0 + idx * 17.0, 0)
	view._environment.background_color = backgrounds[idx]
	view._environment.ambient_light_color = colors[idx].lerp(Color.WHITE, 0.3)
	view._environment.ambient_light_energy = 0.54 if idx == 0 else 0.68
	view._environment.volumetric_fog_density = 0.014 if idx == 2 else 0.008
	view._environment.volumetric_fog_albedo = colors[idx]
	view._environment.fog_light_color = backgrounds[idx].lightened(0.2)
	var gradient: Gradient = Gradient.new()
	gradient.set_color(0, Color(0.01 + idx * 0.002, 0.014, 0.022, 1))
	gradient.set_color(1, colors[idx].lerp(Color.WHITE, 0.86))
	gradient.add_point(0.4, Color(0.39, 0.40, 0.42, 1))
	var lut: GradientTexture1D = GradientTexture1D.new()
	lut.gradient = gradient
	lut.width = 256
	view._environment.adjustment_color_correction = lut
	view._water_material.set_shader_parameter("deep_color", Color("152e43") if idx == 0 else Color("225b65"))
	view._water_material.set_shader_parameter("crest_color", Color("759ba7") if idx == 0 else Color("8cb8ae"))
	view._decor_root.set_meta("theme", theme)

func obstacle(tile: Dictionary, pos: Vector3, seed_id: int) -> void:
	if bool(tile.get("gate_pillar", false)):
		return
	var kind: String = str(tile.get("type", "stone"))
	var model: String = "tree" if kind == "forest" or kind == "grass" else "pillar"
	if kind == "snow":
		model = "pine"
	elif kind == "wood" or kind == "roof":
		model = "crate"
	var p: Node3D = prop(model, pos, 0.45 if model == "tree" or model == "pine" else 0.55)
	p.rotation.y = float(seed_id % 4) * PI * 0.5
	register_occluder(p, pos, 0.72, 2.0, false)

func build_border(w: int, d: int, theme: String, index: int) -> void:
	var stone: StandardMaterial3D = view._material("foundation", Color("263745"))
	var plinth: MeshInstance3D = view._box(view._decor_root, Vector3(w + 1.0, 0.45, d + 1.0), stone)
	plinth.position = Vector3((w - 1) * 0.5, -0.84, (d - 1) * 0.5)
	var trim: MeshInstance3D = view._box(view._decor_root, Vector3(w + 1.15, 0.09, d + 1.15), view._material("plinth_trim", Color("7b7969")))
	trim.position = plinth.position + Vector3(0, -0.24, 0)
	var ground: MeshInstance3D = view._plane(view._decor_root, Vector2(180, 180), view._material("backdrop_" + str(index), view._environment.background_color.lightened(0.025)))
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
		var border_pos := Vector3(x, -0.6, -1.35)
		var border_prop: Node3D = prop(prop_name, border_pos, 0.9 if prop_name == "house" else 0.75)
		if prop_name in ["house", "gate", "pillar", "tree", "pine"]:
			register_occluder(border_prop, border_pos, 1.1 if prop_name == "house" else 0.75, 2.2, false)
		if i % 2 == 0:
			add_torch(Vector3(x, 0.0, -0.65), float(i))
	for j: int in range(3):
		var z: float = 1.5 + float(j) * float(d - 3) * 0.5
		var left_kind: String = "banner" if j == 1 else "pillar"
		var left_pos := Vector3(-1.1, -0.55, z)
		var left_prop: Node3D = prop(left_kind, left_pos, 0.65)
		if left_kind == "pillar":
			register_occluder(left_prop, left_pos, 0.7, 2.0, false)
		add_torch(Vector3(-0.65, -0.1, z), float(j + 5))
	if index == 0:
		prop("boat", Vector3(w + 0.8, -0.3, d * 0.6), 0.85)
		for i: int in range(4):
			prop("crate", Vector3(w + 0.1, -0.55, i * 1.3), 0.45)
	if index == 3:
		for i: int in range(w + 1):
			var wall: MeshInstance3D = view._box(view._decor_root, Vector3(0.9, 1.15 + (i % 2) * 0.25, 0.5), view._material("wall", Color("7a8a98")))
			wall.position = Vector3(i - 0.5, 0.0, -1.05)
			register_occluder(wall, wall.position, 0.55, 1.35, false)
		var bgate_pos := Vector3(w * 0.5, 0.0, -1.7)
		var bgate: Node3D = prop("gate", bgate_pos, 1.1)
		register_occluder(bgate, bgate_pos, 1.65, 2.5, false)
	for i: int in range(2):
		var beam: SpotLight3D = SpotLight3D.new()
		beam.position = Vector3(float(w) * (0.25 + i * 0.5), 9.0, -2.0)
		beam.rotation_degrees = Vector3(-56, -20 + i * 35, 0)
		beam.light_color = Color("b7d5ec") if index == 0 else Color("ffe5b7")
		beam.light_energy = 2.0
		beam.spot_range = 22.0
		beam.spot_angle = 13.0
		beam.light_volumetric_fog_energy = 6.0
		view._decor_root.add_child(beam)

func prop(kind: String, pos: Vector3, size: float) -> Node3D:
	var holder: Node3D = Node3D.new()
	holder.position = pos
	holder.scale = Vector3.ONE * size
	view._decor_root.add_child(holder)
	var slot: Dictionary = {"node": holder, "kind": kind, "loaded": false}
	view._prop_slots.append(slot)
	var model: PackedScene = view._model(kind)
	if model != null:
		holder.add_child(view._instantiate_model(model))
		slot["loaded"] = true
	else:
		prop_fallback(holder, kind)
	return holder

func prop_fallback(parent: Node3D, kind: String) -> void:
	var wood: StandardMaterial3D = view._material("prop_wood", Color("69513c"))
	var stone: StandardMaterial3D = view._material("prop_stone", Color("8c9690"))
	if kind == "tree" or kind == "pine":
		var trunk: MeshInstance3D = view._box(parent, Vector3(0.17, 1.0, 0.17), wood)
		trunk.position.y = 0.5
		for i: int in range(3):
			var mesh: CylinderMesh = CylinderMesh.new()
			mesh.top_radius = 0.04
			mesh.bottom_radius = 0.68 - float(i) * 0.12
			mesh.height = 0.85
			mesh.radial_segments = 7
			var leaves: MeshInstance3D = MeshInstance3D.new()
			leaves.mesh = mesh
			leaves.material_override = view._material("leaves_" + str(i), Color("3f5f55").lightened(i * 0.055))
			leaves.position.y = 0.9 + i * 0.45
			parent.add_child(leaves)
	elif kind == "house" or kind == "gate":
		var house: MeshInstance3D = view._box(parent, Vector3(1.5, 1.5, 1.25), view._material("plaster", Color("c2b296")))
		house.position.y = 0.75
		var roof: MeshInstance3D = view._box(parent, Vector3(1.8, 0.16, 1.55), view._material("roof_fallback", Color("4e6271")))
		roof.position.y = 1.65
		roof.rotation.z = -0.12
		var door: MeshInstance3D = view._box(parent, Vector3(0.44, 0.9, 0.04), wood)
		door.position = Vector3(0, 0.45, 0.65)
	elif kind == "banner":
		var pole: MeshInstance3D = view._box(parent, Vector3(0.06, 2.0, 0.06), wood)
		pole.position.y = 1.0
		var flag: MeshInstance3D = view._box(parent, Vector3(0.65, 0.85, 0.03), view._material("banner_cloth", Color("a55d4d")))
		flag.position = Vector3(0.3, 1.45, 0)
	elif kind == "boat":
		var hull: MeshInstance3D = view._box(parent, Vector3(1, 0.42, 2.6), wood)
		hull.position.y = 0.15
		var mast: MeshInstance3D = view._box(parent, Vector3(0.07, 2.0, 0.07), wood)
		mast.position.y = 1.1
		var sail: MeshInstance3D = view._box(parent, Vector3(0.9, 1.3, 0.025), view._material("sail", Color("d8ccac")))
		sail.position = Vector3(0.45, 1.4, 0)
	elif kind == "pillar":
		var pillar: MeshInstance3D = view._box(parent, Vector3(0.38, 1.7, 0.38), stone)
		pillar.position.y = 0.85
		var cap: MeshInstance3D = view._box(parent, Vector3(0.62, 0.16, 0.62), stone)
		cap.position.y = 1.75
	else:
		var crate: MeshInstance3D = view._box(parent, Vector3(0.7, 0.65, 0.7), wood)
		crate.position.y = 0.325

func add_torch(pos: Vector3, phase: float) -> void:
	prop("torch", pos, 0.65)
	var flame: MeshInstance3D = view._sphere(view._decor_root, 0.085, view._material("flame", Color(1.0, 0.48, 0.13), true, 4.0))
	flame.position = pos + Vector3.UP * 0.9
	var light: OmniLight3D = OmniLight3D.new()
	light.position = flame.position + Vector3.UP * 0.12
	light.light_color = Color("ffae61")
	light.light_energy = 1.4
	light.omni_range = 3.8
	light.omni_attenuation = 1.5
	light.light_volumetric_fog_energy = 2.0
	view._decor_root.add_child(light)
	view._torches.append({"light": light, "phase": phase})

func build_weather(map: Dictionary, w: int, d: int) -> void:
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
	var mat: StandardMaterial3D = view._material("weather_" + weather + theme, color, true, 0.4)
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mesh.material = mat
	particle.mesh = mesh
	view._decor_root.add_child(particle)
	view._particles.append(particle)
	particle.emitting = bool(view._settings.get("particles", true))

func sync_objectives() -> void:
	var signature: String = JSON.stringify([view._battle.get("cards", []), view._battle.get("chest", {}), view._battle.get("flags", {}).get("chest", false), view._battle.get("flags", {}).get("chest_open", false), view._battle.get("level_index", 0), view._battle.get("goal", {})])
	if signature == view._objective_key:
		return
	view._objective_key = signature
	view._clear(view._objective_root)
	var kept_occluders: Array[Dictionary] = []
	for occ: Dictionary in view._occluders:
		if not bool(occ.get("is_objective", false)):
			kept_occluders.append(occ)
	view._occluders = kept_occluders
	view._floating_cards.clear()
	var map: Dictionary = view._battle.get("map", {})
	var cards: Array = view._battle.get("cards", [])
	for raw: Variant in cards:
		if raw is Dictionary:
			var card: Dictionary = raw
			var x: int = int(card.get("x", -1))
			var z: int = int(card.get("z", -1))
			if view._inside(x, z):
				var color: Color = ELEMENT_COLORS.get("light", Color("ffe2a1"))
				var type: String = str(card.get("type", "power"))
				if type == "magic":
					color = ELEMENT_COLORS["water"]
				elif type == "speed":
					color = ELEMENT_COLORS["wind"]
				var d_node: MeshInstance3D = diamond(view._objective_root, color)
				d_node.position = Vector3(x, view._height(x, z) + 0.6, z)
				view._floating_cards.append({"node": d_node, "height": d_node.position.y})
	var chest: Dictionary = view._battle.get("chest", {})
	var chest_open: bool = bool(view._battle.get("flags", {}).get("chest_open", false)) or bool(view._battle.get("flags", {}).get("chest", false))
	if not chest_open and not chest.is_empty():
		add_objective_model("chest", int(chest.get("x", -1)), int(chest.get("z", -1)), Color("e4b866"))
	var goal: Dictionary = view._battle.get("goal", {})
	var gate: Dictionary = goal.get("gate", {}) if goal.get("gate", {}) is Dictionary else {}
	if not gate.is_empty():
		add_objective_model("gate", int(gate.get("x", 12)), int(gate.get("z", 7)), Color("f3c86e"))
	elif int(view._battle.get("level_index", 0)) == 3:
		add_objective_model("gate", 12, 7, Color("f3c86e"))
	elif int(view._battle.get("level_index", 0)) == 2:
		var width: int = int(map.get("width", 1))
		var depth: int = int(map.get("height", 1))
		add_objective_model("exit", width / 2, depth - 2, Color("99e6c0"))

func add_objective_model(kind: String, x: int, z: int, color: Color) -> void:
	if not view._inside(x, z):
		return
	var holder: Node3D = Node3D.new()
	holder.position = Vector3(x, view._height(x, z), z)
	view._objective_root.add_child(holder)
	var model: PackedScene = view._model(kind)
	if model != null:
		holder.add_child(view._instantiate_model(model))
	else:
		if kind == "chest":
			var box: MeshInstance3D = view._box(holder, Vector3(0.55, 0.35, 0.42), view._material("chest_marker", color))
			box.position.y = 0.18
			var lid: MeshInstance3D = view._box(holder, Vector3(0.59, 0.08, 0.46), view._material("chest_lid", color.lightened(0.18)))
			lid.position.y = 0.4
		else:
			var ring: MeshInstance3D = view._ring(holder, 0.38, color, 0.045)
			ring.position.y = 0.04
			var beam: MeshInstance3D = view._box(holder, Vector3(0.04, 1.2, 0.04), view._material("goal_beam", color, true, 2.0))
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
	if view._font != null:
		label.font = view._font
	holder.add_child(label)
	if kind == "gate":
		register_occluder(holder, holder.position, 1.65, 2.5, true)

func diamond(parent: Node3D, color: Color) -> MeshInstance3D:
	var mesh: PrismMesh = PrismMesh.new()
	mesh.size = Vector3(0.25, 0.5, 0.25)
	mesh.left_to_right = 0.18
	return view._mesh(parent, mesh, view._material("card_" + color.to_html(), color, true, 1.2))

func reload_resources() -> void:
	if view._font == null and ResourceLoader.exists("res://assets/fonts/grey-crown.otf"):
		view._font = load("res://assets/fonts/grey-crown.otf") as Font
	for kind: Variant in TERRAIN_COLORS:
		var material_key: String = "terrain_" + str(kind)
		if view._materials.has(material_key):
			var mat: StandardMaterial3D = view._materials[material_key]
			if mat.albedo_texture == null:
				mat.albedo_texture = view._texture("res://assets/tiles/" + str(kind) + ".png")
	for slot: Dictionary in view._prop_slots:
		if bool(slot["loaded"]):
			continue
		var model: PackedScene = view._model(str(slot["kind"]))
		if model != null:
			var holder: Node3D = slot["node"]
			view._clear(holder)
			holder.add_child(view._instantiate_model(model))
			slot["loaded"] = true
			for occ: Dictionary in view._occluders:
				if occ.get("holder") == holder:
					occ["meshes"] = _collect_meshes(holder)
					var alpha: float = float(occ.get("alpha", 0.0))
					for mesh: GeometryInstance3D in occ["meshes"]:
						if is_instance_valid(mesh):
							mesh.transparency = alpha

func _collect_meshes(root: Node) -> Array[GeometryInstance3D]:
	var list: Array[GeometryInstance3D] = []
	if root is GeometryInstance3D:
		list.append(root as GeometryInstance3D)
	for child: Node in root.get_children():
		if child is Label3D:
			continue
		list.append_array(_collect_meshes(child))
	return list

func register_occluder(holder: Node3D, pos: Vector3, radius: float, height: float, is_objective: bool = false) -> void:
	var meshes: Array[GeometryInstance3D] = _collect_meshes(holder)
	if meshes.is_empty():
		return
	view._occluders.append({
		"holder": holder,
		"pos": pos,
		"radius": radius,
		"height": height,
		"alpha": 0.0,
		"meshes": meshes,
		"is_objective": is_objective,
	})

func terrain_material(kind: String) -> StandardMaterial3D:
	var color: Color = TERRAIN_COLORS.get(kind, Color.WHITE)
	var mat: StandardMaterial3D = view._material("terrain_" + kind, color)
	var tex: Texture2D = view._texture("res://assets/tiles/" + kind + ".png")
	if tex != null:
		mat.albedo_texture = tex
		mat.albedo_color = Color.WHITE
	return mat

func tick_ambient(clock: float) -> void:
	for card: Dictionary in view._floating_cards:
		var card_node: Node3D = card["node"]
		card_node.position.y = float(card["height"]) + sin(clock * 2.2) * 0.08
		card_node.rotation.y = clock * 0.6
	for torch: Dictionary in view._torches:
		var light: OmniLight3D = torch["light"]
		var phase: float = float(torch["phase"])
		light.light_energy = 1.4 + sin(clock * 9.1 + phase) * 0.12 + sin(clock * 14.7 + phase) * 0.07
