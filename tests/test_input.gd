extends SceneTree

var app: Node
var failures: int=0
var count: int=0
var frame_times: Array[float]=[]

func _initialize() -> void:
	call_deferred("run")

func expect(value: bool,label: String) -> void:
	count+=1
	if not value:
		failures+=1
		push_error("INPUT_FAIL "+label)

func press(point: Vector2) -> void:
	var motion:=InputEventMouseMotion.new()
	motion.position=point
	motion.global_position=point
	root.push_input(motion,true)
	var event:=InputEventMouseButton.new()
	event.position=point
	event.global_position=point
	event.button_index=MOUSE_BUTTON_LEFT
	event.pressed=true
	root.push_input(event,true)
	await process_frame
	event=InputEventMouseButton.new()
	event.position=point
	event.global_position=point
	event.button_index=MOUSE_BUTTON_LEFT
	event.pressed=false
	root.push_input(event,true)
	await process_frame

func run() -> void:
	app=load("res://main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app.auto_test=true
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	app.campaign=Core.new_campaign("easy")
	app.start_battle()
	app.set_process(false)
	await create_timer(1.0).timeout
	var u: Dictionary=Core.active_unit(app.battle)
	var moved: bool=false
	for cell: Dictionary in Core.reachable(app.battle,u).values():
		if int(cell.cost)<=0: continue
		var tile: Dictionary=Core.tile(app.battle,cell.x,cell.z)
		var point: Vector2=app.view.camera.unproject_position(Vector3(cell.x,float(tile.h)*0.38+0.03,cell.z))
		var bounds: Vector2=root.get_visible_rect().size
		if point.x>bounds.x*0.27 and point.x<bounds.x*0.73 and point.y>bounds.y*0.22 and point.y<bounds.y*0.78:
			await press(point)
			moved=bool(u.moved)
			break
	expect(moved,"real projected mouse click moves unit")
	app.action_lock=0
	var facing_key := InputEventKey.new()
	facing_key.keycode=KEY_UP
	facing_key.pressed=true
	Input.parse_input_event(facing_key)
	await process_frame
	expect(app.end_action_button.text.contains("北") and not is_instance_valid(app.modal),"arrow previews facing without opening a modal")
	expect(root.get_visible_rect().encloses(app.end_action_button.get_global_rect()),"end action button fits the viewport")
	await press(app.end_action_button.get_global_rect().get_center())
	expect(Core.active_unit(app.battle).id!=u.id and int(u.facing)==0,"real UI click ends action with keyboard override")
	for i: int in 90:
		var start: int=Time.get_ticks_usec()
		await process_frame
		frame_times.append(float(Time.get_ticks_usec()-start)/1000.0)
	frame_times.sort()
	var report: Dictionary={"checks":count,"failures":failures,"gpu":RenderingServer.get_video_adapter_name(),"renderer":RenderingServer.get_current_rendering_method(),"viewport":str(root.get_visible_rect().size),"median_frame_ms":frame_times[45],"p95_frame_ms":frame_times[85],"caveat":"编辑器构建短时非专用基准，已关闭VSync；窗口可见性与后台负载影响数据，不保证发布帧率"}
	var f: FileAccess=FileAccess.open("res://tests/input_report.json",FileAccess.WRITE)
	f.store_string(JSON.stringify(report,"\t"));f.close()
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/screenshots/input.png")
	print("INPUT_RESULTS ",JSON.stringify(report))
	app.audio.shutdown()
	await create_timer(0.2).timeout
	app.queue_free()
	await process_frame
	await process_frame
	quit(1 if failures>0 else 0)
