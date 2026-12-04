class_name GameAudio
extends Node

var current: String = ""
var players: Array[AudioStreamPlayer] = []
var effects: Array[AudioStreamPlayer] = []
var cache: Dictionary = {}
var active: int = 0
var faded: Tween
var ducked: bool = false
var ambient: AudioStreamPlayer
var weather_id: String=""

func _ready() -> void:
	for bus_name: String in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus_name) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus_name)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	var limiter := AudioEffectLimiter.new()
	AudioServer.add_bus_effect(0, limiter)
	for i: int in 2:
		var p := AudioStreamPlayer.new()
		p.bus = &"Music"
		add_child(p)
		players.append(p)
	ambient=AudioStreamPlayer.new()
	ambient.bus=&"SFX"
	ambient.volume_db=-16.0
	add_child(ambient)
	for i: int in 12:
		var p := AudioStreamPlayer.new()
		p.bus = &"SFX"
		add_child(p)
		effects.append(p)

func _stream(id: String) -> AudioStream:
	if cache.has(id):
		return cache[id] as AudioStream
	var path: String = "res://assets/audio/%s.wav" % id
	if not ResourceLoader.exists(path):
		return null
	var stream: AudioStream = load(path)
	if not id.begins_with("sfx_") and stream is AudioStreamWAV:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = int(stream.get_length() * stream.mix_rate)
	cache[id] = stream
	return stream

func music(id: String) -> void:
	if DisplayServer.get_name()=="headless" and not OS.get_cmdline_user_args().has("--test-audio"):
		current=id
		return
	if id == current:
		return
	var stream: AudioStream = _stream(id)
	if stream == null:
		return
	current = id
	if faded and faded.is_valid():
		faded.kill()
	var old: AudioStreamPlayer = players[active]
	active = 1 - active
	var next: AudioStreamPlayer = players[active]
	next.stream = stream
	next.volume_db = -50.0
	next.play()
	faded = create_tween().set_parallel(true)
	faded.tween_property(old, "volume_db", -50.0, 0.7)
	faded.tween_property(next, "volume_db", -7.0 if ducked else 0.0, 0.7)
	faded.chain().tween_callback(old.stop)

func sfx(id: String, gain: float = 0.0, pitch: float = 1.0) -> void:
	if DisplayServer.get_name()=="headless" and not OS.get_cmdline_user_args().has("--test-audio"):
		return
	var stream: AudioStream = _stream("sfx_" + id)
	if stream == null:
		return
	for p: AudioStreamPlayer in effects:
		if not p.playing:
			p.stream = stream
			p.volume_db = gain
			p.pitch_scale = pitch * randf_range(0.97, 1.03)
			p.play()
			return

func impact(ratio: float, critical: bool, lethal: bool) -> void:
	if lethal:
		sfx("shield", -9.0, 0.88)
		sfx("down", -2.5, 0.72)
	elif ratio < 0.16:
		sfx("stepStone", -9.0, 1.36)
	elif ratio < 0.32:
		sfx("shield", -8.0, 0.95)
	else:
		sfx("down", -4.0, 1.18)
	if critical:
		sfx("critical", -4.5, 0.94)

func duck(value: bool) -> void:
	ducked = value
	if not players.is_empty():
		create_tween().tween_property(players[active], "volume_db", -7.0 if value else 0.0, 0.35)

func weather(id: String) -> void:
	if id==weather_id: return
	weather_id=id
	ambient.stop()
	ambient.stream=null
	if DisplayServer.get_name()=="headless": return
	if id not in ["rain","snow"]: return
	var source: AudioStream=_stream("sfx_"+id)
	if source is AudioStreamWAV:
		var loop: AudioStreamWAV=source.duplicate()
		loop.loop_mode=AudioStreamWAV.LOOP_FORWARD
		loop.loop_begin=0
		loop.loop_end=int(loop.get_length()*loop.mix_rate)
		ambient.stream=loop
		ambient.play()

func shutdown() -> void:
	if is_instance_valid(ambient):
		ambient.stop()
		ambient.stream=null
	if faded and faded.is_valid(): faded.kill()
	for p: AudioStreamPlayer in players+effects:
		if is_instance_valid(p):
			p.stop()
			p.stream=null
	cache.clear()

func _exit_tree() -> void:
	shutdown()

func apply_settings(s: Dictionary) -> void:
	for pair: Array in [["Master", "master"], ["Music", "music"], ["SFX", "sfx"]]:
		var idx: int = AudioServer.get_bus_index(pair[0])
		var value: float = float(s.get(pair[1], 0.7))
		AudioServer.set_bus_mute(idx, value <= 0.0)
		AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(0.0001, value * value)) - 4.0)
