extends GdUnitTestSuite
## Plan row B31: the Play build leaves `scenes/dev/*` out (export_presets.cfg, preset "Android
## internal"), so nothing the game ships may need a file there. A shipped scene or resource that
## ext-resources a `scenes/dev` file would fail to load in that build. In game code a `scenes/dev`
## or `data/dev` path is named only by DevRoutes, whose routes open behind `is_enabled()` and check
## `ResourceLoader.exists` first, and no game script preloads one (a preload is a hard dependency).
## B32: the Play build also leaves out data/dev and the dev scenarios built on it, so no shipped
## scene or resource may depend on those either (main.tscn names its default scenario by path).

const FileScan: GDScript = preload("res://tests/support/file_scan.gd")
const DEV_SCENES: String = "res://scenes/dev/"
const DEV_DATA: String = "res://data/dev/"
const ROUTES_FILE: String = "res://game/ui/DevRoutes.gd"
## The scenarios only the dev routes open, left out of the Play build with data/dev (B32).
const DEV_SCENARIOS: Array[String] = [
	"res://data/scenarios/controls_test.tres",
	"res://data/scenarios/dev_",
	"res://data/scenarios/perf_",
	"res://data/scenarios/walls_sandbox.tres",
]
## Folders and files that never ship in the Play build, or are the dev files themselves.
const UNSHIPPED: Array[String] = [
	"res://scenes/dev/",
	"res://data/dev/",
	"res://data/scenarios/controls_test.tres",
	"res://data/scenarios/dev_",
	"res://data/scenarios/perf_",
	"res://data/scenarios/walls_sandbox.tres",
	"res://tests/",
	"res://tools/",
	"res://addons/gdUnit4/",
]


func test_no_shipped_scene_or_resource_depends_on_dev_files() -> void:
	var offenders: Array[String] = []
	var scanned: int = 0
	for root: String in ["res://scenes", "res://data", "res://game", "res://assets"]:
		for extension: String in [".tscn", ".tres"]:
			for path: String in FileScan.list_files(root, extension):
				if _unshipped(path):
					continue
				scanned += 1
				var text: String = FileAccess.get_file_as_string(path)
				for dev: String in [DEV_SCENES, DEV_DATA] + DEV_SCENARIOS:
					if text.contains('path="' + dev):
						offenders.append("%s -> %s" % [path, dev])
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
