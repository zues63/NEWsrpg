extends SceneTree
func _initialize() -> void:
	var c: Dictionary=Core.new_campaign("normal")
	var u: Dictionary=Core.roster_unit(c,"shen")
	var samples: Array=[]
	for i: int in 5:
		c.chapter=i
		if i>=2:c.route="order"
		var b: Dictionary=Core.create_battle(c,i)
		var start: int=Time.get_ticks_usec()
		for repeat: int in 20:Core.reachable(b,Core.active_unit(b))
		var path_ms: float=float(Time.get_ticks_usec()-start)/20000.0
		start=Time.get_ticks_usec()
		Core.ai_turn(b)
		var ai_ms: float=float(Time.get_ticks_usec()-start)/1000.0
		samples.append({"map":i+1,"reachable_ms_average":path_ms,"one_ai_turn_ms":ai_ms})
	var f: FileAccess=FileAccess.open("res://tests/cpu_profile.json",FileAccess.WRITE)
	f.store_string(JSON.stringify({"build":"Godot editor headless","samples":samples,"note":"CPU rule timings only; no GPU or player responsiveness claim"},"\t"))
	f.close()
	print("CPU_PROFILE ",JSON.stringify(samples))
	quit()
