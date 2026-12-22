extends GdUnitTestSuite
## The dev menu's "Perf support" button (P296's performance part): it sits after "Perf air", is at
## least 48 dp and opens the perf arena scene with the support arena (the base arena with 24 mines
## and repairs at work), judged against `support_golden_*` and framed as the base arena.

const Rig: GDScript = preload("res://tests/ui/support/perf_hud_rig.gd")
const ArenaRig: GDScript = preload("res://tests/ui/support/arena_rig.gd")
const GATE: String = "res://data/dev/perf_gate.tres"
const MIN_DP: float = 48.0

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


func test_the_dev_menu_has_the_button_after_perf_air_at_48_dp() -> void:
	var menu: Control = (load(DevRoutes.DEV_MENU_SCENE) as PackedScene).instantiate()
	add_child(menu)
	await await_idle_frame()
	var button: Button = menu.find_child("PerfSupportButton", true, false)
	var air: Button = menu.find_child("PerfAirButton", true, false)
	assert_str(button.text).is_equal("Perf support")
	assert_bool(button.disabled).is_false()
	assert_object(button.get_parent()).is_same(air.get_parent())
	assert_int(button.get_index()).is_equal(air.get_index() + 1)
	assert_float(button.get_combined_minimum_size().y).is_greater_equal(UiScale.dp(MIN_DP) - 0.5)
	remove_child(menu)
	menu.free()


func test_the_button_opens_the_perf_scene_with_the_support_arena() -> void:
	var tree: SceneTree = get_tree()
	var menu: Node = (load(DevRoutes.DEV_MENU_SCENE) as PackedScene).instantiate()
	tree.root.add_child(menu)
	tree.current_scene = menu
	await await_idle_frame()
	menu.find_child("PerfSupportButton", true, false).pressed.emit()
	await await_idle_frame()
	var arena: Node = tree.current_scene
	assert_str(arena.scene_file_path).is_equal(DevRoutes.PERF_ARENA_SCENE)
	assert_str(arena.arena_kind).is_equal(PerfHud.ARENA_SUPPORT)
	assert_str(arena.hud.arena_kind).is_equal(PerfHud.ARENA_SUPPORT)
	assert_str(arena.scenario.resource_path).is_equal(DevRoutes.PERF_SUPPORT_SCENARIO)
	arena.find_child("BackButton", true, false).pressed.emit()
	await await_idle_frame()
	assert_str(tree.current_scene.scene_file_path).is_equal(DevRoutes.DEV_MENU_SCENE)
	tree.current_scene.free()
	tree.current_scene = null


## The card reads the gate's `support_golden_*` and no other pair, a mismatch names those fields,
## and the card prints the draw-call forecast the base arena has.
func test_the_card_reads_the_support_pair_and_prints_the_forecast() -> void:
	var gate: PerfGateDef = load(GATE)
	var kind: String = PerfHud.ARENA_SUPPORT
	assert_bool(PerfBases.has_golden(kind)).is_true()
	assert_array(PerfBases.ticks(gate, kind)).is_equal(gate.support_golden_ticks)
	assert_array(PerfBases.hexes(gate, kind)).is_equal(gate.support_golden_hex)
	for other: PackedStringArray in [gate.golden_hex, gate.bases_golden_hex, gate.air_golden_hex]:
		assert_array(PerfBases.hexes(gate, kind)).is_not_equal(other)
	assert_str(PerfBases.fields(kind)).is_equal(" (support_golden_ticks, support_golden_hex)")
	var arena: Node2D = _open(kind)
	assert_str(arena.hud.summary()["arena"]).is_equal("support")
	assert_array(Array(arena.hud.card_lines())).contains([PerfBases.calls_line(0)])


## The whole run on the card: it matches every checkpoint, and the heavy window (600 frames at 4
## frames a tick, so 150 ticks) is there with the arena wholly in view, as the base arena's.
func test_the_shipped_support_arena_matches_every_checkpoint_and_has_a_heavy_window() -> void:
	var gate: PerfGateDef = load(GATE)
	var runner: MatchRunner = auto_free(MatchRunner.new())
	runner.scenario = load(DevRoutes.PERF_SUPPORT_SCENARIO)
	runner.match_seed = 42
	runner.start()
	var hud: PerfHud = auto_free(Rig.hud(gate))
	hud.runner = runner
	hud.arena_kind = PerfHud.ARENA_SUPPORT
	hud.run_ticks = 900
	add_child(hud)
	hud.restart()
	var heavy_ticks: int = 0
	for _tick: int in 900:
		runner.run_ticks(1)
		hud._on_post_draw()  # The card records after the draw.
		heavy_ticks += 1 if _rigs_in(runner.snapshot) >= gate.heavy_rigs else 0
	assert_int(heavy_ticks).is_greater_equal(150)
	var s: Dictionary = hud.summary()
	assert_int(s["golden_checked"]).is_equal(6)
	assert_int(s["golden_mismatch_tick"]).is_equal(-1)
	assert_array(s["verdicts"]).contains(["golden_hashes: PASS (MATCH, 6 checkpoints)"])


func test_the_camera_holds_every_sprite_as_on_the_base_arena() -> void:
	var arena: Node2D = _open(PerfHud.ARENA_SUPPORT)
	arena.frame_camera()
	var view: Rect2 = arena.camera.visible_world_rect().grow(1.0)
	var boxes: Array[Rect2] = arena.sprite_boxes()
	assert_int(boxes.size()).is_greater_equal(180)
	for box: Rect2 in boxes:
		assert_bool(view.encloses(box)).override_failure_message("%s in %s" % [box, view]).is_true()


## The scene draws what the arena is for: player 1's twelve mines and the ones it has found; "rigs
## only" hides them with the rest.
func test_the_scene_draws_the_mines() -> void:
	var arena: Node2D = _open(PerfHud.ARENA_SUPPORT)
	arena.runner.paused = true
	arena.runner.run_ticks(600)
	await await_idle_frame()
	await await_idle_frame()
	assert_int(arena.runner.snapshot.mine_count).is_equal(24)
	assert_int(arena.mine_layer.mark_count()).is_greater(12)
	arena.set_layer_mode(arena.MODE_RIGS_ONLY)
	assert_bool(arena.mine_layer.visible).is_false()
	arena.set_layer_mode(arena.MODE_ALL)
	assert_bool(arena.mine_layer.visible).is_true()


func _rigs_in(snap: MatchSnapshot) -> int:
	var rigs: int = 0
	for type: int in snap.type_index:
		rigs += 1 if snap.type_foot_w[type] == 0 else 0
	return rigs


func _open(kind: String) -> Node2D:
	var arena: Node2D = ArenaRig.make(_calls)
	arena.arena_kind = kind
	add_child(arena)
	_arenas.append(arena)
	return arena
