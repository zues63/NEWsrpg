extends SceneTree
var failures: int=0
var checked: int=0
var app: Node

func _initialize() -> void:
	call_deferred("run")

func check_layout(label: String) -> void:
	var bounds: Rect2=Rect2(Vector2.ZERO,root.get_visible_rect().size)
	for control: Node in app.find_children("*","Control",true,false):
		if not control.is_visible_in_tree() or control.size.x<1 or control.size.y<1: continue
		var inside_scroll: bool=false
		var parent: Node=control.get_parent()
		while parent!=null:
			if parent is ScrollContainer: inside_scroll=true;break
			parent=parent.get_parent()
		if inside_scroll: continue
		checked+=1
		var rect: Rect2=control.get_global_rect()
		if not bounds.grow(4).encloses(rect):
			failures+=1
			push_error("LAYOUT %s %s %s bounds %s" % [label,control.get_class(),rect,bounds])

func run() -> void:
	app=load("res://main.tscn").instantiate()
	root.add_child(app)
	app.auto_test=true
	await process_frame
	for size: Vector2i in [Vector2i(1440,900),Vector2i(1920,1080),Vector2i(1920,800)]:
		root.content_scale_size=size
		root.size=size
		await process_frame
		app.show_title()
		await process_frame
		await process_frame
		check_layout("title %s" % size)
		app.campaign=Core.new_campaign("easy")
		app.battle=Core.create_battle(app.campaign,0)
		app.view.set_battle(app.battle)
		app.screen="battle"
		app.show_battle_ui()
		await process_frame
		await process_frame
		check_layout("battle %s" % size)
		app.show_camp("成长")
		await process_frame
		await process_frame
		check_layout("camp %s" % size)
		app.show_settings()
		await process_frame
		await process_frame
		check_layout("settings %s" % size)
		app.close_modal()
		app.play_scenes(["prologue"],app.show_world)
		await process_frame
		await process_frame
		check_layout("dialogue %s" % size)
	app.queue_free()
	await process_frame
	print("LAYOUT_RESULTS controls=",checked," errors=",failures)
	quit(1 if failures>0 else 0)
