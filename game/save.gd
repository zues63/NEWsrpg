class_name Saves
extends RefCounted

const VERSION: int = 1
static var last_error: String = ""
static var used_backup: bool = false

static func slot_path(slot: String) -> String:
	if not ["1","2","3","auto"].has(slot) and not (slot.begins_with("test_") and slot.is_valid_identifier()):
		return ""
	return "user://save_" + slot + ".json"

static func _valid(c: Dictionary) -> bool:
	if typeof(c.get("version")) not in [TYPE_INT,TYPE_FLOAT] or int(c.get("version",0))!=VERSION:
		last_error = "存档版本不兼容"
		return false
	for key: String in ["chapter","route","difficulty","roster","deployed","inventory","gold","flags","read","log","phase"]:
		if not c.has(key):
			last_error = "存档缺少字段："+key
			return false
	if not c.roster is Array or not c.deployed is Array or not c.inventory is Dictionary or not c.flags is Dictionary or not c.read is Array or not c.log is Array:
		last_error = "存档字段类型错误"
		return false
	for key: String in ["chapter","gold"]:
		if typeof(c[key]) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(c[key])):
			last_error="存档数值字段错误"
			return false
	if int(c.chapter)<0 or int(c.chapter)>5 or int(c.gold)<0 or int(c.gold)>100000000 or not ["","order","chaos"].has(c.route) or not ["easy","normal","hard"].has(c.difficulty):
		last_error = "存档进度或路线无效"
		return false
	if c.roster.is_empty() or c.roster.size()>50 or c.deployed.is_empty() or c.deployed.size()>6 or not c.deployed.has("shen"):
		last_error="编队人数或主角无效"
		return false
	var ids: Dictionary = {}
	for entry in c.roster:
		if not entry is Dictionary:
			last_error = "角色档案损坏"
			return false
		var u: Dictionary = entry
		for key: String in ["id","char_id","name","class_id","team","x","z","facing","base","growth","allocated","equipment","skills","skill_spent","status","ready_at","down","removed","moved","acted","element","alignment","ai","boss","recruitable","dead","retreated","affinity","level","hp","mp","xp","points","sp"]:
			if not u.has(key):
				last_error = "角色缺少字段："+key
				return false
		for key: String in ["level","hp","mp","xp","points","sp","x","z","facing","ready_at","down","affinity"]:
			if typeof(u[key]) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(u[key])) or absf(float(u[key]))>10000000:
				last_error="角色数值无效"
				return false
		for key: String in ["id","char_id","name","class_id","team","element","alignment","ai"]:
			if not u[key] is String:
				last_error="角色文字字段无效"
				return false
		if ids.has(u.id) or not GameData.CLASSES.has(u.class_id) or int(u.level)<1 or int(u.level)>12:
			last_error = "角色身份或等级无效"
			return false
		ids[u.id] = true
		for key: String in ["base","growth","allocated","equipment","skills","skill_spent","status"]:
			if not u[key] is Dictionary:
				last_error = "角色属性格式错误"
				return false
		for attr: String in GameData.ATTRIBUTES:
			if not u.base.has(attr) or not u.growth.has(attr) or not u.allocated.has(attr):
				last_error = "角色属性不完整"
				return false
		for slot: String in ["weapon","armor","accessory"]:
			if not u.equipment.has(slot):
				last_error="装备栏不完整"
				return false
		for group: String in ["base","growth","allocated"]:
			for value in u[group].values():
				if typeof(value) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(value)) or float(value)<0 or float(value)>10000:
					last_error="属性数值无效"
					return false
		for skill in u.skills:
			if not GameData.SKILLS.has(skill) or typeof(u.skills[skill]) not in [TYPE_INT,TYPE_FLOAT] or int(u.skills[skill])<0 or int(u.skills[skill])>3:
				last_error="技能数据无效"
				return false
		for item in u.equipment.values():
			if item!="" and not GameData.ITEMS.has(item):
				last_error = "装备编号无效"
				return false
	for id in c.deployed:
		if not ids.has(id):
			last_error = "编队含未知角色"
			return false
	for line in c.log:
		if not line is Dictionary or not line.get("speaker") is String or not line.get("text") is String:
			last_error="对话记录无效"
			return false
	for line in c.read:
		if not line is String:
			last_error="已读记录无效"
			return false
	for item in c.inventory:
		if not GameData.ITEMS.has(item) or typeof(c.inventory[item]) not in [TYPE_INT,TYPE_FLOAT] or int(c.inventory[item])<0:
			last_error = "背包物品无效"
			return false
	return true

static func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		last_error = "存档不存在"
		return {}
	var file: FileAccess = FileAccess.open(path,FileAccess.READ)
	if file==null:
		last_error = "无法读取存档："+error_string(FileAccess.get_open_error())
		return {}
	var text: String = file.get_as_text()
	file.close()
	var parser: JSON = JSON.new()
	if parser.parse(text)!=OK or not parser.data is Dictionary:
		last_error = "存档损坏，JSON格式无效"
		return {}
	return _integers(parser.data)

static func _integers(value: Variant) -> Variant:
	if value is float:
		return int(value) if float(value)==floor(float(value)) else value
	if value is Dictionary:
		var output: Dictionary = {}
		for key in value:
			output[key] = _integers(value[key])
		return output
	if value is Array:
		var output: Array = []
		for item in value:
			output.append(_integers(item))
		return output
	return value

static func _atomic(path: String, data: Dictionary, keep_old: bool = true) -> bool:
	var tmp: String = path+".tmp"
	var bak: String = path+".bak"
	var file: FileAccess = FileAccess.open(tmp,FileAccess.WRITE)
	if file==null:
		last_error = "无法创建临时存档："+error_string(FileAccess.get_open_error())
		return false
	var stored: bool = file.store_string(JSON.stringify(data,"\t"))
	file.flush()
	var write_error: Error = file.get_error()
	file.close()
	if not stored or write_error!=OK:
		last_error = "写入存档失败"
		return false
	if FileAccess.file_exists(path) and keep_old:
		if FileAccess.file_exists(bak):
			var remove_error: Error = DirAccess.remove_absolute(ProjectSettings.globalize_path(bak))
			if remove_error!=OK:
				last_error = "无法更新存档备份"
				return false
		var backup_error: Error = DirAccess.rename_absolute(ProjectSettings.globalize_path(path),ProjectSettings.globalize_path(bak))
		if backup_error!=OK:
			last_error = "备份存档失败"
			return false
	var rename_error: Error = DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp),ProjectSettings.globalize_path(path))
	if rename_error!=OK:
		last_error = "提交存档失败，可读取备份"
		return false
	return true

static func save_slot(slot: String, c: Dictionary) -> bool:
	last_error = ""
	var path: String = slot_path(slot)
	if path.is_empty():
		last_error = "存档槽名称无效"
		return false
	if not _valid(c):
		return false
	var previous: Dictionary = _read(path) if FileAccess.file_exists(path) else {}
	# Do not overwrite a future-format save, even when an older backup is valid.
	if int(previous.get("version",0))>VERSION:
		last_error = "此槽来自更新版本，拒绝覆盖"
		return false
	var keep_old: bool = not previous.is_empty() and _valid(previous)
	last_error = ""
	var snapshot: Dictionary = c.duplicate(true)
	snapshot.saved_at = int(Time.get_unix_time_from_system())
	return _atomic(path,snapshot,keep_old)

static func load_slot(slot: String) -> Dictionary:
	last_error = ""
	used_backup = false
	var path: String = slot_path(slot)
	if path.is_empty():
		last_error = "存档槽名称无效"
		return {}
	var primary: Dictionary = _read(path)
	if int(primary.get("version",0))>VERSION:
		last_error = "存档来自更新版本，无法读取"
		return {}
	if not primary.is_empty() and _valid(primary):
		last_error = ""
		return primary
	var original_error: String = last_error
	var backup: Dictionary = _read(path+".bak")
	if not backup.is_empty() and _valid(backup):
		used_backup = true
		last_error = "主档损坏，已恢复上一次备份"
		return backup
	last_error = original_error
	return {}

static func save_settings(settings: Dictionary) -> bool:
	last_error = ""
	return _atomic("user://settings.json",{"version":VERSION,"settings":settings.duplicate(true)})

static func load_settings() -> Dictionary:
	for path: String in ["user://settings.json","user://settings.json.bak"]:
		var data: Dictionary = _read(path)
		if int(data.get("version",0))==VERSION and data.get("settings") is Dictionary:
			last_error = ""
			return data.settings
	last_error = ""
	return {"master":0.8,"music":0.7,"sfx":0.8,"text_speed":40,"fullscreen":false,"reduced_motion":false}

static func export_slot(slot: String, path: String) -> bool:
	var c: Dictionary = load_slot(slot)
	if c.is_empty():
		return false
	return _atomic(path,c,false)

static func import_slot(slot: String, path: String) -> bool:
	var c: Dictionary = _read(path)
	if c.is_empty() or not _valid(c):
		return false
	return save_slot(slot,c)
