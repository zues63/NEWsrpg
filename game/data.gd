class_name GameData
extends RefCounted

const ATTRIBUTES: Array[String] = ["str", "vit", "int", "spi", "dex", "agi"]
const TERRAINS: Dictionary = {
	"grass": {"name": "草地", "cost": 1, "evade": 0, "effect": "普通地面"},
	"road": {"name": "道路", "cost": 1, "evade": 0, "effect": "普通地面"},
	"stone": {"name": "石地", "cost": 1, "evade": 0, "effect": "普通地面"},
	"forest": {"name": "森林", "cost": 2, "evade": 15, "effect": "回避+15"},
	"shallow": {"name": "浅水", "cost": 2, "evade": -10, "effect": "回避-10；水伤+15%"},
	"deep": {"name": "深水", "cost": 999, "evade": 0, "effect": "不可通行"},
	"swamp": {"name": "沼泽", "cost": 3, "evade": 0, "effect": "敏捷-2"},
	"sand": {"name": "沙地", "cost": 2, "evade": 0, "effect": "移动消耗2"},
	"snow": {"name": "雪地", "cost": 2, "evade": 0, "effect": "火伤+10%"},
	"wood": {"name": "木板", "cost": 1, "evade": 0, "effect": "普通地面"},
	"roof": {"name": "屋顶", "cost": 1, "evade": 0, "effect": "高台，可利用高度优势"}
}
const CLASSES: Dictionary = {
	"swordsman": {"name": "剑士", "base": {"str":12,"vit":11,"int":6,"spi":8,"dex":11,"agi":10}, "growth": {"str":2,"vit":2,"int":1,"spi":1,"dex":1,"agi":1}, "move":4,"jump":2,"delay":0,"skills":["break_slash","whirlwind","sword_wind","stand_firm"],"weapons":["sword"],"armors":["light","heavy"],"passive":"counter"},
	"knight": {"name":"骑士","base":{"str":10,"vit":15,"int":5,"spi":10,"dex":8,"agi":7},"growth":{"str":1,"vit":3,"int":1,"spi":2,"dex":1,"agi":1},"move":3,"jump":1,"delay":12,"skills":["shield_bash","shelter","challenge","cover"],"weapons":["spear","sword"],"armors":["heavy"],"passive":"armor"},
	"archer": {"name":"弓箭手","base":{"str":10,"vit":8,"int":7,"spi":8,"dex":14,"agi":12},"growth":{"str":1,"vit":1,"int":1,"spi":1,"dex":3,"agi":2},"move":4,"jump":2,"delay":-4,"skills":["snipe","double_shot","fire_arrow","pin_arrow"],"weapons":["bow"],"armors":["light"],"passive":"eagle_eye"},
	"mage": {"name":"元素师","base":{"str":5,"vit":7,"int":16,"spi":13,"dex":9,"agi":9},"growth":{"str":1,"vit":1,"int":3,"spi":2,"dex":1,"agi":1},"move":3,"jump":2,"delay":4,"skills":["flame_ring","frost_tide","wind_blade","earth_spike"],"weapons":["staff"],"armors":["cloth"],"passive":"focus"},
	"cleric": {"name":"神官","base":{"str":6,"vit":10,"int":11,"spi":16,"dex":8,"agi":8},"growth":{"str":1,"vit":2,"int":2,"spi":3,"dex":1,"agi":1},"move":3,"jump":1,"delay":5,"skills":["heal","holy_light","resurrect","blessing"],"weapons":["staff"],"armors":["cloth","light"],"passive":"mercy"},
	"rogue": {"name":"游侠盗贼","base":{"str":10,"vit":8,"int":7,"spi":8,"dex":14,"agi":16},"growth":{"str":2,"vit":1,"int":1,"spi":1,"dex":2,"agi":3},"move":5,"jump":3,"delay":-10,"skills":["backstab","poison_blade","quick_step","throw_blade"],"weapons":["dagger","bow"],"armors":["light"],"passive":"shadow"},
	"oath": {"name":"誓卫骑士","base":{"str":14,"vit":17,"int":8,"spi":14,"dex":10,"agi":8},"growth":{"str":2,"vit":3,"int":1,"spi":2,"dex":1,"agi":1},"move":4,"jump":2,"delay":8,"skills":["judgment","holy_wall","light_spear","oath_revive"],"weapons":["spear","sword"],"armors":["heavy"],"passive":"unyielding"},
	"star": {"name":"逐星者","base":{"str":12,"vit":10,"int":14,"spi":12,"dex":16,"agi":15},"growth":{"str":2,"vit":1,"int":2,"spi":2,"dex":3,"agi":2},"move":5,"jump":3,"delay":-6,"skills":["starfall","cloud_pierce","wind_walk","moon_spring"],"weapons":["bow","staff"],"armors":["light","cloth"],"passive":"star_sight"}
}
const PASSIVE_NAMES: Dictionary = {"counter": "反击：近战反伤20%", "armor": "坚甲：承伤-10%", "eagle_eye": "鹰眼：弓射程+1", "focus": "聚能：每行动额外回复2MP", "mercy": "慈悲：治疗+15%", "shadow": "暗行：背击伤害再+15%", "unyielding": "不屈：低于30%HP承伤-20%", "star_sight": "星视：忽略森林回避一半"}
const CHARACTERS: Dictionary = {
	"shen":{"name":"艾伦","full_name":"艾伦·阿什福德","class_id":"swordsman","element":"fire","alignment":"neutral","age":22,"bio":"暮港剑士，由抄录员托马斯养大，护送粮册原件离开港口。","bonus":{"str":2,"dex":1}},
	"lu":{"name":"罗兰","full_name":"罗兰·格雷沃德","class_id":"knight","element":"earth","alignment":"order","age":28,"bio":"石庭旧军骑士，曾押运军粮，相信秩序可以阻止饥荒。","bonus":{"vit":2,"spi":1}},
	"tang":{"name":"莉娅","full_name":"莉娅·里德","class_id":"archer","element":"wind","alignment":"chaos","age":24,"bio":"芦湾同盟弓手，追查弟弟死后仍被登记领取的救济粮。","bonus":{"dex":2,"agi":1}},
	"wen":{"name":"伊莱亚斯","full_name":"伊莱亚斯·维尔","class_id":"cleric","element":"light","alignment":"neutral","age":31,"bio":"圣灯教廷流亡神官，见过死者的债如何转给活人。","bonus":{"spi":2,"vit":1}},
	"chi":{"name":"塞德里克","full_name":"塞德里克·维恩","class_id":"mage","element":"water","alignment":"neutral","age":26,"bio":"旧税所测算员，测过断碑峡的地脉与芦湾的闸口。","bonus":{"int":2,"spi":1}},
	"ruan":{"name":"芬恩","full_name":"芬恩·洛克","class_id":"rogue","element":"wind","alignment":"chaos","age":23,"bio":"靠开锁和偷渡糊口，为了姐姐的药债替教廷看守欠债的人。","bonus":{"agi":2,"dex":1}},
	"su":{"name":"阿尔德里克","full_name":"阿尔德里克·霍桑","class_id":"knight","element":"earth","alignment":"order","age":35,"bio":"粮运官，主张封闸保粮，愿意为东村的损失作证。","bonus":{"vit":2,"str":1}},
	"ye":{"name":"希尔维娅","full_name":"希尔维娅·阿什伍德","class_id":"archer","element":"wind","alignment":"chaos","age":29,"bio":"舟队领航，主张放弃主槽粮运，为东岸乡民争取撤离时间。","bonus":{"dex":2,"int":1}},
	"pei":{"name":"赫伯特","full_name":"赫伯特·铁沃德","class_id":"knight","element":"earth","alignment":"order","age":46,"bio":"石庭旧军将领，先守断碑峡，后率伤兵退向霜阶堡。","bonus":{"vit":2}},
	"qi":{"name":"奥雷利乌斯","full_name":"奥雷利乌斯·瓦伦","class_id":"oath","element":"light","alignment":"order","age":54,"bio":"兼掌圣灯教廷和摄政文书，以救济灯、粮仓和债誓维持统治。","bonus":{"spi":3,"int":3}}
}
const VILLAGER_NAMES: Array[String] = ["玛莎大婶", "哈罗德", "托比"]
const SKILLS: Dictionary = {
	"attack":{"name":"普通攻击","mp":0,"range":1,"power":1.0,"type":"physical","element":"weapon"},
	"persuade":{"name":"说服","mp":0,"range":2,"power":0,"type":"persuade","element":"none"},
	"potion":{"name":"治疗药","mp":0,"range":1,"power":65,"type":"item_heal","element":"none"},
	"revive_item":{"name":"复苏药","mp":0,"range":1,"power":0.35,"type":"revive","element":"none","item":"revive_item"},
	"break_slash":{"name":"破阵斩","mp":4,"range":1,"power":1.3,"type":"physical","element":"weapon","effect":"push"},
	"whirlwind":{"name":"回旋斩","mp":8,"range":1,"power":1.05,"type":"physical","element":"weapon","aoe":1},
	"sword_wind":{"name":"剑风","mp":6,"range":3,"power":0.95,"type":"physical","element":"wind","los":true},
	"stand_firm":{"name":"坚守","mp":5,"range":0,"power":0,"type":"buff","element":"none","effect":"shield"},
	"shield_bash":{"name":"盾击","mp":4,"range":1,"power":0.9,"type":"physical","element":"weapon","effect":"stun"},
	"shelter":{"name":"庇护","mp":6,"range":3,"power":0,"type":"buff","element":"light","effect":"shield"},
	"challenge":{"name":"挑战","mp":5,"range":3,"power":0.6,"type":"physical","element":"weapon","effect":"taunt","los":true},
	"cover":{"name":"援护","mp":8,"range":3,"power":0,"type":"buff","element":"light","effect":"shield","aoe":1},
	"snipe":{"name":"狙击","mp":5,"range":7,"power":1.3,"type":"physical","element":"weapon","bow":true,"accuracy":10},
	"double_shot":{"name":"连射","mp":8,"range":5,"power":1.6,"type":"physical","element":"weapon","bow":true},
	"fire_arrow":{"name":"火矢","mp":6,"range":5,"power":1.2,"type":"physical","element":"fire","bow":true},
	"pin_arrow":{"name":"制足箭","mp":7,"range":5,"power":1.0,"type":"physical","element":"weapon","bow":true,"effect":"root"},
	"flame_ring":{"name":"焰环","mp":8,"range":4,"power":26,"type":"magic","element":"fire","aoe":1,"los":true},
	"frost_tide":{"name":"霜潮","mp":8,"range":4,"power":26,"type":"magic","element":"water","aoe":1,"effect":"slow","los":true},
	"wind_blade":{"name":"风刃","mp":6,"range":4,"power":30,"type":"magic","element":"wind","los":true},
	"earth_spike":{"name":"地刺","mp":9,"range":4,"power":35,"type":"magic","element":"earth","effect":"stun","los":false},
	"heal":{"name":"治愈","mp":5,"range":4,"power":35,"type":"heal","element":"light"},
	"holy_light":{"name":"圣光","mp":7,"range":4,"power":29,"type":"magic","element":"light","los":true},
	"resurrect":{"name":"圣灯唤醒","mp":12,"range":3,"power":0.35,"type":"revive","element":"light"},
	"blessing":{"name":"祝福","mp":6,"range":3,"power":0,"type":"buff","element":"light","effect":"haste"},
	"backstab":{"name":"背刺","mp":5,"range":1,"power":1.4,"type":"physical","element":"weapon"},
	"poison_blade":{"name":"毒刃","mp":6,"range":1,"power":1.0,"type":"physical","element":"weapon","effect":"poison"},
	"quick_step":{"name":"疾步","mp":4,"range":0,"power":0,"type":"buff","element":"wind","effect":"haste"},
	"throw_blade":{"name":"掷刃","mp":5,"range":3,"power":1.05,"type":"physical","element":"weapon","los":true},
	"judgment":{"name":"裁决","mp":8,"range":1,"power":1.65,"type":"physical","element":"light"},
	"holy_wall":{"name":"圣垒","mp":8,"range":3,"power":0,"type":"buff","element":"light","effect":"shield","aoe":1},
	"light_spear":{"name":"光枪","mp":9,"range":4,"power":38,"type":"magic","element":"light","los":true},
	"oath_revive":{"name":"誓约唤醒","mp":14,"range":3,"power":0.5,"type":"revive","element":"light"},
	"starfall":{"name":"星坠","mp":10,"range":4,"power":38,"type":"magic","element":"light","aoe":1,"los":false},
	"cloud_pierce":{"name":"穿云","mp":8,"range":7,"power":1.5,"type":"physical","element":"wind","bow":true},
	"wind_walk":{"name":"风行","mp":5,"range":3,"power":0,"type":"buff","element":"wind","effect":"haste"},
	"moon_spring":{"name":"月泉","mp":8,"range":4,"power":28,"type":"heal","element":"water","aoe":1},
	"grey_judgment":{"name":"灰冠裁决","mp":10,"range":4,"power":38,"type":"magic","element":"dark","aoe":1,"los":true}
}
const ITEMS: Dictionary = {
	"iron_sword":{"name":"铁剑","slot":"weapon","kind":"sword","power":8,"defense":0,"weight":3,"price":100,"tier":1,"bonus":{}},
	"long_spear":{"name":"长枪","slot":"weapon","kind":"spear","power":10,"defense":0,"weight":5,"price":120,"tier":1,"bonus":{}},
	"hunter_bow":{"name":"猎弓","slot":"weapon","kind":"bow","power":8,"defense":0,"weight":3,"price":110,"tier":1,"bonus":{}},
	"wood_staff":{"name":"木杖","slot":"weapon","kind":"staff","power":5,"defense":0,"weight":2,"price":90,"tier":1,"bonus":{}},
	"short_dagger":{"name":"短匕","slot":"weapon","kind":"dagger","power":7,"defense":0,"weight":1,"price":90,"tier":1,"bonus":{}},
	"steel_sword":{"name":"精钢剑","slot":"weapon","kind":"sword","power":16,"defense":0,"weight":4,"price":240,"tier":2,"bonus":{}},
	"steel_spear":{"name":"破岩枪","slot":"weapon","kind":"spear","power":18,"defense":0,"weight":6,"price":280,"tier":2,"bonus":{}},
	"war_bow":{"name":"长角弓","slot":"weapon","kind":"bow","power":16,"defense":0,"weight":3,"price":260,"tier":2,"bonus":{}},
	"sage_staff":{"name":"明纹杖","slot":"weapon","kind":"staff","power":14,"defense":0,"weight":2,"price":220,"tier":2,"bonus":{"int":2}},
	"steel_dagger":{"name":"月纹匕","slot":"weapon","kind":"dagger","power":15,"defense":0,"weight":1,"price":230,"tier":2,"bonus":{}},
	"crown_sword":{"name":"晨烬剑","slot":"weapon","kind":"sword","power":26,"defense":0,"weight":4,"price":420,"tier":3,"bonus":{}},
	"crown_spear":{"name":"誓约枪","slot":"weapon","kind":"spear","power":28,"defense":0,"weight":6,"price":460,"tier":3,"bonus":{}},
	"star_bow":{"name":"逐星弓","slot":"weapon","kind":"bow","power":25,"defense":0,"weight":3,"price":440,"tier":3,"bonus":{}},
	"crown_staff":{"name":"辉光杖","slot":"weapon","kind":"staff","power":22,"defense":0,"weight":2,"price":380,"tier":3,"bonus":{"int":4}},
	"crown_dagger":{"name":"断流匕","slot":"weapon","kind":"dagger","power":24,"defense":0,"weight":1,"price":400,"tier":3,"bonus":{}},
	"cloth_armor":{"name":"布甲","slot":"armor","kind":"cloth","power":0,"defense":3,"weight":1,"price":60,"tier":1,"bonus":{}},
	"light_armor":{"name":"轻甲","slot":"armor","kind":"light","power":0,"defense":8,"weight":3,"price":90,"tier":1,"bonus":{}},
	"heavy_armor":{"name":"重甲","slot":"armor","kind":"heavy","power":0,"defense":15,"weight":7,"price":130,"tier":1,"bonus":{}},
	"cloth_armor_2":{"name":"绣纹法衣","slot":"armor","kind":"cloth","power":0,"defense":8,"weight":1,"price":180,"tier":2,"bonus":{}},
	"light_armor_2":{"name":"层革甲","slot":"armor","kind":"light","power":0,"defense":13,"weight":3,"price":210,"tier":2,"bonus":{}},
	"heavy_armor_2":{"name":"精钢重甲","slot":"armor","kind":"heavy","power":0,"defense":20,"weight":7,"price":250,"tier":2,"bonus":{}},
	"cloth_armor_3":{"name":"圣灯法衣","slot":"armor","kind":"cloth","power":0,"defense":13,"weight":1,"price":310,"tier":3,"bonus":{}},
	"light_armor_3":{"name":"逐风轻甲","slot":"armor","kind":"light","power":0,"defense":18,"weight":3,"price":340,"tier":3,"bonus":{}},
	"heavy_armor_3":{"name":"誓卫重甲","slot":"armor","kind":"heavy","power":0,"defense":25,"weight":7,"price":380,"tier":3,"bonus":{}},
	"swift_clasp":{"name":"迅捷扣","slot":"accessory","kind":"accessory","power":0,"defense":0,"weight":1,"price":140,"tier":1,"bonus":{"agi":3}},
	"life_charm":{"name":"护命符","slot":"accessory","kind":"accessory","power":0,"defense":0,"weight":0,"price":140,"tier":1,"bonus":{"vit":3}},
	"lamp_stone":{"name":"明灯石","slot":"accessory","kind":"accessory","power":0,"defense":0,"weight":0,"price":140,"tier":1,"bonus":{"spi":3}},
	"potion":{"name":"治疗药","slot":"consumable","kind":"consumable","power":65,"defense":0,"weight":0,"price":35,"tier":1,"bonus":{}},
	"revive_item":{"name":"复苏药","slot":"consumable","kind":"consumable","power":35,"defense":0,"weight":0,"price":85,"tier":1,"bonus":{}}
}
const LEVELS: Array = [
	{"name":"暮港","subtitle":"两道誓印","objective":"击倒所有敌方战斗单位","width":12,"height":12,"theme":"harbor","weather":"clear","type":"rout","chest":{"x":8,"z":5}},
	{"name":"断碑峡","subtitle":"军粮与债印","objective":"击倒赫伯特","width":14,"height":14,"theme":"canyon","weather":"clear","type":"boss","chest":{"x":11,"z":3}},
	{"name":"芦湾村","subtitle":"闸门两侧的人","objective":"护送至少两名乡民到南侧出口并击倒收债队长","width":14,"height":14,"theme":"village","weather":"rain","type":"escort","chest":{"x":8,"z":4}},
	{"name":"霜阶堡","subtitle":"故友的防线","objective":"占领城门连续三次己方行动，或击倒赫伯特","width":16,"height":16,"theme":"fort","weather":"snow","type":"gate","chest":{"x":3,"z":5}},
	{"name":"灰冠神殿","subtitle":"灯阵与原账","objective":"击倒奥雷利乌斯的两个阶段","width":16,"height":16,"theme":"temple","weather":"clear","type":"final","chest":{"x":12,"z":5}}
]

static func make_map(index: int) -> Dictionary:
	var level: Dictionary = LEVELS[clampi(index, 0, 4)]
	var width: int = level.width
	var height: int = level.height
	var tiles: Array = []
	for z in range(height):
		for x in range(width):
			var h: int = 1
			var terrain: String = "grass"
			var obstacle: int = 0
			match index:
				0:
					terrain = "stone" if x > 6 else "wood"
					h = 1 + (1 if x >= 7 else 0) + (1 if x >= 9 and z <= 4 else 0)
					if x < 2:
						terrain = "deep"
						h = 0
					if x == 5 and z > 7:
						terrain = "grass"
				1:
					h = 1 + int((height - 1 - z) / 3)
					terrain = "stone" if x >= 5 and x <= 9 else "sand"
					if x <= 3 and z >= 4 and z <= 8:
						terrain = "forest"
					if x >= 11 and z <= 5:
						terrain = "grass"
				2:
					terrain = "grass"
					if x == 6 or x == 7:
						terrain = "wood" if z == 4 or z == 9 else "deep"
						h = 1 if terrain == "wood" else 0
					elif (x == 5 or x == 8) and z % 4 != 0:
						terrain = "shallow"
					elif x > 9 and z > 8:
						terrain = "swamp"
					if x >= 10 and z <= 3:
						h = 2 if x == 10 or z == 3 else 3
						terrain = "roof"
				3:
					h = clampi(int((15 - z) / 2), 0, 6)
					terrain = "stone" if x == 3 or x == 4 or x >= 10 and x <= 13 else "snow"
					if z <= 4:
						terrain = "roof"
					if x == 12 and z == 7:
						h = 3
					elif (x == 11 or x == 13) and z == 7:
						obstacle = 5
				4:
					h = 1 + int((15 - z) / 3)
					terrain = "stone"
					if x <= 2 or x >= 13:
						terrain = "forest" if z >= 5 else "shallow"
					if z <= 2 and x >= 6 and x <= 9:
						h = 6
						terrain = "roof"
			# Sparse, explicit cover never seals a stair or a bridge.
			if terrain != "deep" and ((x == 3 and z == 3) or (x == width - 3 and z == height - 4)):
				obstacle = 5
			var tile_dict: Dictionary = {"x":x,"z":z,"h":h,"type":terrain,"obstacle":obstacle}
			if index == 3 and z == 7:
				if x == 12:
					tile_dict["gate_arch"] = true
				elif x == 11 or x == 13:
					tile_dict["gate_pillar"] = true
			tiles.append(tile_dict)
	return {"width":width,"height":height,"tiles":tiles,"theme":level.theme,"weather":level.weather}
