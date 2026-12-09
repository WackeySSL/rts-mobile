extends GdUnitTestSuite
## Movement.integrate on its own (P37a2; ADR 0008 section 4, "Integrate and slide"): the intents and
## pushes are written by hand, then one `integrate` call. The new point is intent plus push, clamped
## to the map; on a tile the unit's class cannot enter, the x move alone and the y move alone are
## tried: the open one is taken, none stays, and with both open the axis whose tile border the step
## crosses first is kept (an exact tie stays; "wall slide order", ADR 0008 section 4).
## Maps are built in code (GridWorld).
## Every case runs under both implementations of the INTEGRATE phase (P37n), the GDScript twin and
## the C++ kernel, through SimImpls: gdUnit4 runs it once for each.

const GridWorld: GDScript = preload("res://tests/sim/support/grid_world.gd")
const SimImpls: GDScript = preload("res://tests/sim/support/sim_impls.gd")
const FOOT: int = World.MoveClass.FOOT
const WHEELED: int = World.MoveClass.WHEELED
const TRACKED: int = World.MoveClass.TRACKED
## The index of rock in the terrain of GridWorld (its GROUND string: grass, scrub, rock).
const ROCK: int = 2
const HOLD: int = World.NavMode.HOLD
## Most maps here are 12 x 8 tiles, so a mix-up of columns and rows shows; the last three tests use
## a tall and a wide map, where the axis of a bound or of the slide's own tile cannot be swapped
## without a wrong result.
const COLS: int = 12
const ROWS: int = 8


## A unit at (4950, 4950) on a 12 x 8 map steps (+100, +100) into tile (5, 5). With only that tile
## blocked both single-axis moves are open and both borders are 50 away: an exact tie, the unit
## stays (the order of the two borders is test_a_both_open_corner_keeps_the_axis_crossed_first);
## with (5, 4)
## blocked as well the y move alone; with both blocked it stays; with the destination open it
## takes the whole step. The unit starts off a tile border: a border point past the middle of the
## map belongs to the tile before it (FixedMath.centre_side), which these cases would then have to
## read as another tile (the case on the border is in test_half_turn_rules). Each case is a list of
## the rock tiles and the position that follows.
## Only the destination is tested (ADR 0008 section 4), so with both orthogonal neighbours of an
## open destination blocked the unit still takes the diagonal step between them: the flow field and
## `line_clear` call that corner cutting and forbid it. The last case pins the approximation (ADR
## 0008, Consequences), so a later change to the slide shows.
func test_the_slide_takes_the_open_axis_else_stays(impl: int, _test_parameters := _both()) -> void:
	var cases: Array[Array] = [
		[[], Vector2i(5050, 5050)],
		[[[5, 5]], Vector2i(4950, 4950)],
		[[[5, 5], [5, 4]], Vector2i(4950, 5050)],
		[[[5, 5], [4, 5]], Vector2i(5050, 4950)],
		[[[5, 5], [5, 4], [4, 5]], Vector2i(4950, 4950)],
		# Rock beside the path, not on it, changes nothing.
		[[[6, 6], [3, 3]], Vector2i(5050, 5050)],
		# Rock on both sides of the corner and an open destination: the unit squeezes through.
		[[[5, 4], [4, 5]], Vector2i(5050, 5050)],
	]
	for case: Array in cases:
		var rock: Array[Vector2i] = GridWorld.tiles(case[0])
		var world: World = _in(GridWorld.from_rows(GridWorld.grass(COLS, ROWS, rock)), impl)
		world.add_unit(1, 0, 4950, 4950)
		world.intent_x[0] = 100
		world.intent_y[0] = 100
		Movement.integrate(world)
		(
			assert_that(Vector2i(world.pos_x[0], world.pos_y[0]))
			. override_failure_message(str(case))
			. is_equal(case[1])
		)


## Both single-axis moves open (a diagonal step into a convex corner tile): the axis whose tile
## border the step crosses first is kept. Each case is [rock tile (column, line), start, step,
## result]; the borders are the near edges of the new tile. A positive step measures to the new
## tile's low edge, a negative one from the high edge of the tile it leaves. Ties
## (dx * |step y| == dy * |step x|) stay, also with unequal steps. The map is 12 x 8; the transposed
## twin is the next test.
func _both_open_cases() -> Array[Array]:
	return [
		# x border 50 away, y border 100: x first, keep x.
		[Vector2i(5, 5), Vector2i(4950, 4900), Vector2i(100, 150), Vector2i(5050, 4900)],
		# x border 100, y border 50: y first, keep y.
		[Vector2i(5, 5), Vector2i(4900, 4950), Vector2i(150, 100), Vector2i(4900, 5050)],
		# Exact ties: equal steps, and unequal steps (dx 100 * |step y| 100 == dy 50 * |step x| 200).
		[Vector2i(5, 5), Vector2i(4950, 4950), Vector2i(100, 100), Vector2i(4950, 4950)],
		[Vector2i(5, 5), Vector2i(4900, 4950), Vector2i(200, 100), Vector2i(4900, 4950)],
		# Negative steps into tile (4, 4) from (5, 5): x border 50 away, y border 100: keep x.
		[Vector2i(4, 4), Vector2i(5050, 5100), Vector2i(-100, -150), Vector2i(4950, 5100)],
		[Vector2i(4, 4), Vector2i(5100, 5050), Vector2i(-150, -100), Vector2i(5100, 4950)],
		[Vector2i(4, 4), Vector2i(5050, 5050), Vector2i(-100, -100), Vector2i(5050, 5050)],
		# Mixed signs: into tile (5, 4) from (4, 5): x border (positive) 50, y border (negative) 100.
		[Vector2i(5, 4), Vector2i(4950, 5100), Vector2i(100, -150), Vector2i(5050, 5100)],
		[Vector2i(5, 4), Vector2i(4900, 5050), Vector2i(150, -100), Vector2i(4900, 4950)],
		# A unit on the border it crosses: distance 0 crosses first. Past the middle of the map a
		# border point belongs to the tile before: y = 5000 on this 8-line map is in line 4, so a
		# step down crosses at once (keep y); x = 7000 on the 12-column map is in column 6 (keep x).
		# x = 5000 is in column 5 (not past the middle): a step east does not cross a border.
		[Vector2i(5, 5), Vector2i(4950, 5000), Vector2i(100, 100), Vector2i(4950, 5100)],
		[Vector2i(5, 5), Vector2i(5000, 4950), Vector2i(100, 100), Vector2i(5100, 4950)],
		# Negative step from a border not past the middle: x = 5000 is in column 5, the step west
		# crosses at once (dx 0, keep x) though the y border is 100 away.
		[Vector2i(4, 4), Vector2i(5000, 5100), Vector2i(-100, -100), Vector2i(4900, 5100)],
		[Vector2i(7, 5), Vector2i(7000, 4950), Vector2i(100, 100), Vector2i(7100, 4950)],
	]


func test_a_both_open_corner_keeps_the_axis_crossed_first(
	impl: int, _test_parameters := _both()
) -> void:
	for case: Array in _both_open_cases():
		var rock: Vector2i = case[0]
		var world: World = _in(GridWorld.from_rows(GridWorld.grass(COLS, ROWS, [rock])), impl)
		var start: Vector2i = case[1]
		var step: Vector2i = case[2]
		world.add_unit(1, 0, start.x, start.y)
		world.intent_x[0] = step.x
		world.intent_y[0] = step.y
		Movement.integrate(world)
		(
			assert_that(Vector2i(world.pos_x[0], world.pos_y[0]))
			. override_failure_message(str(case))
			. is_equal(case[3])
		)


## The transposed twin of every case: map 8 x 12, rock, start, step and result with x and y swapped
## gives the mirrored result.
func test_a_both_open_corner_is_the_same_when_the_map_is_transposed(
	impl: int, _test_parameters := _both()
) -> void:
	for case: Array in _both_open_cases():
		var rock: Vector2i = case[0]
		var world: World = _in(
			GridWorld.from_rows(GridWorld.grass(ROWS, COLS, [Vector2i(rock.y, rock.x)])), impl
		)
		var start: Vector2i = case[1]
		var step: Vector2i = case[2]
		var want: Vector2i = case[3]
		world.add_unit(1, 0, start.y, start.x)
		world.intent_x[0] = step.y
		world.intent_y[0] = step.x
		Movement.integrate(world)
		(
			assert_that(Vector2i(world.pos_y[0], world.pos_x[0]))
			. override_failure_message(str(case))
			. is_equal(want)
		)


## An exact tie stays for the tick, and a DIRECT unit asks again: its checked line (nav_cell) is
## set to CHECK_NOW (due on the next tick); a stay with no tie (both moves blocked) resets it to
## -1; a unit that does not stay keeps its mark.
func test_a_tied_corner_resets_the_line_check_of_a_direct_unit(
	impl: int, _test_parameters := _both()
) -> void:
	var world: World = _in(GridWorld.from_rows(GridWorld.grass(COLS, ROWS, [Vector2i(5, 5)])), impl)
	world.add_unit(1, 0, 4950, 4950)
	world.add_unit(1, 0, 4950, 4900)
	for row: int in 2:
		world.order[row] = World.Order.MOVE
		world.nav_mode[row] = World.NavMode.DIRECT
		world.nav_cell[row] = 17
		world.goal_x[row] = 9000
		world.goal_y[row] = 9000 if row == 0 else 6000
		world.intent_x[row] = 100
		world.intent_y[row] = 100 if row == 0 else 150
	Movement.integrate(world)
	assert_array([world.pos_x[0], world.pos_y[0], world.nav_cell[0]]).is_equal(
		[4950, 4950, Movement.CHECK_NOW]
	)
	assert_array([world.pos_x[1], world.pos_y[1], world.nav_cell[1]]).is_equal([5050, 4900, 17])


## The natural case through `Sim.step`: a MOVE unit at (4950, 4950) with rock (5, 5) between it and
## its goal (7500, 7500) takes an exact diagonal tie at its first step (tick 0). The tie makes the
## line check due on the next tick, not on its (tick + id) % period turn, so the unit is FIELD at
## tick 1 (it was at tick 4 before). It then waits for its field to complete, which is the flow
## cache's own time, and has not left (4950, 4950) until tick 3: 3 ticks at the start point, of
## which one is the tie. It arrives at tick 40.
func test_a_tie_makes_the_line_check_due_on_the_next_tick(
	impl: int, _test_parameters := _both()
) -> void:
	var world: World = _in(GridWorld.from_rows(GridWorld.grass(12, 12, [Vector2i(5, 5)])), impl)
	world.add_unit(1, 0, 4950, 4950)
	GridWorld.align_turns(world)
	var order: Command = Command.move(1, PackedInt32Array([1]), 7500, 7500)
	var stayed: int = 0
	var field_at: int = -1
	var arrived: int = -1
	for tick: int in 120:
		var commands: Array[Command] = []
		if tick == 0:
			order.tick = 0
			commands.append(order)
		Sim.step(world, commands)
		if stayed == tick and world.pos_x[0] == 4950 and world.pos_y[0] == 4950:
			stayed += 1
		if field_at < 0 and world.nav_mode[0] == World.NavMode.FIELD:
			field_at = tick
		if arrived < 0 and world.order[0] == World.Order.IDLE:
			arrived = tick
			break
	assert_array([stayed, field_at, arrived]).is_equal([3, 1, 40])


## A unit that is pushed into an exact tie on every tick still gets out. A MOVE unit at (4950, 4950)
## with rock (5, 5) between it and its goal, a push of (84, 84) added after each tick's intents
## (the phases are run by hand, the flow field with its budget): its first ticks tie and stay, the
## tie makes its line check due on the next tick (DIRECT), the check finds the line blocked, the
## unit takes the flow field and steers round the rock, and with the field's intent the sum is no
## tie any more. It leaves within 12 ticks and ends on the far side of the rock.
func test_a_unit_pushed_into_a_tie_every_tick_still_gets_out(
	impl: int, _test_parameters := _both()
) -> void:
	var world: World = _in(GridWorld.from_rows(GridWorld.grass(12, 12, [Vector2i(5, 5)])), impl)
	world.add_unit(1, 0, 4950, 4950)
	var order: Command = Command.move(1, PackedInt32Array([1]), 7500, 7500)
	order.tick = 0
	var commands: Array[Command] = [order]
	Sim.step(world, commands)
	var left_at: int = -1
	for tick: int in 60:
		FlowCache.run(world, world.flow_cells_per_tick)
		Movement.run(world)
		world.push_x[0] = 84
		world.push_y[0] = 84
		Movement.integrate(world)
		world.tick += 1
		if left_at < 0 and (world.pos_x[0] != 4950 or world.pos_y[0] != 4950):
			left_at = tick
	assert_int(left_at).is_between(0, 12)
	assert_int(world.pos_x[0]).is_greater(5500)


## The push counts like the intent: it moves an idle unit, adds to the intent of a moving one, and
## the sum slides at rock. A unit with neither stays where it is.
func test_the_push_is_added_to_the_intent_and_slides_at_rock_too(
	impl: int, _test_parameters := _both()
) -> void:
	var world: World = _in(GridWorld.from_rows(GridWorld.grass(COLS, ROWS, [Vector2i(5, 3)])), impl)
	GridWorld.add_block(world, 4, 1, 2000, 1500, 2000, 0)
	# Row 0 is idle and pushed; row 1 steps 120 and is pushed back 30; row 2 has neither.
	world.push_x[0] = 40
	world.push_y[0] = -25
	world.intent_x[1] = 120
	world.push_x[1] = -30
	world.push_y[1] = 17
	# Row 3 stands at (4950, 3500) and is pushed (60, 10) towards rock tile (5, 3): only the y part
	# of the push is taken.
	world.pos_x[3] = 4950
	world.pos_y[3] = 3500
	world.push_x[3] = 60
	world.push_y[3] = 10
	Movement.integrate(world)
	assert_array([world.pos_x[0], world.pos_y[0]]).is_equal([2040, 1475])
	assert_array([world.pos_x[1], world.pos_y[1]]).is_equal([2090, 3517])
	assert_array([world.pos_x[2], world.pos_y[2]]).is_equal([2000, 5500])
	assert_array([world.pos_x[3], world.pos_y[3]]).is_equal([4950, 3510])


## A unit in HOLD or CHASE, the modes combat sets, is moved by its push like any other ("all units
## separate, including enemies and idle units", ADR 0008 section 4): HOLD has no intent, CHASE adds
## its own step. Neither is steering at its goal (here the point it stands on), so neither arrives
## and each keeps its order and its mode.
func test_a_hold_or_chase_unit_is_still_moved_by_its_push(
	impl: int, _test_parameters := _both()
) -> void:
	var world: World = _in(GridWorld.from_rows(GridWorld.grass(COLS, ROWS)), impl)
	GridWorld.add_block(world, 3, 1, 2000, 1500, 2000, 0)
	var orders: Array[int] = [World.Order.MOVE, World.Order.ATTACK_MOVE, World.Order.ATTACK]
	var modes: Array[int] = [HOLD, World.NavMode.CHASE, HOLD]
	for row: int in 3:
		world.order[row] = orders[row]
		world.nav_mode[row] = modes[row]
		world.push_x[row] = 30 - 10 * row
		world.push_y[row] = -20 + 15 * row
	world.intent_x[1] = 120
	Movement.integrate(world)
	assert_array([world.pos_x[0], world.pos_y[0]]).is_equal([2030, 1480])
	assert_array([world.pos_x[1], world.pos_y[1]]).is_equal([2140, 3495])
	assert_array([world.pos_x[2], world.pos_y[2]]).is_equal([2010, 5510])
	assert_array(world.order.slice(0, 3)).is_equal(orders)
	assert_array(world.nav_mode.slice(0, 3)).is_equal(modes)


## A unit whose goal is within one step at the start of the tick arrives on that tick, whatever
## else moves it: a push (row 0, goal 100 east, pushed 30 further) or a slide that refuses the step
## (row 1, goal on rock tile (5, 4)) leaves it off its goal with the order gone, the mode NONE and
## the line unchecked. P39b's separation relies on this rule. Row 2, a step away, keeps its order.
func test_a_unit_arrives_on_its_snap_tick_though_a_push_or_slide_keeps_it_off(
	impl: int, _test_parameters := _both()
) -> void:
	var world: World = _in(GridWorld.from_rows(GridWorld.grass(COLS, ROWS, [Vector2i(5, 4)])), impl)
	world.add_unit(1, 0, 2000, 2000)
	world.add_unit(1, 0, 4900, 4900)
	world.add_unit(1, 0, 2000, 6000)
	var goals: Array[Vector2i] = [Vector2i(2100, 2000), Vector2i(5000, 4900), Vector2i(2200, 6000)]
	for row: int in 3:
		world.order[row] = World.Order.MOVE
		world.nav_mode[row] = World.NavMode.DIRECT
		world.nav_cell[row] = 17
		world.goal_x[row] = goals[row].x
		world.goal_y[row] = goals[row].y
	Movement.run(world)
	world.push_x[0] = 30
	Movement.integrate(world)
	assert_array([world.pos_x[0], world.pos_y[0]]).is_equal([2130, 2000])
	assert_array([world.pos_x[1], world.pos_y[1]]).is_equal([4900, 4900])
	assert_array([world.pos_x[2], world.pos_y[2]]).is_equal([2120, 6000])
	for row: int in 2:
		assert_array([world.order[row], world.nav_mode[row], world.nav_cell[row]]).is_equal(
			[World.Order.IDLE, World.NavMode.NONE, -1]
		)
	assert_array([world.order[2], world.nav_mode[2], world.nav_cell[2]]).is_equal(
		[World.Order.MOVE, World.NavMode.DIRECT, 17]
	)


## The new point is clamped to 0..map-1 on each axis (11999 and 7999 on this 12 x 8 map), also when
## the push adds to the intent, and a unit at the far edge is in the last tile (no index past the
## grid).
func test_the_new_point_is_clamped_to_the_map(impl: int, _test_parameters := _both()) -> void:
	var world: World = _in(GridWorld.from_rows(GridWorld.grass(COLS, ROWS)), impl)
	GridWorld.add_block(world, 4, 1, 100, 100, 100, 0)
	var starts: Array[Vector2i] = [
		Vector2i(50, 50), Vector2i(11990, 7990), Vector2i(11950, 40), Vector2i(30, 7970)
	]
	# Half of the step comes from the intent and half from the push.
	var halves: Array[Vector2i] = [
		Vector2i(-60, -60), Vector2i(60, 60), Vector2i(60, -60), Vector2i(-60, 60)
	]
	for row: int in 4:
		world.pos_x[row] = starts[row].x
		world.pos_y[row] = starts[row].y
		world.intent_x[row] = halves[row].x
		world.intent_y[row] = halves[row].y
		world.push_x[row] = halves[row].x
		world.push_y[row] = halves[row].y
	Movement.integrate(world)
	assert_array([world.pos_x[0], world.pos_y[0]]).is_equal([0, 0])
	assert_array([world.pos_x[1], world.pos_y[1]]).is_equal([11999, 7999])
	assert_array([world.pos_x[2], world.pos_y[2]]).is_equal([11999, 0])
	assert_array([world.pos_x[3], world.pos_y[3]]).is_equal([0, 7999])


## Every class is stopped by its own blocked ground only: scrub ('^') stops wheeled and tracked
## units and not foot units, 'w' stops tracked units only, 't' wheeled units only, rock all of
## them, and costlier ground ('2') nobody. Three units, of the types tracked, foot and wheeled (so
## a type's index is not its class), step 120 east from x 4900 towards a column of each ground at
## tile 5; a refused step leaves the unit at 4900.
func test_each_class_is_stopped_by_its_own_blocked_ground_only(
	impl: int, _test_parameters := _both()
) -> void:
	var cases: Array[Array] = [
		# ground, then the x that the tracked, foot and wheeled unit end at (type 0, 1 and 2)
		["^", [4900, 5020, 4900]],
		["#", [4900, 4900, 4900]],
		["w", [4900, 5020, 5020]],
		["t", [5020, 5020, 4900]],
		["2", [5020, 5020, 5020]],
		[".", [5020, 5020, 5020]],
	]
	for case: Array in cases:
		var ground: String = case[0]
		var rows: PackedStringArray = GridWorld.grass(COLS, ROWS)
		for line: int in ROWS:
			rows[line] = rows[line].left(5) + ground + rows[line].substr(6)
		var world: World = _in(GridWorld.from_rows(rows, [TRACKED, FOOT, WHEELED]), impl)
		for kind: int in 3:
			world.add_unit(1, kind, 4900, 1500 + kind * 2000)
			world.intent_x[kind] = 120
		Movement.integrate(world)
		var ended: Array[int] = []
		for kind: int in 3:
			ended.append(world.pos_x[kind])
		assert_array(ended).override_failure_message(ground).is_equal(case[1])


## Only the destination is tested. A unit that started on a blocked tile (the map changed under it)
## moves to a passable tile, and a step that ends on another blocked tile is refused as for any
## unit, so it stays put.
func test_a_unit_on_a_blocked_tile_may_move_to_a_passable_one(
	impl: int, _test_parameters := _both()
) -> void:
	var world: World = _in(GridWorld.from_rows(GridWorld.grass(COLS, ROWS)), impl)
	world.add_unit(1, 0, 4950, 4500)
	world.add_unit(1, 0, 4950, 6500)
	world.set_terrain(4 * COLS + 4, ROCK)  # Tile (4, 4), under unit 0.
	world.set_terrain(6 * COLS + 4, ROCK)  # Tile (4, 6), under unit 1.
	world.set_terrain(6 * COLS + 5, ROCK)  # Tile (5, 6), where unit 1 would step.
	assert_bool(world.is_passable(world.cell_of(4950, 4500), TRACKED)).is_false()
	assert_bool(world.is_passable(world.cell_of(4950, 6500), TRACKED)).is_false()
	# Unit 0 steps diagonally: the whole step is taken, not just its x part.
	world.intent_x[0] = 100
	world.intent_y[0] = 100
	world.intent_x[1] = 100
	Movement.integrate(world)
	assert_array([world.pos_x[0], world.pos_y[0]]).is_equal([5050, 4600])
	assert_array([world.pos_x[1], world.pos_y[1]]).is_equal([4950, 6500])


## A world with no map (a hand-built one with a size of 0) has nothing to slide on and no upper
## bound: the unit takes its step, far past any map. The lower bound is 0 on every world, so a step
## below 0 ends at 0 on that axis only (the other axis keeps its step).
func test_a_world_with_no_map_has_no_upper_bound_and_is_clamped_at_zero(
	impl: int, _test_parameters := _both()
) -> void:
	var world: World = _world_with_no_map()
	world.add_unit(1, 0, 90000, 70000)
	world.add_unit(1, 0, 50, 30)
	world.prepare()
	_in(world, impl)
	assert_int(world.map_cols).is_equal(0)
	world.intent_x[0] = 120
	world.intent_y[0] = -99
	world.intent_x[1] = -120
	world.intent_y[1] = 99
	Movement.integrate(world)
	assert_array([world.pos_x[0], world.pos_y[0]]).is_equal([90120, 69901])
	assert_array([world.pos_x[1], world.pos_y[1]]).is_equal([0, 129])


## The upper bound of a world with no map is the largest int32 (what a position column can hold),
## not some smaller number: a unit far out takes a whole step, and a step past the bound ends on it
## (2147483647), on each axis alone.
func test_a_world_with_no_map_is_bounded_by_the_largest_int32(
	impl: int, _test_parameters := _both()
) -> void:
	var world: World = _world_with_no_map()
	world.add_unit(1, 0, 2000000000, 1500000000)
	world.add_unit(1, 0, 2147483640, 2147483600)
	world.prepare()
	_in(world, impl)
	world.intent_x[0] = 120
	world.intent_y[0] = 77
	world.intent_x[1] = 120
	world.intent_y[1] = 120
	Movement.integrate(world)
	assert_array([world.pos_x[0], world.pos_y[0]]).is_equal([2000000120, 1500000077])
	assert_array([world.pos_x[1], world.pos_y[1]]).is_equal([2147483647, 2147483647])


## A hand-built world whose size is not whole tiles (5500 x 2500 milli-tiles: 6 x 3 tiles, the last
## column and row half tiles) keeps every position in 0..map-1, the range the World contract gives,
## not in the last whole tile (5999 and 2999). The clamp takes the smaller of the map's size and
## its tiles' extent, on each axis alone: a step that would end at 5550 and 2550 ends at 5499 and
## 2499, and a step inside the map is taken whole.
func test_a_map_that_is_not_whole_tiles_clamps_to_its_size_not_its_tiles(
	impl: int, _test_parameters := _both()
) -> void:
	var world: World = _world_with_no_map()
	world.map_w = 5500
	world.map_h = 2500
	var starts: Array[Vector2i] = [
		Vector2i(5490, 2490), Vector2i(5490, 1000), Vector2i(1000, 2490), Vector2i(5400, 2400)
	]
	var steps: Array[Vector2i] = [
		Vector2i(60, 60), Vector2i(60, 20), Vector2i(20, 60), Vector2i(60, 60)
	]
	for row: int in 4:
		world.add_unit(1, 0, starts[row].x, starts[row].y)
	world.prepare()
	_in(world, impl)
	assert_array([world.map_cols, world.map_rows]).is_equal([6, 3])
	for row: int in 4:
		world.intent_x[row] = steps[row].x
		world.intent_y[row] = steps[row].y
	Movement.integrate(world)
	assert_array([world.pos_x[0], world.pos_y[0]]).is_equal([5499, 2499])
	assert_array([world.pos_x[1], world.pos_y[1]]).is_equal([5499, 1020])
	assert_array([world.pos_x[2], world.pos_y[2]]).is_equal([1020, 2499])
	assert_array([world.pos_x[3], world.pos_y[3]]).is_equal([5460, 2460])


## A tall map (8 x 12 tiles): the y bound is the map's height (11999), not its width (7999), so a
## step down from 11990 ends on the last row's edge. Square and wide maps cannot tell the two
## apart.
func test_a_tall_map_clamps_y_to_its_height(impl: int, _test_parameters := _both()) -> void:
	var world: World = _in(GridWorld.from_rows(GridWorld.grass(8, 12)), impl)
	world.add_unit(1, 0, 1000, 11990)
	world.intent_y[0] = 60
	Movement.integrate(world)
	assert_array([world.pos_x[0], world.pos_y[0]]).is_equal([1000, 11999])


## The slide reads the unit's own row on a tall map: a unit at (3950, 9950), below y = 8000 (the
## map's width), steps (+100, +100) into rock tile (4, 10). The x move alone ends in rock (4, 9)
## and the y move alone in open (3, 10), so only the y part is taken. If the own row were bounded
## by the map's width it would read row 7, find open ground there and take the x part instead.
func test_a_tall_map_slide_reads_the_units_own_row(impl: int, _test_parameters := _both()) -> void:
	var rock: Array[Vector2i] = GridWorld.tiles([[4, 10], [4, 9]])
	var world: World = _in(GridWorld.from_rows(GridWorld.grass(8, 12, rock)), impl)
	world.add_unit(1, 0, 3950, 9950)
	world.intent_x[0] = 100
	world.intent_y[0] = 100
	Movement.integrate(world)
	assert_array([world.pos_x[0], world.pos_y[0]]).is_equal([3950, 10050])


## The slide reads the unit's own column on a wide map (12 x 8 tiles): a unit at (9950, 3950), east
## of x = 8000 (the map's height), steps (+100, +100) into rock tile (10, 4); the x move alone ends
## in rock (10, 3) and the y move alone in rock (9, 4), so it stays. If the own column were bounded
## by the map's height it would read column 7, find open ground there and take the y part.
func test_a_wide_map_slide_reads_the_units_own_column(
	impl: int, _test_parameters := _both()
) -> void:
	var rock: Array[Vector2i] = GridWorld.tiles([[10, 4], [10, 3], [9, 4]])
	var world: World = _in(GridWorld.from_rows(GridWorld.grass(12, 8, rock)), impl)
	world.add_unit(1, 0, 9950, 3950)
	world.intent_x[0] = 100
	world.intent_y[0] = 100
	Movement.integrate(world)
	assert_array([world.pos_x[0], world.pos_y[0]]).is_equal([9950, 3950])


## A World with the one tank type table and no map yet: the test sets a size and adds the units
## before `prepare()` (a size of 0 on both axes leaves it with no map).
func _world_with_no_map() -> World:
	var world: World = World.new()
	world.type_ids.append(&"tank")
	world.type_speed.append(120)
	world.type_radius.append(400)
	world.type_selection_radius.append(500)
	world.type_spacing.append(1200)
	return world


## The parameter sets of a test that runs under both implementations (gdUnit4 calls it by name).
func _both() -> Array[Array]:
	return SimImpls.CASES.duplicate(true)


## `world` running `impl`: the kernels attached and INTEGRATE in the implementation asked for.
func _in(world: World, impl: int) -> World:
	assert_array(SimImpls.attach(world, impl, SimProbe.Phase.INTEGRATE)).is_empty()
	return world
