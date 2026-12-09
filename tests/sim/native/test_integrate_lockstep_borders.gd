extends GdUnitTestSuite
## INTEGRATE for units that stand exactly on tile borders, twin against kernel (ADR 0033, P195d2):
## the next-tile look-up and the slide read the tile on the map centre's side
## (FixedMath.centre_side) in both. On the pillar map of test_integrate_lockstep_cases (9 x 9, the
## middle at 4500) a unit at (7000, 7000), a border past the middle, is in tile (6, 6) and names the
## tile that a unit at its centre (6500, 6500) names, one at (2000, 2000), before the middle, in
## tile (2, 2).

const LockstepRig: GDScript = preload("res://tests/sim/support/lockstep_rig.gd")
const GridWorld: GDScript = preload("res://tests/sim/support/grid_world.gd")
const TRACKED: int = World.MoveClass.TRACKED
const MOVE: int = World.Order.MOVE
const FIELD: int = World.NavMode.FIELD
const NO_NEXT: int = -2
const BIG: int = 100000


func test_units_on_tile_borders_look_up_the_tile_on_the_centre_side() -> void:
	var pair: Array[World] = _pair(_border_world)
	_integrate_all(pair)
	_assert_same(pair)
	for world: World in pair:
		var border: int = _row_at(world, Vector2i(7000, 7000))
		var centre: int = _row_at(world, Vector2i(6500, 6500))
		assert_int(world.nav_next[border]).is_not_equal(NO_NEXT)
		assert_int(world.nav_next[border]).is_equal(world.nav_next[centre])
		var early: int = _row_at(world, Vector2i(2000, 2000))
		var inside: int = _row_at(world, Vector2i(2500, 2500))
		assert_int(world.nav_next[early]).is_equal(world.nav_next[inside])


## A step that ends exactly on a border reads the destination tile on the centre's side. On a 12 x 8
## map (the middle at (6000, 4000)) the step from (6900, 6900) to (7000, 7000) ends in tile (6, 6),
## the one before both borders, so rock at (7, 7), which the floor would call the destination, does
## not stop it; the step from (2900, 2900) to (3000, 3000) ends before the middle, in tile (3, 3),
## so rock there is the destination; both single-axis moves are open and both borders are 100 away
## (an exact tie), so the unit stays at (2900, 2900) in both versions (wall slide order).
func test_a_step_onto_a_border_reads_the_centre_side_tile_in_both_versions() -> void:
	var cases: Array[Array] = [
		[[7, 7], Vector2i(6900, 6900), Vector2i(7000, 7000)],
		[[3, 3], Vector2i(2900, 2900), Vector2i(2900, 2900)],
	]
	for case: Array in cases:
		var pair: Array[World] = _pair(_step_world.bind(case[0], case[1]))
		_integrate_all(pair)
		_assert_same(pair)
		for world: World in pair:
			var at: Vector2i = Vector2i(world.pos_x[0], world.pos_y[0])
			assert_that(at).override_failure_message(str(case)).is_equal(case[2])


## The wall slide order of a diagonal step into a convex corner (both single-axis moves open):
## the axis whose tile border the step crosses first is kept, an exact tie stays; twin and kernel
## give the same state (every column, nav_cell included) and the same point. Cases are [rock
## ([x, y]), start, step, result, mode]: x first, y first, ties (equal and unequal steps),
## negative and mixed steps, and a unit on the border it crosses (past the middle of the map,
## y = 5000 is in line 4 and x = 7000 in column 6 on this 12 x 8 map). The transposed twins are in
## test_movement_integrate, under both versions.
func test_the_wall_slide_order_is_the_same_in_both_versions() -> void:
	var cases: Array[Array] = [
		[[5, 5], Vector2i(4950, 4900), Vector2i(100, 150), Vector2i(5050, 4900)],
		[[5, 5], Vector2i(4900, 4950), Vector2i(150, 100), Vector2i(4900, 5050)],
		[[5, 5], Vector2i(4950, 4950), Vector2i(100, 100), Vector2i(4950, 4950)],
		[[5, 5], Vector2i(4900, 4950), Vector2i(200, 100), Vector2i(4900, 4950)],
		[[4, 4], Vector2i(5050, 5100), Vector2i(-100, -150), Vector2i(4950, 5100)],
		[[4, 4], Vector2i(5100, 5050), Vector2i(-150, -100), Vector2i(5100, 4950)],
		[[4, 4], Vector2i(5050, 5050), Vector2i(-100, -100), Vector2i(5050, 5050)],
		[[5, 4], Vector2i(4950, 5100), Vector2i(100, -150), Vector2i(5050, 5100)],
		[[5, 4], Vector2i(4900, 5050), Vector2i(150, -100), Vector2i(4900, 4950)],
		[[5, 5], Vector2i(4950, 5000), Vector2i(100, 100), Vector2i(4950, 5100)],
		[[7, 5], Vector2i(7000, 4950), Vector2i(100, 100), Vector2i(7100, 4950)],
		[[4, 4], Vector2i(5000, 5100), Vector2i(-100, -100), Vector2i(4900, 5100)],
	]
	for case: Array in cases:
		var pair: Array[World] = _pair(_step_world.bind(case[0], case[1], case[2]))
		_integrate_all(pair)
		_assert_same(pair)
		for world: World in pair:
			var at: Vector2i = Vector2i(world.pos_x[0], world.pos_y[0])
			assert_that(at).override_failure_message(str(case)).is_equal(case[3])


## A DIRECT unit that ties at the corner stays and has its line check due on the next tick
## (`nav_cell` CHECK_NOW) in both versions; one that keeps an axis keeps its mark.
func test_a_tied_corner_resets_the_line_check_of_a_direct_unit_in_both_versions() -> void:
	for step: Vector2i in [Vector2i(100, 100), Vector2i(100, 150)]:
		var pair: Array[World] = _pair(_step_world.bind([5, 5], Vector2i(4950, 4950), step))
		for world: World in pair:
			world.order[0] = MOVE
			world.nav_mode[0] = World.NavMode.DIRECT
			world.nav_cell[0] = 17
			world.goal_x[0] = 9000
			world.goal_y[0] = 6000
		_integrate_all(pair)
		_assert_same(pair)
		for world: World in pair:
			# (100, 100) from (4950, 4950) ties; (100, 150) keeps y (the y border is crossed first).
			var stays: bool = world.pos_x[0] == 4950 and world.pos_y[0] == 4950
			assert_int(world.nav_cell[0]).is_equal(Movement.CHECK_NOW if stays else 17)


## A FIELD unit whose step ends on a border past the middle enters the tile before it, so it is
## refreshed to the next tile of that one (`entered` in both versions; the floor would call it the
## tile it left and skip the refresh). On the pillar map the steps (7100, 6500) -> (7000, 6500),
## (6500, 7100) -> (6500, 7000) and (7100, 7100) -> (7000, 7000) all end in tile (6, 6), so each
## ends with the next tile of a unit that stood at the centre of (6, 6).
func test_a_field_step_onto_a_far_border_refreshes_the_next_tile_of_the_tile_before_it() -> void:
	var pair: Array[World] = _pair(_cross_world)
	_integrate_all(pair)
	_assert_same(pair)
	for world: World in pair:
		var reference: int = _row_at(world, Vector2i(6500, 6500))
		for point: Vector2i in [Vector2i(7000, 6500), Vector2i(6500, 7000), Vector2i(7000, 7000)]:
			var row: int = _row_at(world, point)
			assert_int(row).override_failure_message(str(point)).is_not_equal(-1)
			assert_int(world.nav_next[row]).override_failure_message(str(point)).is_not_equal(
				NO_NEXT
			)
			assert_int(world.nav_next[row]).override_failure_message(str(point)).is_equal(
				world.nav_next[reference]
			)


## The pillar map with the field of its goal and a unit in FIELD on every border point (x and y both
## multiples of 1000, 1 to 8) whose centre side tile is open, and one at the centre of the tiles
## (6, 6) and (2, 2). Tick 9.
func _border_world() -> World:
	var rock: Array[Vector2i] = [Vector2i(3, 3), Vector2i(5, 3), Vector2i(3, 5), Vector2i(5, 5)]
	var world: World = GridWorld.from_rows(GridWorld.grass(9, 9, rock), [TRACKED])
	assert_int(world.flow.acquire(4 + 4 * 9, TRACKED, world.map_version, 0)).is_equal(0)
	FlowCache.run(world, BIG)
	var points: Array[Vector2i] = [Vector2i(6500, 6500), Vector2i(2500, 2500)]
	for line: int in range(1, 9):
		for column: int in range(1, 9):
			points.append(Vector2i(column * 1000, line * 1000))
	for point: Vector2i in points:
		if not world.is_passable(world.cell_of(point.x, point.y), TRACKED):
			continue
		var row: int = world.add_unit(1, 0, point.x, point.y) - 1
		world.order[row] = MOVE
		world.nav_mode[row] = FIELD
		world.field[row] = 0
		world.goal_x[row] = 4500
		world.goal_y[row] = 4800
	FlowCache.run(world, 0)  # The references.
	world.tick = 9
	return world


## A 12 x 8 map with the `rock` tile ([x, y]) and one unit at `start`
## whose intent is `step` (default (+100, +100)).
func _step_world(rock: Array, start: Vector2i, step := Vector2i(100, 100)) -> World:
	var tiles: Array[Vector2i] = GridWorld.tiles([rock])
	var world: World = GridWorld.from_rows(GridWorld.grass(12, 8, tiles), [TRACKED])
	world.add_unit(1, 0, start.x, start.y)
	world.intent_x[0] = step.x
	world.intent_y[0] = step.y
	return world


## The row of the unit standing at `point`.
func _row_at(world: World, point: Vector2i) -> int:
	for row: int in world.unit_count():
		if world.pos_x[row] == point.x and world.pos_y[row] == point.y:
			return row
	return -1


func _assert_same(pair: Array[World]) -> void:
	assert_str(LockstepRig.difference(pair[0], pair[1])).is_empty()


func _pair(build: Callable) -> Array[World]:
	var problems: Array[String] = []
	var found: Array[World] = LockstepRig.pair(build, false, problems)
	assert_array(problems).is_empty()
	return found


func _integrate_all(pair: Array[World]) -> void:
	for world: World in pair:
		Movement.integrate(world)


## The pillar map with its field and four FIELD units: one at the centre of tile (6, 6) and three
## that step onto a border past the middle (intents -100 on x, on y and on both). Tick 9.
func _cross_world() -> World:
	var rock: Array[Vector2i] = [Vector2i(3, 3), Vector2i(5, 3), Vector2i(3, 5), Vector2i(5, 5)]
	var world: World = GridWorld.from_rows(GridWorld.grass(9, 9, rock), [TRACKED])
	assert_int(world.flow.acquire(4 + 4 * 9, TRACKED, world.map_version, 0)).is_equal(0)
	FlowCache.run(world, BIG)
	var starts: Array[Vector2i] = [
		Vector2i(6500, 6500), Vector2i(7100, 6500), Vector2i(6500, 7100), Vector2i(7100, 7100)
	]
	var steps: Array[Vector2i] = [
		Vector2i(0, 0), Vector2i(-100, 0), Vector2i(0, -100), Vector2i(-100, -100)
	]
	for at: int in starts.size():
		var row: int = world.add_unit(1, 0, starts[at].x, starts[at].y) - 1
		world.order[row] = MOVE
		world.nav_mode[row] = FIELD
		world.field[row] = 0
		world.goal_x[row] = 4500
		world.goal_y[row] = 4800
		world.intent_x[row] = steps[at].x
		world.intent_y[row] = steps[at].y
	FlowCache.run(world, 0)  # The references.
	world.tick = 9
	return world
