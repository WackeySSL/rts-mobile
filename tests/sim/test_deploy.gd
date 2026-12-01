extends GdUnitTestSuite
## DEPLOY and the set-up (plan row P854, ADR 0063 sections 2 and 3): the command's validation and
## effect, the arrival on the spot (`Deploy.run`: NOT_THERE, `Placement.reason` with the deployer,
## the reservation through `Buildings.block`, the refusal and its event), the orders a vehicle in
## set-up skips, and a death in the set-up giving the tiles back. The swap at `ready_tick` is P855's
## (a row in set-up just waits here). Fixture: P853's 24 x 24 grass world, the light tank as the
## deployer and the Headquarters (3x3) as what it deploys to. No data changes, so no golden moves.

const D: GDScript = preload("res://tests/sim/support/deploy_worlds.gd")
const Worlds: GDScript = preload("res://tests/sim/support/building_worlds.gd")
const GridWorld: GDScript = preload("res://tests/sim/support/grid_world.gd")
const Samples: GDScript = preload("res://tests/sim/support/command_samples.gd")


func _step(world: World, commands: Array[Command] = []) -> void:
	Sim.step(world, commands)


## Applies one command and returns how many were dropped by it.
func _dropped_by(world: World, command: Command) -> int:
	var before: int = world.dropped_commands
	_step(world, [command] as Array[Command])
	return world.dropped_commands - before


# --- A. The command ---


func test_the_factory_builds_type_21_with_one_id_a_point_and_no_payload() -> void:
	var command: Command = Command.deploy(2, PackedInt32Array([7]), 4500, 6500)
	assert_int(command.type).is_equal(Command.Type.DEPLOY)
	assert_int(command.player_id).is_equal(2)
	assert_array(Array(command.unit_ids)).is_equal([7])
	assert_int(command.target_x).is_equal(4500)
	assert_int(command.target_y).is_equal(6500)
	assert_int(command.target_id).is_equal(0)
	assert_bool(command.payload.is_empty()).is_true()
	var ids: PackedInt32Array = PackedInt32Array([7])
	var copied: Command = Command.deploy(2, ids, 0, 0)
	ids[0] = 9
	assert_int(copied.unit_ids[0]).is_equal(7)  # The factory duplicates the array it is given.


func test_a_deploy_round_trips_through_the_replay_encoding() -> void:
	var command: Command = Command.deploy(1, PackedInt32Array([42]), 12500, 3500)
	command.tick = 77
	command.sequence = 5
	var data: PackedInt32Array = PackedInt32Array()
	command.encode(data)
	var back: Command = Command.new()
	assert_int(Command.decode(data, 0, back)).is_equal(data.size())
	assert_array(Samples.fields(back)).is_equal(Samples.fields(command))


func test_an_invalid_deploy_is_dropped_and_counted_and_writes_nothing() -> void:
	var cases: Dictionary = {}
	var world: World = D.world()
	var tank: int = D.unit(world, 1, "light_tank", 5, 5)
	var other: int = D.unit(world, 1, "light_tank", 8, 8)
	var foe: int = D.unit(world, 2, "light_tank", 12, 12)
	var rifle: int = D.unit(world, 1, "rifle_squad", 6, 9)
	var hq: int = world.index_of(Buildings.add(world, 1, D.type_of(world, "headquarters"), 15, 15))
	var id: int = world.unit_id[tank]
	cases["two ids"] = D.deploy(world, 1, [id, world.unit_id[other]], 4, 4)
	cases["no id"] = D.deploy(world, 1, [], 4, 4)
	cases["an enemy's row"] = D.deploy(world, 2, [id], 4, 4)
	cases["the enemy's tank by player 1"] = D.deploy(world, 1, [world.unit_id[foe]], 4, 4)
	cases["an unknown id"] = D.deploy(world, 1, [999], 4, 4)
	cases["a building"] = D.deploy(world, 1, [world.unit_id[hq]], 4, 4)
	cases["a type that does not deploy"] = D.deploy(world, 1, [world.unit_id[rifle]], 4, 4)
	cases["off the left edge"] = Command.deploy(1, PackedInt32Array([id]), -1, 4500)
	cases["off the top edge"] = Command.deploy(1, PackedInt32Array([id]), 4500, -1)
	cases["off the right edge"] = D.deploy(world, 1, [id], D.SIZE - 2, 4)
	cases["off the bottom edge"] = D.deploy(world, 1, [id], 4, D.SIZE - 2)
	var payload: Command = D.deploy(world, 1, [id], 4, 4)
	payload.payload = PackedInt32Array([1])
	cases["a payload"] = payload
	cases["player 0"] = D.deploy(world, 0, [id], 4, 4)
	cases["player 3"] = D.deploy(world, 3, [id], 4, 4)
	var wrong: Array[String] = []
	for name: String in cases:
		var command: Command = cases[name]
		command.tick = world.tick
		var before: int = world.dropped_commands
		var hash_before: Array = [
			world.carry_mode[tank], world.deploy_cell[tank], world.order[tank]
		]
		Sim._apply(world, command)
		var after: Array = [world.carry_mode[tank], world.deploy_cell[tank], world.order[tank]]
		if world.dropped_commands != before + 1 or after != hash_before:
			wrong.append(name)
	assert_array(wrong).is_empty()


func test_a_dead_a_site_a_leaving_or_a_setting_up_row_cannot_deploy() -> void:
	for state: String in ["dead", "site", "leaving", "setting up"]:
		var world: World = D.world()
		var tank: int = D.unit(world, 1, "light_tank", 5, 5)
		match state:
			"dead":
				world.hp[tank] = 0
			"site":
				world.build_left[tank] = 100
			"leaving":
				world.exit_left[tank] = 3
			"setting up":
				world.carry_mode[tank] = Deploy.DEPLOYING
				world.ready_tick[tank] = world.tick + 10
				world.deploy_cell[tank] = 77
		var before: int = world.dropped_commands
		Sim._apply(world, D.deploy(world, 1, [world.unit_id[tank]], 9, 9))
		assert_int(world.dropped_commands).override_failure_message(state).is_equal(before + 1)
		if state == "setting up":
			assert_int(world.deploy_cell[tank]).is_equal(77)


func test_a_defeated_player_or_an_ended_match_drops_a_deploy() -> void:
	var world: World = D.world()
	var tank: int = D.unit(world, 1, "light_tank", 5, 5)
	world.defeated_tick[1] = 5
	assert_int(_dropped_by(world, D.deploy(world, 1, [world.unit_id[tank]], 4, 4))).is_equal(1)
	world.defeated_tick[1] = 0
	world.match_end_tick = 5
	assert_int(_dropped_by(world, D.deploy(world, 1, [world.unit_id[tank]], 4, 4))).is_equal(1)


func test_an_accepted_deploy_drives_to_the_footprint_centre_in_mode_deploying() -> void:
	var world: World = D.world()
	var tank: int = D.unit(world, 1, "light_tank", 12, 12)
	var before: int = world.dropped_commands
	Sim._apply(world, D.deploy(world, 1, [world.unit_id[tank]], 4, 6))
	assert_int(world.dropped_commands).is_equal(before)
	assert_int(world.order[tank]).is_equal(World.Order.MOVE)
	assert_int(world.goal_x[tank]).is_equal(4 * D.T + 3 * D.C)
	assert_int(world.goal_y[tank]).is_equal(6 * D.T + 3 * D.C)
	assert_int(world.nav_mode[tank]).is_equal(World.NavMode.DIRECT)
	assert_int(world.carry_mode[tank]).is_equal(Deploy.DEPLOYING)
	assert_int(world.deploy_cell[tank]).is_equal(6 * D.SIZE + 4 + 1)
	assert_int(world.ready_tick[tank]).is_equal(0)


func test_a_deploy_over_a_unit_a_building_or_rock_is_accepted_at_command_time() -> void:
	var world: World = D.world([Vector2i(5, 5)])
	var tank: int = D.unit(world, 1, "light_tank", 12, 12)
	D.unit(world, 2, "light_tank", 10, 4)
	Buildings.add(world, 2, D.type_of(world, "headquarters"), 15, 3)
	for spot: Vector2i in [Vector2i(4, 4), Vector2i(9, 3), Vector2i(15, 3)]:
		var before: int = world.dropped_commands
		Sim._apply(world, D.deploy(world, 1, [world.unit_id[tank]], spot.x, spot.y))
		assert_int(world.dropped_commands).override_failure_message(str(spot)).is_equal(before)
		assert_int(world.deploy_cell[tank]).is_equal(spot.y * D.SIZE + spot.x + 1)


func test_a_second_deploy_while_driving_retargets() -> void:
	var world: World = D.world()
	var tank: int = D.unit(world, 1, "light_tank", 12, 12)
	Sim._apply(world, D.deploy(world, 1, [world.unit_id[tank]], 4, 4))
	Sim._apply(world, D.deploy(world, 1, [world.unit_id[tank]], 16, 4))
	assert_int(world.deploy_cell[tank]).is_equal(4 * D.SIZE + 16 + 1)
	assert_int(world.carry_mode[tank]).is_equal(Deploy.DEPLOYING)
	assert_int(world.goal_x[tank]).is_equal(16 * D.T + 3 * D.C)


func test_a_move_stop_attack_move_or_attack_before_the_set_up_cancels_the_deploy() -> void:
	var orders: Array[String] = ["move", "stop", "attack_move", "attack"]
	for kind: String in orders:
		var world: World = D.world()
		var tank: int = D.unit(world, 1, "light_tank", 12, 12)
		var foe: int = D.unit(world, 2, "light_tank", 14, 12)
		var ids: PackedInt32Array = PackedInt32Array([world.unit_id[tank]])
		Sim._apply(world, D.deploy(world, 1, [world.unit_id[tank]], 4, 4))
		var command: Command
		match kind:
			"move":
				command = Command.move(1, ids, 9000, 9000)
			"stop":
				command = Command.stop(1, ids)
			"attack_move":
				command = Command.attack_move(1, ids, 9000, 9000)
			"attack":
				command = Command.attack(1, ids, world.unit_id[foe])
		command.tick = world.tick
		var before: int = world.dropped_commands
		Sim._apply(world, command)
		assert_int(world.dropped_commands).override_failure_message(kind).is_equal(before)
		assert_int(world.carry_mode[tank]).override_failure_message(kind).is_equal(0)
		assert_int(world.deploy_cell[tank]).override_failure_message(kind).is_equal(0)


# --- B. The arrival ---


func test_a_driving_row_is_not_judged() -> void:
	var world: World = D.world()
	var tank: int = D.arrived(world)
	world.order[tank] = World.Order.MOVE
	var version: int = world.map_version
	Deploy.run(world)
	assert_int(world.ready_tick[tank]).is_equal(0)
	assert_int(world.carry_mode[tank]).is_equal(Deploy.DEPLOYING)
	assert_int(world.map_version).is_equal(version)
	assert_array(D.refusals(world)).is_empty()


func test_an_arrival_on_a_free_spot_starts_the_set_up_and_reserves_the_footprint() -> void:
	var world: World = D.world()
	var tank: int = D.arrived(world)
	var version: int = world.map_version
	var cell: int = world.deploy_cell[tank]
	Deploy.run(world)
	assert_int(world.ready_tick[tank]).is_equal(world.tick + 1 + D.SETUP)
	assert_int(world.carry_mode[tank]).is_equal(Deploy.DEPLOYING)
	assert_int(world.deploy_cell[tank]).is_equal(cell)
	assert_int(world.map_version).is_equal(version + 1)
	var zeros: Array[int] = []
	zeros.resize(27)
	zeros.fill(0)
	assert_array(D.costs(world, D.SPOT.x, D.SPOT.y)).is_equal(zeros)
	assert_array(D.refusals(world)).is_empty()


func test_the_reservation_clears_mines_and_repicks_attack_goals_once() -> void:
	var world: World = D.world()
	var hq: int = world.index_of(Buildings.add(world, 2, D.type_of(world, "headquarters"), 4, 8))
	var attacker: int = D.unit(world, 1, "light_tank", 2, 12)
	world.order[attacker] = World.Order.ATTACK
	world.order_target[attacker] = world.unit_id[hq]
	world.goal_x[attacker] = 5 * D.T + D.C  # A ring tile above the target, inside the deploy spot.
	world.goal_y[attacker] = 6 * D.T + D.C
	var tank: int = D.arrived(world)
	Deploy.run(world)
	assert_int(world.ready_tick[tank]).is_greater(0)
	var goal: Vector2i = Vector2i(world.goal_x[attacker] / D.T, world.goal_y[attacker] / D.T)
	var inside: bool = goal.x >= 4 and goal.x < 7 and goal.y >= 4 and goal.y < 7
	assert_bool(inside).override_failure_message(str(goal)).is_false()
	var version: int = world.map_version
	var goal_after: Vector2i = Vector2i(world.goal_x[attacker], world.goal_y[attacker])
	for _tick: int in 3:
		Deploy.run(world)  # Set up: nothing is judged or blocked again.
	assert_int(world.map_version).is_equal(version)
	assert_object(Vector2i(world.goal_x[attacker], world.goal_y[attacker])).is_equal(goal_after)


func test_the_reservation_clears_the_mines_on_the_footprint_only() -> void:
	var world: World = D.world()
	_put_mine(world, 2, 6, 5)  # Inside the 3x3 at (4, 4).
	_put_mine(world, 2, 7, 5)  # One tile past its right edge.
	var tank: int = D.arrived(world)
	Deploy.run(world)
	assert_int(world.ready_tick[tank]).is_greater(0)
	assert_int(world.mine_count).is_equal(1)
	assert_int(world.mine_cell[0]).is_equal(5 * D.SIZE + 7)
	assert_int(world.mine_at[5 * D.SIZE + 6]).is_equal(0)
	assert_int(world.mine_at[5 * D.SIZE + 7]).is_equal(1)


## A mine of `owner` put straight into the table on tile (col, line), armed (a hand-built state, as
## `support/mine_suite.gd` does).
func _put_mine(world: World, owner: int, col: int, line: int) -> void:
	for column_name: StringName in World.MINE_ARRAYS:
		var column: PackedInt32Array = world.get(column_name)
		column.resize(maxi(column.size(), world.mine_count + 1))
	if world.mine_at.size() < world.map_cols * world.map_rows:
		world.mine_at.resize(world.map_cols * world.map_rows)
	var at: int = world.mine_count
	world.mine_id[at] = world.next_mine_id
	world.mine_owner[at] = owner
	world.mine_cell[at] = line * world.map_cols + col
	world.mine_armed_tick[at] = 1
	world.mine_at[line * world.map_cols + col] = at + 1
	world.next_mine_id += 1
	world.mine_count += 1


func test_a_building_still_blocks_its_footprint_as_before() -> void:
	var world: World = D.world()
	var version: int = world.map_version
	Buildings.add(world, 1, D.type_of(world, "headquarters"), 10, 10)
	assert_int(world.map_version).is_equal(version + 1)
	var zeros: Array[int] = []
	zeros.resize(27)
	zeros.fill(0)
	assert_array(D.costs(world, 10, 10)).is_equal(zeros)
	assert_int(world.had_producer[1]).is_equal(1)


func test_a_vehicle_that_stopped_outside_its_footprint_is_refused_not_there() -> void:
	var world: World = D.world()
	var tank: int = D.arrived(world)
	world.pos_x[tank] = 7 * D.T  # One milli-tile past the footprint's right edge (it ends at 7000).
	var version: int = world.map_version
	Deploy.run(world)
	assert_array(D.refusals(world)).is_equal(
		[[World.Event.DEPLOY_REFUSED, world.unit_id[tank], Deploy.NOT_THERE, 4, 4, 1, 0, 0]]
	)
	assert_int(world.map_version).is_equal(version)
	world.events.clear()
	world.pos_x[tank] = 20 * D.T  # Out of the way: its disc no longer touches the spot.
	var edge: int = D.arrived(world)
	world.pos_x[edge] = 7 * D.T - 1  # The last milli-tile inside.
	Deploy.run(world)
	assert_array(D.refusals(world)).is_empty()


func test_each_refusal_of_the_spot_gives_its_reason() -> void:
	var cases: Array[Array] = [
		["rock", Placement.Reason.GROUND],
		["building", Placement.Reason.GROUND],
		["own unit", Placement.Reason.OCCUPIED],
		["enemy unit", Placement.Reason.OCCUPIED],
		["cap", Placement.Reason.CAP],
	]
	for case: Array in cases:
		var world: World = D.world([Vector2i(6, 6)] if case[0] == "rock" else [])
		match case[0]:
			"building":
				Buildings.add(world, 2, D.type_of(world, "power_plant"), 5, 5)
			"own unit":
				D.unit(world, 1, "rifle_squad", 4, 6)
			"enemy unit":
				D.unit(world, 2, "rifle_squad", 6, 4)
			"cap":
				world.building_cap = 0
		var tank: int = D.arrived(world)
		var version: int = world.map_version
		var costs: Array[int] = D.costs(world, D.SPOT.x, D.SPOT.y)
		Deploy.run(world)
		var name: String = case[0]
		assert_array(D.refusals(world)).override_failure_message(name).is_equal(
			[[World.Event.DEPLOY_REFUSED, world.unit_id[tank], case[1], 4, 4, 1, 0, 0]]
		)
		assert_int(world.carry_mode[tank]).override_failure_message(name).is_equal(0)
		assert_int(world.deploy_cell[tank]).override_failure_message(name).is_equal(0)
		assert_int(world.ready_tick[tank]).override_failure_message(name).is_equal(0)
		assert_int(world.map_version).override_failure_message(name).is_equal(version)
		assert_array(D.costs(world, D.SPOT.x, D.SPOT.y)).override_failure_message(name).is_equal(
			costs
		)


func test_a_spot_far_from_every_building_with_the_vehicle_on_it_is_accepted() -> void:
	var world: World = D.world()
	Buildings.add(world, 1, D.type_of(world, "headquarters"), 19, 19)  # Far out of reach.
	var tank: int = D.arrived(world)
	Deploy.run(world)
	assert_array(D.refusals(world)).is_empty()
	assert_int(world.ready_tick[tank]).is_greater(0)


func test_a_refused_vehicle_can_be_sent_again_and_deploys() -> void:
	var world: World = D.world()
	var tank: int = D.arrived(world)
	world.building_cap = 0
	Deploy.run(world)
	assert_int(world.carry_mode[tank]).is_equal(0)
	world.building_cap = 40
	Sim._apply(world, D.deploy(world, 1, [world.unit_id[tank]], 4, 4))
	world.order[tank] = World.Order.IDLE  # It already stands there.
	Deploy.run(world)
	assert_int(world.ready_tick[tank]).is_greater(0)


func test_two_vehicles_on_one_spot_in_one_tick_the_lower_row_wins() -> void:
	# Footprints (4..6, 4..6) and (6..8, 4..6) share column 6; each vehicle stands in its own
	# footprint with its disc clear of the other's, so only the reservation decides.
	var world: World = D.world()
	var first: int = D.arrived(world)
	var second: int = D.arrived(world, 6, 4)
	world.pos_x[first] = 4 * D.T + D.C
	world.pos_x[second] = 8 * D.T + D.C
	Deploy.run(world)
	assert_int(world.ready_tick[first]).is_greater(0)
	assert_int(world.ready_tick[second]).is_equal(0)
	var refused: Array[Array] = D.refusals(world)
	assert_int(refused.size()).is_equal(1)
	assert_int(refused[0][1]).is_equal(world.unit_id[second])
	assert_int(refused[0][2]).is_equal(Placement.Reason.GROUND)


func test_a_whole_deploy_runs_through_the_sim_and_two_runs_agree() -> void:
	var hashes: Array[Array] = []
	for _run: int in 2:
		var world: World = D.world()
		var tank: int = D.unit(world, 1, "light_tank", 14, 14)
		var id: int = world.unit_id[tank]
		var run_hashes: Array = []
		_step(world, [D.deploy(world, 1, [id], 4, 4)] as Array[Command])
		var started: int = -1
		for tick: int in 300:
			_step(world)
			run_hashes.append(world.state_hash())
			var row: int = world.index_of(id)
			if world.ready_tick[row] > 0:
				started = world.tick
				break  # The set-up has begun; the swap is `test_deploy_swap.gd`'s (P855).
		assert_int(started).is_greater(0)
		var row_now: int = world.index_of(id)
		assert_int(world.carry_mode[row_now]).is_equal(Deploy.DEPLOYING)
		assert_int(world.pos_x[row_now] / D.T).is_between(4, 6)
		assert_int(world.pos_y[row_now] / D.T).is_between(4, 6)
		hashes.append(run_hashes)
	assert_array(hashes[0]).is_equal(hashes[1])
