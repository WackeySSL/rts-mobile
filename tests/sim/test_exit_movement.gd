extends GdUnitTestSuite
## The drive-out's movement (plan row P793, ADR 0060 sections 3 and 5): a row with `exit_left` above
## 0 steps along its `exit_dir` by `type_speed` per tick whatever its order, `Movement.run` counts
## `exit_left` down, and `Movement.integrate` (the GDScript twin and the C++ kernel, through
## SimImpls) moves every step but the last by the intent alone: no push, no passability test or
## slide, no arrival, no field upkeep, no stall. The last step (`exit_left` 0 after the count) runs
## under today's rules. Worlds are built by hand with `exit_left` set (P792 writes it in a match).
## Facing vectors: SOUTH +y, WEST -x, NORTH -y, EAST +x. Speed is 120 (GridWorld).

const GridWorld: GDScript = preload("res://tests/sim/support/grid_world.gd")
const SimImpls: GDScript = preload("res://tests/sim/support/sim_impls.gd")
const MOVE: int = World.Order.MOVE
const IDLE: int = World.Order.IDLE
const DIRECT: int = World.NavMode.DIRECT
const FIELD: int = World.NavMode.FIELD
const SPEED: int = 120
const FACINGS: Array[int] = [
	Buildings.Facing.SOUTH, Buildings.Facing.WEST, Buildings.Facing.NORTH, Buildings.Facing.EAST
]
const UNIT_VECTORS: Array[Vector2i] = [
	Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, 0)
]


func _both() -> Array[Array]:
	return SimImpls.CASES.duplicate(true)


## Each facing: n steps of the speed along its vector land exactly n x 120 away, `exit_left` ends at
## 0, and the order, goal and mode of the row are kept (no arrival, no end of the order).
func test_n_steps_land_on_the_target_point_for_all_four_facings(
	impl: int, _test_parameters := _both()
) -> void:
	for facing: int in FACINGS:
		var world: World = _world(impl, 12, 12, [])
		world.add_unit(0, 0, 6500, 6500)
		_leave(world, 0, facing, 5)
		_order(world, 0, 1500, 1500)
		var unit: Vector2i = UNIT_VECTORS[facing]
		for tick: int in 5:
			Sim.step(world, [])
			var done: int = tick + 1
			(
				assert_array([world.pos_x[0], world.pos_y[0], world.exit_left[0]])
				. override_failure_message("facing %d tick %d" % [facing, done])
				. is_equal([6500 + unit.x * SPEED * done, 6500 + unit.y * SPEED * done, 5 - done])
			)
		assert_array([world.order[0], world.goal_x[0], world.goal_y[0]]).is_equal(
			[MOVE, 1500, 1500]
		)


## A row of an IDLE order still drives out (the order is ignored), and a row with `exit_left` 0
## does not move: the intent comes from `exit_left`, not from the direction column.
func test_an_idle_row_leaves_and_a_free_row_keeps_still(
	impl: int, _test_parameters := _both()
) -> void:
	var world: World = _world(impl, 12, 12, [])
	world.add_unit(0, 0, 6500, 6500)
	world.add_unit(0, 0, 2500, 2500)
	_leave(world, 0, Buildings.Facing.EAST, 3)
	world.exit_dir[1] = Buildings.Facing.EAST
	for _t: int in 3:
		Sim.step(world, [])
	assert_array([world.pos_x[0], world.pos_y[0], world.exit_left[0]]).is_equal([6860, 6500, 0])
	assert_array([world.pos_x[1], world.pos_y[1], world.exit_left[1]]).is_equal([2500, 2500, 0])


## The leaving row takes no push: a unit standing on the same spot is pushed aside by separation as
## today (its half of the pair push), and the leaver still advances by its speed exactly.
func test_a_leaving_row_takes_no_push_and_the_other_unit_does(
	impl: int, _test_parameters := _both()
) -> void:
	var world: World = _world(impl, 12, 12, [])
	world.add_unit(0, 0, 6500, 6500)
	world.add_unit(0, 0, 6560, 6500)
	_leave(world, 0, Buildings.Facing.SOUTH, 4)
	var other_moved: bool = false
	for tick: int in 3:
		Sim.step(world, [])
		(
			assert_array([world.pos_x[0], world.pos_y[0]])
			. override_failure_message("tick %d" % tick)
			. is_equal([6500, 6500 + SPEED * (tick + 1)])
		)
		other_moved = other_moved or world.pos_x[1] != 6560 or world.pos_y[1] != 6500
	assert_bool(other_moved).is_true()


## A blocked tile crossed while leaving: the rows y 6 and 7 are rock and the unit starts inside
## row 6, so the steps in the footprint are neither tested nor slid, and the last step lands on
## open ground (row 8) as the rule wants.
func test_a_footprint_is_crossed_while_leaving(impl: int, _test_parameters := _both()) -> void:
	var rock: Array = []
	for column: int in 12:
		rock.append(Vector2i(column, 6))
		rock.append(Vector2i(column, 7))
	var world: World = _world(impl, 12, 12, rock)
	world.add_unit(0, 0, 6500, 6500)
	_leave(world, 0, Buildings.Facing.SOUTH, 17)
	for _t: int in 17:
		Sim.step(world, [])
	# 6500 + 17 x 120 = 8540, in row 8: open.
	assert_array([world.pos_x[0], world.pos_y[0], world.exit_left[0]]).is_equal([6500, 8540, 0])


## The last step is tested as today: into rock it stops. Rock fills row 4 and the unit stands at
## y 5100 facing NORTH. With one step left the (last) step is refused. With two, the first step
## enters the rock unchecked (y 4980) and the last one, from rock into rock, is refused too.
func test_the_last_step_is_tested_normally_and_stops_on_rock(
	impl: int, _test_parameters := _both()
) -> void:
	var rock: Array = []
	for column: int in 12:
		rock.append(Vector2i(column, 4))
	var world: World = _world(impl, 12, 12, rock)
	world.add_unit(0, 0, 6500, 5100)
	_leave(world, 0, Buildings.Facing.NORTH, 1)
	Sim.step(world, [])
	assert_array([world.pos_x[0], world.pos_y[0], world.exit_left[0]]).is_equal([6500, 5100, 0])
	var second: World = _world(impl, 12, 12, rock)
	second.add_unit(0, 0, 6500, 5100)
	_leave(second, 0, Buildings.Facing.NORTH, 2)
	Sim.step(second, [])
	assert_int(second.pos_y[0]).is_equal(4980)
	Sim.step(second, [])
	assert_array([second.pos_y[0], second.exit_left[0]]).is_equal([4980, 0])


## No arrival while leaving: a MOVE whose goal lies within one step keeps its order until the last
## step, which is the first one that may end it.
func test_no_arrival_while_leaving_and_the_last_step_may_end_the_order(
	impl: int, _test_parameters := _both()
) -> void:
	var world: World = _world(impl, 12, 12, [])
	world.add_unit(0, 0, 6500, 6500)
	_leave(world, 0, Buildings.Facing.SOUTH, 3)
	_order(world, 0, 6500, 6560)
	for _t: int in 2:
		Sim.step(world, [])
		assert_array([world.order[0], world.goal_x[0], world.goal_y[0]]).is_equal(
			[MOVE, 6500, 6560]
		)
	Sim.step(world, [])
	assert_int(world.exit_left[0]).is_equal(0)
	assert_int(world.pos_y[0]).is_equal(6860)


## The navigation state of a DIRECT row and of a FIELD row is left alone by every step but the
## last: no stall count, no best distance, no line check, no field or next tile.
func test_navigation_state_is_untouched_while_leaving(
	impl: int, _test_parameters := _both()
) -> void:
	for mode: int in [DIRECT, FIELD]:
		var world: World = _world(impl, 12, 12, [])
		world.add_unit(0, 0, 6500, 6500)
		_leave(world, 0, Buildings.Facing.WEST, 4)
		_order(world, 0, 9500, 6500)
		world.nav_mode[0] = mode
		world.nav_cell[0] = 7 if mode == DIRECT else -1
		world.field[0] = -1
		world.nav_next[0] = -1
		world.best_dist[0] = 2999
		world.stall[0] = 4
		world.group_cell[0] = 5
		for tick: int in 3:
			Sim.step(world, [])
		(
			assert_array([world.nav_mode[0], world.nav_cell[0], world.field[0], world.nav_next[0]])
			. override_failure_message("mode %d" % mode)
			. is_equal([mode, 7 if mode == DIRECT else -1, -1, -1])
		)
		assert_array([world.best_dist[0], world.stall[0], world.group_cell[0]]).is_equal(
			[2999, 4, 5]
		)
		assert_int(world.stats[World.Stat.LINE_CHECKS]).is_equal(0)


func _world(impl: int, cols: int, rows: int, rock: Array) -> World:
	var world: World = GridWorld.from_rows(GridWorld.grass(cols, rows, rock))
	assert_array(SimImpls.attach(world, impl, SimProbe.Phase.INTEGRATE)).is_empty()
	return world


func _leave(world: World, row: int, facing: int, steps: int) -> void:
	world.exit_dir[row] = facing
	world.exit_left[row] = steps


func _order(world: World, row: int, x: int, y: int) -> void:
	world.order[row] = MOVE
	world.goal_x[row] = x
	world.goal_y[row] = y
