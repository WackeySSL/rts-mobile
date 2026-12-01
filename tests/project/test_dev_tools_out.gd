extends GdUnitTestSuite
## Plan row B30: the developer capture and probe tools never ship. `scenes/dev` is packed into every
## build (`export_filter="all_resources"`; the Web preview's dev menu opens its routes), so a shot
## tool there would land in the store APK. They live under `tools/capture/`, which every preset
## leaves out. The dev routes stay in `scenes/dev`: the dev menu, the art gallery, the touch probe
## and the perf arena (DevRoutes). The scene scan (`test_scenes_instantiate`) only walks
## `res://scenes`, so this suite opens every tool scene once too: each saves nothing and starts no
## match without its `--out`.

const FileScan: GDScript = preload("res://tests/support/file_scan.gd")
const DEV_DIR: String = "res://scenes/dev"
const TOOLS_DIR: String = "res://tools/capture"
const PRESETS: String = "res://export_presets.cfg"
const EXCLUDE: String = "tools/capture/*"
## Name parts that mark a shot or probe tool.
const TOOL_MARKS: Array[String] = ["_capture", "_probe", "_shots"]
## A dev route that is a probe by name but belongs to the Web preview's dev menu.
const ROUTES: Array[String] = [DevRoutes.TOUCH_PROBE_SCENE]
## The tools B30 moved: each must be under tools/capture.
const MOVED: Array[String] = [
	"dock_capture",
	"radar_capture",
	"silhouette_capture",
	"uf1_capture",
	"walls_capture",
	"guide_shots",
	"model_matrix_probe",
	"silhouette_probe",
	"silhouette_tanks",
]


func test_no_capture_or_probe_tool_is_under_scenes_dev() -> void:
	var offenders: Array[String] = []
	for path: String in _files(DEV_DIR):
		if ROUTES.has(path.trim_suffix(".gd") + ".tscn") or ROUTES.has(path):
			continue
		for mark: String in TOOL_MARKS:
			if path.get_file().contains(mark):
				offenders.append(path)
	assert_array(offenders).is_empty()


func test_the_dev_routes_stay_under_scenes_dev() -> void:
	for path: String in [
		DevRoutes.DEV_MENU_SCENE,
		DevRoutes.ART_GALLERY_SCENE,
		DevRoutes.TOUCH_PROBE_SCENE,
		DevRoutes.PERF_ARENA_SCENE,
	]:
		assert_str(path).starts_with(DEV_DIR + "/")
		assert_bool(ResourceLoader.exists(path)).override_failure_message(path).is_true()


func test_every_moved_tool_is_under_tools_capture() -> void:
	for name: String in MOVED:
		var scene: String = "%s/%s.tscn" % [TOOLS_DIR, name]
		assert_bool(ResourceLoader.exists(scene)).override_failure_message(scene).is_true()
		var old: String = "%s/%s.tscn" % [DEV_DIR, name]
		assert_bool(ResourceLoader.exists(old)).override_failure_message(old).is_false()


func test_every_export_preset_leaves_tools_capture_out() -> void:
	var presets: ConfigFile = ConfigFile.new()
	assert_int(presets.load(PRESETS)).is_equal(OK)
	var checked: int = 0
	for section: String in presets.get_sections():
		if section.ends_with(".options") or not presets.has_section_key(section, "exclude_filter"):
			continue
		var filters: Array[String] = []
		for part: String in String(presets.get_value(section, "exclude_filter")).split(","):
			filters.append(part.strip_edges())
		assert_array(filters).override_failure_message(section).contains([EXCLUDE])
		checked += 1
	assert_int(checked).is_greater_equal(4)


func test_every_tool_scene_opens_without_its_arguments() -> void:
	var scenes: Array[String] = FileScan.list_files(TOOLS_DIR, ".tscn")
	assert_int(scenes.size()).is_greater_equal(MOVED.size())
	for path: String in scenes:
		var packed: PackedScene = load(path)
		assert_object(packed).override_failure_message("cannot load %s" % path).is_not_null()
		var root: Node = auto_free(packed.instantiate())
		add_child(root)
		await await_idle_frame()
		assert_bool(root.is_inside_tree()).override_failure_message(path).is_true()
		remove_child(root)
		root.free()


func _files(dir: String) -> Array[String]:
	var found: Array[String] = []
	for extension: String in [".tscn", ".gd"]:
		found.append_array(FileScan.list_files(dir, extension))
	return found
