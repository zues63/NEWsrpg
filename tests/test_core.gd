extends SceneTree

const C = preload("res://game/core.gd")
const D = preload("res://game/data.gd")
const S = preload("res://game/save.gd")
var passed: int = 0
var failed: int = 0
var report: Array[String] = []

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, label: String) -> void:
	if condition:
		passed += 1
	else:
		failed += 1
		note("FAIL "+label)

func note(text: String) -> void:
	report.append(text)
	print(text)

func run() -> void:
	if OS.get_cmdline_user_args().has("--verify-failure"):
		check(false,"intentional runner failure")
		quit(1 if failed>0 else 0)
		return
	for method: String in ["test_data","test_formula","test_paths","test_actions","test_wt_rewind","test_progression","test_saves","test_outcomes","test_edges","test_story_battles","test_campaigns"]:
		note("RUN "+method)
		if call(method)!=true:
			failed += 1
			note("FAIL "+method+" did not complete")
	note("RESULT passed=%d failed=%d" % [passed,failed])
	var file: FileAccess = FileAccess.open("res://tests/core_report.txt",FileAccess.WRITE)
	if file!=null:
		file.store_string("\n".join(report)+"\n")
		file.close()
	quit(1 if failed>0 else 0)

func arena() -> Dictionary:
	var c: Dictionary = C.new_campaign("normal")
	var b: Dictionary = C.create_battle(c,0)
	b.units = []
	for t: Dictionary in b.map.tiles:
		t.h = 1
		t.type = "grass"
		t.obstacle = 0
	b.history = []
	b.goal = {"type":"rout","boss_id":"","rescued":0,"gate_count":0}
	b.outcome = ""
	b.events = []
	b.time = 0
	return b

func add_unit(b: Dictionary, id: String, cls: String, team: String, x: int, z: int) -> Dictionary:
	var u: Dictionary = C.make_unit(id,cls,1,team,id)
	C.place(u,x,z)
	u.ready_at = 100
	b.units.append(u)
	return u

func test_data() -> bool:
	check(D.CLASSES.size()==8,"eight classes")
	check(D.CHARACTERS.size()==10,"ten named characters")
	for cls: Dictionary in D.CLASSES.values():
		check(cls.skills.size()==4,"four actives per class")
		check(D.PASSIVE_NAMES.has(cls.passive),"localized passive")
		for skill: String in cls.skills:
			check(D.SKILLS.has(skill),"skill exists "+skill)
	for i in range(5):
		var map: Dictionary = D.make_map(i)
		check(map.tiles.size()==int(map.width)*int(map.height),"map dimensions")
		var b: Dictionary = {"map":map,"units":[]}
		var walker: Dictionary = C.make_unit("test_walker","knight")
		C.place(walker,4,int(map.height)-3)
		b.units.append(walker)
		var connected: Dictionary = C._paths(b,walker,9999)
		var walkable: int = 0
		for t: Dictionary in map.tiles:
			check(D.TERRAINS.has(t.type),"terrain exists")
			check(t.has("h") and int(t.h)>=0 and int(t.h)<=10,"valid tile height")
			if t.type!="deep" and int(t.obstacle)==0:
				walkable += 1
		check(connected.size()==walkable,"all walkable cells connected with jump1 map%d" % i)
	return true

func test_formula() -> bool:
	var b: Dictionary = arena()
	var a: Dictionary = add_unit(b,"test_a","swordsman","player",4,4)
	var t: Dictionary = add_unit(b,"test_t","knight","enemy",4,3)
	b.active_id = a.id
	a.element = "none"
	t.element = "none"
	t.facing = 2
	var s: Dictionary = C.stats(a)
	var ts: Dictionary = C.stats(t)
	check(int(s.hp)==70+int(s.vit)*5+5,"HP formula")
	check(int(s.mp)==18+int(s.spi)*3,"MP formula")
	var p: Dictionary = C.preview(b,a,t,"attack")
	var expected: int = maxi(1,roundi((18.0+float(s.str)*1.8+float(s.power))*40.0/(40.0+float(ts.vit)*1.2+float(ts.defense))*0.9*1.15))
	check(p.valid and int(p.damage)==expected,"physical damage single rounding")
	var front: int = p.damage
	t.facing = 1
	p = C.preview(b,a,t)
	check(int(p.damage)>front,"side damage")
	var side: int = p.damage
	t.facing = 0
	p = C.preview(b,a,t)
	check(int(p.damage)>side,"back damage")
	check(C.element_multiplier("wind","earth")==1.25,"element advantage")
	check(C.element_multiplier("earth","wind")==0.8,"element disadvantage")
	check(C.element_multiplier("light","dark")==1.25 and C.element_multiplier("dark","light")==1.25,"light dark mutual")
	var archer: Dictionary = add_unit(b,"test_bow","archer","player",7,6)
	var enemy: Dictionary = add_unit(b,"test_enemy","swordsman","enemy",7,2)
	enemy.facing = 2
	var clear: Dictionary = C.preview(b,archer,enemy)
	b.map.weather = "rain"
	var rain: Dictionary = C.preview(b,archer,enemy)
	check(int(clear.hit)-int(rain.hit)==8,"rain bow accuracy")
	C.tile(b,7,6).h = 5
	check(int(C.preview(b,archer,enemy).range)==8,"highground bow range")
	check(C.action_range(b,archer,"attack").has("7,2"),"range highlight includes legal highground bow target")
	C.tile(b,7,4).obstacle = 9
	check(not C.preview(b,archer,enemy).valid,"obstacle blocks bow ray")
	check(not C.action_range(b,archer,"attack").has("7,2"),"range highlight excludes obstructed shot")
	var invalid: Dictionary = C.preview(b,a,{},"unknown")
	for key: String in ["valid","reason","hit","damage","heal","kill","range","critical","element"]:
		check(invalid.has(key),"invalid preview stable schema")
	return true

func test_paths() -> bool:
	var b: Dictionary = arena()
	var a: Dictionary = add_unit(b,"test_a","knight","player",4,4)
	add_unit(b,"test_friend","swordsman","player",5,4)
	add_unit(b,"test_enemy","swordsman","enemy",4,3)
	C.tile(b,3,4).h = 4
	C.tile(b,4,5).type = "forest"
	var paths: Dictionary = C.reachable(b,a)
	check(not paths.has("4,3"),"enemy cannot be crossed")
	check(not paths.has("5,4") and paths.has("6,4"),"friendly pass but no shared stop")
	check(not paths.has("3,4"),"jump limit")
	check(int(paths["4,5"].cost)==2,"terrain movement cost")
	check(int(paths["6,4"].cost)==2,"Dijkstra shortest cost")
	b.active_id = a.id
	check(C.move_unit(b,a,6,4).ok,"legal move")
	check(not C.move_unit(b,a,6,5).ok,"no double move")
	return true

func test_actions() -> bool:
	var b: Dictionary = arena()
	var a: Dictionary = add_unit(b,"test_a","cleric","player",4,4)
	var ally: Dictionary = add_unit(b,"test_ally","swordsman","player",5,4)
	var enemy: Dictionary = add_unit(b,"test_enemy","swordsman","enemy",4,3)
	b.active_id = a.id
	ally.hp -= 80
	var p: Dictionary = C.preview(b,a,ally,"heal")
	var hp: int = ally.hp
	check(C.perform_action(b,a,ally,"heal").ok,"heal legal")
	check(int(ally.hp)==hp+int(p.heal),"healing prediction")
	check(not C.perform_action(b,a,ally,"heal").ok,"no double cast")
	check(C.move_unit(b,a,3,4).ok,"act then move")
	a.acted = false
	C.place(ally,3,5)
	ally.hp = 0
	ally.down = 3
	check(C.perform_action(b,a,ally,"revive_item").ok,"revive item")
	check(int(ally.hp)>0 and int(ally.down)==0 and int(b.inventory.revive_item)==1,"revive state and inventory")
	a.acted = false
	var recruit: Dictionary = C.make_unit("ruan","rogue",3,"enemy")
	C.place(recruit,3,3)
	recruit.recruitable = true
	recruit.hp = roundi(float(C.stats(recruit).hp)*0.3)
	b.units.append(recruit)
	b.difficulty = "easy"
	check(C.preview(b,a,recruit,"persuade").hit==100,"easy weakened recruit guarantee")
	check(C.perform_action(b,a,recruit,"persuade").ok and recruit.team=="player","successful persuade changes allegiance")
	check(b.flags.get("event3",false),"recruit event only after persuade")
	# Controlled fixtures are used only for unit assertions; campaign play below never edits combat HP.
	var attack_b: Dictionary = arena()
	var attacker: Dictionary = add_unit(attack_b,"test_attack","swordsman","player",4,4)
	var victim: Dictionary = add_unit(attack_b,"test_victim","knight","enemy",4,3)
	attack_b.active_id = attacker.id
	victim.facing = 0
	attack_b.rng = 12345
	var preview: Dictionary = C.preview(attack_b,attacker,victim)
	var simulation: Dictionary = {"rng":attack_b.rng}
	var hit_roll: int = C._random(simulation)
	var crit_roll: int = C._random(simulation) if hit_roll<int(preview.hit) else 100
	var expected_damage: int = 0 if hit_roll>=int(preview.hit) else roundi(float(preview.damage)*1.5) if crit_roll<int(preview.critical) else int(preview.damage)
	var old_hp: int = victim.hp
	C.perform_action(attack_b,attacker,victim)
	check(old_hp-int(victim.hp)==expected_damage,"preview and resolution same formula")
	check(int(attack_b.rng)==int(simulation.rng),"predictable random stream")
	return true

func test_wt_rewind() -> bool:
	var b: Dictionary = arena()
	var a: Dictionary = add_unit(b,"a","swordsman","player",4,4)
	var t: Dictionary = add_unit(b,"z","swordsman","enemy",4,3)
	a.mp = 0
	C._advance(b)
	check(b.active_id=="a","WT stable id tie")
	check(int(a.mp)==3,"start turn MP")
	var rng: int = b.rng
	var before: int = t.hp
	C.perform_action(b,a,t)
	C.move_unit(b,a,5,4)
	var time: int = b.time
	C.end_turn(b,1)
	check(int(a.ready_at)==time+C.wt(a)+25,"move and action WT surcharge")
	check(C.rewind(b).ok,"rewind snapshot")
	check(int(b.rng)==rng and int(C.unit_by_id(b,"z").hp)==before,"rewind restores RNG and HP")
	check(int(b.rewinds_left)==2,"rewind resource outside snapshot")
	C.rewind(b)
	check(int(b.rewinds_left)==1,"repeated rewind cannot refund charges")
	var downed: Dictionary = C.unit_by_id(b,"a")
	downed.hp = 0
	downed.down = 3
	add_unit(b,"support","cleric","player",8,8).ready_at = 99999
	C.unit_by_id(b,"z").ready_at = 99999
	downed.ready_at = 0
	C._advance(b)
	check(downed.removed and int(downed.down)==0,"three own WT countdown")
	check(downed.dead,"unnamed normal unit permanent death")
	return true

func test_progression() -> bool:
	var c: Dictionary = C.new_campaign()
	var u: Dictionary = C.roster_unit(c,"shen")
	var base: Dictionary = u.base.duplicate(true)
	C.grant_xp(u,500)
	check(int(u.level)>=4 and int(u.points)>=9,"multi-level XP loop")
	check(C.allocate(c,u.id,"vit").ok,"manual allocation")
	var growth: Dictionary = u.growth.duplicate(true)
	check(C.change_class(c,u.id,"knight").ok,"class change")
	check(C.change_class(c,u.id,"swordsman").ok,"class change back")
	check(u.base==base and u.growth==growth and int(u.allocated.vit)==1,"class cycling preserves history without duplication")
	check(int(c.inventory.get("iron_sword",0))==0,"compatible weapon retained")
	check(C.learn_skill(c,u.id,"sword_wind").ok,"learn level gated skill")
	check(not C.change_class(c,u.id,"oath").ok,"advanced class alignment gate")
	var gold: int = c.gold
	check(not C.buy(c,"crown_sword").ok and int(c.gold)==gold,"locked purchase atomic")
	check(C.buy(c,"potion").ok and int(c.gold)>=0,"legal shop purchase")
	check(not C.set_deployed(c,"shen",false).ok,"hero mandatory")
	c.phase = "battle"
	check(not C.equip_item(c,u.id,"potion").ok and not C.reset_points(c,u.id).ok,"no camp exploit in combat")
	return true

func test_saves() -> bool:
	var slot: String = "test_core"
	cleanup_slot(slot)
	var c: Dictionary = C.new_campaign("easy")
	c.chapter = 2
	c.phase = "camp"
	check(C.choose_route(c,"chaos").ok,"route choice for save fixture")
	check(S.save_slot(slot,c),"save initial")
	c.gold += 33
	check(S.save_slot(slot,c),"save creates backup")
	var loaded: Dictionary = S.load_slot(slot)
	check(not loaded.is_empty() and loaded.route=="chaos" and int(loaded.gold)==int(c.gold),"save roundtrip route and gold")
	check(loaded.chapter is int and loaded.roster[0].level is int,"JSON integers normalized")
	check(loaded.saved_at is int and int(loaded.saved_at)>1700000000,"Unix save timestamp for continue sorting")
	for manual: String in ["1","2","3","auto"]:
		check(S.slot_path(manual)=="user://save_"+manual+".json","manual and auto slot names accepted")
	check(S.slot_path("../escape").is_empty() and S.slot_path("bad-slot").is_empty(),"unsafe slot names rejected")
	var path: String = S.slot_path(slot)
	var file: FileAccess = FileAccess.open(path,FileAccess.WRITE)
	file.store_string("{broken")
	file.close()
	loaded = S.load_slot(slot)
	check(S.used_backup and int(loaded.gold)==int(c.gold)-33,"corrupt primary backup recovery")
	file = FileAccess.open(path,FileAccess.WRITE)
	file.store_string('{"version":999}')
	file.close()
	check(S.load_slot(slot).is_empty(),"future version refused even with backup")
	check(not S.save_slot(slot,c),"future save protected from overwrite")
	cleanup_slot(slot)
	check(S.load_slot(slot).is_empty(),"missing returns empty")
	return true

func cleanup_slot(slot: String) -> void:
	for suffix: String in ["",".bak",".tmp"]:
		var path: String = S.slot_path(slot)+suffix
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func test_outcomes() -> bool:
	for difficulty: String in ["easy","normal","hard"]:
		var rescue: Dictionary=arena()
		rescue.difficulty=difficulty
		var hero: Dictionary=add_unit(rescue,"shen","swordsman","player",2,2)
		var optional: Dictionary=add_unit(rescue,"ruan","rogue","player",3,2)
		add_unit(rescue,"opponent","knight","enemy",8,8)
		optional.hp=0
		optional.down=1
		optional.ready_at=0
		rescue.active_id=hero.id
		C.end_turn(rescue)
		check(optional.removed,"expired optional ally removed")
		check(optional.dead==(difficulty!="easy"),"optional ally permadeath by difficulty")
	for i in range(5):
		var c: Dictionary = C.new_campaign("easy")
		c.chapter = i
		c.route = "order" if i>=2 else ""
		var b: Dictionary = C.create_battle(c,i)
		for u: Dictionary in b.units:
			if u.team=="player":
				u.hp = 0
		check(C.outcome(b)=="defeat","all party down defeat map%d"%i)
		check(not C.finish_battle(c,b).ok and int(c.chapter)==i,"defeat never advances chapter")
	var b: Dictionary = arena()
	var a: Dictionary = add_unit(b,"hero","swordsman","player",2,2)
	var e: Dictionary = add_unit(b,"foe","swordsman","enemy",5,5)
	e.hp = 0
	e.down = 3
	check(C.outcome(b)=="victory","downed enemy does not delay rout")
	return true

func test_edges() -> bool:
	var b: Dictionary = arena()
	var mage: Dictionary = add_unit(b,"area_mage","mage","player",4,4)
	var primary: Dictionary = add_unit(b,"area_primary","knight","enemy",4,1)
	var secondary: Dictionary = add_unit(b,"area_secondary","knight","enemy",5,1)
	b.active_id = mage.id
	C.tile(b,4,4).h = 3
	mage.mp = 8
	var p: Dictionary = C.preview(b,mage,secondary,"flame_ring",true)
	var area: Dictionary = C._area_preview(b,mage,secondary,primary,"flame_ring")
	check(p.damage==area.damage,"AOE retains caster height and direction")
	var old_hp: int = secondary.hp
	var cast: Dictionary = C.perform_action(b,mage,primary,"flame_ring")
	var has_secondary: bool = false
	for event: Dictionary in cast.events:
		if event.type=="hit" and event.target==secondary.id:
			has_secondary = true
	check(cast.ok and int(mage.mp)==0 and has_secondary,"AOE processes secondaries after exact MP spend")
	check(int(secondary.hp)<=old_hp,"AOE never heals enemy")
	b = arena()
	var a: Dictionary = add_unit(b,"card_actor","swordsman","player",4,4)
	add_unit(b,"card_enemy","swordsman","enemy",9,9)
	b.active_id = a.id
	b.cards = [{"x":5,"z":4,"type":"power"}]
	var before_strength: int = C.stats(a).str
	check(C.move_unit(b,a,5,4).ok and int(C.stats(a).str)==before_strength+3,"card pickup boosts stat")
	check(b.cards.is_empty(),"picked card removed")
	b = arena()
	a = add_unit(b,"status_actor","swordsman","player",4,4)
	var enemy: Dictionary = add_unit(b,"status_enemy","knight","enemy",9,9)
	enemy.ready_at = 999
	a.status.poison = 2
	a.status.stun = 1
	var hp: int = a.hp
	C._advance(b)
	check(int(a.hp)==hp-2*roundi(float(C.stats(a).hp)*0.08),"poison ticks at own WT only")
	check(not a.status.has("stun") and int(a.ready_at)>100,"stun skips one WT action")
	a.status.haste = 1
	b.active_id = a.id
	var time: int = b.time
	C.end_turn(b)
	check(int(a.ready_at)==time+roundi(float(roundi(float(C.wt(a))*0.7))*0.8),"wait and haste WT stack")
	b = arena()
	a = add_unit(b,"gate_actor","knight","player",4,4)
	enemy = add_unit(b,"gate_enemy","knight","enemy",9,9)
	# Separate objective fixture: the real campaign exercises moving to the actual gate.
	b.map = D.make_map(3)
	C.place(a,12,7)
	C.place(enemy,1,1)
	b.goal = {"type":"gate","boss_id":enemy.id,"gate_count":0,"rescued":0}
	b.level_index = 3
	enemy.ready_at = 99999
	b.active_id = a.id
	C.end_turn(b)
	check(int(b.goal.gate_count)==1,"gate first player action")
	C.place(a,11,7)
	C.outcome(b)
	check(int(b.goal.gate_count)==0,"leaving gate immediately breaks consecutive occupation")
	C.place(a,12,7)
	for i in range(3):
		C.end_turn(b)
	check(C.outcome(b)=="victory" and C.living(enemy),"gate alternative victory without boss kill")
	var c: Dictionary = C.new_campaign("hard")
	c.chapter = 2
	c.route = "order"
	b = C.create_battle(c,2)
	check(int(b.rewinds_left)==1,"hard rewind budget")
	var normals: Dictionary = C.new_campaign("normal")
	normals.chapter = 2
	normals.route = "order"
	var normal_b: Dictionary = C.create_battle(normals,2)
	var hard_boss: Dictionary = C.unit_by_id(b,"captain")
	var normal_boss: Dictionary = C.unit_by_id(normal_b,"captain")
	check(int(hard_boss.base.str)==int(normal_boss.base.str)+2,"hard enemy attribute bonus")
	for u: Dictionary in b.units:
		if u.team=="neutral":
			u.hp = 0
			u.down = 3
	check(C.outcome(b).is_empty(),"downed civilians still revivable")
	var removed_count: int = 0
	for u: Dictionary in b.units:
		if u.team=="neutral" and removed_count<2:
			u.removed = true
			removed_count += 1
	check(C.outcome(b)=="defeat","irrecoverable escort objective defeat on hard")
	c = C.new_campaign("hard")
	b = C.create_battle(c,0)
	b.rewinds_left = 0
	var hard_enemy: Dictionary = C.unit_by_id(b,"enemy_0_0")
	var hard_strength: int = hard_enemy.base.str
	var snapshot: Dictionary = b.duplicate(true)
	snapshot.erase("history")
	snapshot.erase("rewinds_left")
	b.history = [snapshot]
	check(C.lower_difficulty(c,b,"normal").ok,"lower hard to normal")
	check(c.difficulty=="normal" and b.difficulty=="normal" and int(b.rewinds_left)==2,"lowering grants only budget difference")
	check(int(hard_enemy.base.str)==hard_strength-2,"lowering removes hard attribute modifier")
	check(C.rewind(b).ok and b.difficulty=="normal" and int(b.rewinds_left)==1,"rewind cannot undo difficulty or refund uses")
	check(int(C.unit_by_id(b,"enemy_0_0").base.str)==hard_strength-2,"rewound enemy keeps lowered attributes")
	check(C.lower_difficulty(c,b,"easy").ok and int(b.rewinds_left)==6,"second lowering grants remaining difference")
	check(not C.lower_difficulty(c,b,"normal").ok,"cannot raise difficulty through lower API")
	b = arena()
	a = add_unit(b,"damage_player","swordsman","player",4,4)
	enemy = add_unit(b,"damage_enemy","swordsman","enemy",4,3)
	a.element = "none"
	enemy.element = "none"
	a.facing = 0
	enemy.facing = 2
	var ordinary: Dictionary = C.preview(b,enemy,a)
	b.difficulty = "hard"
	var hard: Dictionary = C.preview(b,enemy,a)
	check(int(hard.damage)>int(ordinary.damage),"hard enemy damage formula")
	b.difficulty = "normal"
	var hit_enemy: int = C.preview(b,a,enemy).damage
	var hit_player: int = C.preview(b,enemy,a).damage
	note("BALANCE level1 normal basic enemy hits=%d hero survival hits=%d" % [ceili(float(enemy.hp)/float(hit_enemy)),ceili(float(a.hp)/float(hit_player))])
	check(ceili(float(enemy.hp)/float(hit_enemy))>=3 and ceili(float(enemy.hp)/float(hit_enemy))<=5,"normal enemy three to five hits")
	check(ceili(float(a.hp)/float(hit_player))>=5 and ceili(float(a.hp)/float(hit_player))<=8,"normal player five to eight hits")
	c = C.new_campaign()
	c.gold = 1000
	a = C.roster_unit(c,"shen")
	a.hp -= 50
	var hurt_hp: int = a.hp
	check(C.buy(c,"life_charm").ok and C.equip_item(c,a.id,"life_charm").ok,"accessory equip")
	check(int(a.hp)==hurt_hp,"equipping vitality does not heal")
	var strength: int = C.stats(a).str
	check(C.change_class(c,a.id,"mage").ok,"incompatible class transition")
	check(int(c.inventory.get("iron_sword",0))==1 and int(c.inventory.get("light_armor",0))==1,"incompatible gear returned without loss")
	check(C.change_class(c,a.id,"swordsman").ok and C.equip_item(c,a.id,"iron_sword").ok and C.equip_item(c,a.id,"light_armor").ok,"equipment recovered on class return")
	check(int(C.stats(a).str)==strength,"class return derived attributes stable")
	C.grant_xp(a,100000)
	check(int(a.level)==12 and int(a.xp)==0,"level cap")
	c.phase = "camp"
	C.allocate(c,a.id,"str")
	var points: int = a.points
	check(C.reset_points(c,a.id).ok and int(a.points)==points+1,"reset returns allocated points")
	return true

func prepare_camp(c: Dictionary) -> void:
	for u: Dictionary in c.roster:
		if u.get("departed",false) or u.get("dead",false):
			continue
		var attr: String = "spi" if u.class_id=="cleric" else "int" if u.class_id=="mage" else "str" if u.class_id in ["swordsman","knight","oath"] else "dex"
		while int(u.points)>0:
			if not C.allocate(c,u.id,attr).ok:
				break
		var class_skills: Array = D.CLASSES[u.class_id].skills
		# Give the healer offensive options; damage skills before rank upgrades.
		for index in [1,2,3,0]:
			C.learn_skill(c,u.id,class_skills[index])
		if int(c.chapter)>=2:
			var weapon: String = {"swordsman":"steel_sword","knight":"steel_spear","archer":"war_bow","mage":"sage_staff","cleric":"sage_staff","rogue":"steel_dagger","oath":"steel_spear","star":"war_bow"}[u.class_id]
			if int(c.gold)>=int(D.ITEMS[weapon].price)+140 and C.buy(c,weapon).ok:
				C.equip_item(c,u.id,weapon)
	while int(c.inventory.get("potion",0))<6 and int(c.gold)>=35:
		C.buy(c,"potion")
	while int(c.inventory.get("revive_item",0))<2 and int(c.gold)>=85:
		C.buy(c,"revive_item")

func test_story_battles() -> bool:
	var harbor: Dictionary = arena()
	var hero: Dictionary = add_unit(harbor,"shen","swordsman","player",2,2)
	add_unit(harbor,"foe","swordsman","enemy",8,8)
	harbor.active_id = hero.id
	C.end_turn(harbor)
	check(not harbor.flags.get("event1",false),"harbor dialogue waits for the second player action")
	harbor.active_id = hero.id
	C.end_turn(harbor)
	check(harbor.flags.get("event1",false),"harbor dialogue unlocks after the second player action")

	var canyon: Dictionary = arena()
	canyon.level_index = 1
	canyon.goal.type = "boss"
	canyon.goal.boss_id = "pei"
	var attacker: Dictionary = add_unit(canyon,"shen","swordsman","player",2,2)
	var boss: Dictionary = add_unit(canyon,"pei","knight","enemy",3,2)
	canyon.active_id = attacker.id
	var damage: int = int(C.preview(canyon,attacker,boss).damage)
	boss.hp = int(C.stats(boss).hp) / 2 + 1
	canyon.rng = 0
	check(damage>1,"canyon attack can cross the halfway threshold")
	var r: Dictionary = C.perform_action(canyon,attacker,boss)
	check(r.ok and canyon.flags.get("event2",false),"a strike that crosses half health unlocks the canyon scene")

	for route: String in ["order","chaos"]:
		var c: Dictionary = C.new_campaign("normal")
		c.chapter = 2
		C.choose_route(c,route)
		c.chapter = 3
		var fort: Dictionary = C.create_battle(c,3)
		var friend_id: String = "tang" if route=="order" else "lu"
		var companion_id: String = "su" if route=="order" else "ye"
		var promotion: String = "oath" if route=="order" else "star"
		var old_friend: Dictionary = C.unit_by_id(fort,friend_id)
		check(fort.goal.boss_id=="pei" and not old_friend.boss,"Herbert commands and former ally remains a regular opponent")
		var boss_path: Dictionary = fort.duplicate(true)
		var striker: Dictionary = C.unit_by_id(boss_path,"shen")
		var herbert: Dictionary = C.unit_by_id(boss_path,"pei")
		C.place(striker,int(herbert.x),int(herbert.z)+1)
		boss_path.active_id = striker.id
		boss_path.rng = 0
		var wound: Dictionary = C.perform_action(boss_path,striker,herbert)
		check(wound.ok and herbert.hp<C.stats(herbert).hp and boss_path.flags.get("event4",false) and boss_path.goal.gate_count==0,"wounding Herbert triggers the scene without occupying the gate")
		old_friend.hp = 0
		check(C.outcome(fort).is_empty(),"defeating the former ally does not win the fortress")
		var guard: Dictionary = C.unit_by_id(fort,"shen")
		C.place(guard,12,7)
		fort.active_id = guard.id
		C.end_turn(fort)
		check(int(fort.goal.gate_count)==1 and fort.flags.get("event4",false),"first gate occupation triggers the fortress scene")
		var companion: Dictionary = C.unit_by_id(fort,companion_id)
		C.apply_fort_promotion(fort)
		var promoted: Dictionary = companion.duplicate(true)
		C.apply_fort_promotion(fort)
		check(companion.class_id==promotion and companion==promoted,"story promotion applies once")
		C.unit_by_id(fort,"pei").hp=0
		check(C.finish_battle(c,fort).ok and C.roster_unit(c,companion_id).class_id==promotion,"fortress boss victory persists promotion")
		check(C.roster_unit(c,friend_id).departed and not C.roster_unit(c,friend_id).dead,"former ally survives and stays off the roster")
	return true

func test_campaigns() -> bool:
	for difficulty: String in ["easy","normal"]:
		for route: String in ["order","chaos"]:
			var c: Dictionary = C.new_campaign(difficulty)
			for index in range(5):
				if index==2:
					check(C.choose_route(c,route).ok,"real progression route "+route)
					check(C.roster_unit(c,"shen").alignment==route,"choice changes hero alignment")
					var departed: String = "tang" if route=="order" else "lu"
					check(C.roster_unit(c,departed).departed and not c.deployed.has(departed),"route departure")
					check(c.deployed.has("su" if route=="order" else "ye"),"route join")
				prepare_camp(c)
				var b: Dictionary = C.create_battle(c,index)
				check(not b.is_empty(),"campaign map created")
				if b.is_empty():
					break
				if index==3:
					check(b.goal.boss_id=="pei","Herbert commands both routes")
				var actions: int = 0
				while C.outcome(b).is_empty() and actions<650:
					var active: Dictionary = C.active_unit(b)
					check(C.living(active),"scheduled live actor")
					var action: Dictionary = C.ai_turn(b)
					check(action.ok,"AI legal full action")
					if index==3:
						C.apply_fort_promotion(b)
					actions += 1
					b.events = []
					if actions%100==0:
						note("progress %s map%d action%d players=%s" % [route,index+1,actions,str(_health(b))])
				note("CAMPAIGN %s %s map%d outcome=%s actions=%d time=%d roster=%s" % [difficulty,route,index+1,C.outcome(b),actions,b.time,str(_health(b))])
				check(C.outcome(b)=="victory","legal AI victory %s map%d"%[route,index+1])
				if C.outcome(b)!="victory":
					break
				if index==2:
					check(int(b.goal.rescued)>=2,"two civilians safely rescued")
					check(b.flags.get("recruited_ruan",false),"recruit through actual persuade")
				if index==4:
					check(b.flags.get("boss_phase2",false),"two boss phases naturally fought")
				check(C.finish_battle(c,b).ok,"finish victorious stage")
				check(int(c.chapter)==index+1,"chapter progresses once")
				check(not C.finish_battle(c,b).ok,"no duplicate reward")
				if index==1:
					check(not C.roster_unit(c,"chi").is_empty(),"chi joins after second victory")
				if index==2:
					check(c.flags.get("recruited",false),"recruit persistence flag")
					check(c.flags.villagers.size()==3 and c.flags.villagers.values().count("evacuated")==int(b.goal.rescued),"each villager outcome persists")
				check(S.save_slot("test_campaign",c),"campaign boundary save")
				c = S.load_slot("test_campaign")
				check(not c.is_empty(),"continue real campaign from save")
			check(int(c.chapter)==5 and c.phase=="ending" and c.flags.get("ending","")==route,"complete ending "+route)
			cleanup_slot("test_campaign")
	return true

func _health(b: Dictionary) -> Array:
	var health: Array = []
	for u: Dictionary in b.units:
		if u.team=="player" or u.boss:
			health.append("%s:%d/%d@%d,%d" % [u.id,u.hp,C.stats(u).hp,u.x,u.z])
	return health
