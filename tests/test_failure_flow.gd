extends SceneTree
var failed: int=0
var app: Node
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	app=load("res://main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app.auto_test=true
	for i: int in 5:
		app.campaign=Core.new_campaign("easy")
		if i>=2:
			app.campaign.chapter=2
			Core.choose_route(app.campaign,"order")
		app.campaign.chapter=i
		app.start_battle()
		for u: Dictionary in app.battle.units:
			if u.team=="player":u.hp=0
		app.resolve_battle()
		if app.screen!="result" or Core.outcome(app.battle)!="defeat":failed+=1
		app.start_battle()
		if app.screen!="battle" or not Core.outcome(app.battle).is_empty():failed+=1
		await process_frame
		await process_frame
	app.queue_free()
	await process_frame
	await process_frame
	print("FAILURE_FLOW_RESULTS five stages errors=",failed)
	quit(1 if failed>0 else 0)
