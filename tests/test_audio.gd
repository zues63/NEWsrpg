extends SceneTree
var failures: int=0
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var audio: Node=load("res://game/audio.gd").new()
	root.add_child(audio)
	audio.apply_settings({"master":0.5,"music":0.6,"sfx":0.7})
	for bus: String in ["Master","Music","SFX"]:
		if AudioServer.get_bus_index(bus)<0: failures+=1
	audio.music("title")
	await create_timer(0.25).timeout
	if audio.current!="title" or not audio.players[audio.active].playing: failures+=1
	var before: float=audio.players[audio.active].get_playback_position()
	await create_timer(0.25).timeout
	if audio.players[audio.active].get_playback_position()<=before: failures+=1
	audio.sfx("confirm")
	await create_timer(0.7).timeout
	audio.music("battle")
	await create_timer(1.0).timeout
	if audio.current!="battle" or not audio.players[audio.active].playing: failures+=1
	audio.duck(true)
	await create_timer(0.5).timeout
	if absf(audio.players[audio.active].volume_db+7.0)>0.5: failures+=1
	audio.apply_settings({"master":0.0,"music":0.0,"sfx":0.0})
	if not AudioServer.is_bus_mute(0): failures+=1
	audio.shutdown()
	await create_timer(0.5).timeout
	audio.queue_free()
	await process_frame
	print("AUDIO_RESULTS errors=",failures)
	quit(1 if failures>0 else 0)
