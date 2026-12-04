extends SceneTree

var errors: int=0
var checks: int=0
var app: Node

func check(value: bool, message: String) -> void:
	checks+=1
	if not value:
		errors+=1
		push_error("UI FAIL: "+message)

func _initialize() -> void:
	call_deferred("run")

func click_text(text: String, parent: Node) -> bool:
	for n: Node in parent.find_children("*","Button",true,false):
		if str(n.text).contains(text) and not n.disabled:
			n.pressed.emit()
			return true
	return false

func run() -> void:
	app=load("res://main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	await process_frame
	app.auto_test=true
	check(app.screen=="title","title opens")
	check(click_text("新游戏",app.ui),"new game button wired")
	check(is_instance_valid(app.modal),"difficulty modal opens")
	check(click_text("简单",app.modal),"difficulty button wired")
	check(app.screen=="dialogue","new game opens prologue")
	var count: int=0
	while app.screen=="dialogue" and count<60:
		app.advance_dialogue()
		count+=1
	check(app.screen=="world","prologue completes")
	app.chapter_intro(0)
	check(app.screen=="chapter","chapter card")
	app.begin_chapter(0)
	count=0
	while app.screen=="dialogue" and count<60:
		app.advance_dialogue();count+=1
	check(app.screen=="camp" and app.camp_tab=="出战","prebattle reaches deployment")
	app.start_battle()
	check(app.screen=="battle","battle starts")
	var b: Dictionary=app.battle
	var guard: int=0
	while Core.active_unit(b).team!="player" and guard<30:
		Core.ai_turn(b);guard+=1
	app.refresh_battle()
	var u: Dictionary=Core.active_unit(b)
	check(u.team=="player","player WT reached")
	var cells: Dictionary=Core.reachable(b,u)
	for pos: Dictionary in cells.values():
		if pos.cost>0:
			app.on_tile(pos.x,pos.z)
			check(u.moved,"mouse tile handler moves unit")
			break
	app.action_lock=0
	app.select_skill("attack")
	var opponent: Dictionary={}
	for enemy: Dictionary in b.units:
		if enemy.team=="enemy":opponent=enemy;break
	app.on_tile(int(opponent.x),int(opponent.z))
	check(app.target_id==opponent.id,"action tile selection opens prediction")
	app.action_lock=0
	app.facing_target=Vector2i(int(u.x)+1,int(u.z))
	check(app.end_facing(u)==1,"default faces last target")
	check(click_text("结束行动",app.ui),"end action button wired")
	check(not is_instance_valid(app.modal) and int(u.facing)==1,"one click commits automatic facing")
	check(Core.active_unit(b).id!=u.id,"WT advances")
	app.show_settings()
	check(is_instance_valid(app.modal),"settings opens")
	app.set_crt(2)
	check(app.crt.get_shader_parameter("enabled")==1.0,"CRT preset enables fullscreen effect")
	app.set_crt(0)
	app.close_modal()
	for tab: String in ["队伍","成长","技能","装备","转职","商店","人物志","出战"]:
		app.show_camp(tab)
		check(app.screen=="camp","camp tab "+tab)
	app.campaign.chapter=2
	app.campaign.route=""
	app.campaign.phase="world"
	app.begin_chapter(2)
	check(not app.battle.is_empty(),"third chapter preview works before route selected")
	app.show_choice()
	app.select_route("order")
	check(app.campaign.route=="order","route selection survives preview battle")
	check(Core.roster_unit(app.campaign,"tang").departed,"companion leaves")
	check(not Core.roster_unit(app.campaign,"su").is_empty(),"route companion joins")
	for route: String in ["order","chaos"]:
		app.campaign=Core.new_campaign("easy")
		app.campaign.chapter=2
		app.campaign.phase="world"
		Core.choose_route(app.campaign,route)
		app.campaign.chapter=5
		app.play_scenes(["ending"+route.capitalize()],app.show_ending)
		count=0
		while app.screen=="dialogue" and count<80:
			app.advance_dialogue();count+=1
		check(app.screen=="ending","ending reachable "+route)
	app.settings.resolution=999
	app.settings.text_speed="错误"
	app.sanitize_settings()
	check(app.settings.resolution==2 and app.settings.text_speed is float,"invalid settings sanitized")
	app.settings.resolution=0
	app.audio.shutdown()
	await create_timer(0.1).timeout
	app.queue_free()
	await process_frame
	await create_timer(0.1).timeout
	print("UI_RESULTS",checks," checks, ",errors," errors")
	quit(1 if errors>0 else 0)
