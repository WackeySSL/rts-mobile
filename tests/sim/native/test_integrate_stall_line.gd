extends GdUnitTestSuite
## Row 100: a DIRECT unit gives up (the stall, ADR 0008 section 2) only in the cell its line was
## checked from. A clear line stays clear on a static map, so a DIRECT unit never checks it again;
## but a push can move it into a cell from which the line is blocked. At a building's corner, a
## unit pushed round it by another coming the other way slid along the wall within the stall range
## and went IDLE about 2.6 tiles short of its goal (24 of 784 runs of the corner sweep). Now, at the
## limit in another cell whose line to the goal is blocked, its check is due on the next tick
## (CHECK_NOW) and its best distance and count start again: the check gives the unit a field round
## the corner. With the line still clear (a crowd on open ground) it gives up as before.
## Both implementations (INTEGRATE has the C++ twin, core/integrate.cpp).

const LockstepRig: GDScript = preload("res://tests/sim/support/lockstep_rig.gd")
const GridWorld: GDScript = preload("res://tests/sim/support/grid_world.gd")
const Worlds: GDScript = preload("res://tests/sim/support/harvest_worlds.gd")
const SimImpls: GDScript = preload("res://tests/sim/support/sim_impls.gd")
const TRACKED: int = World.MoveClass.TRACKED
const IDLE: int = World.Order.IDLE
const MOVE: int = World.Order.MOVE
const DIRECT: int = World.NavMode.DIRECT
const TICKS: int = 400


func _both() -> Array[Array]:
	return SimImpls.CASES.duplicate(true)


## One INTEGRATE: row 0, in its checked cell at the limit, gives up where it stands (rock on its
## line or not: only a unit off its checked cell tests the line); row 1, one
## cell off it at the limit with rock on its line, checks again and keeps its order and goal; row 3,
## off it at the limit with a clear line, gives up as before; row 2, off it with rock on its line
## but two ticks short, only counts. The C++ twin ends in the same state.
func test_a_direct_unit_gives_up_only_in_the_cell_its_line_was_checked_from() -> void:
	var problems: Array[String] = []
	var pair: Array[World] = LockstepRig.pair(_stale_line_world, false, problems)
	assert_array(problems).is_empty()
	for world: World in pair:
		Movement.integrate(world)
	assert_str(LockstepRig.difference(pair[0], pair[1])).is_empty()
	for world: World in pair:
		var limit: int = world.stall_ticks
		assert_array([world.order[0], world.goal_x[0], world.goal_y[0]]).is_equal(
			[IDLE, world.pos_x[0], world.pos_y[0]]
		)
		(
			assert_array(
				[
					world.order[1],
					world.nav_mode[1],
					world.nav_cell[1],
					world.stall[1],
					world.goal_x[1]
				]
			)
			. is_equal([MOVE, DIRECT, Movement.CHECK_NOW, 0, 10500])
		)
		assert_int(world.best_dist[1]).is_equal(FlowField.UNREACHED)
		assert_array([world.order[2], world.nav_cell[2], world.stall[2]]).is_equal(
			[MOVE, world.cell_of(30000, 6000) + 1, limit - 1]
		)
		assert_array([world.order[3], world.goal_x[3], world.goal_y[3]]).is_equal(
			[IDLE, world.pos_x[3], world.pos_y[3]]
		)


## The corner sweep (`test_flow_corner_transpose.gd`'s rig, played for 400 ticks with no order sent
## again): every one of 392 start pairs and its transposed twin ends with both units within a tile
## of their goals.
func test_every_unit_of_the_corner_sweep_reaches_its_goal(
	impl: int, _test_parameters := _both()
) -> void:
	var short: Array[String] = []
	var runs: int = 0
	for a_y: int in range(9000, 11800, 100):
		for b_x: int in range(9000, 11800, 200):
			for swap: bool in [false, true]:
				short.append_array(_short_of(impl, a_y, b_x, swap))
				runs += 1
	assert_int(runs).is_equal(784)
	assert_array(short).is_empty()


## Four DIRECT units 2000 east of their goals' west (within the stall range), no closer than their
## best distance 1500: row 0 in its checked cell, rows 1 and 3 one cell off it, all three one tick
## short of the stall limit; row 2 one cell off it, two ticks short. Rock at tiles (9, 6), (9, 9)
## and (31, 6) lies on the lines of rows 0, 1 and 2 (row 0 stands in its checked cell, so the rock
## does not matter to it); row 3's line is clear.
func _stale_line_world() -> World:
	var world: World = GridWorld.from_rows(
		GridWorld.grass(64, 12, [Vector2i(9, 6), Vector2i(9, 9), Vector2i(31, 6)]), [TRACKED]
	)
	var limit: int = world.stall_ticks
	var starts: Array[Vector2i] = [
		Vector2i(8000, 6000), Vector2i(8500, 9500), Vector2i(30000, 6000), Vector2i(50000, 6000)
	]
	var counts: Array[int] = [limit - 1, limit - 1, limit - 2, limit - 1]
	var shifts: Array[int] = [0, 1, 1, 1]
	for index: int in 4:
		var at: Vector2i = starts[index]
		var row: int = world.add_unit(1, 0, at.x, at.y) - 1
		world.order[row] = MOVE
		world.nav_mode[row] = DIRECT
		world.nav_cell[row] = world.cell_of(at.x, at.y) + shifts[index]
		world.goal_x[row] = at.x + 2000
		world.goal_y[row] = at.y
		world.best_dist[row] = 1500
		world.stall[row] = counts[index]
	return world


func _point(x: int, y: int, swap: bool) -> Vector2i:
	return Vector2i(y, x) if swap else Vector2i(x, y)


## The units of one corner run that end more than a tile from their goals, one line each.
func _short_of(impl: int, a_y: int, b_x: int, swap: bool) -> Array[String]:
	var world: World = Worlds.world(Worlds.grass(22, 22))
	assert_array(SimImpls.attach(world, impl, SimProbe.Phase.INTEGRATE)).is_empty()
	world.map_symmetry = MapRelief.SYM_TRANSPOSE
	world.line_check_period_ticks = 1
	Worlds.add_refinery(world, 1, 8, 8)
	var goals: Array[Vector2i] = [_point(14500, 9500, swap), _point(8500, 11500, swap)]
	var starts: Array[Vector2i] = [_point(7500, a_y, swap), _point(b_x, 7500, swap)]
	var ids: Array[int] = []
	var orders: Array[Command] = []
	for unit: int in 2:
		var id: int = Worlds.add_harvester(
			world, 1, starts[unit].x, starts[unit].y, World.HarvestMode.IDLE
		)
		ids.append(id)
		orders.append(Command.move(1, PackedInt32Array([id]), goals[unit].x, goals[unit].y))
	Worlds.send(world, orders)
	Worlds.step(world, TICKS)
	var short: Array[String] = []
	for unit: int in 2:
		var row: int = world.index_of(ids[unit])
		var dx: int = world.pos_x[row] - goals[unit].x
		var dy: int = world.pos_y[row] - goals[unit].y
		if dx * dx + dy * dy > World.MILLI_PER_TILE * World.MILLI_PER_TILE:
			short.append(
				(
					"a_y %d b_x %d swap %s unit %d at %d,%d"
					% [a_y, b_x, swap, unit, world.pos_x[row], world.pos_y[row]]
				)
			)
	return short
