extends GdUnitTestSuite
## The field yield (plan row P697f): a unit that follows a flow field and has a next tile, and has
## not entered a cell of a lower field cost for `field_stall_tiles` tiles of its own travel time,
## yields for `stall_ticks + cost % (2 * stall_ticks)` ticks (no intent; it keeps its order and its
## field) and resumes. Two units nose to nose at a building's corner, each one's intent cancelled by
## the other's push, held there for good before (stall 0: neither was a stall case).
##
## The rigs are 22 x 22 grass with a refinery's footprint at tiles 8..10 x 8..10, on a half-turn
## map: on a transpose map best_neighbour's transpose tie (P697f's first fix) already parts these
## pairs without the yield. Unit A comes up the west side and goes round the north-west
## corner to (14 500, 9 500); unit B comes along the north wall and goes round it to
## (8 500, 11 500).

const Worlds: GDScript = preload("res://tests/sim/support/harvest_worlds.gd")
const SimImpls: GDScript = preload("res://tests/sim/support/sim_impls.gd")
const HandPushProbe: GDScript = preload("res://tests/sim/support/hand_push_probe.gd")

const GOAL_A: Vector2i = Vector2i(14500, 9500)
const GOAL_B: Vector2i = Vector2i(8500, 11500)
const REACH: int = 1000


func _both() -> Array[Array]:
	return SimImpls.CASES.duplicate(true)


## The field yield's window divides by `2 * stall_ticks`, so a rules file with `stall_ticks` below 1
## is not a valid rule (the sim does not guard the division), nor a negative `field_stall_tiles` (0
## turns the yield off).
func test_every_rules_file_has_a_stall_of_a_tick_or_more_and_a_yield_of_zero_or_more() -> void:
	for path: String in [
		"res://data/rules.tres",
		"res://data/dev/arena/rules.tres",
		"res://data/dev/arena/arena_4b/rules.tres"
	]:
		var rules: RulesDef = load(path)
		assert_int(rules.stall_ticks).override_failure_message(path).is_greater_equal(1)
		assert_int(rules.field_stall_tiles).override_failure_message(path).is_equal(3)
	assert_int(RulesDef.new().field_stall_tiles).is_equal(3)


## The corner pairs: with the yield every pair has ended both orders after 900 ticks (no unit is
## left nose to nose with its order open); with it off some pairs hold for good. Every second start
## of the 392 the probe measured (16 of these 98 jammed with the yield off, none with it on).
func test_corner_pairs_never_hold_nose_to_nose_with_the_yield(
	impl: int, _test_parameters := _both()
) -> void:
	var held: Array[int] = [0, 0]
	for tiles: int in [0, 3]:
		for a_y: int in range(9000, 11800, 400):
			for b_x: int in range(9000, 11800, 400):
				for off: int in [0, 300]:
					var world: World = _corner(impl, a_y, b_x, off, tiles)
					Worlds.step(world, 900)
					var open: bool = false
					for row: int in world.unit_count():
						open = open or world.order[row] != World.Order.IDLE
					held[0 if tiles == 0 else 1] += 1 if open else 0
	assert_int(held[0]).is_greater(0)
	assert_int(held[1]).is_equal(0)


## Twenty tanks through a one-tile gap in a wall to a far goal: a moving queue never waits long
## enough to yield in a way that keeps one from arriving; all twenty arrive.
func test_twenty_tanks_through_a_one_tile_bridge_all_arrive(
	impl: int, _test_parameters := _both()
) -> void:
	var rows: Array[String] = []
	for y: int in 20:
		var line: String = ""
		for x: int in 44:
			line += "#" if x == 22 and y != 10 else "."
		rows.append(line)
	var world: World = Worlds.world(rows, ["light_tank"])
	assert_array(SimImpls.attach(world, impl, SimProbe.Phase.INTEGRATE)).is_empty()
	assert_int(world.field_stall_tiles).is_equal(3)
	var tank: int = Worlds.type_of(world, "light_tank")
	assert_int(tank).is_greater_equal(0)
	var ids: PackedInt32Array = PackedInt32Array()
	for k: int in 20:
		ids.append(world.add_unit(1, tank, 2500 + (k % 5) * 1500, 4500 + (k / 5) * 2500))
	Worlds.send(world, [Command.move(1, ids, 40500, 10500)])
	Worlds.step(world, 2400)
	var arrived: int = 0
	for id: int in ids:
		arrived += 1 if world.pos_x[world.index_of(id)] > 30000 else 0
	assert_int(arrived).is_equal(20)


## The equal window, crafted: the corner pair at tick 50, nose to nose, each set one tick short of
## its yield with a nearness record of 0 (no point of its cell beats it), so both yield on tick 51,
## in the field costs 78 and 50, which differ by 28: with `stall_ticks` 14 both windows are 14 + 22
## = 36 ticks. The two resume together and still part: the pair yields again a tick apart, and both
## reach their goals.
func test_two_units_with_equal_yield_windows_still_part(
	impl: int, _test_parameters := _both()
) -> void:
	var world: World = _corner(impl, 9000, 9000, 0, 3)
	Worlds.step(world, 50)
	world.stall_ticks = 14
	for row: int in [1, 2]:
		world.field_stall[row] = _limit(world, row) - 1
		world.field_near[row] = 0
	var windows: Array[int] = []
	var before: Array[int] = [0, world.field_stall[1], world.field_stall[2]]
	var parted: int = -1
	for tick: int in range(51, 1500):
		Worlds.step(world)
		for row: int in [1, 2]:
			var limit: int = _limit(world, row)
			if before[row] < limit and world.field_stall[row] >= limit:
				windows.append_array([tick, limit + 3 * 14 - world.field_stall[row]])
			before[row] = world.field_stall[row]
		if world.order[1] == World.Order.IDLE and world.order[2] == World.Order.IDLE:
			parted = tick
			break
	assert_array(windows.slice(0, 4)).is_equal([51, 36, 51, 36])
	assert_int(parted).is_between(51, 600)
	for row: int in [1, 2]:
		var goal: Vector2i = GOAL_A if row == 1 else GOAL_B
		var dx: int = world.pos_x[row] - goal.x
		var dy: int = world.pos_y[row] - goal.y
		assert_int(dx * dx + dy * dy).is_less_equal(REACH * REACH)


## Progress inside a cell (perf_bases' harvester 87 at t621): a tank pushed back against its own
## intent so that it creeps 8 milli-tiles a tick through one tile (125 ticks for the tile, far past
## its limit of 3000 / 120 = 25) never yields, because every tick brings it nearer to its next
## tile's centre than before. Held still by the same push (creep 0) it yields.
func test_a_unit_pushed_slowly_through_one_tile_does_not_yield(
	impl: int, _test_parameters := _both()
) -> void:
	for creep: int in [8, 0]:
		var rows: Array[String] = []
		for y: int in 22:
			var line: String = ""
			for x: int in 22:
				line += "#" if y == 10 and x != 2 else "."
			rows.append(line)
		var world: World = Worlds.world(rows, ["light_tank"])
		assert_array(SimImpls.attach(world, impl, SimProbe.Phase.INTEGRATE)).is_empty()
		var tank: int = Worlds.type_of(world, "light_tank")
		var speed: int = world.type_speed[tank]
		assert_int(speed).is_equal(120)
		var id: int = world.add_unit(1, tank, 2500, 2500)
		Worlds.send(world, [Command.move(1, PackedInt32Array([id]), 8500, 18500)])
		var row: int = world.index_of(id)
		var probe: SimProbe = HandPushProbe.new(world)
		var top: int = 0
		for _tick: int in 200:
			world.push_x[row] = 0
			world.push_y[row] = 0
			if world.nav_mode[row] == World.NavMode.FIELD and world.pos_y[row] >= 4000:
				world.push_y[row] = creep - speed
			Sim.step(world, [] as Array[Command], probe)
			top = maxi(top, world.field_stall[row])
		if creep > 0:
			assert_int(top).is_equal(0)
			assert_int(world.pos_y[row]).is_greater(5500)
		else:
			assert_int(top).is_greater_equal(_limit(world, row))


## A field that re-integrates mid-route (P697f-3; Curlew s11's shot truck on P697e's tree): a tank
## follows its field south to a wall's only gap; when it is close, the gap shuts and another opens
## at the far end, so the field completes again in the same slot with costs far above the record
## the tank took on the old one. Its record starts again at the swap: driving on along the new
## field is progress, and it never yields.
func test_a_field_reintegrated_at_a_higher_cost_does_not_make_its_units_yield(
	impl: int, _test_parameters := _both()
) -> void:
	var rows: Array[String] = []
	for y: int in 22:
		var line: String = ""
		for x: int in 22:
			line += "#" if y == 10 and x != 2 else "."
		rows.append(line)
	var world: World = Worlds.world(rows, ["light_tank"])
	assert_array(SimImpls.attach(world, impl, SimProbe.Phase.INTEGRATE)).is_empty()
	var tank: int = Worlds.type_of(world, "light_tank")
	assert_int(tank).is_greater_equal(0)
	var id: int = world.add_unit(1, tank, 2500, 2500)
	Worlds.send(world, [Command.move(1, PackedInt32Array([id]), 8500, 18500)])
	var row: int = world.index_of(id)
	var wall: int = world.terrain[10 * 22 + 0]
	var open: int = world.terrain[10 * 22 + 2]
	var limit: int = _limit(world, row)
	var shut_at: int = -1
	var record: int = -1
	var raised: bool = false
	var top: int = 0
	for tick: int in 900:
		if shut_at < 0 and world.nav_mode[row] == World.NavMode.FIELD and world.pos_y[row] >= 7000:
			shut_at = tick
			record = world.field_best[row]
			world.set_terrain(10 * 22 + 2, wall)
			world.set_terrain(10 * 22 + 20, open)
		Worlds.step(world)
		if shut_at >= 0 and not raised and world.field[row] >= 0:
			var field: FlowField = world.flow.fields[world.field[row]]
			var cell: int = world.cell_of(world.pos_x[row], world.pos_y[row])
			raised = (
				field.complete
				and field.cost[(cell / 22 + 1) * field.stride + cell % 22 + 1] > record
			)
		top = maxi(top, world.field_stall[row])
	assert_int(shut_at).is_greater(0)
	assert_bool(raised).is_true()  # The rig reached the rule: the new field costs more.
	assert_int(top).is_less(limit)
	assert_int(world.pos_y[row]).is_greater(11000)


## The reset itself, in FLOW (both implementations): when a slot's field completes, every row whose
## `field` is that slot gets the values of a new field (no best cost, no record, no count); a row on
## no slot keeps its own.
func test_a_completed_field_restarts_the_yield_of_the_rows_on_its_slot(
	impl: int, _test_parameters := _both()
) -> void:
	var world: World = Worlds.world(Worlds.grass(22, 22))
	assert_array(SimImpls.attach(world, impl, SimProbe.Phase.FLOW)).is_empty()
	var on_slot: int = world.index_of(
		Worlds.add_harvester(world, 1, 2500, 2500, World.HarvestMode.IDLE)
	)
	var off_slot: int = world.index_of(
		Worlds.add_harvester(world, 1, 4500, 2500, World.HarvestMode.IDLE)
	)
	var move_class: int = world.type_move_class[world.type_index[on_slot]]
	var slot: int = world.flow.acquire(10 * 22 + 15, move_class, world.map_version, world.tick)
	assert_int(slot).is_greater_equal(0)
	world.field[on_slot] = slot
	for row: int in [on_slot, off_slot]:
		world.field_best[row] = 40
		world.field_near[row] = 300
		world.field_stall[row] = 17
	FlowCache.run(world, 100000)
	assert_bool(world.flow.fields[slot].complete).is_true()
	(
		assert_array(
			[world.field_best[on_slot], world.field_near[on_slot], world.field_stall[on_slot]]
		)
		. is_equal([FlowField.UNREACHED, FlowField.UNREACHED, 0])
	)
	(
		assert_array(
			[world.field_best[off_slot], world.field_near[off_slot], world.field_stall[off_slot]]
		)
		. is_equal([40, 300, 17])
	)


## A unit that has partly counted a field yield and then drops to DIRECT (its line clears) starts
## its DIRECT stall count from 0 and keeps no yield count: the two counts are separate columns, and
## the yield's starts again whenever the field slot changes.
func test_a_unit_that_drops_to_direct_keeps_no_yield_count() -> void:
	var world: World = Worlds.world(Worlds.grass(22, 22))
	var id: int = Worlds.add_harvester(world, 1, 2500, 2500, World.HarvestMode.IDLE)
	var row: int = world.index_of(id)
	world.order[row] = World.Order.MOVE
	world.nav_mode[row] = World.NavMode.FIELD
	world.goal_x[row] = 12500
	world.goal_y[row] = 2500
	world.field_best[row] = 40
	world.field_stall[row] = 20
	world.field_near[row] = -700
	assert_int(Movement._check_line(world, row, 2500, 2500, 12500, 2500, 2)).is_equal(
		World.NavMode.DIRECT
	)
	(
		assert_array(
			[world.stall[row], world.field_stall[row], world.field_best[row], world.field_near[row]]
		)
		. is_equal([0, 0, FlowField.UNREACHED, FlowField.UNREACHED])
	)


## Two harvesters (plain units: their harvest mode is IDLE) head-on round the corner.
func _corner(impl: int, a_y: int, b_x: int, off: int, tiles: int) -> World:
	var world: World = Worlds.world(Worlds.grass(22, 22))
	assert_array(SimImpls.attach(world, impl, SimProbe.Phase.INTEGRATE)).is_empty()
	world.line_check_period_ticks = 1
	world.map_symmetry = MapRelief.SYM_HALF_TURN
	world.field_stall_tiles = tiles
	Worlds.add_refinery(world, 1, 8, 8)
	var a: int = Worlds.add_harvester(world, 1, 7500 + off, a_y, World.HarvestMode.IDLE)
	var b: int = Worlds.add_harvester(world, 1, b_x, 7500 + off, World.HarvestMode.IDLE)
	Worlds.send(
		world,
		[
			Command.move(1, PackedInt32Array([a]), GOAL_A.x, GOAL_A.y),
			Command.move(1, PackedInt32Array([b]), GOAL_B.x, GOAL_B.y)
		]
	)
	return world


## The yield's limit of row `row`: `field_stall_tiles` tiles of its own travel time.
func _limit(world: World, row: int) -> int:
	return maxi(
		world.field_stall_tiles * World.MILLI_PER_TILE / world.type_speed[world.type_index[row]], 1
	)
