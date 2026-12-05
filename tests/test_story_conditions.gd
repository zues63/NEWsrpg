extends SceneTree
var errors: int=0
var app: Node
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	app=load("res://main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app.auto_test=true
	var legacy: Dictionary=Core.new_campaign("normal")
	legacy.roster[0].name="沈烬"
	legacy.read.append("prologue_000")
	app.load_campaign(legacy)
	if Core.roster_unit(app.campaign,"shen").name!="艾伦":errors+=1
	app.settings.skip_read=true
	app.play_scenes(["prologue"],app.show_world)
	if app.dialogue_index!=0 or app.current_line.speaker_id!="narrator":errors+=1
	if app.stories.endingChaos.lines[-1].speaker_id!="narrator":errors+=1
	app.settings.skip_read=false
	app.campaign=Core.new_campaign("normal")
	app.campaign.chapter=2
	app.campaign.phase="world"
	Core.choose_route(app.campaign,"order")
	app.battle=Core.create_battle(app.campaign,2)
	app.view.set_battle(app.battle)
	app.screen="battle"
	app.show_battle_ui()
	app.after_action([{"type":"recruit","actor":"shen","target":"ruan","amount":0,"element":"none"}])
	if app.screen!="battle" or app.campaign.flags.get("recruited",false):errors+=1
	app.campaign.flags.recruited=false
	app.play_scenes(["event3"],app.show_world)
	if app.screen!="world":errors+=1
	app.play_scenes(["post3order"],app.show_world)
	for line: Dictionary in app.dialogue_lines:
		if line.speaker_id=="ruan":errors+=1
	app.campaign.flags.recruited=true
	var ruan: Dictionary=Core.make_unit("ruan")
	ruan.dead=true
	app.campaign.roster.append(ruan)
	app.play_scenes(["post3order"],app.show_world)
	for line: Dictionary in app.dialogue_lines:
		if line.speaker_id=="ruan":errors+=1
	app.campaign.roster.back().dead=false
	Core.unit_by_id(app.battle,"captain").hp=0
	app.play_scenes(["event3"],app.show_world)
	var finn_spoke: bool=false
	for line: Dictionary in app.dialogue_lines:
		if line.speaker_id=="captain":errors+=1
		if line.speaker_id=="ruan":finn_spoke=true
	if not finn_spoke:errors+=1
	app.campaign=Core.new_campaign("normal")
	app.auto_test=false
	app.show_camp("出战")
	app.start_battle()
	if app.screen!="dialogue":errors+=1
	app.auto_test=true
	app.audio.shutdown()
	app.queue_free()
	await process_frame
	await process_frame
	print("STORY_CONDITION_RESULTS errors=",errors)
	quit(1 if errors>0 else 0)
