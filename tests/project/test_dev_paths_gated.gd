extends GdUnitTestSuite
## Plan row B31: the Play build leaves `scenes/dev/*` out (export_presets.cfg, preset "Android
## internal"), so nothing the game ships may need a file there. A shipped scene or resource that
## ext-resources a `scenes/dev` file would fail to load in that build. In game code a `scenes/dev`
## or `data/dev` path is named only by DevRoutes, whose routes open behind `is_enabled()` and check
## `ResourceLoader.exists` first, and no game script preloads one (a preload is a hard dependency).
## data/dev stays in every build (main.tscn's default scenario loads data/dev/arena files), so a
## resource may still depend on data/dev; only game code is held to DevRoutes for it.

const FileScan: GDScript = preload("res://tests/support/file_scan.gd")
const DEV_SCENES: String = "res://scenes/dev/"
const DEV_DATA: String = "res://data/dev/"
const ROUTES_FILE: String = "res://game/ui/DevRoutes.gd"
## Folders that never ship, or are the dev files themselves.
const UNSHIPPED: Array[String] = [
	"res://scenes/dev/",
	"res://data/dev/",
	"res://tests/",
	"res://tools/",
	"res://addons/gdUnit4/",
]


func test_no_shipped_scene_or_resource_depends_on_a_dev_scene() -> void:
	var offenders: Array[String] = []
	var scanned: int = 0
	for root: String in ["res://scenes", "res://data", "res://game", "res://assets"]:
		for extension: String in [".tscn", ".tres"]:
			for path: String in FileScan.list_files(root, extension):
				if _unshipped(path):
					continue
				scanned += 1
				if FileAccess.get_file_as_string(path).contains('path="' + DEV_SCENES):
					offenders.append(path)
	assert_int(scanned).is_greater(100)
	assert_array(offenders).is_empty()


func test_only_dev_routes_names_a_dev_path_in_game_code() -> void:
	var offenders: Array[String] = []
	var routes_named: int = 0
	for path: String in FileScan.list_files("res://game", ".gd"):
		var lines: PackedStringArray = FileScan.code_lines(FileAccess.get_file_as_string(path))
		for number: int in lines.size():
			var line: String = lines[number]
			if not (line.contains(DEV_SCENES) or line.contains(DEV_DATA)):
				continue
			if path == ROUTES_FILE and not line.contains("preload("):
				routes_named += 1
				continue
			offenders.append("%s:%d" % [path, number + 1])
	assert_array(offenders).is_empty()
	assert_int(routes_named).is_greater(0)  # The scan sees DevRoutes' constants.


func _unshipped(path: String) -> bool:
	for prefix: String in UNSHIPPED:
		if path.begins_with(prefix):
			return true
	return false
