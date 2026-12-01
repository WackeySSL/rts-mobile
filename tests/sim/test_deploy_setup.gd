extends GdUnitTestSuite
## The set-up of a deploy (plan row P854, ADR 0063 section 3): orders naming a vehicle in set-up
## skip it, it stays on its spot, it can be hit, and a death in the set-up gives the reserved tiles
## back exactly (a DEPLOYED mark keeps them for the Headquarters). The swap at `ready_tick` is
## `test_deploy_swap.gd` (P855).
## Fixture: `support/deploy_worlds.gd`.

const D: GDScript = preload("res://tests/sim/support/deploy_worlds.gd")
const Worlds: GDScript = preload("res://tests/sim/support/building_worlds.gd")
const GridWorld: GDScript = preload("res://tests/sim/support/grid_world.gd")


func _step(world: World, commands: Array[Command] = []) -> void:
	Sim.step(world, commands)


## Applies one command and returns how many were dropped by it.
func _dropped_by(world: World, command: Command) -> int:
	var before: int = world.dropped_commands
	_step(world, [command] as Array[Command])
	return world.dropped_commands - before


# --- D.C. The set-up ---


func test_orders_naming_a_vehicle_in_set_up_skip_it() -> void:
	var world: World = D.world()
	var tank: int = D.arrived(world)
	Deploy.run(world)
	var due: int = world.ready_tick[tank]
	var mate: int = D.unit(world, 1, "light_tank", 12, 12)
	var foe: int = D.unit(world, 2, "light_tank", 14, 12)
	var alone: PackedInt32Array = PackedInt32Array([world.unit_id[tank]])
	var mixed: PackedInt32Array = PackedInt32Array([world.unit_id[tank], world.unit_id[mate]])
	var lone: Array[Command] = [
		Command.move(1, alone, 9000, 9000),
		Command.stop(1, alone),
		Command.attack_move(1, alone, 9000, 9000),
		Command.attack(1, alone, world.unit_id[foe]),
		Command.stance(1, alone, true),
		Command.lay_mine(1, alone, 9000, 9000),
		Command.board(1, alone, world.unit_id[mate]),
		Command.deploy(1, alone, 15500, 15500),
	]
	for command: Command in lone:
		command.tick = world.tick
		var before: int = world.dropped_commands
		Sim._apply(world, command)
		var name: String = str(command.type)
		assert_int(world.dropped_commands).override_failure_message(name).is_equal(before + 1)
	var move: Command = Command.move(1, mixed, 9000, 9000)
	move.tick = world.tick
	Sim._apply(world, move)
	assert_int(world.order[mate]).is_equal(World.Order.MOVE)
	assert_int(world.order[tank]).is_equal(World.Order.IDLE)
	assert_int(world.carry_mode[tank]).is_equal(Deploy.DEPLOYING)
	assert_int(world.ready_tick[tank]).is_equal(due)
	assert_int(world.deploy_cell[tank]).is_equal(D.SPOT.y * D.SIZE + D.SPOT.x + 1)


## A ground REPAIR builds its own id list (`Repair.apply_ground`): it skips a vehicle in set-up as
## `Sim._own_rows` does, so a select-all and a tap on a repair bay leaves the set-up alone.
func test_a_ground_repair_skips_a_vehicle_in_set_up() -> void:
	var world: World = D.world()
	var tank: int = D.arrived(world)
	Deploy.run(world)
	var due: int = world.ready_tick[tank]
	var bay_type: int = D.type_of(world, "power_plant")
	world.type_repair_classes[bay_type] = 6  # Tracked and wheeled, as the Weld Shed.
	var bay: int = Buildings.add(world, 1, bay_type, 12, 4)
	var mate: int = D.unit(world, 1, "light_tank", 12, 12)
	var alone: Command = Command.repair(1, PackedInt32Array([world.unit_id[tank]]), bay)
	alone.tick = world.tick
	var before: int = world.dropped_commands
	Sim._apply(world, alone)
	assert_int(world.dropped_commands).is_equal(before + 1)
	var ids: PackedInt32Array = PackedInt32Array([world.unit_id[tank], world.unit_id[mate]])
	var mixed: Command = Command.repair(1, ids, bay)
	mixed.tick = world.tick
	Sim._apply(world, mixed)
	assert_int(world.dropped_commands).is_equal(before + 1)
	assert_int(world.order[mate]).is_equal(World.Order.MOVE)
	assert_int(world.order[tank]).is_equal(World.Order.IDLE)
	assert_int(world.carry_mode[tank]).is_equal(Deploy.DEPLOYING)
	assert_int(world.deploy_cell[tank]).is_equal(D.SPOT.y * D.SIZE + D.SPOT.x + 1)
	assert_int(world.ready_tick[tank]).is_equal(due)


func test_a_vehicle_in_set_up_stays_on_its_spot_while_a_friend_pushes_into_it() -> void:
	var world: World = D.world()
	var tank: int = D.unit(world, 1, "light_tank", 5, 5)
	var id: int = world.unit_id[tank]
	_step(world, [D.deploy(world, 1, [id], 4, 4)] as Array[Command])
	for _tick: int in 20:
		_step(world)
	var row: int = world.index_of(id)
	assert_int(world.ready_tick[row]).is_greater(0)
	var at: Vector2i = Vector2i(world.pos_x[row], world.pos_y[row])
	var mate: int = D.unit(world, 1, "light_tank", 9, 5)
	var push: Command = Command.move(1, PackedInt32Array([world.unit_id[mate]]), at.x, at.y)
	push.tick = world.tick
	_step(world, [push] as Array[Command])
	for _tick: int in D.SETUP - 21:
		_step(world)
		row = world.index_of(id)
		var now: Vector2i = Vector2i(world.pos_x[row], world.pos_y[row])
		assert_object(now).override_failure_message("tick %d" % world.tick).is_equal(at)


func test_a_vehicle_in_set_up_can_be_hit_and_killed() -> void:
	var world: World = D.world()
	var tank: int = D.arrived(world)
	Deploy.run(world)
	var id: int = world.unit_id[tank]
	D.unit(world, 2, "light_tank", 4, 8)
	var hp: int = world.hp[tank]
	for _tick: int in 60:
		_step(world)
	var row: int = world.index_of(id)
	assert_bool(row < 0 or world.hp[row] < hp).is_true()


func test_a_death_in_set_up_gives_the_tiles_back_exactly() -> void:
	# A rock tile at the spot's edge-neighbour and a scrub tile inside: the costs come back per class.
	var rows: PackedStringArray = GridWorld.grass(D.SIZE, D.SIZE)
	rows[5] = rows[5].left(5) + "2" + rows[5].substr(6)  # A dearer tile inside the footprint.
	var world: World = Worlds.world(rows, D.ROSTER, true)
	var tank_type: int = D.type_of(world, "light_tank")
	world.type_deploys_to[tank_type] = D.type_of(world, "headquarters")
	world.type_deploy_ticks[tank_type] = D.SETUP
	world.building_cap = 40
	var before: Array[int] = D.costs(world, D.SPOT.x, D.SPOT.y)
	var tank: int = D.arrived(world)
	Deploy.run(world)
	assert_int(world.ready_tick[tank]).is_greater(0)
	var version: int = world.map_version
	world.hp[tank] = 0
	world.events.clear()
	world.remove_dead()
	assert_array(D.costs(world, D.SPOT.x, D.SPOT.y)).is_equal(before)
	assert_int(world.map_version).is_equal(version + 1)
	var flags: Array[int] = []
	for at: int in range(0, world.events.size(), World.EVENT_STRIDE):
		if world.events[at] == World.Event.DIED:
			flags.append(world.events[at + Removal.DIED_FLAG_AT])
		assert_int(world.events[at]).is_not_equal(World.Event.DEPLOYED)
	assert_array(flags).is_equal([0])  # A plain death: a loss, not the DEPLOYED flag.


func test_a_death_while_driving_leaves_the_map_alone() -> void:
	var world: World = D.world()
	var tank: int = D.unit(world, 1, "light_tank", 12, 12)
	Sim._apply(world, D.deploy(world, 1, [world.unit_id[tank]], 4, 4))
	var costs: Array[int] = D.costs(world, D.SPOT.x, D.SPOT.y)
	var version: int = world.map_version
	world.hp[tank] = 0
	world.remove_dead()
	assert_int(world.map_version).is_equal(version)
	assert_array(D.costs(world, D.SPOT.x, D.SPOT.y)).is_equal(costs)


func test_a_deployed_mark_keeps_the_tiles_blocked_for_the_headquarters() -> void:
	var world: World = D.world()
	var tank: int = D.arrived(world)
	Deploy.run(world)
	world.hp[tank] = 0
	world.build_left[tank] = Deploy.DEPLOYED  # P855's swap: the HQ takes the tiles over.
	var version: int = world.map_version
	world.remove_dead()
	assert_int(world.map_version).is_equal(version)
	var zeros: Array[int] = []
	zeros.resize(27)
	zeros.fill(0)
	assert_array(D.costs(world, D.SPOT.x, D.SPOT.y)).is_equal(zeros)
