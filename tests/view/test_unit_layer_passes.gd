extends GdUnitTestSuite
## A frame that merges new rows (a death, P211) runs one full pass over the rigs, not two: the sync
## a `ticked` handler makes (`sync_rows`) only merges, and the frame's `_process` places every rig.
## The rows a sync makes (a new match, a spawn, a claim) have their rigs placed at once, so a
## `ticked` handler that reads a position right after `sync_rows()` is right. On controls_test, as
## test_unit_layer_rows.gd.

const SCENARIO: String = "res://data/scenarios/controls_test.tres"

var _runner: MatchRunner
var _layer: UnitLayer
var _camera: RtsCamera


func before_test() -> void:
	_runner = auto_free(MatchRunner.new())
	_runner.scenario = load(SCENARIO)
	_runner.start()
	_camera = auto_free(RtsCamera.new())
	add_child(_camera)
	_layer = auto_free(UnitLayer.new())
	_layer.runner = _runner
	_layer.camera = _camera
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


func test_new_rows_have_their_rigs_placed_right_after_sync_rows() -> void:
	var fresh: UnitLayer = auto_free(UnitLayer.new())  # Every row of a new match is new.
	fresh.runner = _runner
	fresh.camera = _camera
	fresh.set_process(false)
	add_child(fresh)  # Its _ready syncs.
	var snap: MatchSnapshot = _runner.snapshot
	assert_int(fresh.rig_passes).is_equal(0)  # Placing the new rows is not a full pass.
	for row: int in snap.unit_count():
		var from: Vector2 = IsoProjection.ground_to_px(snap.prev_pos_x[row], snap.prev_pos_y[row])
		var to: Vector2 = IsoProjection.ground_to_px(snap.pos_x[row], snap.pos_y[row])
		var want: Vector2 = from.lerp(to, _runner.alpha())
		assert_vector(fresh.rig(row).position).is_equal_approx(want, Vector2(0.001, 0.001))
