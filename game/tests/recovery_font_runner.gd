extends SceneTree

var seen := {}

func _initialize() -> void:
	var font: FontVariation = load("res://assets/fonts/PlayerUIFont.tres")
	var open_stack: bool = font.base_font.resource_path.ends_with("FusionPixel.otf") and font.fallbacks.size() == 1 and font.fallbacks[0].resource_path.ends_with("NotoSansCJKsc-Regular.otf")
	for directory in ["res://scripts", "res://scenes", "res://data"]:
		_collect(directory)
	var missing := ""
	var primary := 0
	for code: int in seen:
		if font.base_font.has_char(code):
			primary += 1
		elif not font.fallbacks[-1].has_char(code):
			missing += String.chr(code)
	var ok := open_stack and missing.is_empty() and primary > 500
	print("RECOVERY_FONT=", "PASS" if ok else "FAIL", " checked=",seen.size()," primary=", primary, " open_stack=", open_stack, " missing=",missing)
	quit(0 if ok else 1)

func _collect(path: String) -> void:
	for sub in DirAccess.get_directories_at(path):
		_collect(path.path_join(sub))
	for file in DirAccess.get_files_at(path):
		if file.get_extension() not in ["gd","tscn","json","csv","tres"]:
			continue
		var copy := FileAccess.get_file_as_string(path.path_join(file))
		for i in copy.length():
			var c := copy.unicode_at(i)
			if c >= 32 and c != 127 and c != 0xfeff:
				seen[c] = true

