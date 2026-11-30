extends GdUnitTestSuite
## Every export preset excludes `tools/prerender/` (ADR 0053 section 5), so nothing that ships may
## name a class declared there or a path inside it: the script would be missing from the pck and
## whatever loads the name would fail to compile (P644a2 put `OwnedIds` there and `ArtGen`, which
## the dev galleries load, named it). This scans `game/`, `scenes/` and `tools/artgen/` against the
## `class_name`s of `tools/prerender/`; comment lines do not count.

const PRERENDER: String = "res://tools/prerender"
const SHIPPED: PackedStringArray = ["res://game", "res://scenes", "res://tools/artgen"]
const EXTENSIONS: PackedStringArray = ["gd", "tscn", "tres"]


func _files(dir: String, extensions: PackedStringArray) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for name: String in DirAccess.get_files_at(dir):
		if name.get_extension() in extensions:
			found.append(dir.path_join(name))
	for sub: String in DirAccess.get_directories_at(dir):
		found.append_array(_files(dir.path_join(sub), extensions))
	return found


func _class_names() -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray()
	var declared: RegEx = RegEx.create_from_string("(?m)^class_name\\s+(\\w+)")
	for path: String in _files(PRERENDER, PackedStringArray(["gd"])):
		var hit: RegExMatch = declared.search(FileAccess.get_file_as_string(path))
		if hit != null:
			names.append(hit.get_string(1))
	return names


func test_the_prerender_folder_declares_classes_to_check_against() -> void:
	assert_array(Array(_class_names())).contains(["ArtManifest", "DetailModel"])
	assert_array(Array(_class_names())).not_contains(["OwnedIds"])


func test_nothing_that_ships_names_a_prerender_class_or_path() -> void:
	var names: PackedStringArray = _class_names()
	var word: RegEx = RegEx.create_from_string("\\b(%s)\\b" % "|".join(names))
	var offenders: PackedStringArray = PackedStringArray()
	for root: String in SHIPPED:
		for path: String in _files(root, EXTENSIONS):
			var lines: PackedStringArray = FileAccess.get_file_as_string(path).split("\n")
			for i: int in lines.size():
				var line: String = lines[i]
				if line.strip_edges().begins_with("#") or line.begins_with(";"):
					continue
				var hit: RegExMatch = word.search(line)
				if hit != null or line.contains(PRERENDER + "/"):
					offenders.append("%s:%d %s" % [path, i + 1, line.strip_edges()])
	assert_array(Array(offenders)).is_empty()
