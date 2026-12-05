class_name Core
extends RefCounted

const D = preload("res://game/data.gd")
const DIRS: Array[Vector2i] = [Vector2i(0,-1),Vector2i(1,0),Vector2i(0,1),Vector2i(-1,0)]

static func result(ok: bool, reason: String = "", events: Array = []) -> Dictionary:
	return {"ok":ok,"reason":reason,"events":events}

static func make_unit(char_id: String, class_id: String = "", level: int = 1, team: String = "player", id: String = "") -> Dictionary:
	var person: Dictionary = D.CHARACTERS.get(char_id, {})
	if class_id.is_empty():
		class_id = person.get("class_id", "swordsman")
	var template: Dictionary = D.CLASSES[class_id]
	var base: Dictionary = template.base.duplicate(true)
	var growth: Dictionary = {}
	var allocated: Dictionary = {}
	for attribute: String in D.ATTRIBUTES:
		base[attribute] += int(person.get("bonus", {}).get(attribute, 0))
		growth[attribute] = int(template.growth[attribute]) * (level - 1)
		allocated[attribute] = 0
	var weapon: String = {"swordsman":"iron_sword","knight":"long_spear","archer":"hunter_bow","mage":"wood_staff","cleric":"wood_staff","rogue":"short_dagger","oath":"long_spear","star":"hunter_bow"}[class_id]
	var armor: String = str(template.armors[0]) + "_armor"
	var skills: Dictionary = {str(template.skills[0]):1}
	if team == "enemy":
		for i in range(mini(4, level)):
			skills[template.skills[i]] = 1
	var u: Dictionary = {"id":id if not id.is_empty() else char_id,"char_id":char_id,"name":person.get("name",template.name),"class_id":class_id,"team":team,"x":0,"z":0,"facing":0,"level":level,"base":base,"growth":growth,"allocated":allocated,"hp":1,"mp":0,"xp":0,"points":0,"sp":maxi(0,level-1),"skills":skills,"skill_spent":{},"equipment":{"weapon":weapon,"armor":armor,"accessory":""},"ready_at":0,"status":{},"down":0,"removed":false,"moved":false,"acted":false,"element":person.get("element","earth"),"alignment":person.get("alignment","neutral"),"ai":"attack","boss":false,"recruitable":false,"dead":false,"retreated":false,"affinity":0}
	var s: Dictionary = stats(u)
	u.hp = s.hp
	u.mp = s.mp
	return u

static func stats(u: Dictionary) -> Dictionary:
	var template: Dictionary = D.CLASSES.get(u.get("class_id","swordsman"), D.CLASSES.swordsman)
	var s: Dictionary = {}
	for attribute: String in D.ATTRIBUTES:
		s[attribute] = int(u.get("base",template.base).get(attribute,0)) + int(u.get("growth",{}).get(attribute,0)) + int(u.get("allocated",{}).get(attribute,0))
	s.power = 0
	s.defense = 0
	s.weight = 0
	s.range = 1
	for item_id: String in u.get("equipment",{}).values():
		if not D.ITEMS.has(item_id):
			continue
		var item: Dictionary = D.ITEMS[item_id]
		s.power += int(item.power)
		s.defense += int(item.defense)
		s.weight += int(item.weight)
		if item.kind == "bow":
			s.range = 5
		for key: String in item.bonus:
			s[key] += int(item.bonus[key])
	var status: Dictionary = u.get("status",{})
	s.str += int(status.get("power_card",0)) * 3
	s.int += int(status.get("magic_card",0)) * 3
	s.agi += int(status.get("speed_card",0)) * 3
	if status.get("swamp",false):
		s.agi -= 2
	for attribute: String in D.ATTRIBUTES:
		s[attribute] = maxi(1, int(s[attribute]))
	s.hp = 70 + int(s.vit) * 5 + int(u.get("level",1)) * 5
	s.mp = 18 + int(s.spi) * 3
	s.move = int(template.move)
	s.jump = int(template.jump)
	if int(status.get("root",0)) > 0:
		s.move = 0
	if int(status.get("slow",0)) > 0:
		s.move = maxi(1, int(s.move)-1)
	if template.passive == "eagle_eye" and s.range > 1:
		s.range += 1
	return s

static func new_campaign(difficulty: String = "normal") -> Dictionary:
	if not ["easy","normal","hard"].has(difficulty):
		difficulty = "normal"
	var roster: Array = []
	for id: String in ["shen","lu","tang","wen"]:
		roster.append(make_unit(id))
	return {"version":1,"chapter":0,"route":"","difficulty":difficulty,"roster":roster,"deployed":["shen","lu","tang","wen"],"inventory":{"potion":6,"revive_item":2},"gold":360,"flags":{},"read":[],"log":[],"phase":"world"}

static func roster_unit(c: Dictionary, id: String) -> Dictionary:
	for u: Dictionary in c.get("roster",[]):
		if u.id == id:
			return u
	return {}

static func unit_by_id(b: Dictionary, id: String) -> Dictionary:
	for u: Dictionary in b.get("units",[]):
		if u.id == id:
			return u
	return {}

static func tile(b: Dictionary, x: int, z: int) -> Dictionary:
	var map: Dictionary = b.map
	if x < 0 or z < 0 or x >= int(map.width) or z >= int(map.height):
		return {}
	return map.tiles[z * int(map.width) + x]

static func living(u: Dictionary) -> bool:
	return not u.is_empty() and not u.get("removed",false) and int(u.get("hp",0)) > 0

static func hostile(a: Dictionary, t: Dictionary) -> bool:
	return (a.team == "enemy") != (t.team == "enemy")

static func occupant(b: Dictionary, x: int, z: int, except_id: String = "") -> Dictionary:
	for u: Dictionary in b.units:
		if living(u) and u.id != except_id and int(u.x) == x and int(u.z) == z:
			return u
	return {}

static func place(u: Dictionary, x: int, z: int) -> void:
	u.x = x
	u.z = z
	u.start_x = x
	u.start_z = z
	u.facing = 2 if u.team == "enemy" else 0

static func create_battle(c: Dictionary, index: int) -> Dictionary:
	if index < 0 or index >= D.LEVELS.size() or index != int(c.chapter):
		return {}
	if index >= 2 and not ["order","chaos"].has(c.route):
		return {}
	var roster: Array = []
	var limit: int = mini(6,4+index)
	for id: String in c.deployed:
		var u: Dictionary = roster_unit(c,id)
		if not u.is_empty() and not u.get("dead",false) and not u.get("departed",false) and roster.size() < limit:
			roster.append(u.duplicate(true))
	var found_hero: bool = false
	for u: Dictionary in roster:
		found_hero = found_hero or u.id == "shen"
	if roster.is_empty() or not found_hero:
		return {}
	var level: Dictionary = D.LEVELS[index]
	var b: Dictionary = {"level_index":index,"map":D.make_map(index),"units":roster,"active_id":"","time":0,"turn":0,"player_turns":0,"rng":7919+index*7919,"history":[],"rewinds_left":{"easy":8,"normal":3,"hard":1}[c.difficulty],"cards":[],"log":[],"events":[],"flags":{},"goal":{"type":level.type,"rescued":0,"gate_count":0,"boss_id":""},"outcome":"","difficulty":c.difficulty,"route":c.route,"inventory":c.inventory.duplicate(true),"gold":0,"chest":level.chest.duplicate(true),"campaign_flags":c.flags.duplicate(true)}
	var spawn: Array = [[4,10],[5,10],[3,10],[4,11],[5,11],[3,11]] if index == 0 else [[4,int(level.height)-3],[5,int(level.height)-3],[3,int(level.height)-3],[4,int(level.height)-2],[5,int(level.height)-2],[3,int(level.height)-2]]
	if index==3:
		spawn = [[11,13],[12,13],[10,13],[11,14],[12,14],[10,14]]
	for i in range(roster.size()):
		var u: Dictionary = roster[i]
		place(u,spawn[i][0],spawn[i][1])
		u.status = {}
		u.removed = false
		u.retreated = false
		u.down = 0
		u.hp = stats(u).hp
		u.mp = stats(u).mp
	var enemies: Array = []
	match index:
		0:
			enemies = [["swordsman",1,4,5,"attack"],["swordsman",1,6,4,"attack"],["swordsman",1,8,5,"defend"],["swordsman",1,9,3,"defend"],["archer",1,8,2,"defend"],["archer",1,10,5,"defend"]]
		1:
			enemies = [["knight",3,7,2,"guard","pei"],["archer",2,4,3,"defend"],["archer",2,9,3,"defend"],["archer",2,11,5,"defend"],["swordsman",2,6,6,"attack"],["swordsman",2,8,7,"attack"],["cleric",2,7,1,"guard"]]
		2:
			enemies = [["knight",3,9,4,"guard","captain"],["swordsman",3,4,5,"attack"],["swordsman",3,9,7,"attack"],["archer",3,11,3,"defend"],["rogue",3,5,7,"attack","ruan"]]
		3:
			var old_friend: String = "tang" if c.route == "order" else "lu"
			enemies = [["knight",5,12,3,"guard","pei"],["knight",4,10,5,"guard"],["knight",4,13,6,"guard"],["knight",4,5,5,"defend"],["archer",4,4,3,"defend"],["archer",4,10,2,"defend"],["cleric",4,12,2,"guard"]]
			if c.route == "order":
				enemies[4] = ["archer",5,4,3,"defend",old_friend]
				enemies[1] = ["swordsman",4,10,5,"defend"]
				enemies[2] = ["knight",4,13,3,"guard"]
			else:
				enemies[1] = ["knight",5,10,5,"guard",old_friend]
		4:
			enemies = [["oath",6,8,1,"guard","qi"],["oath",5,6,5,"guard"],["oath",5,9,5,"guard"],["mage",5,4,4,"defend"],["mage",5,11,4,"defend"],["cleric",5,8,3,"guard"]]
			if roster.size()<=5 and c.difficulty!="hard":
				enemies.remove_at(4)
	for i in range(enemies.size()):
		var row: Array = enemies[i]
		var char_id: String = str(row[5]) if row.size() > 5 else str(row[0])
		var id: String = char_id if row.size() > 5 else "enemy_%d_%d" % [index,i]
		var enemy: Dictionary = make_unit(char_id,str(row[0]),int(row[1]),"enemy",id)
		place(enemy,row[2],row[3])
		enemy.ai = row[4]
		if c.difficulty == "hard":
			enemy.hard_bonus = true
			for attr: String in D.ATTRIBUTES:
				enemy.base[attr] += 2
		if i == 0 and index > 0:
			enemy.boss = true
			b.goal.boss_id = id
			enemy.name = "收债队长" if char_id == "captain" else enemy.name
		if id == "qi":
			enemy.status.shield = 1
		if id == "ruan":
			enemy.recruitable = true
			enemy.affinity = 2
		enemy.hp = stats(enemy).hp
		enemy.mp = stats(enemy).mp
		b.units.append(enemy)
	if index == 2:
		for i in range(D.VILLAGER_NAMES.size()):
			var civilian: Dictionary = make_unit("civilian","cleric",1,"neutral","civilian_%d" % i)
			civilian.name = D.VILLAGER_NAMES[i]
			civilian.skills = {}
			civilian.equipment = {"weapon":"","armor":"cloth_armor","accessory":""}
			place(civilian,2+i,6)
			b.units.append(civilian)
	for u: Dictionary in b.units:
		u.ready_at = wt(u,true)
	c.phase = "battle"
	_advance(b)
	return b

static func wt(u: Dictionary, initial: bool = false) -> int:
	var s: Dictionary = stats(u)
	return maxi(35,(110 if initial else 100)-int(s.agi)*2+int(s.weight)*2+int(D.CLASSES[u.class_id].delay))

static func active_unit(b: Dictionary) -> Dictionary:
	return unit_by_id(b,str(b.get("active_id","")))

static func turn_order(b: Dictionary, count: int = 8) -> Array:
	var candidates: Array = []
	for u: Dictionary in b.units:
		if not u.removed:
			candidates.append({"id":u.id,"ready_at":int(u.ready_at)})
	var queue: Array = []
	for i in range(count):
		candidates.sort_custom(func(a: Dictionary,t: Dictionary) -> bool: return a.ready_at < t.ready_at or a.ready_at == t.ready_at and str(a.id) < str(t.id))
		if candidates.is_empty():
			break
		var chosen: Dictionary = candidates[0]
		queue.append(chosen.duplicate())
		chosen.ready_at += wt(unit_by_id(b,chosen.id))
	return queue

static func reachable(b: Dictionary, u: Dictionary) -> Dictionary:
	if not living(u):
		return {}
	var s: Dictionary = stats(u)
	var maximum: int = 0 if u.moved else int(s.move)
	return _paths(b,u,maximum)

static func _paths(b: Dictionary, u: Dictionary, maximum: int) -> Dictionary:
	var start: String = "%d,%d" % [u.x,u.z]
	var distances: Dictionary = {start:0}
	var nodes: Dictionary = {start:{"x":int(u.x),"z":int(u.z),"cost":0,"path":[]}}
	var frontier: Array = [start]
	var closed: Dictionary = {}
	var jump: int = stats(u).jump
	while not frontier.is_empty():
		var best_i: int = 0
		for i in range(1,frontier.size()):
			if int(distances[frontier[i]]) < int(distances[frontier[best_i]]):
				best_i = i
		var key: String = frontier.pop_at(best_i)
		if closed.has(key):
			continue
		closed[key] = true
		var node: Dictionary = nodes[key]
		var from: Dictionary = tile(b,node.x,node.z)
		for dir: Vector2i in DIRS:
			var x: int = int(node.x)+dir.x
			var z: int = int(node.z)+dir.y
			var t: Dictionary = tile(b,x,z)
			if t.is_empty() or t.type == "deep" or int(t.obstacle)>0 or absi(int(from.h)-int(t.h))>jump:
				continue
			var block: Dictionary = occupant(b,x,z,u.id)
			if not block.is_empty() and hostile(u,block):
				continue
			var cost: int = int(node.cost)+int(D.TERRAINS[t.type].cost)
			var next_key: String = "%d,%d" % [x,z]
			if cost > maximum or cost >= int(distances.get(next_key,999999)):
				continue
			var path: Array = node.path.duplicate(true)
			path.append({"x":x,"z":z})
			distances[next_key] = cost
			nodes[next_key] = {"x":x,"z":z,"cost":cost,"path":path}
			frontier.append(next_key)
	for key: String in nodes.keys():
		var node: Dictionary = nodes[key]
		if key != start and not occupant(b,node.x,node.z,u.id).is_empty():
			nodes.erase(key)
	return nodes

static func move_unit(b: Dictionary, u: Dictionary, x: int, z: int) -> Dictionary:
	if not b.outcome.is_empty() or u.id != b.active_id or u.moved or not living(u):
		return result(false,"当前不能移动")
	var options: Dictionary = reachable(b,u)
	var key: String = "%d,%d" % [x,z]
	if not options.has(key) or (int(u.x)==x and int(u.z)==z):
		return result(false,"目的格不可达")
	var path: Array = options[key].path
	u.x = x
	u.z = z
	u.moved = true
	u.status.swamp = tile(b,x,z).type == "swamp"
	var events: Array = [_event("move",u,u,0,"none")]
	events[0].path = path
	for card: Dictionary in b.cards.duplicate():
		if int(card.x)==x and int(card.z)==z:
			var status_key: String = str(card.type)+"_card"
			u.status[status_key] = int(u.status.get(status_key,0))+1
			b.cards.erase(card)
			events.append(_event("card",u,u,1,card.type))
	if u.team == "player" and not b.flags.get("chest",false) and int(b.chest.x)==x and int(b.chest.z)==z:
		b.flags.chest = true
		b.gold += 80
		if int(b.level_index)==2:
			b.inventory.potion = int(b.inventory.get("potion",0))+2
		events.append(_event("card",u,u,80,"gold"))
	_record(b,events)
	_check_objectives(b)
	return result(true,"",events)

static func distance(a: Dictionary, t: Dictionary) -> int:
	return absi(int(a.x)-int(t.x))+absi(int(a.z)-int(t.z))

static func direction_bonus(a: Dictionary, t: Dictionary) -> Dictionary:
	var dx: int = int(a.x)-int(t.x)
	var dz: int = int(a.z)-int(t.z)
	var facing_vector: Vector2i = DIRS[int(t.facing)%4]
	var dot: int = dx*facing_vector.x+dz*facing_vector.y
	if dot < 0:
		return {"hit":15,"damage":1.25,"side":"back"}
	if dot == 0:
		return {"hit":8,"damage":1.1,"side":"side"}
	return {"hit":0,"damage":1.0,"side":"front"}

static func element_multiplier(attack_element: String, defense_element: String) -> float:
	var defeats: Dictionary = {"wind":"earth","earth":"water","water":"fire","fire":"wind","light":"dark","dark":"light"}
	if defeats.get(attack_element,"") == defense_element:
		return 1.25
	if defeats.get(defense_element,"") == attack_element:
		return 0.8
	return 1.0

static func line_of_sight(b: Dictionary, a: Dictionary, t: Dictionary, bow: bool = false) -> bool:
	var from: Dictionary = tile(b,a.x,a.z)
	var to: Dictionary = tile(b,t.x,t.z)
	if from.is_empty() or to.is_empty():
		return false
	var steps: int = maxi(absi(int(a.x)-int(t.x)),absi(int(a.z)-int(t.z)))*8
	for i in range(1,steps):
		var fraction: float = float(i)/float(steps)
		var x: int = roundi(lerpf(float(a.x),float(t.x),fraction))
		var z: int = roundi(lerpf(float(a.z),float(t.z),fraction))
		if x==int(a.x) and z==int(a.z) or x==int(t.x) and z==int(t.z):
			continue
		var cell: Dictionary = tile(b,x,z)
		var ray_h: float = lerpf(float(from.h)+1.2,float(to.h)+1.2,fraction)
		if bow:
			ray_h += 4.0*fraction*(1.0-fraction)*2.0
		if float(cell.h)+float(cell.obstacle) > ray_h:
			return false
	return true

static func preview(b: Dictionary, u: Dictionary, target: Dictionary, skill_id: String = "attack", area_hit: bool = false) -> Dictionary:
	var p: Dictionary = {"valid":false,"reason":"","hit":0,"damage":0,"heal":0,"kill":false,"range":0,"critical":5,"element":"none"}
	if not D.SKILLS.has(skill_id) or target.is_empty() or not living(u) or target.get("removed",false):
		p.reason = "无效单位或技能"
		return p
	var skill: Dictionary = D.SKILLS[skill_id]
	if not ["attack","persuade","potion","revive_item"].has(skill_id) and not u.skills.has(skill_id):
		p.reason = "尚未学习此技能"
		return p
	if not area_hit and int(u.mp)<int(skill.mp):
		p.reason = "MP不足"
		return p
	var item_id: String = "potion" if skill_id=="potion" else str(skill.get("item",""))
	if not item_id.is_empty() and (u.team != "player" or int(b.inventory.get(item_id,0))<=0):
		p.reason = "背包药品不足"
		return p
	var kind: String = skill.type
	var offensive: bool = kind=="physical" or kind=="magic" or kind=="persuade"
	if offensive != hostile(u,target):
		p.reason = "目标阵营不符"
		return p
	if kind=="revive":
		if int(target.hp)>0 or int(target.down)<=0 or not occupant(b,target.x,target.z).is_empty():
			p.reason = "目标不可复苏或格子被占用"
			return p
	elif int(target.hp)<=0:
		p.reason = "目标已倒地"
		return p
	if kind=="persuade" and (not target.get("recruitable",false) or u.team!="player"):
		p.reason = "此人不能被说服"
		return p
	var us: Dictionary = stats(u)
	var ts: Dictionary = stats(target)
	var from: Dictionary = tile(b,u.x,u.z)
	var to: Dictionary = tile(b,target.x,target.z)
	if from.is_empty() or to.is_empty():
		p.reason = "目标不在地图中"
		return p
	var height_delta: int = int(from.h)-int(to.h)
	var bow: bool = bool(skill.get("bow",false)) or skill_id=="attack" and int(us.range)>1
	var range_max: int = int(us.range) if skill_id=="attack" else int(skill.range)
	if bow:
		if skill_id!="attack" and D.CLASSES[u.class_id].passive=="eagle_eye":
			range_max += 1
		range_max += int(height_delta/2) if height_delta>=0 else maxi(-2,int(floor(float(height_delta)/2.0)))
		range_max = maxi(1,range_max)
	p.range = range_max
	if not area_hit and distance(u,target)>range_max:
		p.reason = "超出射程"
		return p
	if not area_hit and kind=="physical" and range_max==1 and absi(height_delta)>2:
		p.reason = "近战高度差过大"
		return p
	if not area_hit and (bow or skill.get("los",false)) and not line_of_sight(b,u,target,bow):
		p.reason = "射线被地形或障碍遮挡"
		return p
	p.valid = true
	p.hit = 100
	p.critical = 0 if not offensive or kind=="persuade" else 5
	p.element = str(u.element) if skill.element=="weapon" else str(skill.element)
	var rank: int = int(u.skills.get(skill_id,1))
	var rank_scale: float = 1.0+float(rank-1)*0.15
	if kind=="persuade":
		p.hit = clampi(roundi(20.0+(1.0-float(target.hp)/float(ts.hp))*60.0+(15.0 if u.alignment==target.alignment else 0.0)+float(target.get("affinity",0))*5.0),15,95)
		if b.difficulty=="easy" and float(target.hp)/float(ts.hp)<=0.4:
			p.hit = 100
		return p
	if kind=="revive":
		p.heal = roundi(float(ts.hp)*float(skill.power))
		return p
	if kind=="heal" or kind=="item_heal":
		var heal_amount: float = float(skill.power)
		if kind=="heal":
			heal_amount = (heal_amount+float(us.spi)*1.5)*rank_scale
			if D.CLASSES[u.class_id].passive=="mercy":
				heal_amount *= 1.15
		p.heal = mini(int(ts.hp)-int(target.hp),roundi(heal_amount))
		if int(p.heal)<=0:
			p.valid = false
			p.reason = "目标生命已满"
		return p
	if kind=="buff":
		if int(target.status.get(skill.effect,0))>0:
			p.valid = false
			p.reason = "目标已有该状态"
		return p
	var direction: Dictionary = direction_bonus(u,target)
	var evade: float = float(D.TERRAINS[to.type].evade)
	if to.type=="forest" and D.CLASSES[u.class_id].passive=="star_sight":
		evade *= 0.5
	var weather_hit: int = (-8 if b.map.weather=="rain" else -5 if b.map.weather=="snow" else 0) if bow else 0
	p.hit = clampi(roundi(90.0+(float(us.dex)-float(ts.agi))*1.1-evade+float(height_delta)*3.0+float(direction.hit)+float(weather_hit)+float(skill.get("accuracy",0))),30,100)
	var raw: float = float(skill.power)+float(us.int)*1.8 if kind=="magic" else (18.0+float(us.str)*1.8+float(us.power))*float(skill.power)
	var damage: float = raw*40.0/(40.0+float(ts.vit)*1.2+float(ts.defense))*rank_scale
	damage *= float(direction.damage)*clampf(1.0+float(height_delta)*0.05,0.85,1.25)*element_multiplier(p.element,target.element)
	if direction.side=="back" and D.CLASSES[u.class_id].passive=="shadow":
		damage *= 1.15
	if b.map.weather=="rain":
		damage *= 0.85 if p.element=="fire" else 1.15 if p.element=="water" else 1.0
	if b.map.weather=="snow" and p.element=="fire":
		damage *= 1.1
	if to.type=="shallow" and p.element=="water":
		damage *= 1.15
	if to.type=="snow" and p.element=="fire":
		damage *= 1.1
	if D.CLASSES[target.class_id].passive=="armor":
		damage *= 0.9
	if D.CLASSES[target.class_id].passive=="unyielding" and float(target.hp)<float(ts.hp)*0.3:
		damage *= 0.8
	if int(target.status.get("shield",0))>0:
		damage *= 0.7
	if b.difficulty=="easy":
		damage *= 0.5 if u.team=="enemy" else 1.4
	elif b.difficulty=="normal":
		damage *= 0.8 if u.team=="enemy" else 1.15
	elif b.difficulty=="hard" and u.team=="enemy":
		damage *= 1.1
	p.damage = maxi(1,roundi(damage))
	p.kill = int(p.damage)>=int(target.hp)
	return p

static func action_range(b: Dictionary, u: Dictionary, skill_id: String = "attack") -> Dictionary:
	var cells: Dictionary = {}
	if not living(u) or u.get("acted",false) or not D.SKILLS.has(skill_id):
		return cells
	var skill: Dictionary = D.SKILLS[skill_id]
	var target: Dictionary = u.duplicate(true)
	target.id = "range_preview_target"
	target.team = ("player" if u.team=="enemy" else "enemy") if skill.type in ["physical","magic","persuade"] else u.team
	target.recruitable = true
	target.hp = 1
	target.down = 0
	target.status = {}
	if skill.type=="revive":
		target.hp = 0
		target.down = 3
	for cell: Dictionary in b.map.tiles:
		target.x = cell.x
		target.z = cell.z
		# Occupied cells are valid revive targets only when the living occupant is absent.
		var p: Dictionary = preview(b,u,target,skill_id)
		if p.valid:
			cells["%d,%d" % [cell.x,cell.z]] = {"x":int(cell.x),"z":int(cell.z)}
	return cells

static func best_attack_plan(b: Dictionary, u: Dictionary, target: Dictionary, skill_id: String = "attack") -> Dictionary:
	var direct: Dictionary = preview(b, u, target, skill_id)
	if bool(direct.get("valid", false)):
		return {"valid": true, "needs_move": false, "move_to": {"x": int(u.x), "z": int(u.z)}, "path": [], "cost": 0, "preview": direct, "reason": ""}
	if bool(u.get("moved", false)) or bool(u.get("acted", false)) or not living(u):
		return {"valid": false, "needs_move": false, "move_to": {}, "path": [], "cost": 0, "preview": direct, "reason": str(direct.get("reason", "目标不在范围内"))}
	var reaches: Dictionary = reachable(b, u)
	var orig_x: int = int(u.x)
	var orig_z: int = int(u.z)
	var best_score: float = -1e18
	var best_plan: Dictionary = {}
	for cell_var: Variant in reaches.values():
		var cell: Dictionary = cell_var
		var cx: int = int(cell.x)
		var cz: int = int(cell.z)
		if cx == orig_x and cz == orig_z:
			continue
		if not occupant(b, cx, cz, str(u.id)).is_empty():
			continue
		u.x = cx
		u.z = cz
		var p: Dictionary = preview(b, u, target, skill_id)
		if bool(p.get("valid", false)):
			var score: float = (10000.0 if bool(p.get("kill", false)) else 0.0) + float(int(p.get("damage", 0))) * 10.0 + float(int(p.get("heal", 0))) * 10.0 + float(int(p.get("hit", 0))) * 3.0 - float(int(cell.get("cost", 0))) * 15.0
			if score > best_score:
				best_score = score
				best_plan = {"valid": true, "needs_move": true, "move_to": {"x": cx, "z": cz}, "path": cell.get("path", []), "cost": int(cell.get("cost", 0)), "preview": p, "reason": ""}
	u.x = orig_x
	u.z = orig_z
	if not best_plan.is_empty():
		return best_plan
	return {"valid": false, "needs_move": false, "move_to": {}, "path": [], "cost": 0, "preview": direct, "reason": str(direct.get("reason", "移动后仍无法触及目标"))}

static func lower_difficulty(c: Dictionary, b: Dictionary, difficulty: String) -> Dictionary:
	var ranks: Dictionary = {"easy":0,"normal":1,"hard":2}
	var old: String = str(b.get("difficulty",c.get("difficulty","normal")))
	if not ranks.has(difficulty) or not ranks.has(old) or int(ranks[difficulty])>=int(ranks[old]):
		return result(false,"只能降低难度")
	c.difficulty = difficulty
	if b.is_empty():
		return result(true)
	var budgets: Dictionary = {"easy":8,"normal":3,"hard":1}
	b.rewinds_left += int(budgets[difficulty])-int(budgets[old])
	_adjust_difficulty_state(b,old,difficulty)
	for snapshot: Dictionary in b.history:
		_adjust_difficulty_state(snapshot,old,difficulty)
	return result(true)

static func _adjust_difficulty_state(b: Dictionary, old: String, difficulty: String) -> void:
	b.difficulty = difficulty
	if old!="hard":
		return
	for u: Dictionary in b.units:
		# Only initial enemy units receive the hard bonus; recruits retain it after persuasion.
		if u.get("hard_bonus",false):
			for attribute: String in D.ATTRIBUTES:
				u.base[attribute] -= 2
			u.hard_bonus = false
			u.hp = mini(int(u.hp),int(stats(u).hp))
			u.mp = mini(int(u.mp),int(stats(u).mp))

static func _random(b: Dictionary, maximum: int = 100) -> int:
	b.rng = (int(b.rng)*48271)%2147483647
	return int(b.rng)%maximum

static func _event(type: String, actor: Dictionary, target: Dictionary, amount: int = 0, element: String = "none") -> Dictionary:
	return {"type":type,"actor":actor.get("id",""),"target":target.get("id",""),"amount":amount,"element":element}

static func _record(b: Dictionary, events: Array) -> void:
	b.events.append_array(events)
	for event: Dictionary in events:
		b.log.append(event.duplicate(true))
	if b.log.size()>300:
		b.log = b.log.slice(b.log.size()-300)

static func _down(b: Dictionary, u: Dictionary, attacker: Dictionary, events: Array) -> void:
	if u.get("id", "") == b.goal.get("boss_id", ""):
		if int(b.level_index) == 1 and int(u.hp) * 2 <= int(stats(u).hp):
			b.flags.event2 = true
		if int(b.level_index) == 3:
			b.flags.event4 = true
	if int(u.hp)>0 or u.removed:
		return
	if u.id=="qi" and not b.flags.get("boss_phase2",false):
		b.flags.boss_phase2 = true
		b.flags.event5 = true
		u.hp = roundi(float(stats(u).hp)*0.75)
		u.element = "dark"
		u.status = {}
		u.skills.grey_judgment = 1
		u.mp = stats(u).mp
		events.append(_event("phase",u,u,2,"fire"))
		return
	u.hp = 0
	u.down = 3
	events.append(_event("down",attacker,u,3))
	if attacker.team=="player":
		grant_xp(attacker,25)
	if u.team=="enemy" and _random(b)<30:
		var card_type: String = ["power","magic","speed"][_random(b,3)]
		b.cards.append({"x":int(u.x),"z":int(u.z),"type":card_type})

static func perform_action(b: Dictionary, u: Dictionary, target: Dictionary, skill_id: String = "attack") -> Dictionary:
	if not b.outcome.is_empty() or u.id!=b.active_id or u.acted or not living(u):
		return result(false,"当前不能行动")
	var p: Dictionary = preview(b,u,target,skill_id)
	if not p.valid:
		return result(false,p.reason)
	var skill: Dictionary = D.SKILLS[skill_id]
	var kind: String = skill.type
	var events: Array = [_event("attack" if skill_id=="attack" else "cast",u,target,0,p.element)]
	u.acted = true
	u.mp -= int(skill.mp)
	if skill_id=="potion" or skill_id=="revive_item":
		b.inventory[skill_id] -= 1
	if kind=="persuade":
		if _random(b)<int(p.hit):
			target.team = "player"
			target.recruitable = false
			target.status = {}
			b.flags.recruited_ruan = true
			b.flags.event3 = true
			events.append(_event("recruit",u,target,1))
		else:
			events.append(_event("recruit",u,target,0))
		_record(b,events)
		return result(true,"",events)
	var targets: Array = [target]
	if int(skill.get("aoe",0))>0:
		for other: Dictionary in b.units:
			if other.id!=target.id and living(other) and hostile(u,other)==hostile(u,target) and distance(other,target)<=int(skill.aoe):
				targets.append(other)
	var earned: bool = false
	for victim: Dictionary in targets:
		var prediction: Dictionary = p if victim.id==target.id else _area_preview(b,u,victim,target,skill_id)
		if not prediction.valid:
			continue
		if kind=="heal" or kind=="item_heal" or kind=="revive":
			victim.hp = mini(int(stats(victim).hp),int(victim.hp)+int(prediction.heal))
			victim.down = 0
			if kind=="revive": events.append(_event("revive",u,victim,prediction.heal,prediction.element))
			events.append(_event("heal",u,victim,prediction.heal,prediction.element))
			earned = true
		elif kind=="buff":
			victim.status[skill.effect] = 1
			events.append(_event("cast",u,victim,1,prediction.element))
			earned = true
		elif _random(b)<int(prediction.hit):
			var amount: int = int(prediction.damage)
			if _random(b)<int(prediction.critical):
				amount = roundi(float(amount)*1.5)
				events.append(_event("critical",u,victim,amount,prediction.element))
			victim.status.erase("shield")
			victim.hp = maxi(0,int(victim.hp)-amount)
			events.append(_event("hit",u,victim,amount,prediction.element))
			earned = true
			var effect: String = skill.get("effect","")
			if living(victim) and not effect.is_empty():
				if effect=="push":
					_push(b,u,victim,events)
				elif effect=="taunt":
					victim.status.taunt = u.id
				else:
					victim.status[effect] = 3 if effect=="poison" else 1
			_down(b,victim,u,events)
			if living(victim) and D.CLASSES[victim.class_id].passive=="counter" and kind=="physical" and distance(u,victim)==1:
				var counter_damage: int = maxi(1,roundi(float(amount)*0.2))
				u.hp = maxi(0,int(u.hp)-counter_damage)
				events.append(_event("hit",victim,u,counter_damage,"none"))
				_down(b,u,victim,events)
		else:
			events.append(_event("hit",u,victim,0,prediction.element))
	if earned and u.team=="player":
		var before_level: int = u.level
		grant_xp(u,12)
		if int(u.level)>before_level:
			events.append(_event("level",u,u,u.level))
	if int(b.level_index)==0 and not b.flags.get("tutorial_attack",false):
		b.flags.tutorial_attack = true
	_record(b,events)
	_check_objectives(b)
	return result(true,"",events)

static func _area_preview(b: Dictionary, u: Dictionary, victim: Dictionary, _center: Dictionary, skill_id: String) -> Dictionary:
	# Secondary hits retain the real attacker's height, direction and attributes.
	return preview(b,u,victim,skill_id,true)

static func _push(b: Dictionary, u: Dictionary, victim: Dictionary, events: Array) -> void:
	var dx: int = int(signi(int(victim.x)-int(u.x)))
	var dz: int = int(signi(int(victim.z)-int(u.z)))
	if dx!=0:
		dz = 0
	var destination: Dictionary = tile(b,int(victim.x)+dx,int(victim.z)+dz)
	if destination.is_empty() or destination.type=="deep" or int(destination.obstacle)>0 or not occupant(b,destination.x,destination.z).is_empty():
		return
	if absi(int(destination.h)-int(tile(b,victim.x,victim.z).h))>2:
		return
	victim.x = destination.x
	victim.z = destination.z
	events.append(_event("move",u,victim,1))

static func end_turn(b: Dictionary, facing: int = 0) -> Dictionary:
	var u: Dictionary = active_unit(b)
	if u.is_empty() or not b.outcome.is_empty():
		return result(false,"战斗已经结束")
	var begin_events: int = b.events.size()
	u.facing = clampi(facing,0,3)
	var delay: int = wt(u)
	if u.moved and u.acted:
		delay += 25
	elif not u.moved and not u.acted:
		delay = roundi(float(delay)*0.7)
	if int(u.status.get("haste",0))>0:
		delay = roundi(float(delay)*0.8)
		u.status.erase("haste")
	for key: String in ["root","slow"]:
		if int(u.status.get(key,0))>0:
			u.status.erase(key)
	u.status.erase("taunt")
	u.ready_at = int(b.time)+maxi(1,delay)
	b.turn += 1
	if u.team=="player":
		b.player_turns += 1
		if int(b.level_index)==0 and int(b.player_turns)>=2:
			b.flags.event1 = true
		if int(b.level_index)==3:
			var guard: Dictionary = occupant(b,12,7)
			if not guard.is_empty() and guard.team=="player":
				b.goal.gate_count += 1
				b.flags.gate_contested = true
				b.flags.event4 = true
				for enemy: Dictionary in b.units:
					if enemy.team=="enemy":
						enemy.ai = "attack"
			else:
				b.goal.gate_count = 0
	if int(b.level_index)==3 and int(b.turn)>=12 and not b.flags.get("reinforced",false):
		b.flags.reinforced = true
		for i in range(2):
			var reinforcement: Dictionary = make_unit("swordsman","swordsman",4,"enemy","reinforcement_%d"%i)
			var found: bool = false
			for z in range(2,6):
				for x in range(6,10):
					if not found and occupant(b,x,z).is_empty() and int(tile(b,x,z).obstacle)==0:
						place(reinforcement,x,z)
						found = true
			if found:
				reinforcement.ready_at = int(b.time)+wt(reinforcement,true)
				b.units.append(reinforcement)
	_check_objectives(b)
	if b.outcome.is_empty():
		_advance(b)
	return result(true,"",b.events.slice(begin_events))

static func _advance(b: Dictionary) -> void:
	for iteration in range(200):
		_check_objectives(b)
		if not b.outcome.is_empty():
			return
		var queue: Array = []
		for u: Dictionary in b.units:
			if not u.removed:
				queue.append(u)
		queue.sort_custom(func(a: Dictionary,t: Dictionary) -> bool: return int(a.ready_at)<int(t.ready_at) or int(a.ready_at)==int(t.ready_at) and str(a.id)<str(t.id))
		if queue.is_empty():
			return
		var u: Dictionary = queue[0]
		b.time = int(u.ready_at)
		b.active_id = u.id
		if int(u.hp)<=0:
			u.down = maxi(0,int(u.down)-1)
			u.ready_at += wt(u)
			if int(u.down)==0:
				u.removed = true
				u.retreated = u.team!="neutral" and (b.difficulty=="easy" or (D.CHARACTERS.has(u.char_id) and u.char_id!="ruan"))
				u.dead = not u.retreated
			continue
		u.moved = false
		u.acted = false
		u.mp = mini(int(stats(u).mp),int(u.mp)+3+(2 if D.CLASSES[u.class_id].passive=="focus" else 0))
		if int(u.status.get("poison",0))>0:
			var poison_damage: int = maxi(1,roundi(float(stats(u).hp)*0.08))
			u.hp = maxi(0,int(u.hp)-poison_damage)
			u.status.poison -= 1
			var poison_events: Array = [_event("hit",u,u,poison_damage,"poison")]
			_down(b,u,u,poison_events)
			_record(b,poison_events)
			if int(u.hp)==0:
				u.ready_at += wt(u)
				continue
		if int(u.status.get("stun",0))>0:
			u.status.erase("stun")
			u.ready_at += wt(u)
			b.turn += 1
			continue
		if u.team=="player":
			var snap: Dictionary = b.duplicate(true)
			snap.erase("history")
			snap.erase("rewinds_left")
			b.history.append(snap)
			if b.history.size()>20:
				b.history.pop_front()
		return

static func rewind(b: Dictionary, steps: int = 1) -> Dictionary:
	if int(b.rewinds_left)<=0 or steps<1 or steps>b.history.size():
		return result(false,"没有可用回溯")
	var left: int = int(b.rewinds_left)-1
	var history: Array = b.history
	var index: int = history.size()-steps
	var state: Dictionary = history[index].duplicate(true)
	var retained: Array = history.slice(0,index+1)
	b.clear()
	b.merge(state)
	b.history = retained
	b.rewinds_left = left
	b.events = []
	return result(true)

static func _check_objectives(b: Dictionary) -> void:
	if not b.outcome.is_empty():
		return
	var players: int = 0
	var enemies: int = 0
	var possible_civilians: int = int(b.goal.get("rescued",0))
	for u: Dictionary in b.units:
		if u.team=="neutral" and not u.removed and not u.get("escaped",false):
			possible_civilians += 1
		if living(u):
			if u.team=="player":
				players += 1
			elif u.team=="enemy":
				enemies += 1
	if b.goal.type=="gate":
		var gate_occupant: Dictionary = occupant(b,12,7)
		if gate_occupant.is_empty() or gate_occupant.team!="player":
			b.goal.gate_count = 0
	if players==0 or b.goal.type=="escort" and possible_civilians<2:
		b.outcome = "defeat"
		return
	var boss: Dictionary = unit_by_id(b,str(b.goal.get("boss_id","")))
	var boss_defeated: bool = not boss.is_empty() and not living(boss)
	match b.goal.type:
		"rout":
			if enemies==0:
				b.outcome = "victory"
		"boss":
			if boss_defeated:
				b.outcome = "victory"
		"escort":
			if boss_defeated and int(b.goal.rescued)>=2:
				b.outcome = "victory"
		"gate":
			if boss_defeated or int(b.goal.gate_count)>=3:
				b.outcome = "victory"
		"final":
			if boss_defeated and b.flags.get("boss_phase2",false):
				b.outcome = "victory"

static func outcome(b: Dictionary) -> String:
	_check_objectives(b)
	return str(b.outcome)

static func _facing_toward(u: Dictionary, t: Dictionary) -> int:
	var dx: int = int(t.x)-int(u.x)
	var dz: int = int(t.z)-int(u.z)
	if absi(dx)>absi(dz):
		return 1 if dx>0 else 3
	return 2 if dz>0 else 0

static func available_skills(u: Dictionary) -> Array:
	var list: Array = ["attack"]
	list.append_array(u.skills.keys())
	if u.team=="player":
		list.append_array(["persuade","potion","revive_item"])
	return list

static func ai_turn(b: Dictionary) -> Dictionary:
	var u: Dictionary = active_unit(b)
	if not living(u) or not b.outcome.is_empty():
		return result(false,"没有可行动单位")
	var begin_events: int = b.events.size()
	if u.team=="neutral":
		var choices: Dictionary = reachable(b,u)
		var best: Dictionary = {"x":u.x,"z":u.z}
		var best_score: float = -9999.0
		for cell: Dictionary in choices.values():
			var score: float = float(cell.z)*10.0-float(absi(int(cell.x)-3))
			for enemy: Dictionary in b.units:
				if living(enemy) and enemy.team=="enemy" and distance(cell,enemy)<=2:
					score -= 12.0
			if score>best_score:
				best = cell
				best_score = score
		if int(best.x)!=int(u.x) or int(best.z)!=int(u.z):
			move_unit(b,u,best.x,best.z)
		if int(u.z)>=int(b.map.height)-2:
			u.removed = true
			u.escaped = true
			b.goal.rescued += 1
		end_turn(b,2)
		return result(true,"",b.events.slice(begin_events))
	var targets: Array = []
	for t: Dictionary in b.units:
		if not t.removed:
			targets.append(t)
	var cells: Dictionary = reachable(b,u)
	var best_action: Dictionary = {}
	var best_value: float = -1.0
	var original_x: int = u.x
	var original_z: int = u.z
	var skills: Array = available_skills(u)
	var boss: Dictionary = unit_by_id(b,str(b.goal.get("boss_id","")))
	var guard_anchor: Dictionary = {"x":u.start_x,"z":u.start_z} if u.boss or not living(boss) else {"x":boss.x,"z":boss.z}
	var cautious: bool = u.team=="player" and (int(stats(u).range)>1 or u.class_id in ["mage","cleric","star"])
	for cell: Dictionary in cells.values():
		if u.team=="enemy" and u.ai=="defend" and distance(cell,{"x":u.start_x,"z":u.start_z})>2:
			continue
		if u.team=="enemy" and u.ai=="guard" and distance(cell,guard_anchor)>(2 if u.boss else 4):
			continue
		u.x = cell.x
		u.z = cell.z
		for skill_id: String in skills:
			if u.acted:
				break
			for t: Dictionary in targets:
				var p: Dictionary = preview(b,u,t,skill_id)
				if not p.valid:
					continue
				var skill: Dictionary = D.SKILLS[skill_id]
				var value: float = 0.0
				if skill.type=="persuade":
					value = 180.0 if int(p.hit)>=75 else 5.0
				elif skill.type=="revive":
					value = float(p.heal)*1.4+80.0
				elif skill.type=="heal" or skill.type=="item_heal":
					value = float(p.heal)*1.25
					if float(t.hp)/float(stats(t).hp)<0.4:
						value += 45.0
					if skill_id=="potion":
						value -= 20.0
				elif skill.type=="buff":
					value = 6.0
				else:
					value = float(mini(int(p.damage),int(t.hp)))*float(p.hit)/100.0
					if p.kill:
						value += 45.0
					value += (1.0-float(t.hp)/float(stats(t).hp))*8.0
					if t.boss:
						value += 8.0
					if t.team=="neutral":
						value *= 0.55
					if u.team=="enemy" and u.ai=="guard" and living(boss) and distance(t,boss)<=4:
						value += 12.0
					if t.recruitable and u.team=="player":
						if int(p.damage)*1.5>=int(t.hp):
							value = -100.0
						else:
							value += 12.0
					if int(skill.get("aoe",0))>0:
						for other: Dictionary in targets:
							if other.id!=t.id and living(other) and hostile(u,other) and distance(other,t)<=int(skill.aoe):
								value += float(p.damage)*0.5
					if skill.get("effect","")=="stun":
						value += 12.0
					if str(u.status.get("taunt",""))==str(t.id):
						value += 65.0
					if u.team=="enemy" and b.difficulty=="hard":
						value *= 1.15
				value -= float(skill.mp)*0.35+float(cell.get("cost",0))*0.25
				value += float(tile(b,u.x,u.z).h)*0.25
				if cautious:
					for threat: Dictionary in targets:
						if living(threat) and hostile(u,threat):
							value -= float(maxi(0,4-distance(u,threat)))*9.0
				if value>best_value:
					best_value = value
					best_action = {"x":int(u.x),"z":int(u.z),"target":t.id,"skill":skill_id}
	u.x = original_x
	u.z = original_z
	if not best_action.is_empty() and best_value>8.0:
		if int(best_action.x)!=original_x or int(best_action.z)!=original_z:
			move_unit(b,u,best_action.x,best_action.z)
		perform_action(b,u,unit_by_id(b,best_action.target),best_action.skill)
	else:
		# Full-grid Dijkstra gives progress around walls, rivers and staircases.
		var paths: Dictionary = _paths(b,u,9999)
		var destination: Dictionary = {}
		var minimum: int = 999999
		var attack_distance: int = int(stats(u).range)
		if u.class_id in ["mage","cleric","star"]:
			attack_distance = maxi(4,attack_distance)
		for t: Dictionary in targets:
			if not living(t) or not hostile(u,t):
				continue
			for candidate: Dictionary in paths.values():
				if distance(candidate,t)>attack_distance or distance(candidate,t)<mini(3,attack_distance):
					continue
				if int(candidate.cost)<minimum and line_of_sight(b,candidate,t,attack_distance>4):
					minimum = int(candidate.cost)
					destination = candidate
		if not destination.is_empty():
			var last: Dictionary = {}
			for step: Dictionary in destination.path:
				var key: String = "%d,%d" % [step.x,step.z]
				if cells.has(key):
					if u.team=="enemy" and u.ai=="defend" and distance(step,{"x":u.start_x,"z":u.start_z})>2:
						continue
					if u.team=="enemy" and u.ai=="guard" and distance(step,guard_anchor)>(2 if u.boss else 4):
						continue
					last = step
			if not last.is_empty() and (int(last.x)!=original_x or int(last.z)!=original_z):
				move_unit(b,u,last.x,last.z)
		# A buff is useful on an approach turn but never replaces reaching combat.
		if not u.acted:
			for skill_id: String in skills:
				if D.SKILLS[skill_id].type=="buff" and preview(b,u,u,skill_id).valid:
					perform_action(b,u,u,skill_id)
					break
	var nearest: Dictionary = {}
	var nearest_distance: int = 9999
	for t: Dictionary in b.units:
		if living(t) and hostile(u,t) and distance(u,t)<nearest_distance:
			nearest = t
			nearest_distance = distance(u,t)
	if b.outcome.is_empty():
		end_turn(b,_facing_toward(u,nearest) if not nearest.is_empty() else int(u.facing))
	return result(true,"",b.events.slice(begin_events))

static func grant_xp(u: Dictionary, amount: int) -> Dictionary:
	u.xp += maxi(0,amount)
	var levels: int = 0
	while int(u.level)<12 and int(u.xp)>=80+int(u.level)*25:
		u.xp -= 80+int(u.level)*25
		u.level += 1
		levels += 1
		u.points += 3
		u.sp += 1
		for attribute: String in D.ATTRIBUTES:
			u.growth[attribute] += int(D.CLASSES[u.class_id].growth[attribute])
	if int(u.level)>=12:
		u.xp = 0
	return {"levels":levels,"level":u.level}

static func finish_battle(c: Dictionary, b: Dictionary) -> Dictionary:
	if outcome(b)!="victory" or int(c.chapter)!=int(b.level_index) or b.flags.get("finished",false):
		return result(false,"未取得胜利或奖励已领取")
	b.flags.finished = true
	var participating: Dictionary = {}
	for u: Dictionary in b.units:
		if u.team!="player":
			continue
		participating[u.id] = true
		var persistent: Dictionary = u.duplicate(true)
		persistent.status = {}
		persistent.removed = false
		persistent.down = 0
		persistent.moved = false
		persistent.acted = false
		persistent.retreated = false
		grant_xp(persistent,60+int(b.level_index)*15)
		persistent.hp = 0 if persistent.dead else stats(persistent).hp
		persistent.mp = stats(persistent).mp
		var old: Dictionary = roster_unit(c,persistent.id)
		if old.is_empty():
			c.roster.append(persistent)
			if c.deployed.size()<6:
				c.deployed.append(persistent.id)
		else:
			old.clear()
			old.merge(persistent)
	for member: Dictionary in c.roster:
		if member.get("dead",false): c.deployed.erase(member.id)
	for u: Dictionary in c.roster:
		if not u.get("departed",false) and not u.get("dead",false):
			if not participating.has(u.id):
				grant_xp(u,60+int(b.level_index)*15)
			u.hp = stats(u).hp
			u.mp = stats(u).mp
	c.inventory = b.inventory.duplicate(true)
	c.gold += 180+int(b.level_index)*100+int(b.gold)
	for key: String in b.flags:
		if key!="finished":
			c.flags[key] = b.flags[key]
	c.flags["won_%d"%int(b.level_index)] = true
	if int(b.level_index)==2:
		c.flags.rescued = b.goal.rescued
		c.flags.villagers = {}
		for i: int in range(D.VILLAGER_NAMES.size()):
			var id: String = "civilian_%d" % i
			var civilian: Dictionary = unit_by_id(b,id)
			if not civilian.is_empty():
				c.flags.villagers[id] = "evacuated" if civilian.get("escaped",false) else ("dead" if civilian.get("dead",false) else "unrescued")
		c.flags.ruan_regret = not b.flags.get("recruited_ruan",false)
		c.flags.recruited = bool(b.flags.get("recruited_ruan",false))
	if int(b.level_index)==3 and b.flags.get("event4",false):
		_promote_route_companion(roster_unit(c,_route_companion(b)),b.route,c.inventory)
	if int(b.level_index)==1 and roster_unit(c,"chi").is_empty():
		var joined: Dictionary = make_unit("chi","",3)
		c.roster.append(joined)
		c.deployed.append("chi")
		c.flags.chi_joined = true
	c.chapter += 1
	c.phase = "ending" if int(c.chapter)>=5 else "camp"
	if int(c.chapter)>=5:
		c.flags.ending = c.route
	return result(true)

static func choose_route(c: Dictionary, route: String) -> Dictionary:
	if int(c.chapter)!=2 or not c.route.is_empty() or not ["order","chaos"].has(route) or c.phase=="battle":
		return result(false,"当前不能选择路线")
	c.route = route
	var hero: Dictionary=roster_unit(c,"shen")
	if not hero.is_empty(): hero.alignment=route
	var leaving: String = "tang" if route=="order" else "lu"
	var joining: String = "su" if route=="order" else "ye"
	var old: Dictionary = roster_unit(c,leaving)
	if not old.is_empty():
		old.departed = true
	c.deployed.erase(leaving)
	var u: Dictionary = make_unit(joining,"",3)
	c.roster.append(u)
	c.deployed.append(joining)
	c.flags.route_chosen = true
	return result(true)

static func _camp_unit(c: Dictionary, id: String) -> Dictionary:
	if c.phase=="battle":
		return {}
	var u: Dictionary = roster_unit(c,id)
	if u.get("dead",false) or u.get("departed",false):
		return {}
	return u

static func change_class(c: Dictionary, id: String, class_id: String) -> Dictionary:
	var u: Dictionary = _camp_unit(c,id)
	if u.is_empty() or not D.CLASSES.has(class_id) or class_id==u.class_id:
		return result(false,"无法转职")
	var s: Dictionary = stats(u)
	if class_id=="oath" and (int(u.level)<4 or int(s.vit)<16 or u.alignment!="order"):
		return result(false,"誓卫骑士需要等级4、体质16与秩序倾向")
	if class_id=="star" and (int(u.level)<4 or int(s.dex)<16 or u.alignment=="order"):
		return result(false,"逐星者需要等级4、灵巧16与自由或中立倾向")
	if int(c.gold)<80:
		return result(false,"金币不足")
	c.gold -= 80
	_apply_class(u,class_id,c.inventory)
	return result(true)

static func _route_companion(b: Dictionary) -> String:
	return "su" if b.route=="order" else "ye"

static func apply_fort_promotion(b: Dictionary) -> void:
	if int(b.level_index)==3 and b.flags.get("event4",false):
		_promote_route_companion(unit_by_id(b,_route_companion(b)),b.route,b.inventory)

static func _promote_route_companion(u: Dictionary, route: String, inventory: Dictionary) -> void:
	var class_id: String = "oath" if route=="order" else "star"
	if not u.is_empty() and not u.get("dead",false) and u.class_id!=class_id:
		_apply_class(u,class_id,inventory)

static func _apply_class(u: Dictionary, class_id: String, inventory: Dictionary) -> void:
	var previous: Dictionary = D.CLASSES[u.class_id]
	var next: Dictionary = D.CLASSES[class_id]
	for attr: String in D.ATTRIBUTES:
		u.base[attr] += int(next.base[attr])-int(previous.base[attr])
	u.class_id = class_id
	if not u.skills.has(next.skills[0]):
		u.skills[next.skills[0]] = 1
	for slot: String in ["weapon","armor"]:
		var item_id: String = u.equipment[slot]
		if not item_id.is_empty():
			var allowed: Array = next.weapons if slot=="weapon" else next.armors
			if not allowed.has(D.ITEMS[item_id].kind):
				inventory[item_id] = int(inventory.get(item_id,0))+1
				u.equipment[slot] = ""
	u.hp = mini(int(u.hp),int(stats(u).hp))
	u.mp = mini(int(u.mp),int(stats(u).mp))

static func equip_item(c: Dictionary, id: String, item_id: String) -> Dictionary:
	var u: Dictionary = _camp_unit(c,id)
	if u.is_empty() or not D.ITEMS.has(item_id) or int(c.inventory.get(item_id,0))<=0:
		return result(false,"无法装备此物品")
	var item: Dictionary = D.ITEMS[item_id]
	if item.slot=="consumable":
		return result(false,"药品应在战斗中使用")
	var template: Dictionary = D.CLASSES[u.class_id]
	if item.slot=="weapon" and not template.weapons.has(item.kind) or item.slot=="armor" and not template.armors.has(item.kind):
		return result(false,"职业不能使用该装备")
	var previous: String = u.equipment.get(item.slot,"")
	c.inventory[item_id] -= 1
	if not previous.is_empty():
		c.inventory[previous] = int(c.inventory.get(previous,0))+1
	u.equipment[item.slot] = item_id
	u.hp = mini(int(u.hp),int(stats(u).hp))
	u.mp = mini(int(u.mp),int(stats(u).mp))
	return result(true)

static func learn_skill(c: Dictionary, id: String, skill_id: String) -> Dictionary:
	var u: Dictionary = _camp_unit(c,id)
	if u.is_empty() or not D.CLASSES[u.class_id].skills.has(skill_id):
		return result(false,"当前职业无法学习此技能")
	var index: int = D.CLASSES[u.class_id].skills.find(skill_id)
	var rank: int = int(u.skills.get(skill_id,0))
	var cost: int = 1 if rank>0 else maxi(1,index)
	if rank>=3 or int(u.level)<index+1 or int(u.sp)<cost:
		return result(false,"等级、技能点不足或已达三级")
	u.sp -= cost
	u.skills[skill_id] = rank+1
	u.skill_spent[skill_id] = int(u.skill_spent.get(skill_id,0))+cost
	return result(true)

static func allocate(c: Dictionary, id: String, stat: String) -> Dictionary:
	var u: Dictionary = _camp_unit(c,id)
	if u.is_empty() or not D.ATTRIBUTES.has(stat) or int(u.points)<=0:
		return result(false,"没有可分配属性点")
	u.points -= 1
	u.allocated[stat] += 1
	return result(true)

static func buy(c: Dictionary, item_id: String) -> Dictionary:
	if c.phase=="battle" or not D.ITEMS.has(item_id):
		return result(false,"当前不能购买")
	var item: Dictionary = D.ITEMS[item_id]
	var tier: int = mini(3,1+int(c.chapter)/2)
	if int(item.tier)>tier:
		return result(false,"当前章节尚未解锁")
	if int(c.gold)<int(item.price):
		return result(false,"金币不足")
	c.gold -= int(item.price)
	c.inventory[item_id] = int(c.inventory.get(item_id,0))+1
	return result(true)

static func reset_points(c: Dictionary, id: String) -> Dictionary:
	var u: Dictionary = _camp_unit(c,id)
	if u.is_empty() or int(c.gold)<120:
		return result(false,"无法重置属性点")
	c.gold -= 120
	for attr: String in D.ATTRIBUTES:
		u.points += int(u.allocated[attr])
		u.allocated[attr] = 0
	u.hp = mini(int(u.hp),int(stats(u).hp))
	u.mp = mini(int(u.mp),int(stats(u).mp))
	return result(true)

static func reset_skills(c: Dictionary, id: String) -> Dictionary:
	var u: Dictionary = _camp_unit(c,id)
	if u.is_empty() or int(c.gold)<120:
		return result(false,"无法重置技能点")
	c.gold -= 120
	for spent: int in u.skill_spent.values():
		u.sp += spent
	u.skill_spent = {}
	u.skills = {str(D.CLASSES[u.class_id].skills[0]):1}
	return result(true)

static func set_deployed(c: Dictionary, id: String, enabled: bool) -> Dictionary:
	if _camp_unit(c,id).is_empty() or id=="shen" and not enabled:
		return result(false,"主角必须出战且不能选择阵亡者")
	if enabled:
		if c.deployed.has(id):
			return result(true)
		if c.deployed.size()>=mini(6,4+int(c.chapter)):
			return result(false,"出战人数已满")
		c.deployed.append(id)
	else:
		c.deployed.erase(id)
	return result(true)
