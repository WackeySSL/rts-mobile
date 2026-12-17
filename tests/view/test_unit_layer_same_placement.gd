extends GdUnitTestSuite
## Row 211 PR B: `UnitLayer._update_rigs` reads each rig once and skips the shot lookup when no
## shot is noted, and `DockView` lists its rows when they change, not at every tick. The rigs must
## stand, show and face exactly as with the old code (`tests/support/old_unit_update.gd`,
## `old_dock_view.gd`) over fights of many ticks and frames: tanks sent into the red block (hits,
## deaths, merges), rifle squads, and the bases arena's tankers that dock at their refineries.

const OldUpdate: GDScript = preload("res://tests/support/old_unit_update.gd")
const OldDock: GDScript = preload("res://tests/support/old_dock_view.gd")
const CONTROLS: String = "res://data/scenarios/controls_test.tres"
const ARENA: String = "res://data/scenarios/perf_arena.tres"

var _runner: MatchRunner
var _camera: RtsCamera
var _now: Array[int] = [100]
var _new: UnitLayer
var _old: UnitLayer
var _docked_seen: int = 0


func _start(scenario_path: String) -> void:
	_runner = auto_free(MatchRunner.new())
	_runner.scenario = load(scenario_path)
	_runner.start()
	_camera = auto_free(RtsCamera.new())
	add_child(_camera)
	_new = _layer(UnitLayer.new())
	_old = _layer(OldUpdate.new())
	_old.docks = OldDock.new()


func after_test() -> void:
	CommandQueue.clear()


func _layer(made: UnitLayer) -> UnitLayer:
	made.runner = _runner
	made.camera = _camera
	made.clock = func() -> int: return _now[0]
	auto_free(made)
	add_child(made)
	made.set_process(false)
	return made


func _frame(why: String) -> void:
	_now[0] += 17
	for layer: UnitLayer in [_new, _old]:
		layer._process(0.017)
	assert_int(_new._rigs.size()).override_failure_message(why + ": rows").is_equal(
		_old._rigs.size()
	)
	for row: int in _new._rigs.size():
		var a: Node2D = _new._rigs[row]
		var b: Node2D = _old._rigs[row]
		if a == null or b == null:
			assert_bool(a == b).is_true()
			continue
		(
			assert_bool(a.position == b.position)
			. override_failure_message("%s: position of row %d" % [why, row])
			. is_true()
		)
		assert_bool(a.visible == b.visible).override_failure_message(why + ": visible").is_true()
	for pair: Array in [
		[_new._frames, _old._frames],
		[_new._heading, _old._heading],
		[_new._aim, _old._aim],
		[_new._turret, _old._turret],
		[_new.docks.touched, _old.docks.touched],
		[_new.docks._weight, _old.docks._weight],
	]:
		assert_array(pair[0]).override_failure_message(why + ": columns").is_equal(pair[1])
	_docked_seen += _new.docks.touched.count(1)


func _play(ticks: int, frames: int, tag: String) -> void:
	for tick: int in ticks:
		_runner.run_ticks(1)
		for frame: int in frames:
			_frame("%s tick %d frame %d" % [tag, tick, frame])


func test_a_fight_of_tanks_places_the_rigs_as_before() -> void:
	_start(CONTROLS)
	var ids: PackedInt32Array = PackedInt32Array([1, 2, 3, 4, 5, 6, 7, 8])
	CommandQueue.submit(Command.attack_move(1, ids, 33000, 10000))
	_play(90, 3, "tanks")
	var turned: bool = false
	for angle: float in _new._heading:
		turned = turned or angle != 0.0
	assert_bool(turned).is_true()  # They drove and turned.


func test_squads_place_the_rigs_as_before() -> void:
	_start(ARENA)
	_play(60, 2, "squads")


func test_tankers_that_dock_are_placed_as_before_and_ask_the_docks_the_same() -> void:
	_start(DevRoutes.PERF_BASES_SCENARIO)
	_play(300, 1, "bases")
	assert_int(_docked_seen).is_greater(0)
	var blended: bool = false
	for weight: float in _new.docks._weight:
		blended = blended or weight > 0.0
	assert_bool(blended).is_true()  # A tanker was docked at the end.
