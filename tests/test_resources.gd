extends SceneTree
var failures: int=0
func _initialize() -> void:
	for folder: String in ["sprites","portraits","tiles","audio","models"]:
		var items: PackedStringArray=DirAccess.get_files_at("res://assets/"+folder)
		for item: String in items:
			if item.get_extension() in ["png","wav","glb"]:
				if load("res://assets/"+folder+"/"+item)==null:
					failures+=1
					push_error("missing asset "+item)
	var font: Font=load("res://assets/fonts/grey-crown.otf")
	var story: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://assets/story.json"))
	var glyphs: Dictionary={}
	for scene: Dictionary in story.values():
		for line: Dictionary in scene.lines:
			for c: String in line.text:
				var code: int=c.unicode_at(0)
				if code>=0x4e00 and code<=0x9fff: glyphs[code]=true
	for code: int in glyphs:
		if not font.has_char(code): failures+=1;push_error("font missing "+str(code))
	print("RESOURCE_RESULTS glyphs=",glyphs.size()," errors=",failures)
	quit(1 if failures>0 else 0)
