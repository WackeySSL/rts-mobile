extends GdUnitTestSuite
## The capture director core (plan row C1, ADR 0058 section 6), headless with no render: the demo
## script loader and its problems, the camera between keys in both shapes, the arguments, the still
## names, and the match a script builds (both seats the computer, SYNC, the script's seed), played
## a few ticks twice to the same hash.

const SAMPLE: String = "res://tools/capture/demos/curlew_crags_overview.tres"
const SCENARIO: String = "res://data/scenarios/skirmish_curlew_crags.tres"
const AI_FOSSIL: String = "res://data/ai/opponent_fossil.tres"
const AI_RENEW: String = "res://data/ai/opponent_renew.tres"
const LEVEL: String = "res://data/ai/difficulty/hard.tres"
const Director: GDScript = preload("res://tools/capture/capture_director.gd")
const SHORT_RUN: int = 30


func test_the_sample_demo_loads_with_no_problems() -> void:
	var loaded: Dictionary = DemoScript.load_script(SAMPLE)
	assert_array(Array(loaded["problems"])).is_empty()
	var demo: DemoScript = loaded["demo"]
	assert_object(demo).is_not_null()
	assert_int(demo.seats.size()).is_equal(2)
	assert_int(demo.camera_keys.size()).is_greater(0)
	assert_str(String(demo.shape)).is_equal("wide")


func test_a_missing_file_or_another_resource_is_refused() -> void:
	var missing: Dictionary = DemoScript.load_script("res://tools/capture/demos/none.tres")
	assert_object(missing["demo"]).is_null()
	assert_str(missing["problems"][0]).contains("no file")
	var other: Dictionary = DemoScript.load_script(SCENARIO)
	assert_object(other["demo"]).is_null()
	assert_str(other["problems"][0]).contains("not a DemoScript")


func test_a_good_script_has_no_problems() -> void:
	assert_array(Array(_demo().problems())).is_empty()


func test_each_broken_field_is_a_problem() -> void:
	var cases: Dictionary[String, Callable] = {
		"no scenario": func(d: DemoScript) -> void: d.scenario = null,
		"seats must": func(d: DemoScript) -> void: d.seats = [d.seats[0]],
		"no level": func(d: DemoScript) -> void: d.level = null,
		"is not wide or tall": func(d: DemoScript) -> void: d.shape = &"square",
		"end_tick must": func(d: DemoScript) -> void: d.end_tick = 0,
		"no camera key": func(d: DemoScript) -> void: d.camera_keys = [],
		"is not after": func(d: DemoScript) -> void: d.camera_keys[1].tick = 0,
		"is after end_tick": func(d: DemoScript) -> void: d.camera_keys[1].tick = 5000,
		"has no zoom": func(d: DemoScript) -> void: d.camera_keys[0].zoom = 0.0,
		"aims off the map": func(d: DemoScript) -> void: d.camera_keys[0].cell = Vector2i(99, 3),
		"out of order": func(d: DemoScript) -> void: d.stills = PackedInt32Array([300, 100]),
	}
	for expected: String in cases:
		var demo: DemoScript = _demo()
		cases[expected].call(demo)
		var found: String = " | ".join(demo.problems())
		assert_str(found).override_failure_message(expected + ": " + found).contains(expected)
	# A seat that is not an AiDef is refused too.
	var wrong: DemoScript = _demo()
	wrong.seats = [wrong.level, wrong.seats[1]]
	assert_str(" | ".join(wrong.problems())).contains("seats must")


func test_the_camera_holds_before_the_first_key_and_after_the_last() -> void:
	var demo: DemoScript = _demo()
	var first: Dictionary = demo.camera_at(0.0, DemoScript.SHAPE_WIDE)
	assert_vector(first["centre"]).is_equal(DemoScript.cell_px(Vector2i(10, 10)))
	assert_float(first["zoom"]).is_equal(1.0)
	var past: Dictionary = demo.camera_at(9999.0, DemoScript.SHAPE_WIDE)
	assert_vector(past["centre"]).is_equal(DemoScript.cell_px(Vector2i(40, 40)))
	assert_float(past["zoom"]).is_equal(0.5)


func test_the_camera_eases_between_keys_on_the_later_keys_curve() -> void:
	var demo: DemoScript = _demo()
	var a: Vector2 = DemoScript.cell_px(Vector2i(10, 10))
	var b: Vector2 = DemoScript.cell_px(Vector2i(40, 40))
	var half: Dictionary = demo.camera_at(150.0, DemoScript.SHAPE_WIDE)  # Linear: the middle.
	assert_vector(half["centre"]).is_equal_approx(a.lerp(b, 0.5), Vector2.ONE * 0.01)
	assert_float(half["zoom"]).is_equal_approx(0.75, 0.0001)
	demo.camera_keys[1].ease_curve = -2.0  # In and out: slow at the ends, the middle unchanged.
	var early: Dictionary = demo.camera_at(30.0, DemoScript.SHAPE_WIDE)
	var weight: float = ease(0.1, -2.0)
	assert_vector(early["centre"]).is_equal_approx(a.lerp(b, weight), Vector2.ONE * 0.01)
	assert_float(weight).is_less(0.1)


func test_the_tall_shape_takes_its_own_zoom_where_one_is_set() -> void:
	var demo: DemoScript = _demo()
	demo.camera_keys[0].zoom_tall = 0.8
	assert_float(demo.camera_at(0.0, DemoScript.SHAPE_TALL)["zoom"]).is_equal(0.8)
	assert_float(demo.camera_at(0.0, DemoScript.SHAPE_WIDE)["zoom"]).is_equal(1.0)
	# No tall zoom on the last key: the tall shape uses its wide zoom.
	assert_float(demo.camera_at(9999.0, DemoScript.SHAPE_TALL)["zoom"]).is_equal(0.5)


## An exported typed array of a script class (`Array[CameraKey]`) keeps the script in a cache that
## GDScript::clear() leaves alone, and hundreds of scripts leak at exit (it broke a CI shard): the
## capture tools export such lists as `Array[Resource]` and check each entry instead.
func test_no_capture_tool_exports_a_typed_array_of_a_script_class() -> void:
	var allowed: PackedStringArray = ["Resource", "int", "float", "bool", "String", "StringName"]
	var offenders: PackedStringArray = PackedStringArray()
	var scanned: int = 0
	for file_name: String in DirAccess.get_files_at("res://tools/capture/"):
		if not file_name.ends_with(".gd"):
			continue
		scanned += 1
		for line: String in FileAccess.get_file_as_string("res://tools/capture/" + file_name).split(
			"\n"
		):
			if not (line.begins_with("@export var ") and line.contains(": Array[")):
				continue
			var element: String = line.get_slice(": Array[", 1).get_slice("]", 0)
			if not allowed.has(element):
				offenders.append(file_name + ": " + line)
	assert_int(scanned).is_greater(3)
	assert_array(Array(offenders)).is_empty()


func test_the_arguments() -> void:
	var good: Dictionary = Director.parse_args(
		PackedStringArray(["--demo=" + SAMPLE, "--out=/tmp/x", "--shape=tall"])
	)
	assert_str(good["error"]).is_empty()
	assert_str(good["demo"]).is_equal(SAMPLE)
	assert_str(good["out"]).is_equal("/tmp/x")
	assert_str(String(good["shape"])).is_equal("tall")
	assert_str(Director.parse_args(PackedStringArray([]))["error"]).contains("--demo=")
	var shape: Dictionary = Director.parse_args(PackedStringArray(["--demo=a", "--shape=square"]))
	assert_str(shape["error"]).contains("wide or tall")
	var unknown: Dictionary = Director.parse_args(PackedStringArray(["--demo=a", "--fast"]))
	assert_str(unknown["error"]).contains("unknown argument --fast")


func test_a_still_is_named_by_the_script_the_shape_and_the_tick() -> void:
	var demo: DemoScript = DemoScript.load_script(SAMPLE)["demo"]
	var name: String = Director.still_name(demo, DemoScript.SHAPE_TALL, 2700)
	assert_str(name).is_equal("curlew_crags_overview_tall_t2700.png")


func test_the_match_seats_the_computer_on_both_sides_in_sync_mode() -> void:
	var demo: DemoScript = _demo()
	var main: Node = auto_free(Director.build_match(demo))
	var runner: MatchRunner = main.get_node("MatchRunner") as MatchRunner
	assert_object(runner.scenario).is_same(demo.scenario)
	assert_int(runner.match_seed).is_equal(demo.match_seed)
	assert_int(runner.first_opponent).is_equal(1)
	assert_int(runner.opponents.size()).is_equal(2)
	assert_object(runner.opponents[0]).is_same(demo.seats[0])
	assert_object(runner.opponents[1]).is_same(demo.seats[1])
	assert_array(runner.opponent_levels).is_equal([demo.level, demo.level])
	assert_int(runner.tick_mode).is_equal(MatchRunner.TickMode.SYNC)


func test_the_same_script_plays_to_the_same_hash() -> void:
	var hashes: Array[int] = []
	for _run: int in 2:
		var main: Node = Director.build_match(_demo())
		add_child(main)
		var runner: MatchRunner = main.get_node("MatchRunner") as MatchRunner
		runner.paused = true
		Director.apply_view(main, _demo())
		assert_bool((main.get_node("Hud") as CanvasLayer).visible).is_false()
		assert_bool((main.get_node("FogLayer") as CanvasItem).visible).is_false()
		runner.run_ticks(SHORT_RUN)
		assert_int(runner.world.tick).is_equal(SHORT_RUN)
		hashes.append(runner.last_hash)
		main.queue_free()
		await get_tree().process_frame
	assert_int(hashes[0]).is_equal(hashes[1])


## Keys at ticks 0 (cell 10,10, zoom 1) and 300 (cell 40,40, zoom 0.5, linear); end at 600.
func _demo() -> DemoScript:
	var demo: DemoScript = DemoScript.new()
	demo.scenario = load(SCENARIO) as ScenarioDef
	demo.seats = [load(AI_FOSSIL), load(AI_RENEW)]
	demo.level = load(LEVEL) as AiDifficultyDef
	demo.end_tick = 600
	demo.stills = PackedInt32Array([0, 300])
	demo.camera_keys = [_key(0, Vector2i(10, 10), 1.0, 1.0), _key(300, Vector2i(40, 40), 0.5, 1.0)]
	return demo


func _key(tick: int, cell: Vector2i, zoom: float, curve: float) -> CameraKey:
	var key: CameraKey = CameraKey.new()
	key.tick = tick
	key.cell = cell
	key.zoom = zoom
	key.ease_curve = curve
	return key
