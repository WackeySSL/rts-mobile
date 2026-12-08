extends GdUnitTestSuite
## Perf on relief (plan row P692, ADR 0055 sections 11 and 15): the dev menu's "Perf showcase"
## button opens the perf arena scene on P691's Highland showcase with a Normal computer on each seat
## (the shipped defs, `first_opponent` 1) and no golden pair; the base arena's map now has relief.
## On a relief map the card's second line is the relief line (`PerfRelief`): fps, frame p95, draw
## calls p95, the relief sprites the `WallLayer` made (pieces and props) and `mapgen_ms`, one
## generation of the medium landscape at 64 timed while the scene loads. Flat arenas print no such
## line and time nothing. No time is asserted (a clock here is noise): only that one was taken.
## The draw-call figures below ("draw calls 40", "draw calls 11") are fixtures fed to the HUD, not
## measurements of any arena; the measured ones are in ADR 0055's P687d notes.

const Rig: GDScript = preload("res://tests/ui/support/perf_hud_rig.gd")
const ArenaRig: GDScript = preload("res://tests/ui/support/arena_rig.gd")
const RELIEF_HEAD: String = "relief | fps "

var _calls: Array[String] = []
var _arenas: Array[Node2D] = []


func after_test() -> void:
	_arenas.reverse()
	for arena: Node2D in _arenas:
		if is_instance_valid(arena):
			ArenaRig.close(self, arena)
	_arenas.clear()
	_calls.clear()
	CommandQueue.clear()


func test_the_dev_menu_has_the_showcase_button_last_at_48_dp() -> void:
	assert_bool(ResourceLoader.exists(DevRoutes.PERF_SHOWCASE_SCENARIO)).is_true()
	var menu: Control = (load(DevRoutes.DEV_MENU_SCENE) as PackedScene).instantiate()
	add_child(menu)
	await await_idle_frame()
	var button: Button = menu.find_child("PerfShowcaseButton", true, false)
	var before: Button = menu.find_child("PerfAiBaseButton", true, false)
	assert_str(button.text).is_equal("Perf showcase")
	assert_bool(button.disabled).is_false()
	assert_object(button.get_parent()).is_same(before.get_parent())
	assert_int(button.get_index()).is_equal(before.get_index() + 1)
	assert_float(button.size.y).is_greater_equal(UiScale.dp(48.0) - 0.5)
	remove_child(menu)
	menu.free()


func test_the_button_opens_the_showcase_with_two_normal_computers_and_back_returns() -> void:
	var tree: SceneTree = get_tree()
	var menu: Node = (load(DevRoutes.DEV_MENU_SCENE) as PackedScene).instantiate()
	tree.root.add_child(menu)
	tree.current_scene = menu
	await await_idle_frame()
	menu.find_child("PerfShowcaseButton", true, false).pressed.emit()
	await await_idle_frame()
	var arena: Node = tree.current_scene
	assert_str(arena.scene_file_path).is_equal(DevRoutes.PERF_ARENA_SCENE)
	assert_str(arena.arena_kind).is_equal(PerfHud.ARENA_SHOWCASE)
	assert_str(arena.hud.summary()["arena"]).is_equal("showcase")
	assert_str(arena.scenario.resource_path).is_equal(DevRoutes.PERF_SHOWCASE_SCENARIO)
	assert_bool(arena.scenario.map.relief).is_true()
	var runner: MatchRunner = arena.runner
	assert_int(runner.first_opponent).is_equal(1)
	var paths: Array = runner.opponents.map(func(def: AiDef) -> String: return def.resource_path)
	assert_array(paths).is_equal([DevRoutes.OPPONENT_FOSSIL, DevRoutes.OPPONENT_RENEW])
	for level: AiDifficultyDef in runner.opponent_levels:
		assert_str(level.resource_path).is_equal(DevRoutes.LEVEL_NORMAL)
	arena.find_child("BackButton", true, false).pressed.emit()
	await await_idle_frame()
	assert_str(tree.current_scene.scene_file_path).is_equal(DevRoutes.DEV_MENU_SCENE)
	tree.current_scene.free()
	tree.current_scene = null


## Both relief arenas time one generation while they load and count the relief they draw; the card
## prints the relief line second, and the showcase has no golden pair.
func test_the_relief_arenas_put_the_relief_line_on_the_card() -> void:
	for kind: String in [PerfHud.ARENA_SHOWCASE, PerfHud.ARENA_BASES]:
		var arena: Node2D = _open(kind)
		for frame: int in 3:
			await await_idle_frame()
		var hud: PerfHud = arena.hud
		var s: Dictionary = hud.summary()
		assert_float(s["mapgen_ms"]).override_failure_message(kind).is_greater(0.0)
		assert_int(s["mapgen_attempts"]).override_failure_message(kind).is_greater(0)
		assert_int(s["relief_sprites"]).override_failure_message(kind).is_greater(0)
		assert_int(s["relief_sprites"]).is_equal(PerfRelief.sprites(arena.wall_layer))
		assert_int(s["relief_props"]).is_equal(arena.wall_layer.prop_count())
		assert_int(s["relief_props"]).override_failure_message(kind).is_greater(0)  # Woods.
		var lines: PackedStringArray = hud.card_lines()
		assert_str(lines[1]).override_failure_message(kind).starts_with(RELIEF_HEAD)
	assert_bool(PerfBases.has_golden(PerfHud.ARENA_SHOWCASE)).is_false()
	assert_bool(PerfBases.is_ai(PerfHud.ARENA_SHOWCASE)).is_true()


func test_the_flat_arenas_time_nothing_and_print_no_relief_line() -> void:
	for kind: String in [PerfHud.ARENA_UNITS, PerfHud.ARENA_AIR]:
		var arena: Node2D = _open(kind)
		await await_idle_frame()
		var hud: PerfHud = arena.hud
		assert_float(hud.mapgen_ms).override_failure_message(kind).is_equal(0.0)
		assert_int(hud.relief_sprites).override_failure_message(kind).is_equal(0)
		for text: String in hud.card_lines():
			assert_bool(text.begins_with(RELIEF_HEAD)).override_failure_message(kind).is_false()


func test_the_relief_line_over_fixed_numbers() -> void:
	var hud: PerfHud = auto_free(Rig.hud())
	hud.arena_kind = PerfHud.ARENA_BASES
	Rig.run(hud)
	hud.relief_sprites = 412
	hud.relief_props = 30
	hud.mapgen_ms = 87.25
	hud.mapgen_attempts = 2
	var s: Dictionary = hud.summary()
	var want: String = (
		"relief | fps %.1f | frame p95 %.1f ms | all frames p95: draw calls 40, view 3.00 ms, "
		+ "render CPU 1.00 ms | relief sprites 412 (props 30) | mapgen_ms 87.2 (map_2 64, 2 "
		+ "attempts; target 150 typical, 400 worst) (no verdict)"
	)
	want = want % [s["fps_avg"], s["frame_p95_ms"]]
	assert_str(PerfRelief.line(s)).is_equal(want)
	assert_str(hud.card_lines()[1]).is_equal(want)


## A relief arena whose rigs never fill the heavy window (the showcase's match start: 12 units)
## still reports draw calls, view and render CPU on the relief line, over every recorded frame; the
## heavy-window keys and their verdicts stay as they were (0, and the work rows fail for it).
func test_zero_heavy_frames_still_give_all_frame_figures_on_the_relief_line() -> void:
	var hud: PerfHud = auto_free(Rig.hud())
	hud.arena_kind = PerfHud.ARENA_SHOWCASE
	hud.relief_sprites = 1394
	hud.mapgen_ms = 1.0
	# 600 frames with 3 rigs in view: none is heavy.
	Rig.frames(hud, 600, {"rigs": 3, "calls": 11, "process": 4000, "render": 2000})
	var s: Dictionary = hud.summary()
	assert_int(s["heavy_frames"]).is_equal(0)
	assert_int(s["draw_calls_p95"]).is_equal(0)
	assert_int(s["draw_calls_all_p95"]).is_equal(11)
	assert_float(s["view_all_p95_ms"]).is_equal_approx(4.0, 0.001)
	assert_float(s["render_cpu_all_p95_ms"]).is_equal_approx(2.0, 0.001)
	var line: String = hud.card_lines()[1]
	assert_str(line).contains("all frames p95: draw calls 11, view 4.00 ms, render CPU 2.00 ms")
	assert_str(line).contains("relief sprites 1394")


## The showcase frames a fixed view: zoom 1 on its central plateau, the same at every run start.
func test_the_showcase_frames_its_plateau_at_zoom_1() -> void:
	var arena: Node2D = _open(PerfHud.ARENA_SHOWCASE)
	await await_idle_frame()
	var cell: Vector2i = arena.SHOWCASE_CELL
	var map: MapDef = arena.scenario.map
	assert_str(map.heights[cell.y][cell.x]).is_equal("1")  # High ground.
	for run: int in 2:
		arena.camera.zoom = Vector2(1.7, 1.7)  # Wherever a finger left it.
		arena.frame_camera()
		assert_float(arena.camera.zoom.x).is_equal(1.0)
		var centre: Vector2 = arena.camera.get_screen_center_position()
		var want: Vector2 = IsoProjection.cell_centre_px(cell.x, cell.y)
		assert_float(centre.distance_to(want)).is_less(1.0)


## The screen stays on while a run records (P692): the arena asks at the first run's start and at
## each "Run again", and lets it sleep when the run ends and when the arena is left. Headless (and
## off the web) `ScreenWake` is a no-op and says it cannot ask.
func test_the_screen_is_kept_on_from_run_start_to_run_end() -> void:
	var wakes: Array[bool] = []
	var arena: Node2D = ArenaRig.make(_calls)
	arena.arena_kind = PerfHud.ARENA_SHOWCASE
	arena.wake_sink = func(on: bool) -> void: wakes.append(on)
	add_child(arena)
	_arenas.append(arena)
	await await_idle_frame()
	assert_array(wakes).is_equal([true])
	arena.hud.run_finished.emit()
	assert_array(wakes).is_equal([true, false])
	arena.hud.before_restart.call()  # "Run again".
	assert_array(wakes).is_equal([true, false, true])
	ArenaRig.close(self, arena)
	assert_array(wakes).is_equal([true, false, true, false])
	assert_bool(ScreenWake.available()).is_false()
	ScreenWake.set_on(true)  # Nothing to ask headless: no error.
	ScreenWake.set_on(false)


## The timed map is a real one: the preset exists, the size is one of its sizes and it generates.
func test_the_timed_generation_makes_its_map() -> void:
	var preset: MapGenPresetDef = GeneratedMatch.preset_of(PerfRelief.MAPGEN_TYPE)
	assert_object(preset).is_not_null()
	assert_bool(preset.sizes.has(PerfRelief.MAPGEN_SIZE)).is_true()
	assert_int(PerfRelief.MAPGEN_SIZE).is_equal(preset.sizes[preset.sizes.size() - 1])
	var timed: Dictionary = PerfRelief.time_mapgen()
	assert_bool(timed["ok"]).is_true()
	assert_int(timed["attempts"]).is_greater(0)
	assert_int(PerfRelief.sprites(null)).is_equal(0)


func _open(kind: String) -> Node2D:
	var arena: Node2D = ArenaRig.make(_calls)
	arena.arena_kind = kind
	add_child(arena)
	_arenas.append(arena)
	return arena
