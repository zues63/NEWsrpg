extends SceneTree
var failures: int=0
func _initialize() -> void:
	var checked: int=0
	for route: String in ["order","chaos"]:
		for recruited: bool in [true,false]:
			var c: Dictionary=Core.new_campaign("normal")
			c.chapter=2
			var mage: Dictionary=Core.make_unit("chi","",3)
			c.roster.append(mage)
			c.deployed.append(mage.id)
			Core.choose_route(c,route)
			c.flags.recruited=recruited
			if recruited:
				var ally: Dictionary=Core.make_unit("ruan","",3)
				c.roster.append(ally)
				c.deployed.append(ally.id)
			c.chapter=4
			c.phase="camp"
			for u: Dictionary in c.roster:
				if u.get("departed",false):continue
				Core.grant_xp(u,900)
			var b: Dictionary=Core.create_battle(c,4)
			if b.is_empty():failures+=1
			else:
				var enemies: int=0
				for u: Dictionary in b.units:
					if u.team=="enemy":enemies+=1
				if enemies!=(6 if recruited else 5):failures+=1
			checked+=1
	print("ROUTE_CONFIGURATION_RESULTS cases=",checked," errors=",failures)
	quit(1 if failures>0 else 0)
