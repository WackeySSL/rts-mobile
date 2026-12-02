extends GdUnitTestSuite
## Plan row P880: the shot capture tool (`tools/capture/projectile_capture.tscn`). It is a developer
## tool, so it must never ship: it sits under `tools/capture/`, which every export preset leaves
## out. Without `--out` it starts no match and saves nothing, so a scene scan can open it. Every
## case fires an armed unit at the unarmed harvester, so no return fire enters the shots.

const Capture: GDScript = preload("res://tools/capture/projectile_capture.gd")
const SCENE: String = "res://tools/capture/projectile_capture.tscn"
const PRESETS: String = "res://export_presets.cfg"
const EXCLUDE: String = "tools/capture/*"
const UNITS: String = "res://data/units/%s.tres"


func test_the_scene_opens_without_out_and_starts_no_match() -> void:
	var packed: PackedScene = load(SCENE)
	assert_object(packed).is_not_null()
	var root: Node = auto_free(packed.instantiate())
	add_child(root)
	await await_idle_frame()
	await await_idle_frame()
	assert_bool(root.is_inside_tree()).is_true()
	assert_int(root.get_child_count()).is_equal(0)  # No main scene, so no match.
	assert_bool(root.is_processing()).is_false()
	remove_child(root)
	root.free()


func test_every_export_preset_leaves_the_tool_out() -> void:
	var presets: ConfigFile = ConfigFile.new()
	assert_int(presets.load(PRESETS)).is_equal(OK)
	var checked: int = 0
	for section: String in presets.get_sections():
		if not section.ends_with(".options") and presets.has_section_key(section, "exclude_filter"):
			var filters: PackedStringArray = []
			for part: String in String(presets.get_value(section, "exclude_filter")).split(","):
				filters.append(part.strip_edges())
			assert_array(Array(filters)).override_failure_message(section).contains([EXCLUDE])
			checked += 1
	assert_int(checked).is_greater_equal(4)
	assert_bool(SCENE.begins_with("res://" + EXCLUDE.trim_suffix("*"))).is_true()


func test_every_case_fires_an_armed_unit_at_the_unarmed_target() -> void:
	var target: UnitDef = load(UNITS % Capture.TARGET)
	assert_object(target).is_not_null()
	assert_object(target.weapon).is_null()  # Nothing fires back.
	var cases: Dictionary = Capture.CASES
	assert_array(cases.keys()).contains(["breaker", "wildcatter", "tank", "heavy", "artillery"])
	for name: String in cases:
		var plan: Array = cases[name]
		var attacker: UnitDef = load(UNITS % plan[0])
		assert_object(attacker).override_failure_message(name).is_not_null()
		assert_object(attacker.weapon).override_failure_message(name).is_not_null()
		assert_int(int(plan[1])).override_failure_message(name).is_greater(0)  # Gap in tiles.
		assert_int(int(plan[2])).override_failure_message(name).is_greater(0)  # Mid-flight ticks.
