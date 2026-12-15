extends GdUnitTestSuite
## A frame that merges new rows (a death, P211) runs one full pass over the rigs, not two: the sync
## a `ticked` handler makes (`sync_rows`) only merges, and the frame's `_process` places every rig.
## A reader of positions outside a frame still finds them placed. On controls_test, as
## test_unit_layer_rows.gd.

const SCENARIO: String = "res://data/scenarios/controls_test.tres"

var _runner: MatchRunner
var _layer: UnitLayer


func before_test() -> void:
	_runner = auto_free(MatchRunner.new())
	_runner.scenario = load(SCENARIO)
	_runner.start()
	var camera: RtsCamera = auto_free(RtsCamera.new())
	add_child(camera)
	_layer = auto_free(UnitLayer.new())
	_layer.runner = _runner
	_layer.camera = camera
	add_child(_layer)
	_layer.set_process(false)  # Frames come only from the calls here.
	_layer._process(0.0)


func after_test() -> void:
	CommandQueue.clear()


func test_a_merge_in_a_handler_and_the_frame_after_it_run_one_pass() -> void:
	_runner.world.hp[0] = 0  # Tank 1 dies in the next tick: the rows move.
	_runner.run_ticks(1)
	var before: int = _layer.rig_passes
	_layer.sync_rows()  # What a `ticked` handler does.
	_layer.sync_rows()
	assert_int(_layer.rig_passes).is_equal(before)
	_layer._process(0.05)
	assert_int(_layer.rig_passes).is_equal(before + 1)
	assert_int(_layer.rig_count()).is_equal(39)
	_layer._process(0.05)  # A frame with no change is one pass as well.
	assert_int(_layer.rig_passes).is_equal(before + 2)


func test_a_frame_with_its_own_merge_runs_one_pass() -> void:
	_runner.world.hp[0] = 0
	_runner.run_ticks(1)
	var before: int = _layer.rig_passes
	_layer._process(0.05)
	assert_int(_layer.rig_passes).is_equal(before + 1)


func test_a_reader_of_positions_finds_new_rows_placed() -> void:
	_runner.world.hp[0] = 0
	_runner.run_ticks(1)
	_layer.sync_rows()
	var before: int = _layer.rig_passes
	var at: Vector2 = _layer.unit_screen_position(0)  # Syncs and places.
	assert_int(_layer.rig_passes).is_equal(before + 1)
	var snap: MatchSnapshot = _runner.snapshot
	var want: Vector2 = IsoProjection.ground_to_px(snap.prev_pos_x[0], snap.prev_pos_y[0])
	assert_vector(_layer.rig(0).position).is_equal_approx(want, Vector2(0.001, 0.001))
	assert_bool(at != Vector2.ZERO).is_true()
