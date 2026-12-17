extends "res://tests/view/support/squad_pose_suite.gd"
## Row 249: with a publish in every frame (15 fps or less, a hitch, a worker resume, a web frame of
## two ticks) a rig that waits sees only every other tick's pair, so what a tick gives the hull must
## not wait with it. A tank that turns in one tick and stops in the next must end on the aim of its
## turn, and a squad must add every tick's step to its walk. The reference is the same layer with
## `stagger` off, which does what the code did before the stagger: it sees every pair.

var _stag: UnitLayer


func before_test() -> void:
	super.before_test()
	_stag = auto_free(UnitLayer.new())
	_stag.runner = _runner
	_stag.life = _life
	_stag.camera = _camera
	_stag.stagger = true
	add_child(_stag)
	_stag.set_process(false)
	_stag._process(0.0)


## One frame of tick `tick`: the layers see the same snapshot, at alpha 0, in a frame of one tick.
func _both(tick: int) -> void:
	Rig.at(_runner, tick, 0.0)
	_layer._process(0.067)
	_stag._process(0.067)


## Tank `row` moves (dx, dy) in each of the ticks `from` to `to` (inclusive), then no more.
func _move(row: int, tick: int, dx: int, dy: int) -> void:
	var snap: MatchSnapshot = _runner.snapshot
	snap.type_speed[snap.type_index[row]] = 120  # Test-only: a full step is 120, as in the turn suite.
	snap.prev_pos_x[row] = snap.pos_x[row]
	snap.prev_pos_y[row] = snap.pos_y[row]
	snap.pos_x[row] += dx
	snap.pos_y[row] += dy
	_both(tick)


func test_a_tank_that_turns_and_stops_in_the_next_tick_ends_on_the_aim_of_its_turn() -> void:
	var row: int = _row(TANK)
	var tick: int = FIRST_TICK
	var turns: Array[Vector2i] = [Vector2i(0, 120), Vector2i(-120, 0), Vector2i(0, -120)]
	for round: int in 6:  # Turns at ticks of both parities, each followed by a standing tick.
		var step: Vector2i = turns[round % 3]
		_move(row, tick, step.x, step.y)
		tick += 1
		_move(row, tick, 0, 0)
		tick += 1 + round % 2  # A gap of one or two ticks: the turn falls on either half.
		for _gap: int in range(round % 2):
			_move(row, tick - 1, 0, 0)
		for settle: int in 4:
			_move(row, tick + settle, 0, 0)
		tick += 4
		assert_float(_stag._aim[row]).override_failure_message("aim, round %d" % round).is_equal(
			_layer._aim[row]
		)
		(
			assert_float(_stag._heading[row])
			. override_failure_message("heading, round %d" % round)
			. is_equal_approx(_layer._heading[row], 1.0e-9)
		)
		assert_int(_stag._frames[row * 2]).override_failure_message("hull frame").is_equal(
			_layer._frames[row * 2]
		)


func test_a_squad_walking_with_a_publish_in_every_frame_walks_every_tick() -> void:
	var row: int = _row(RIFLE)
	var snap: MatchSnapshot = _runner.snapshot
	for tick: int in 24:
		snap.prev_pos_x[row] = snap.pos_x[row]
		snap.prev_pos_y[row] = snap.pos_y[row]
		snap.pos_x[row] += SPEED
		_both(FIRST_TICK + tick)
		var at: int = row * RigLife.WALK_INTS
		(
			assert_int(_stag._walk[at + RigLife.W_SUM])
			. override_failure_message("walk sum, tick %d" % tick)
			. is_equal(_layer._walk[at + RigLife.W_SUM])
		)
		assert_int(_stag._walk[at + RigLife.W_STEP]).is_equal(_layer._walk[at + RigLife.W_STEP])
		(
			assert_bool(
				_hull(row).region_rect == (_stag.rig(row).get_node("Hull") as Sprite2D).region_rect
			)
			. override_failure_message("walk frame, tick %d" % tick)
			. is_true()
		)
