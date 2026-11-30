extends SceneTree
var failures: int=0
func _initialize() -> void:
	var c: Dictionary=Core.new_campaign()
	var invalid: Array=[]
	var bad: Dictionary=c.duplicate(true)
	bad.roster[0].erase("name");invalid.append(bad)
	bad=c.duplicate(true);bad.roster[0].base.str="文字";invalid.append(bad)
	bad=c.duplicate(true);bad.roster[0].equipment.erase("armor");invalid.append(bad)
	bad=c.duplicate(true);bad.log=["错误记录"];invalid.append(bad)
	bad=c.duplicate(true);bad.chapter="字符串";invalid.append(bad)
	bad=c.duplicate(true);bad.roster[0].level={};invalid.append(bad)
	for item: Dictionary in invalid:
		if Saves.save_slot("test_invalid",item): failures+=1
	print("INVALID_SAVE_RESULTS cases=",invalid.size()," errors=",failures)
	quit(1 if failures>0 else 0)
