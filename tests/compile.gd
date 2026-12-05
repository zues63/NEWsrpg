extends SceneTree

func _initialize() -> void:
	var failed: int=0
	for path: String in ["res://game/data.gd","res://game/rules/combat_rules.gd","res://game/rules/turn_and_battle.gd","res://game/rules/tactical_ai.gd","res://game/rules/campaign_progression.gd","res://game/core.gd","res://game/save.gd","res://game/view/map_builder.gd","res://game/view/unit_rig.gd","res://game/view/combat_fx.gd","res://game/view/camera_rig.gd","res://game/view.gd","res://game/audio.gd","res://game/ui/ui_kit.gd","res://game/ui/menus_modal.gd","res://game/ui/camp_screen.gd","res://game/ui/dialogue_screen.gd","res://game/ui/battle_hud.gd","res://game/main.gd"]:
		var script: Script=load(path)
		if script==null or not script.can_instantiate():
			failed+=1
			push_error("BROKEN "+path)
	for path: String in ["res://shaders/crt.gdshader","res://shaders/water.gdshader","res://shaders/tilt_shift.gdshader"]:
		var shader: Shader=load(path)
		if shader==null:
			failed+=1
		else:
			shader.get_shader_uniform_list()
	print("COMPILE_RESULTS errors=",failed)
	quit(1 if failed>0 else 0)
