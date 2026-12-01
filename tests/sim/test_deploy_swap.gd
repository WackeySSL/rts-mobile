extends GdUnitTestSuite
## The swap and the limit (plan row P855, ADR 0063 sections 1 and 5): at `ready_tick` a vehicle in
## set-up becomes its Headquarters in REMOVE (`Deploy.finish`): gone with DIED flag 6 and no loss,
## the HQ complete on the footprint with the vehicle's share of hit points, `had_producer`, event
## DEPLOYED, no second `stat_built`, power and a STRUCTURES producer from that tick; a vehicle
## killed in the same tick's FIRE does not deploy. `owned_max` refuses one more QUEUE, living and
## queued ones counted. Two runs give one hash, and a seat-swapped pair mirrors. Fixture:
## `support/deploy_worlds.gd` (the light tank, 300 hp, deploys to the Headquarters, 2000 hp).

const D: GDScript = preload("res://tests/sim/support/deploy_worlds.gd")


## A world whose tank has arrived on the spot and started its set-up in the last ECONOMY.
func _set_up(world: World, owner: int = 1, col: int = D.SPOT.x, line: int = D.SPOT.y) -> int:
	var row: int = D.arrived(world, col, line)
	world.owner[row] = owner
	Deploy.run(world)
	assert_int(world.ready_tick[row]).is_greater(0)
	return world.unit_id[row]


func _hq_type(world: World) -> int:
	return D.type_of(world, "headquarters")


## The row of the HQ of `owner` on the footprint at (col, line), or -1.
func _hq_at(world: World, owner: int, col: int, line: int) -> int:
	var x: int = col * D.T + 3 * D.C
	var y: int = line * D.T + 3 * D.C
	for row: int in world.unit_id.size():
		if (
			world.owner[row] == owner
			and world.type_index[row] == _hq_type(world)
			and world.pos_x[row] == x
			and world.pos_y[row] == y
		):
			return row
	return -1


func _events_of(world: World, kind: int) -> Array[Array]:
	var found: Array[Array] = []
	for at: int in range(0, world.events.size(), World.EVENT_STRIDE):
		if world.events[at] == kind:
			found.append(Array(world.events.slice(at, at + World.EVENT_STRIDE)))
	return found


## Steps until the world's tick + 1 reaches `stamp` (the step that runs at that stamp is next).
func _step_to(world: World, stamp: int) -> void:
	while world.tick + 1 < stamp:
		Sim.step(world, [])


func test_the_swap_comes_at_exactly_ready_tick() -> void:
	var world: World = D.world()
	var id: int = _set_up(world)
	var due: int = world.ready_tick[world.index_of(id)]
	_step_to(world, due - 1)
	Sim.step(world, [])  # The step at stamp due - 1: still setting up.
	assert_int(world.index_of(id)).is_greater_equal(0)
	assert_int(_hq_at(world, 1, D.SPOT.x, D.SPOT.y)).is_equal(-1)
	Sim.step(world, [])  # The step at stamp due: the swap.
	assert_int(world.index_of(id)).is_equal(-1)
	assert_int(_hq_at(world, 1, D.SPOT.x, D.SPOT.y)).is_greater_equal(0)


func test_the_vehicle_leaves_with_flag_6_and_no_loss_and_the_hq_spawns() -> void:
	var world: World = D.world()
	var id: int = _set_up(world)
	world.pos_x[world.index_of(id)] = D.SPOT.x * D.T + 600  # Off the HQ's centre, still inside.
	var lost: int = world.stat_lost_units[1]
	var built: int = world.stat_built[1]
	_step_to(world, world.ready_tick[world.index_of(id)])
	Sim.step(world, [])
	var died: Array[Array] = _events_of(world, World.Event.DIED)
	assert_int(died.size()).is_equal(1)
	assert_int(died[0][1]).is_equal(id)
	assert_int(died[0][Removal.DIED_FLAG_AT]).is_equal(Removal.FLAG_DEPLOYED)
	assert_int(world.stat_lost_units[1]).is_equal(lost)
	assert_int(world.stat_built[1]).is_equal(built)
	var hq: int = _hq_at(world, 1, D.SPOT.x, D.SPOT.y)
	assert_int(world.build_left[hq]).is_equal(0)
	assert_int(world.had_producer[1]).is_equal(1)
	var spawned: Array[Array] = _events_of(world, World.Event.SPAWNED)
	assert_bool(spawned.any(func(e: Array) -> bool: return e[1] == world.unit_id[hq])).is_true()
	assert_array(_events_of(world, World.Event.DEPLOYED)).is_equal(
		[
			[
				World.Event.DEPLOYED,
				id,
				world.unit_id[hq],
				D.SPOT.x * D.T + 3 * D.C,
				D.SPOT.y * D.T + 3 * D.C,
				1,
				0,
				0
			]
		]
	)


func test_the_hq_takes_the_vehicles_share_of_hit_points() -> void:
	# The tank has 300 hp, the HQ 2000: ceil(2000 * hp / 300), at least 1.
	for case: Array in [[300, 2000], [150, 1000], [100, 667], [1, 7]]:
		var world: World = D.world()
		var id: int = _set_up(world)
		var row: int = world.index_of(id)
		assert_int(world.type_max_hp[world.type_index[row]]).is_equal(300)
		world.hp[row] = case[0]
		world.tick = world.ready_tick[row] - 1  # The step whose stamp is `ready_tick`.
		Deploy.finish(world)
		world.remove_dead()
		var hq: int = _hq_at(world, 1, D.SPOT.x, D.SPOT.y)
		assert_int(world.hp[hq]).override_failure_message(str(case)).is_equal(case[1])


func test_the_tiles_stay_blocked_through_the_swap() -> void:
	var world: World = D.world()
	var id: int = _set_up(world)
	_step_to(world, world.ready_tick[world.index_of(id)])
	Sim.step(world, [])
	var zeros: Array[int] = []
	zeros.resize(27)
	zeros.fill(0)
	assert_array(D.costs(world, D.SPOT.x, D.SPOT.y)).is_equal(zeros)


func test_the_hq_makes_power_and_produces_structures_from_the_swap_tick() -> void:
	var world: World = D.world()
	var id: int = _set_up(world)
	_step_to(world, world.ready_tick[world.index_of(id)])
	Sim.step(world, [])
	var hq: int = _hq_at(world, 1, D.SPOT.x, D.SPOT.y)
	assert_int(world.power_made[1]).is_equal(world.type_power[_hq_type(world)])
	assert_int(Production.producer_row(world, 1, World.Tab.STRUCTURES)).is_equal(hq)


func test_a_vehicle_killed_in_the_swap_tick_does_not_deploy() -> void:
	var world: World = D.world()
	var id: int = _set_up(world)
	var costs_free: Array[int] = D.costs(D.world(), D.SPOT.x, D.SPOT.y)
	var row: int = world.index_of(id)
	world.hp[row] = 0  # As FIRE leaves it in the tick its set-up ends.
	world.tick = world.ready_tick[row] - 1
	Deploy.finish(world)
	world.remove_dead()
	assert_int(_hq_at(world, 1, D.SPOT.x, D.SPOT.y)).is_equal(-1)
	assert_array(_events_of(world, World.Event.DEPLOYED)).is_empty()
	assert_array(D.costs(world, D.SPOT.x, D.SPOT.y)).is_equal(costs_free)


func test_a_full_row_table_makes_the_vehicle_wait() -> void:
	var world: World = D.world()
	var id: int = _set_up(world)
	var row: int = world.index_of(id)
	var rows_max: int = world.max_rows
	var due: int = world.ready_tick[row]
	var cell: int = world.deploy_cell[row]
	world.max_rows = world.unit_id.size()  # No room for the HQ.
	world.tick = due - 1
	Deploy.finish(world)
	# It waits whole: still in set-up on its reserved footprint, nothing dropped.
	assert_int(world.hp[row]).is_greater(0)
	assert_int(world.build_left[row]).is_equal(0)
	assert_int(world.carry_mode[row]).is_equal(Deploy.DEPLOYING)
	assert_int(world.ready_tick[row]).is_equal(due)
	assert_int(world.deploy_cell[row]).is_equal(cell)
	assert_array(_events_of(world, World.Event.DEPLOYED)).is_empty()
	var zeros: Array[int] = []
	zeros.resize(27)
	zeros.fill(0)
	assert_array(D.costs(world, D.SPOT.x, D.SPOT.y)).is_equal(zeros)
	# With room again, the next step swaps.
	world.max_rows = rows_max
	world.events.clear()
	Sim.step(world, [])
	assert_int(world.index_of(id)).is_equal(-1)
	assert_int(_hq_at(world, 1, D.SPOT.x, D.SPOT.y)).is_greater_equal(0)
	assert_int(_events_of(world, World.Event.DEPLOYED).size()).is_equal(1)


func test_owned_max_refuses_one_more_queue_living_and_queued_counted() -> void:
	var world: World = D.world()
	var tank: int = D.type_of(world, "light_tank")
	var hq: int = world.index_of(Buildings.add(world, 1, _hq_type(world), 15, 15))
	world.index_of(Buildings.add(world, 1, D.type_of(world, "vehicle_factory"), 10, 15))
	assert_int(hq).is_greater_equal(0)
	world.credits[1] = 100000
	world.type_owned_max[tank] = 1
	# None owned: allowed.
	assert_bool(Deploy.queue_refused(world, 1, tank)).is_false()
	# One alive: refused; the enemy's does not count.
	var mine: int = D.unit(world, 1, "light_tank", 3, 3)
	D.unit(world, 2, "light_tank", 20, 20)
	assert_bool(Deploy.queue_refused(world, 1, tank)).is_true()
	assert_bool(Deploy.queue_refused(world, 2, tank)).is_true()
	world.hp[mine] = 0  # Dead but not yet removed (between FIRE and REMOVE): it does not count.
	assert_bool(Deploy.queue_refused(world, 1, tank)).is_false()
	world.remove_dead()
	assert_bool(Deploy.queue_refused(world, 1, tank)).is_false()
	# One queued: a second QUEUE is dropped.
	var queue: Command = Command.queue(1, tank)
	queue.tick = world.tick
	var before: int = world.dropped_commands
	Sim._apply(world, queue)
	assert_int(world.dropped_commands).is_equal(before)
	Sim._apply(world, queue)
	assert_int(world.dropped_commands).is_equal(before + 1)
	assert_int(world.queue_count[1 * World.TABS + World.Tab.VEHICLES]).is_equal(1)
	# No limit (0): never refused.
	world.type_owned_max[tank] = 0
	assert_bool(Deploy.queue_refused(world, 1, tank)).is_false()


func test_two_runs_of_a_deploy_give_one_hash_and_a_seat_swapped_pair_mirrors() -> void:
	var runs: Array[Array] = []
	for _run: int in 2:
		var world: World = D.world()
		var one: int = _set_up(world, 1, 2, 4)
		var two: int = _set_up(world, 2, D.SIZE - 5, 4)
		var hashes: Array = []
		_step_to(world, world.ready_tick[world.index_of(one)] + 1)
		for _tick: int in 3:
			Sim.step(world, [])
			hashes.append(world.state_hash())
		var first: int = _hq_at(world, 1, 2, 4)
		var second: int = _hq_at(world, 2, D.SIZE - 5, 4)
		assert_int(world.index_of(one)).is_equal(-1)
		assert_int(world.index_of(two)).is_equal(-1)
		assert_int(world.hp[first]).is_equal(world.hp[second])
		assert_int(world.pos_x[first] + world.pos_x[second]).is_equal(D.SIZE * D.T)
		runs.append(hashes)
	assert_array(runs[0]).is_equal(runs[1])
