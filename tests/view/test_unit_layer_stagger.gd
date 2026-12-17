extends GdUnitTestSuite
## Row 249: on a publish frame half of the rigs do the hull side of their flip work and the other
## half does it in the next frame (`UnitLayer._flips.owed`). The rule, as these cases pin it:
## - with no half owing, the half of the rows whose parity is `_first_half` goes first, and
##   `_first_half` flips at each publish; with a half owing, it goes first and the rest owe;
## - so no frame does both halves, a rig owes for one frame only, and a publish in the next frame
##   (a catch-up, a web frame of two ticks) runs the pending half at once with the newest pair;
## - never staggered: positions and visibility, a new rig's setup, a death, the selection ring and
##   the turret's aim and frame, and what the health bars read.
## Against the unstaggered code of `tests/support/old_unit_update.gd`.

const OldUpdate: GDScript = preload("res://tests/support/old_unit_update.gd")
const CONTROLS: String = "res://data/scenarios/controls_test.tres"

var _runner: MatchRunner
var _camera: RtsCamera
var _now: Array[int] = [100]
var _new: UnitLayer
var _old: UnitLayer


func before_test() -> void:
	_runner = auto_free(MatchRunner.new())
	_runner.scenario = load(CONTROLS)
	_runner.start()
	_camera = auto_free(RtsCamera.new())
	add_child(_camera)
	_new = _layer(UnitLayer.new())
	_new.stagger = true
	_old = _layer(OldUpdate.new())
	var ids: PackedInt32Array = PackedInt32Array([1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12])
	CommandQueue.submit(Command.attack_move(1, ids, 33000, 10000))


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


func _frame() -> void:
	_now[0] += 17
	_new._process(0.017)
	_old._process(0.017)


## The rows that owe their hull side after the last frame.
func _owing() -> Array[int]:
	var rows: Array[int] = []
	for row: int in _new._flips.owed.size():
		if _new._flips.owed[row] != 0 and _new._rigs[row] != null:
			rows.append(row)
	return rows


func _hull(layer: UnitLayer, row: int) -> Array:
	return [layer._frames[row * 2], layer._heading[row], layer._aim[row]]


func test_a_publish_frame_defers_one_parity_and_the_next_frame_catches_up() -> void:
	_runner.run_ticks(3)
	_frame()  # The merge and the first publish.
	_runner.run_ticks(1)
	var before: Array = []
	for row: int in _new._rigs.size():
		before.append(_hull(_new, row))
	_frame()  # A publish frame: one half waits.
	var owing: Array[int] = _owing()
	assert_int(owing.size()).is_greater(0)
	var parity: int = owing[0] & 1
	for row: int in owing:
		assert_int(row & 1).is_equal(parity)  # One half only,
		assert_array(_hull(_new, row)).is_equal(before[row])  # showing what it showed before.
	for row: int in _new._rigs.size():
		if _new._rigs[row] != null and (row & 1) != parity:
			assert_bool(_new._rigs[row].position == _old._rigs[row].position).is_true()
	_frame()  # No publish: the waiting half does its work, and nobody waits.
	assert_array(_owing()).is_empty()
	for row: int in _new._rigs.size():
		if _new._rigs[row] != null:
			assert_int(_new._frames[row * 2]).is_equal(_old._frames[row * 2])
			assert_float(_new._heading[row]).is_equal_approx(_old._heading[row], 1.0e-9)


func test_the_halves_alternate_and_never_land_in_one_frame() -> void:
	_runner.run_ticks(1)
	_frame()
	var last_parity: int = -1
	for tick: int in 12:
		_runner.run_ticks(1)
		_frame()  # A publish in every frame: the pending half goes first each time.
		var owing: Array[int] = _owing()
		assert_int(owing.size()).is_greater(0)
		var parity: int = owing[0] & 1
		for row: int in owing:
			assert_int(row & 1).is_equal(parity)
		if last_parity >= 0:
			assert_int(parity).override_failure_message("tick %d" % tick).is_not_equal(last_parity)
		last_parity = parity


func test_a_frame_with_two_ticks_defers_one_half_and_the_old_pending_half_goes_first() -> void:
	_runner.run_ticks(1)
	_frame()
	_runner.run_ticks(1)
	_frame()
	var waiting: Array[int] = _owing()
	var was: int = waiting[0] & 1
	_runner.run_ticks(2)  # A catch-up frame: two ticks, one publish seen.
	_frame()
	var now: Array[int] = _owing()
	assert_int(now.size()).is_greater(0)
	assert_int(now[0] & 1).is_not_equal(was)  # The half that waited ran; the other one waits now.
	_frame()
	assert_array(_owing()).is_empty()


func test_a_new_rig_is_set_up_at_once_a_death_leaves_at_once() -> void:
	_runner.run_ticks(2)
	_frame()
	var rows_before: int = _new.rig_count()
	var world: World = _runner.world
	var tank: int = world.type_ids.find(&"light_tank")
	world.add_unit(1, tank, 6000, 6000)
	world.hp[0] = 0  # The first unit dies.
	_runner.run_ticks(1)
	_frame()
	assert_int(_new.rig_count()).is_equal(_old.rig_count())
	assert_int(_new.rig_count()).is_equal(rows_before)
	var last: int = _new._rigs.size() - 1
	assert_array(_hull(_new, last)).is_equal(_hull(_old, last))  # The new rig is fully dressed.


func test_the_selection_ring_shows_in_the_frame_of_the_call_for_both_halves() -> void:
	_runner.run_ticks(2)
	_frame()
	_runner.run_ticks(1)
	_frame()
	var ids: PackedInt32Array = PackedInt32Array([1, 2, 3, 4])
	_new.set_selected(ids)
	_old.set_selected(ids)
	var mask: PackedByteArray = PackedByteArray()
	var old_mask: PackedByteArray = PackedByteArray()
	_new.fill_ring_mask(mask, _new._rigs.size())
	_old.fill_ring_mask(old_mask, _old._rigs.size())
	assert_array(mask).is_equal(old_mask)
	assert_int(mask.count(1)).is_equal(4)
	_frame()
	for row: int in 4:
		assert_bool(_new.is_ringed(row)).is_true()


func test_the_turret_aims_and_shows_in_every_frame_publish_or_not() -> void:
	_runner.run_ticks(2)
	var aimed: int = 0
	var following: int = 0
	for tick: int in 160:
		_runner.run_ticks(1)
		for frame: int in 2:
			_frame()
			for row: int in _new._rigs.size():
				if (
					_new._rigs[row] == null
					or _new._layers[row * UnitLayer.PARTS + UnitLayer.TURRET] == null
				):
					continue
				var targeted: bool = _runner.snapshot.target_row[row] >= 0
				var untargeted: bool = not targeted and _runner.snapshot.target[row] == 0
				if not (targeted or untargeted):
					continue  # A held target the sim has not replaced: the turret stays.
				if untargeted:
					# The turret follows the hull wherever the hull is: not a step behind it.
					(
						assert_float(_new._turret[row])
						. override_failure_message(
							(
								"turret of row %d trails its hull, tick %d frame %d"
								% [row, tick, frame]
							)
						)
						. is_equal_approx(_new._heading[row], 1.0e-9)
					)
					following += 1
				else:
					aimed += 1
				if _new._flips.owed[row] != 0:
					continue  # A waiting hull: the turret follows the one it shows.
				(
					assert_float(_new._turret[row])
					. override_failure_message(
						"turret of row %d, tick %d frame %d" % [row, tick, frame]
					)
					. is_equal_approx(_old._turret[row], 1.0e-9)
				)
				assert_int(_new._frames[row * 2 + 1]).is_equal(_old._frames[row * 2 + 1])
	assert_int(aimed).is_greater(0)
	assert_int(following).is_greater(0)


## An untargeted tank turns right round under the stagger: its turret is on its hull in every
## frame, in the frames in which the hull waits and in those in which it catches up two frames of
## turn, and ends where the unstaggered layer's does.
func test_an_untargeted_tank_that_reverses_keeps_its_turret_on_its_hull() -> void:
	_runner.run_ticks(2)
	_frame()
	var snap: MatchSnapshot = _runner.snapshot
	var row: int = 0
	for at: int in snap.unit_id.size():
		if _new._layers[at * UnitLayer.PARTS + UnitLayer.TURRET] != null and snap.owner[at] == 1:
			row = at
			break
	snap.type_speed[snap.type_index[row]] = 120  # Test-only: a full step is 120.
	var tick: int = snap.tick
	for leg: int in 4:  # East, west, east, west: a half turn each time, a publish in every frame.
		for _step: int in 3:
			tick += 1
			snap.tick = tick
			var dx: int = 120 if leg % 2 == 0 else -120
			snap.prev_pos_x[row] = snap.pos_x[row]
			snap.prev_pos_x[row] = snap.pos_x[row]
			snap.pos_x[row] += dx
			snap.prev_pos_y[row] = snap.pos_y[row]
			snap.target_row[row] = -1
			snap.target[row] = 0
			_now[0] += 17
			_new._process(0.067)
			_old._process(0.067)
			(
				assert_float(_new._turret[row])
				. override_failure_message("leg %d tick %d: turret off its hull" % [leg, tick])
				. is_equal_approx(_new._heading[row], 1.0e-9)
			)
	for _settle: int in 6:  # No more moves: both settle on the same heading and turret.
		tick += 1
		snap.tick = tick
		snap.prev_pos_x[row] = snap.pos_x[row]
		_now[0] += 17
		_new._process(0.067)
		_old._process(0.067)
	assert_float(_new._heading[row]).is_equal_approx(_old._heading[row], 1.0e-9)
	assert_float(_new._turret[row]).is_equal_approx(_old._turret[row], 1.0e-9)
	assert_int(_new._frames[row * 2 + 1]).is_equal(_old._frames[row * 2 + 1])


## The owing half meets a death, in back-to-back publishes: the rig that owed and died is gone at
## once, and the rest still go by what they owe (by unit id), the owing ones first.
func test_a_rig_that_owes_and_dies_leaves_at_once_and_the_rest_keep_their_turn() -> void:
	_runner.run_ticks(2)
	_frame()
	_runner.run_ticks(1)
	_frame()  # A publish: one half owes now.
	var owed: Dictionary = _owed_by_id()
	var victim: int = -1
	for id: int in owed:
		if owed[id] == 1:
			victim = id
			break
	assert_int(victim).is_greater(-1)
	var world: World = _runner.world
	world.hp[_runner.snapshot.index_of(victim)] = 0
	_runner.run_ticks(1)  # The next publish, with the death in it.
	_frame()
	assert_bool(_new._ids.has(victim)).is_false()
	assert_int(_new.rig_count()).is_equal(_old.rig_count())
	var after: Dictionary = _owed_by_id()
	for id: int in after:
		if id == victim or not owed.has(id):
			continue
		# Back to back: the ones that owed ran, the ones that ran now owe.
		assert_int(after[id]).override_failure_message("unit %d" % id).is_equal(1 - owed[id])


## The same with a merge that shifts the rows under the owing half (an earlier unit dies).
func test_a_merge_that_shifts_the_rows_keeps_what_each_rig_owes() -> void:
	_runner.run_ticks(2)
	_frame()
	_runner.run_ticks(1)
	_frame()
	var owed: Dictionary = _owed_by_id()
	var world: World = _runner.world
	world.hp[0] = 0  # Row 0 dies: every later row moves up by one.
	var gone: int = _runner.snapshot.unit_id[0]
	_runner.run_ticks(1)
	_frame()
	assert_bool(_new._ids.has(gone)).is_false()
	var after: Dictionary = _owed_by_id()
	var checked: int = 0
	for id: int in after:
		if owed.has(id):
			checked += 1
			assert_int(after[id]).override_failure_message("unit %d" % id).is_equal(1 - owed[id])
	assert_int(checked).is_greater(10)


## What each row owes, by unit id.
func _owed_by_id() -> Dictionary:
	var out: Dictionary = {}
	for row: int in _new._ids.size():
		if _new._rigs[row] != null:
			out[_new._ids[row]] = _new._flips.owed[row]
	return out


## The rule on its own: eight rows, publishes in consecutive frames, a quiet frame, a double tick.
func test_the_rule_alone_alternates_never_doubles_and_skips_the_first_pass() -> void:
	var flips: FlipStagger = FlipStagger.new()
	flips.owed.resize(8)
	flips.begin(true, 5, 0.017)  # A match's first pass: nothing waits.
	for row: int in 8:
		assert_int(flips.take(row)).is_equal(FlipStagger.RUN)
	var skipped: Array[int] = []
	for tick: int in [6, 7, 8]:  # Publishes in consecutive frames.
		flips.begin(true, tick, 0.017)
		var now: Array[int] = []
		for row: int in 8:
			var what: int = flips.take(row)
			if what == FlipStagger.SKIP:
				now.append(row)
		assert_int(now.size()).is_equal(4)
		for row: int in now:
			assert_bool(skipped.has(row)).is_false()  # Nobody waits two frames in a row.
		skipped = now
	flips.begin(true, 8, 0.017)  # Not a publish: the waiting half does its work, once.
	var caught: int = 0
	for row: int in 8:
		caught += int(flips.take(row) == FlipStagger.CATCH_UP)
	assert_int(caught).is_equal(4)
	assert_bool(flips.owed.has(1)).is_false()
	flips.begin(true, 10, 0.017)  # A catch-up frame of two ticks: one publish, one half.
	var halves: int = 0
	for row: int in 8:
		halves += int(flips.take(row) == FlipStagger.SKIP)
	assert_int(halves).is_equal(4)
	flips.begin(false, 11, 0.017)  # Switched off: everyone runs.
	for row: int in 8:
		assert_int(flips.take(row)).is_not_equal(FlipStagger.SKIP)


## After a merge the rows that owe are no parity: the owing rigs go first, whatever their rows.
func test_the_rigs_that_owe_go_first_whatever_their_rows() -> void:
	var flips: FlipStagger = FlipStagger.new()
	flips.owed = PackedByteArray([1, 1, 0, 0, 1, 0, 0, 1])
	flips.flip_tick = 3
	flips.begin(true, 4, 0.017)
	for row: int in 8:
		var owed: bool = [1, 1, 0, 0, 1, 0, 0, 1][row] == 1
		assert_int(flips.take(row)).is_equal(FlipStagger.CATCH_UP if owed else FlipStagger.SKIP)
