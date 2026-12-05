extends SceneTree

var app: Node
var failures: int=0
var log: Array[String]=[]

func _initialize() -> void:
	call_deferred("run")

func expect(value: bool, why: String) -> void:
	if not value:
		failures+=1
		push_error("FLOW FAIL "+why)

func drain() -> void:
	var n: int=0
	while app.screen=="dialogue" and n<120:
		app.advance_dialogue()
		n+=1
	expect(n<120,"dialogue not stuck")

func prepare() -> void:
	app.campaign.phase="camp"
	for u: Dictionary in app.campaign.roster:
		if u.get("departed",false) or u.get("dead",false): continue
		var attr: String="spi" if u.class_id=="cleric" else "int" if u.class_id=="mage" else "str" if u.class_id in ["swordsman","knight","oath"] else "dex"
		while int(u.points)>0:
			if not Core.allocate(app.campaign,u.id,attr).ok: break
		for i: int in [1,2,3,0]: Core.learn_skill(app.campaign,u.id,GameData.CLASSES[u.class_id].skills[i])
		if int(app.campaign.chapter)>=2:
			var item: String={"swordsman":"steel_sword","knight":"steel_spear","archer":"war_bow","mage":"sage_staff","cleric":"sage_staff","rogue":"steel_dagger","oath":"steel_spear","star":"war_bow"}[u.class_id]
			if int(app.campaign.gold)>=int(GameData.ITEMS[item].price)+140 and Core.buy(app.campaign,item).ok: Core.equip_item(app.campaign,u.id,item)
	while int(app.campaign.inventory.get("potion",0))<6 and int(app.campaign.gold)>=35: Core.buy(app.campaign,"potion")
	while int(app.campaign.inventory.get("revive_item",0))<2 and int(app.campaign.gold)>=85: Core.buy(app.campaign,"revive_item")

func run() -> void:
	app=load("res://main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app.auto_test=true
	app.set_process(false)
	var skip_recruit: bool = OS.get_cmdline_user_args().has("--without-recruit")
	for route: String in ["order","chaos"]:
		app.start_game("normal")
		drain()
		expect(app.screen=="world","prologue to world")
		for chapter: int in 5:
			expect(int(app.campaign.chapter)==chapter,"expected chapter")
			app.begin_chapter(chapter)
			drain()
			if chapter==2:
				expect(app.screen=="choice","choice displayed")
				app.select_route(route)
				drain()
			expect(app.screen=="camp" and app.camp_tab=="出战","deployment displayed")
			prepare()
			app.start_battle()
			if chapter==2 and skip_recruit:
				Core.unit_by_id(app.battle,"ruan").recruitable=false
			var actions: int=0
			while app.screen=="battle" and actions<700:
				var result: Dictionary=Core.ai_turn(app.battle)
				expect(result.ok,"legal action")
				app.after_action(result.events)
				# This runner advances rules directly rather than waiting for the action camera.
				app.start_pending_phase_scene()
				if app.screen=="battle": app.trigger_battle_event()
				drain()
				if app.screen=="battle" and not Core.outcome(app.battle).is_empty(): app.resolve_battle()
				actions+=1
				if actions%5==0:
					await process_frame
					await process_frame
			expect(app.screen=="result" and Core.outcome(app.battle)=="victory","actual victory UI")
			if chapter in [0,1,3,4]:
				var event_key: String="event%d" % (chapter+1)
				if chapter==3: event_key+=route
				var seen: bool=false
				for id: String in app.campaign.read:
					if id.begins_with(event_key+"_"): seen=true
				expect(seen,"midbattle dialogue actually shown "+event_key)
			if Core.outcome(app.battle)!="victory": break
			if chapter==2:
				expect(bool(app.campaign.flags.get("recruited",false))!=skip_recruit,"success-only recruit dialogue flag")
			app.finish_victory()
			drain()
			expect(app.screen==("ending" if chapter==4 else "camp"),"postbattle destination")
			var entry: String="UI_CAMPAIGN %s chapter=%d legal_actions=%d destination=%s" % [route,chapter+1,actions,app.screen]
			print(entry)
			log.append(entry)
			await process_frame
			expect(Saves.save_slot("test_ui_flow",app.campaign),"save boundary")
			var restored: Dictionary=Saves.load_slot("test_ui_flow")
			expect(not restored.is_empty(),"load boundary")
			app.load_campaign(restored)
			expect(app.screen==("ending" if chapter==4 else "world"),"loaded destination")
		expect(app.screen=="ending","full route ends")
	for suffix: String in ["",".bak",".tmp"]:
		var p: String=Saves.slot_path("test_ui_flow")+suffix
		if FileAccess.file_exists(p): DirAccess.remove_absolute(p)
	app.audio.shutdown()
	await create_timer(0.2).timeout
	app.queue_free()
	await process_frame
	await process_frame
	var file: FileAccess=FileAccess.open("res://tests/flow_report.txt",FileAccess.WRITE)
	file.store_string("\n".join(log)+"\nFAILURES="+str(failures))
	file.close()
	print("FLOW_RESULTS errors=",failures)
	quit(1 if failures>0 else 0)
