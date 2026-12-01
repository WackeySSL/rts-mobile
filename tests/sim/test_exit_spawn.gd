extends "res://tests/sim/support/mine_suite.gd"
## The factory gate and the birth in the doorway (plan row P792, ADR 0060 sections 2 to 5). A
## producer whose type has `door_depth_milli` above 0 opens its gate when a unit is done
## (`exit_left` of the producer = `exit_wait_ticks`), counts it down once per PRODUCTION and then
## adds the unit `n x speed` behind the exit tile's centre along the facing, with `exit_left` n and
## `exit_dir` the facing, `n = ceil(depth / speed)`. The depth is test data here (the shipped
## buildings stay at 0 until P796): a 40 x 40 grass map, a vehicle factory (3x3, exit offset (1, 3)
## for the south side) at the spot of each facing, 1140 deep, and the light tank (speed 120, n 10)
## or the harvester (speed 73, n 16).

const Rig: GDScript = preload("res://tests/sim/support/production_worlds.gd")
const Ore: GDScript = preload("res://tests/sim/support/harvest_worlds.gd")
const Worlds: GDScript = preload("res://tests/sim/support/air_worlds.gd")
const TargetingRig: GDScript = preload("res://tests/sim/support/targeting_rig.gd")
const CarryRig: GDScript = preload("res://tests/sim/support/carry_rig.gd")
const DEPTH: int = 1140
const WAIT: int = 4
const SPOTS: Dictionary[int, Vector2i] = {
	Buildings.Facing.SOUTH: Vector2i(19, 2),
	Buildings.Facing.NORTH: Vector2i(19, 35),
	Buildings.Facing.EAST: Vector2i(2, 19),
	Buildings.Facing.WEST: Vector2i(35, 19),
}
const BACK: Dictionary[int, Vector2i] = {
	Buildings.Facing.SOUTH: Vector2i(0, -1),
	Buildings.Facing.NORTH: Vector2i(0, 1),
	Buildings.Facing.EAST: Vector2i(-1, 0),
	Buildings.Facing.WEST: Vector2i(1, 0),
}
const QUEUE: int = 1 * World.TABS + World.Tab.VEHICLES


## A world with player 1's factory facing `facing` (its id is 1) and `depth` on its type.
func _rig(
	facing: int = Buildings.Facing.SOUTH, depth: int = DEPTH, ore: Array = [], depth_e: int = 0
) -> World:
	var world: World = Ore.world(Ore.grass(40, 40, ore), ["vehicle_factory", "light_tank"])
	var spot: Vector2i = SPOTS[facing]
	var type: int = Ore.type_of(world, "vehicle_factory")
	world.add_building(1, type, spot.x, spot.y)
	world.type_door_depth[type] = depth
	world.type_door_depth_e[type] = depth_e  # The shipped data's east depth is not under test here.
	world.credits[1] = 10000
	return world


## The exit tile of factory row 0, turned (the spec's `Buildings.turned` over the footprint origin).
func _exit_tile(world: World) -> Vector2i:
	var kind: int = world.type_index[0]
	var exit: Vector2i = Vector2i(world.type_exit_x[kind], world.type_exit_y[kind])
	var side: int = Buildings.facing_of(world, 0)
	return world.footprint_origin(0) + Buildings.turned(exit, 3, side)


func _centre(tile: Vector2i) -> Vector2i:
	return Vector2i(tile.x * 1000 + 500, tile.y * 1000 + 500)


## Queues `id` and sets its progress to done, so that the next step finishes it.
func _queue_done(world: World, id: String = "light_tank") -> void:
	Rig.step(world, [Rig.queue(world, 1, id)])
	_done(world, id)


func _done(world: World, id: String = "light_tank") -> void:
	var type: int = Ore.type_of(world, id)
	world.queue_progress[QUEUE] = world.type_build_ticks[type] * Production.PROGRESS_PER_TICK


func _tanks(world: World) -> Array[int]:
	return Rig.rows_of(world, 1, "light_tank")


## Steps until the first unit of `id` exists (at most `limit` steps) and returns the steps taken.
func _until_born(world: World, id: String = "light_tank", limit: int = 12) -> int:
	for taken: int in limit:
		Rig.step(world)
		if not Rig.rows_of(world, 1, id).is_empty():
			return taken + 1
	return -1


func test_the_gate_opens_for_the_wait_and_the_unit_is_born_on_the_tick_it_runs_out() -> void:
	var world: World = _rig()
	_queue_done(world)
	Rig.step(world)  # The done step: the gate opens.
	assert_array([world.exit_left[0], _tanks(world).size()]).is_equal([WAIT, 0])
	assert_int(world.queue_count[QUEUE]).is_equal(1)
	assert_int(world.queue_progress[QUEUE]).is_equal(
		world.type_build_ticks[Ore.type_of(world, "light_tank")] * Production.PROGRESS_PER_TICK
	)
	for left: int in [WAIT - 1, WAIT - 2, WAIT - 3]:
		Rig.step(world)
		assert_array([world.exit_left[0], _tanks(world).size()]).is_equal([left, 0])
	Rig.step(world)  # The timer reaches 0: the unit is born, the item leaves the queue.
	assert_array([world.exit_left[0], _tanks(world).size(), world.queue_count[QUEUE]]).is_equal(
		[0, 1, 0]
	)


func test_a_producer_with_no_depth_places_the_unit_on_the_exit_tile_at_once() -> void:
	var world: World = _rig(Buildings.Facing.SOUTH, 0)
	_queue_done(world)
	Rig.step(world)
	var row: int = _tanks(world)[0]
	var tile: Vector2i = _exit_tile(world)
	assert_array([world.pos_x[row], world.pos_y[row]]).is_equal([_centre(tile).x, _centre(tile).y])
	assert_array([world.exit_left[row], world.exit_left[0]]).is_equal([0, 0])


func test_the_birth_is_n_steps_behind_the_exit_tile_turned_for_all_four_facings() -> void:
	for facing: int in SPOTS:
		var world: World = _rig(facing)
		assert_int(Buildings.facing_of(world, 0)).is_equal(facing)
		_queue_done(world)
		_until_born(world)
		var row: int = _tanks(world)[0]
		var speed: int = world.type_speed[world.type_index[row]]
		var steps: int = (DEPTH + speed - 1) / speed
		var at: Vector2i = _centre(_exit_tile(world)) + BACK[facing] * (steps * speed)
		(
			assert_array(
				[world.pos_x[row], world.pos_y[row], world.exit_left[row], world.exit_dir[row]]
			)
			. override_failure_message("facing %d" % facing)
			. is_equal([at.x, at.y, steps, facing])
		)
		assert_int(steps).is_equal(10)  # ceil(1140 / 120): born up to one step past the plane.


## The birth of a light tank (speed 120) for a producer facing `facing` with the given depths.
func _born_at(facing: int, depth: int, depth_e: int) -> Array:
	var world: World = _rig(facing, depth, [], depth_e)
	_queue_done(world)
	_until_born(world)
	var row: int = _tanks(world)[0]
	return [world.pos_x[row], world.pos_y[row], world.exit_left[row], _centre(_exit_tile(world))]


func _check_east_and_west_use_the_east_depth_with_the_sign_mirrored() -> void:
	for facing: int in [Buildings.Facing.EAST, Buildings.Facing.WEST]:
		var got: Array = _born_at(facing, DEPTH, 900)  # ceil(900 / 120) = 8 steps.
		var at: Vector2i = (got[3] as Vector2i) + BACK[facing] * (8 * 120)
		(
			assert_array([got[0], got[1], got[2]])
			. override_failure_message("facing %d" % facing)
			. is_equal([at.x, at.y, 8])
		)


func _check_north_and_south_ignore_the_east_depth() -> void:
	for facing: int in [Buildings.Facing.NORTH, Buildings.Facing.SOUTH]:
		var got: Array = _born_at(facing, DEPTH, 900)
		var at: Vector2i = (got[3] as Vector2i) + BACK[facing] * (10 * 120)
		assert_array([got[0], got[1], got[2]]).is_equal([at.x, at.y, 10])


func _check_an_east_depth_of_0_falls_back_to_the_depth() -> void:
	for facing: int in [Buildings.Facing.EAST, Buildings.Facing.WEST]:
		var got: Array = _born_at(facing, DEPTH, 0)
		var at: Vector2i = (got[3] as Vector2i) + BACK[facing] * (10 * 120)
		assert_array([got[0], got[1], got[2]]).is_equal([at.x, at.y, 10])


## P809s: the per-facing door depth (`door_depth_e_milli`) for EAST and WEST, the fallback, and the
## gate's steps; one test, so that the suite stays under the public method limit.
func test_east_and_west_use_the_east_depth_and_north_and_south_do_not() -> void:
	_check_east_and_west_use_the_east_depth_with_the_sign_mirrored()
	_check_north_and_south_ignore_the_east_depth()
	_check_an_east_depth_of_0_falls_back_to_the_depth()
	_check_the_gate_runs_its_steps_from_the_east_depth()


func _check_the_gate_runs_its_steps_from_the_east_depth() -> void:
	var world: World = _rig(Buildings.Facing.EAST, DEPTH, [], 900)
	world.rally_x[QUEUE] = 20000
	world.rally_y[QUEUE] = 20000
	_queue_done(world)
	_until_born(world)
	var row: int = _tanks(world)[0]
	for step: int in 8:
		Rig.step(world)
	assert_int(world.exit_left[row]).is_equal(0)  # 8 steps, not the south depth's 10.
	var centre: Vector2i = _centre(_exit_tile(world))
	assert_array([world.pos_x[row], world.pos_y[row]]).is_equal([centre.x, centre.y])


func test_the_n_steps_of_the_real_sim_land_exactly_on_the_exit_tile_centre() -> void:
	for facing: int in SPOTS:
		var world: World = _rig(facing)
		world.rally_x[QUEUE] = 20000  # A MOVE order to the middle, kept for the release.
		world.rally_y[QUEUE] = 20000
		_queue_done(world)
		_until_born(world)
		var row: int = _tanks(world)[0]
		var steps: int = world.exit_left[row]
		for step: int in steps:
			Rig.step(world)
			assert_int(world.exit_left[row]).is_equal(steps - step - 1)
		var centre: Vector2i = _centre(_exit_tile(world))
		(
			assert_array([world.pos_x[row], world.pos_y[row]])
			. override_failure_message("facing %d" % facing)
			. is_equal([centre.x, centre.y])
		)
		assert_int(world.order[row]).is_equal(World.Order.MOVE)  # The kept order is not ended.


func test_the_rally_move_runs_from_the_exit_tile_after_the_release() -> void:
	var world: World = _rig(Buildings.Facing.SOUTH)
	world.rally_x[QUEUE] = 25500
	world.rally_y[QUEUE] = 25500
	_queue_done(world)
	_until_born(world)
	var row: int = _tanks(world)[0]
	assert_array([world.order[row], world.goal_x[row] > 0]).is_equal([World.Order.MOVE, true])
	var goal: Vector2i = Vector2i(world.goal_x[row], world.goal_y[row])
	for _step: int in world.exit_left[row] + 20:
		Rig.step(world)
	var centre: Vector2i = _centre(_exit_tile(world))
	var from: int = (goal - centre).length_squared()
	var now: int = (goal - Vector2i(world.pos_x[row], world.pos_y[row])).length_squared()
	assert_bool(now < from).is_true()
	assert_int(world.order[row]).is_equal(World.Order.MOVE)


func test_a_harvester_is_born_in_seek_and_goes_for_the_ore_after_the_release() -> void:
	var world: World = _rig(Buildings.Facing.SOUTH, DEPTH, [Vector2i(30, 30)])
	_queue_done(world, "harvester")
	_until_born(world, "harvester")
	var row: int = Rig.rows_of(world, 1, "harvester")[0]
	var steps: int = (DEPTH + 73 - 1) / 73
	assert_array([world.exit_left[row], world.harvest_mode[row]]).is_equal(
		[steps, World.HarvestMode.SEEK]
	)
	var start: Vector2i = Vector2i(world.pos_x[row], world.pos_y[row])
	for _step: int in steps + 30:
		Rig.step(world)
	assert_int(world.exit_left[row]).is_equal(0)
	assert_int(world.harvest_mode[row]).is_not_equal(World.HarvestMode.IDLE)
	var ore: Vector2i = _centre(Vector2i(30, 30))
	var before: int = (ore - start).length_squared()
	var after: int = (ore - Vector2i(world.pos_x[row], world.pos_y[row])).length_squared()
	assert_bool(after < before).is_true()


func test_a_command_to_a_leaving_unit_is_kept_and_runs_after_the_release() -> void:
	var world: World = _rig()
	_queue_done(world)
	_until_born(world)
	var row: int = _tanks(world)[0]
	var id: int = world.unit_id[row]
	var steps: int = world.exit_left[row]
	var before: int = world.dropped_commands
	var move: Command = Command.move(1, PackedInt32Array([id]), 30500, 30500)
	Rig.step(world, [move])
	assert_int(world.dropped_commands).is_equal(before)  # Accepted, not dropped.
	assert_array([world.order[row], world.goal_x[row], world.goal_y[row]]).is_equal(
		[World.Order.MOVE, 30500, 30500]
	)
	assert_int(world.exit_left[row]).is_equal(steps - 1)
	assert_int(world.pos_x[row]).is_equal(_centre(_exit_tile(world)).x)  # The goal is ignored.
	for _step: int in steps - 1:
		Rig.step(world)
	var centre: Vector2i = _centre(_exit_tile(world))
	assert_array([world.pos_x[row], world.pos_y[row]]).is_equal([centre.x, centre.y])
	for _step: int in 10:
		Rig.step(world)
	assert_array([world.order[row], world.goal_x[row]]).is_equal([World.Order.MOVE, 30500])
	assert_bool(world.pos_x[row] > centre.x).is_true()  # It heads for the goal now.
	# A STOP given during the drive leaves the unit standing on the exit tile.
	var stopped: World = _rig()
	_queue_done(stopped)
	_until_born(stopped)
	var stopper: int = _tanks(stopped)[0]
	Rig.step(stopped, [Command.stop(1, PackedInt32Array([stopped.unit_id[stopper]]))])
	for _step: int in 14:
		Rig.step(stopped)
	var spot: Vector2i = _centre(_exit_tile(stopped))
	assert_array([stopped.pos_x[stopper], stopped.pos_y[stopper], stopped.order[stopper]]).is_equal(
		[spot.x, spot.y, World.Order.IDLE]
	)


func test_the_next_unit_waits_while_the_gate_timer_runs_or_a_leaving_row_stands_inside() -> void:
	var world: World = _rig()
	Rig.step(world, [Rig.queue(world, 1, "light_tank")])
	# A row driving out stands in the footprint (centre of the 3x3 at (19, 2)): the gate stays shut.
	var guard: int = world.add_unit(1, Ore.type_of(world, "light_tank"), 20500, 3500)
	var row: int = world.index_of(guard)
	for _step: int in 3:
		world.exit_left[row] = 5
		world.exit_dir[row] = Buildings.Facing.SOUTH
		_done(world)
		Rig.step(world)
		assert_array([world.exit_left[0], world.queue_count[QUEUE]]).is_equal([0, 1])
	assert_int(_tanks(world).size()).is_equal(1)  # Only the guard.
	world.exit_left[row] = 0
	_done(world)
	Rig.step(world)
	assert_int(world.exit_left[0]).is_equal(WAIT)  # Free again: the gate opens.
	# The producer's own timer holds a head that is done: nothing is born before it runs out.
	for _step: int in WAIT - 1:
		Rig.step(world)
		assert_int(_tanks(world).size()).is_equal(1)
	Rig.step(world)
	assert_int(_tanks(world).size()).is_equal(2)


func test_a_queue_of_three_leaves_one_per_cycle() -> void:
	var world: World = _rig()
	for _item: int in 3:
		Rig.step(world, [Rig.queue(world, 1, "light_tank")])
	var born: Array[int] = []
	for tick: int in 60:
		if world.queue_count[QUEUE] > 0:
			_done(world)
		Rig.step(world)
		if _tanks(world).size() > born.size():
			born.append(tick)
	# Inside the footprint for 6 positions (1200 back, 500 to the edge), then 4 ticks of gate wait.
	assert_array(born.slice(1)).is_equal([born[0] + 10, born[0] + 20])
	assert_int(born.size()).is_equal(3)


func test_a_closed_exit_tile_falls_back_to_the_ring_walk_with_no_drive_out() -> void:
	var world: World = _rig()
	var tile: Vector2i = _exit_tile(world)
	world.add_building(1, Ore.type_of(world, "power_plant"), tile.x, tile.y)  # A footprint on it.
	_queue_done(world)
	Rig.step(world)
	var row: int = _tanks(world)[0]
	assert_array([world.exit_left[row], world.exit_left[0]]).is_equal([0, 0])
	var at: Vector2i = Vector2i(world.pos_x[row] / 1000, world.pos_y[row] / 1000)
	assert_array([at.x, at.y]).is_equal(
		[ProductionSpawn.exit_tile(world, 0, 2).x, ProductionSpawn.exit_tile(world, 0, 2).y]
	)
	assert_bool(at != tile).is_true()
	assert_array([world.pos_x[row] % 1000, world.pos_y[row] % 1000]).is_equal([500, 500])


func test_a_door_that_closes_while_the_gate_waits_gives_the_ring_walk_and_clears_the_timer(
) -> void:
	var world: World = _rig()
	_queue_done(world)
	Rig.step(world)
	assert_int(world.exit_left[0]).is_equal(WAIT)
	var tile: Vector2i = _exit_tile(world)
	world.add_building(1, Ore.type_of(world, "power_plant"), tile.x, tile.y)
	Rig.step(world)
	assert_int(world.exit_left[0]).is_equal(0)
	var row: int = _tanks(world)[0]
	assert_int(world.exit_left[row]).is_equal(0)


func test_a_closed_ring_holds_production_as_before() -> void:
	var world: World = _rig()
	var origin: Vector2i = world.footprint_origin(0)
	for at: int in ProductionSpawn.ring_length(Vector2i(3, 3)):
		var ring: Vector2i = ProductionSpawn.ring_tile(origin, Vector2i(3, 3), at)
		world.set_terrain(ring.y * world.map_cols + ring.x, 2)  # Rock.
	_queue_done(world)
	for _step: int in 8:
		Rig.step(world)
	assert_array([world.exit_left[0], _tanks(world).size(), world.queue_count[QUEUE]]).is_equal(
		[0, 0, 1]
	)


func test_the_producer_dying_while_a_unit_leaves_lets_it_finish_its_steps() -> void:
	var world: World = _rig()
	_queue_done(world)
	_until_born(world)
	var row: int = _tanks(world)[0]
	var id: int = world.unit_id[row]
	world.hp[0] = 0  # The factory dies (REMOVE in the next step).
	Rig.step(world)
	assert_int(Rig.rows_of(world, 1, "light_tank").size()).is_equal(1)
	row = world.index_of(id)
	var left: int = world.exit_left[row]
	assert_bool(left > 0).is_true()
	for _step: int in left:
		Rig.step(world)
	row = world.index_of(id)
	assert_int(world.exit_left[row]).is_equal(0)
	assert_bool(world.pos_y[row] > 0).is_true()


func test_the_producer_dying_while_the_gate_waits_leaves_the_item_waiting() -> void:
	var world: World = _rig()
	_queue_done(world)
	Rig.step(world)
	world.hp[0] = 0
	for _step: int in 8:
		Rig.step(world)
	assert_array([_tanks(world).size(), world.queue_count[QUEUE]]).is_equal([0, 1])


func test_cancelling_the_done_head_closes_the_gate() -> void:
	var world: World = _rig()
	_queue_done(world)
	Rig.step(world)
	assert_int(world.exit_left[0]).is_equal(WAIT)
	var cancel: Command = Command.cancel(1, World.Tab.VEHICLES, 0)
	Rig.step(world, [cancel])
	assert_array([world.exit_left[0], world.queue_count[QUEUE]]).is_equal([0, 0])


## The ECONOMY skips: a row with `exit_left` above 0 does not lay, board, unload or repair; after
## the release it does. Each case plants the state by hand on the mine rig's world.
func test_mines_lay_skips_a_leaving_row_and_lays_after_the_release() -> void:
	var world: World = _world()
	var layer: int = _add(world, 1, LAYER, 5, 5)
	world.carry_mode[layer] = Mines.LAYING
	world.exit_left[layer] = 3
	world.exit_dir[layer] = Buildings.Facing.EAST
	for _step_count: int in 2:  # ECONOMY sees exit_left 2 and 1: skipped.
		_step(world)
		assert_array([world.ready_tick[layer], world.carry_mode[layer]]).is_equal([0, Mines.LAYING])
	_step(world)  # The last drive step counts it to 0 before ECONOMY: the lay starts.
	assert_int(world.ready_tick[layer]).is_greater(0)


func test_carry_board_skips_a_leaving_row_and_boards_after_the_release() -> void:
	var world: World = _world()
	var squad: int = _add(world, 1, SQUAD, 5, 5)
	var carrier: int = _add(world, 1, CARRIER, 6, 5)
	world.order[squad] = World.Order.MOVE
	world.order_target[squad] = world.unit_id[carrier]
	world.exit_left[squad] = 3
	world.exit_dir[squad] = Buildings.Facing.EAST
	for _step_count: int in 2:
		_step(world)
		assert_int(world.pass_count).is_equal(0)  # Leaving: it does not board.
	_step(world)
	assert_int(world.pass_count).is_equal(1)  # Released: it boards.


func test_carry_unload_skips_a_leaving_carrier_and_unloads_after_the_release() -> void:
	var world: World = _world()
	var truck: int = _add(world, 1, CARRIER, 8, 8)
	var passenger: int = _add(world, 1, SQUAD, 3, 3)
	CarryRig.aboard(world, world.unit_id[passenger], world.unit_id[truck])
	world.carry_mode[truck] = 1
	world.exit_left[truck] = 3
	world.exit_dir[truck] = Buildings.Facing.EAST
	for _step_count: int in 2:
		_step(world)
		assert_int(world.pass_count).is_equal(1)
	_step(world)
	assert_int(world.pass_count).is_equal(0)


func test_repair_skips_a_leaving_medic_but_not_a_repair_building_with_a_gate_timer() -> void:
	var world: World = _repair_world()
	var medic: int = Worlds.add(world, 1, "medic", 8500, 8500)
	var hurt: int = Worlds.add(world, 1, "squad", 8500, 9000)
	world.hp[hurt] = 50
	world.exit_left[medic] = 3
	world.exit_dir[medic] = Buildings.Facing.EAST
	Worlds.step(world)  # Tick 0; the medic (rank 1) has its turn at ticks 1 and 16.
	Worlds.step(world)  # Tick 1: exit_left is 1 in ECONOMY, skipped.
	assert_int(world.hp[hurt]).is_equal(50)
	for _step_count: int in 15:
		Worlds.step(world)
	assert_int(world.hp[hurt]).is_greater(50)  # Released: its turn at tick 16 repairs.
	# A repair building (speed 0) whose `exit_left` is a gate timer keeps repairing.
	var shed_world: World = _repair_world()
	var tank: int = Worlds.add(shed_world, 1, "squad", 3000, 3000)
	shed_world.hp[tank] = 50
	shed_world.exit_left[0] = 5
	Worlds.step(shed_world)
	assert_int(shed_world.hp[tank]).is_greater(50)


func _repair_world() -> World:
	var shed: BuildingDef = BuildingDef.new()
	shed.type_id = &"shed"
	shed.max_hp = 1000
	shed.armour = World.Armour.BUILDING
	shed.footprint = Vector2i(2, 2)
	shed.sight_range = 4000
	shed.repair_classes = 1
	shed.repair_hp = 30
	shed.repair_period_ticks = 15
	shed.repair_reach_milli = 2700
	shed.repair_slots = 2
	var medic: UnitDef = _unit("medic", 0)
	medic.speed = 67
	medic.repair_classes = 1
	medic.repair_hp = 6
	medic.repair_period_ticks = 15
	medic.repair_reach_milli = 1500
	medic.repair_slots = 1
	var squad: UnitDef = _unit("squad", 0, 0, 100)
	var units: Array[UnitDef] = [shed, medic, squad]
	var made: World = TargetingRig.world_of(units, 24, 16, true, 2)
	made.add_building(1, Worlds.type_of(made, "shed"), 2, 2)
	return made
