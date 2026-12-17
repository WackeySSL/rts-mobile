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
var _waiting_total: int = 0


func _start(scenario_path: String) -> void:
	_runner = auto_free(MatchRunner.new())
	_runner.scenario = load(scenario_path)
	_runner.start()
	_camera = auto_free(RtsCamera.new())
	add_child(_camera)
	_new = _layer(UnitLayer.new())
	_new.stagger = true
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


## One frame of both layers. The old layer does all of its flip work at once; the new one staggers
## it (row 249): a row that did not wait shows what the old layer shows; a row that waited
## (`_flips.owed` after the frame) keeps what it showed before the frame, and does the work in
## the next frame, where it shows what the old layer shows again. Positions and visibility never
## differ.
func _frame(why: String) -> void:
	_now[0] += 17
	var before: Dictionary = _hull_state(_new)
	var owed_before: Dictionary = _owed_by_id()  # Rows move with a merge: by unit id.
	var flipped_before: int = _new._flips.flip_tick
	_new._process(0.017)
	_old._process(0.017)
	assert_int(_new._rigs.size()).override_failure_message(why + ": rows").is_equal(
		_old._rigs.size()
	)
	var waiting: int = 0
	# Rows that owed work and run in a frame with a new publish turn toward the newest pair, which
	# the old code met a frame earlier: they are not compared there.
	var catches_up: bool = owed_before.values().has(1) and _new._flips.flip_tick != flipped_before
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
		var waited: bool = _new._flips.owed[row] != 0
		waiting += int(waited)
		if waited:
			# The frame and the heading did not move (the aim, a tick's input, is taken at once),
			# and a row never waits two frames in a row.
			(
				assert_int(owed_before.get(_new._ids[row], 0))
				. override_failure_message("%s: row %d waits twice" % [why, row])
				. is_equal(0)
			)
			if before.has(_new._ids[row]):
				(
					assert_array(_hull_of(_new, row).slice(0, 2))
					. override_failure_message("%s: waiting row %d moved" % [why, row])
					. is_equal(before[_new._ids[row]].slice(0, 2))
				)
		elif not catches_up:
			var now: Array = _hull_of(_new, row)
			var then: Array = _hull_of(_old, row)
			(
				assert_int(now[0])
				. override_failure_message("%s: hull frame of row %d" % [why, row])
				. is_equal(then[0])
			)
			# One turn of two steps against two turns of one: the same angle but for the last bit.
			assert_float(now[1]).is_equal_approx(then[1], 1.0e-9)
			assert_float(now[2]).is_equal_approx(then[2], 1.0e-9)
			# The turret too, shown and angled: it follows the hull as far as the hull turned.
			(
				assert_int(_new._frames[row * 2 + 1])
				. override_failure_message("%s: turret frame of row %d" % [why, row])
				. is_equal(_old._frames[row * 2 + 1])
			)
			assert_float(_new._turret[row]).is_equal_approx(_old._turret[row], 1.0e-9)
	# Never both halves in one frame: a frame that owes work has run the other half only.
	_waiting_total += waiting
	for pair: Array in [[_new.docks.touched, _old.docks.touched]]:
		assert_array(pair[0]).override_failure_message(why + ": columns").is_equal(pair[1])
	_docked_seen += _new.docks.touched.count(1)


## What each row owes, by unit id.
func _owed_by_id() -> Dictionary:
	var out: Dictionary = {}
	for row: int in _new._ids.size():
		out[_new._ids[row]] = _new._flips.owed[row] if row < _new._flips.owed.size() else 0
	return out


## The hull side of row `row`: the frame, the heading and the aim.
func _hull_of(layer: UnitLayer, row: int) -> Array:
	return [layer._frames[row * 2], layer._heading[row], layer._aim[row]]


func _hull_state(layer: UnitLayer) -> Dictionary:
	var out: Dictionary = {}
	for row: int in layer._ids.size():
		if layer._rigs[row] != null:
			out[layer._ids[row]] = _hull_of(layer, row)
	return out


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
	_play(300, 3, "bases")
	assert_int(_docked_seen).is_greater(0)
	var blended: bool = false
	for weight: float in _new.docks._weight:
		blended = blended or weight > 0.0
	assert_bool(blended).is_true()  # A tanker was docked at the end.
