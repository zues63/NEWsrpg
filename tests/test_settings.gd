extends SceneTree

func _initialize() -> void:
	var mode: String=""
	for arg: String in OS.get_cmdline_user_args():
		if arg in ["write","read"]: mode=arg
	var original: Dictionary=Saves.load_settings()
	if mode=="write":
		var settings_path: String="user://settings.json"
		var snapshot: FileAccess=FileAccess.open("user://settings_test_original.json",FileAccess.WRITE)
		snapshot.store_string(JSON.stringify({"existed":FileAccess.file_exists(settings_path),"settings":original}))
		snapshot.close()
		var desired: Dictionary={"brightness":1.2,"crt":2,"scanline":0.22,"master":0.31,"music":0.42,"sfx":0.53,"text_speed":75,"fullscreen":false}
		if not Saves.save_settings(desired): quit(1);return
		print("SETTINGS_WRITE_OK")
		quit(0)
	elif mode=="read":
		var loaded: Dictionary=Saves.load_settings()
		var ok: bool=absf(float(loaded.get("brightness",0))-1.2)<0.001 and int(loaded.get("crt",0))==2 and absf(float(loaded.get("master",0))-0.31)<0.001 and int(loaded.get("text_speed",0))==75
		var backup: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("user://settings_test_original.json"))
		if backup.existed: Saves.save_settings(backup.settings)
		else:
			for suffix: String in ["",".bak",".tmp"]:
				if FileAccess.file_exists("user://settings.json"+suffix): DirAccess.remove_absolute("user://settings.json"+suffix)
		DirAccess.remove_absolute("user://settings_test_original.json")
		print("SETTINGS_RELAUNCH_OK" if ok else "SETTINGS_RELAUNCH_FAILED")
		quit(0 if ok else 1)
	else: quit(1)
