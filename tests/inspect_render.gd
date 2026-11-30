extends SceneTree
func _initialize() -> void:
	for p: Dictionary in ProjectSettings.get_property_list():
		var n: String=p.name
		if n.begins_with("rendering/") and (n.contains("motion") or n.contains("thread") or n.contains("pipeline") or n.contains("msaa")):
			print(n,"=",ProjectSettings.get_setting(n))
	for m: Dictionary in ClassDB.class_get_method_list("RenderingServer"):
		if str(m.name).contains("motion") or str(m.name).contains("sync"):print(m.name)
	quit()
