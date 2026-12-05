extends RefCounted

## 相机轨道控制、屏幕拾取、战术高亮、移动预览线与攻击弹道。

const HEIGHT_STEP: float = 0.38

var view: Node3D

func _init(p_view: Node3D = null) -> void:
	view = p_view

func setup_camera_and_markers() -> void:
	view._move_preview = MeshInstance3D.new()
	view._move_preview.material_override = view._material("move_preview", Color("fff0c9"), true)
	view._move_preview.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED
	view.add_child(view._move_preview)
	view.camera = Camera3D.new()
	view.camera.name = "BattleCamera"
	view.camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	view.camera.size = view._zoom
	view.camera.near = 0.1
	view.camera.far = 180.0
	view.camera.current = true
	view.add_child(view.camera)
	view._selection = view._ring(view._mark_root, 0.47, Color("ffe2a1"), 0.045)
	view._selection.visible = false
	view._hover = view._plane(view._mark_root, Vector2(0.96, 0.96), view._material("hover", Color(0.94, 0.86, 0.61, 0.18), true))
	view._hover.visible = false

func update_camera(dt: float) -> void:
	if not view._cinematic_active and not view._follow_actor_id.is_empty():
		if view._units.has(view._follow_actor_id) and (view._clock < view._follow_until or not view._pending_events.is_empty()):
			var actor_entry: Dictionary = view._units[view._follow_actor_id]
			var actor_node: Node3D = actor_entry["node"]
			var actor_pos: Vector3 = actor_node.position + Vector3.UP * 0.35
			if not view._follow_target_id.is_empty() and view._follow_target_id != view._follow_actor_id and view._units.has(view._follow_target_id):
				var target_entry: Dictionary = view._units[view._follow_target_id]
				var target_node: Node3D = target_entry["node"]
				var target_pos: Vector3 = target_node.position + Vector3.UP * 0.35
				view._focus_target = actor_pos.lerp(target_pos, 0.42)
			else:
				view._focus_target = actor_pos
		else:
			view._follow_actor_id = ""
			view._follow_target_id = ""
	view._camera_clock += dt
	var remaining: float = view._action_camera_until - view._camera_clock
	var emphasis: float = smoothstep(0.0, 0.15, remaining) * view._action_camera_strength
	var blend: float = 1.0 - exp(-dt * (10.0 if remaining > 0.0 else 7.0))
	view._focus = view._focus.lerp(view._focus_target.lerp(view._action_camera_focus, emphasis), blend)
	view._yaw = lerpf(view._yaw, view._yaw_target, blend)
	view._zoom = lerpf(view._zoom, maxf(6.5, view._zoom_target * (1.0 - emphasis * 0.22)), blend)
	view.camera.size = view._zoom
	var distance: float = 24.0
	var offset: Vector3 = Vector3(sin(view._yaw) * distance, distance, cos(view._yaw) * distance)
	var jitter: Vector3 = (Vector3(sin(view._camera_clock * 71.0), cos(view._camera_clock * 57.0), 0.0) * 0.38 + view._shake_direction) * view._shake
	view.camera.position = view._focus + offset + jitter
	view.camera.look_at(view._focus + jitter, Vector3.UP)
	view._shake = move_toward(view._shake, 0.0, dt * 1.25)

func rotate_camera(dir: int) -> void:
	view._yaw_target += float(dir) * PI * 0.5

func zoom_camera(delta: float) -> void:
	view._zoom_target = clampf(view._zoom_target + delta, 6.5, 27.0)

func focus_tile(x: int, z: int) -> void:
	view._focus_target = Vector3(x, view._height(x, z) + 0.35, z)

func select_unit(u: Dictionary) -> void:
	if view._selected_id != str(u.get("id", "")):
		view._facing_preview = -1
	view._selected_id = str(u.get("id", ""))
	view._selection.visible = not u.is_empty() and not bool(u.get("removed", false))
	if view._selection.visible:
		view._selection.position = view._unit_position(u) + Vector3(0, 0.04, 0)
		if not view.is_following_action():
			focus_tile(int(u.get("x", 0)), int(u.get("z", 0)))

func highlight(cells: Dictionary, action: bool = false) -> void:
	for child: Node in view._mark_root.get_children():
		if child != view._selection and child != view._hover:
			view._retire(child)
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
		if not view._inside(x, z):
			continue
		var tint := Color(0.86, 0.42, 0.30, 0.55) if action else Color(0.28, 0.81, 0.96, 0.86)
		if value is Dictionary and value.has("color") and value["color"] is Color:
			tint = value["color"]
		if view._range_texture == null:
			var mask := Image.create_empty(32, 32, false, Image.FORMAT_RGBA8)
			mask.fill(Color(1, 1, 1, 0.24))
			for edge: Rect2i in [Rect2i(0, 0, 32, 1), Rect2i(0, 31, 32, 1), Rect2i(0, 1, 1, 30), Rect2i(31, 1, 1, 30)]:
				mask.fill_rect(edge, Color(1, 1, 1, 0.82))
			view._range_texture = ImageTexture.create_from_image(mask)
		var material: StandardMaterial3D = view._material("range_" + tint.to_html(), tint, true)
		material.albedo_texture = view._range_texture
		var plane: MeshInstance3D = view._plane(view._mark_root, Vector2(0.97, 0.97), material)
		plane.position = Vector3(x, view._height(x, z) + 0.022, z)

func preview_move(unit: Dictionary, steps: Array) -> void:
	view._move_preview.mesh = null
	if steps.is_empty():
		return
	var route := ImmediateMesh.new()
	route.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var start: Vector3 = view._unit_position(unit) + Vector3.UP * 0.055
	for step: Dictionary in steps:
		var finish := Vector3(step.x, view._height(step.x, step.z) + 0.055, step.z)
		var side: Vector3 = (finish - start).cross(Vector3.UP).normalized() * 0.026
		for vertex: Vector3 in [start - side, finish - side, finish + side, start - side, finish + side, start + side]:
			route.surface_add_vertex(vertex)
		start = finish
	var tip: Vector3 = start + Vector3.UP * 0.01
	for vertex: Vector3 in [tip + Vector3.FORWARD * 0.16, tip + Vector3.RIGHT * 0.16, tip + Vector3.BACK * 0.16, tip + Vector3.FORWARD * 0.16, tip + Vector3.BACK * 0.16, tip + Vector3.LEFT * 0.16]:
		route.surface_add_vertex(vertex)
	route.surface_end()
	view._move_preview.mesh = route

func trajectory(a: Dictionary, t: Dictionary, valid: bool) -> void:
	view._clear(view._trajectory_root)
	if a.is_empty() or t.is_empty():
		return
	var start: Vector3 = view._unit_position(a) + Vector3.UP * 0.7
	var finish: Vector3 = view._unit_position(t) + Vector3.UP * 0.35
	var tint: Color = Color("ffe2a1") if valid else Color("ec6b61")
	var mat: StandardMaterial3D = view._material("arc_" + str(valid), tint, true)
	var rise: float = maxf(0.8, start.distance_to(finish) * 0.23)
	for i: int in range(25):
		var fraction: float = float(i) / 24.0
		var position_on_arc: Vector3 = start.lerp(finish, fraction) + Vector3.UP * sin(fraction * PI) * rise
		var dot: MeshInstance3D = view._sphere(view._trajectory_root, 0.035, mat)
		dot.position = position_on_arc

func update_hover() -> void:
	var cell: Vector2i = pick_tile(view.get_viewport().get_mouse_position())
	if cell != view._hover_cell:
		view._hover_cell = cell
		view.tile_hovered.emit(cell.x, cell.y)
	view._hover.visible = cell.x >= 0
	if view._hover.visible:
		view._hover.position = Vector3(cell.x, view._height(cell.x, cell.y) + 0.035, cell.y)

func update_occlusion(dt: float) -> void:
	if view.camera == null or view._occluders.is_empty():
		return
	var pois: Array[Vector3] = []
	for raw: Variant in view._units.values():
		var entry: Dictionary = raw
		var data: Dictionary = entry.get("data", {})
		if bool(data.get("removed", false)):
			continue
		var node: Node3D = entry.get("node")
		if is_instance_valid(node):
			pois.append(node.position + Vector3.UP * 0.55)
	if view._hover != null and view._hover.visible:
		pois.append(view._hover.position + Vector3.UP * 0.4)
	var cam_inv: Transform3D = view.camera.global_transform.affine_inverse()
	var pois_local: Array[Vector3] = []
	for p: Vector3 in pois:
		pois_local.append(cam_inv * p)
	for occ: Dictionary in view._occluders:
		var occ_local: Vector3 = cam_inv * (occ["pos"] as Vector3)
		var radius: float = float(occ.get("radius", 0.8))
		var height: float = float(occ.get("height", 2.0))
		var occluded: bool = false
		for pl: Vector3 in pois_local:
			if pl.z < occ_local.z - 0.15 and absf(pl.x - occ_local.x) < radius + 0.6 and pl.y >= occ_local.y - 0.75 and pl.y <= occ_local.y + height + 0.75:
				occluded = true
				break
		var target_t: float = 0.72 if occluded else 0.0
		var next_t: float = move_toward(float(occ.get("alpha", 0.0)), target_t, dt * 6.0)
		occ["alpha"] = next_t
		var meshes: Array = occ.get("meshes", [])
		for m: Variant in meshes:
			var gi: GeometryInstance3D = m as GeometryInstance3D
			if is_instance_valid(gi):
				gi.transparency = next_t

func pick_tile(screen_position: Vector2) -> Vector2i:
	if view.camera == null or view._battle.is_empty():
		return Vector2i(-1, -1)
	var origin: Vector3 = view.camera.project_ray_origin(screen_position)
	var direction: Vector3 = view.camera.project_ray_normal(screen_position)
	if absf(direction.y) < 0.0001:
		return Vector2i(-1, -1)
	var map: Dictionary = view._battle.get("map", {})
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
