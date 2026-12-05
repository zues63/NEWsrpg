extends SceneTree

const V = preload("res://game/view.gd")
const C = preload("res://game/core.gd")
var failures: int = 0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func run() -> void:
	root.size = Vector2i(1440, 900)
	var view: Node3D = V.new()
	root.add_child(view)
	await process_frame
	await process_frame
	check(view.camera != null and view.camera.current, "Current camera missing")
	for iteration: int in range(10):
		var i: int = iteration % 5
		var campaign: Dictionary = C.new_campaign("easy")
		if i >= 2:
			campaign.chapter = 2
			C.choose_route(campaign, "order")
		campaign.chapter = i
		var battle: Dictionary = C.create_battle(campaign, i)
		if battle.is_empty():
			check(false, "Battle setup failed at level " + str(i))
			continue
		for unit: Dictionary in battle.units:
			unit.max_hp = C.stats(unit).hp
		view.set_battle(battle)
		var actor: Dictionary = battle.units[0]
		view.select_unit(actor)
		view.highlight(C.reachable(battle, actor))
		view.trajectory(actor, battle.units[-1], true)
		view.apply_settings({"bloom": true, "dof": true, "particles": true, "animation_speed": 1.5})
		if DisplayServer.get_name() != "headless":
			await create_timer(0.6).timeout
			await RenderingServer.frame_post_draw
			await process_frame
		view.cinematic(str(actor.char_id), "angry", i)
		var original_x: int = actor.x
		var original_z: int = actor.z
		var actor_entry: Dictionary = view._units[str(actor.id)]
		var actor_node: Node3D = actor_entry.node
		var before_staging: Vector3 = actor_node.position
		for frame: int in range(12):
			view._process(0.05)
		check(actor_node.position.distance_to(before_staging) > 0.01, "Cinematic actor did not walk")
		check(actor.x == original_x and actor.z == original_z, "Cinematic mutated battle coordinates")
		var count_before: int = view.get_node("Units").get_child_count()
		view.cinematic("ye", "normal", i + 1)
		check(view.get_node("Units").get_child_count() == count_before + 1, "Missing temporary story actor")
		view.end_cinematic()
		check(view.get_node("Units").get_child_count() == count_before, "Temporary story actor leaked")
		check(is_equal_approx(float(view._zoom_target), 16.0), "Cinematic camera did not reset")
		view.effect([{"type":"attack","actor":actor.id,"target":battle.units[-1].id,"amount":27,"element":"fire"}, {"type":"cast","actor":actor.id,"target":battle.units[-1].id,"amount":12,"element":"water"}, {"type":"heal","actor":actor.id,"target":actor.id,"amount":15}])
		for frame: int in range(30):
			view._process(0.05)
		await process_frame
		check(view.get_node("Terrain").get_child_count() == battle.map.tiles.size() * 2, "Terrain count invalid at level " + str(i))
		check(view.get_node("Units").get_child_count() == battle.units.size(), "Unit count invalid at level " + str(i))
		var terrain_id: int = view.get_node("Terrain").get_child(0).get_instance_id()
		view.sync(battle)
		check(view.get_node("Terrain").get_child(0).get_instance_id() == terrain_id, "sync rebuilt map")
		view.rotate_camera(1)
		view.zoom_camera(-2)
		view.focus_tile(int(actor.x), int(actor.z))
		for frame: int in range(20):
			view._process(0.05)
		var actor_point: Vector3 = Vector3(actor.x, float(battle.map.tiles[actor.x + actor.z * battle.map.width].h) * 0.38, actor.z)
		var screen_point: Vector2 = view.camera.unproject_position(actor_point)
		var picked: Vector2i = view.pick_tile(screen_point)
		check(picked == Vector2i(actor.x, actor.z), "Height-aware pick mismatch: " + str(picked))
		view.trajectory({}, {}, false)
		view.highlight({})
		view.select_unit({})
		view.set_settings({"particles": false, "bloom": false, "dof": false})
		print("VIEW_MAP_OK ", i + 1, " units=", battle.units.size(), " tiles=", battle.map.tiles.size())
	view.free()
	await process_frame
	print("VIEW_SMOKE_COMPLETE failures=", failures)
	quit(1 if failures > 0 else 0)
