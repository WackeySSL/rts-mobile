extends GdUnitTestSuite
## A living HQ vehicle keeps its side in the match (plan row P856, ADR 0063 section 7):
## `Outcome.run` defeats a player who had a producer only once it owns no complete producer and
## no living row of a type that deploys. The fixture marks the frozen light tank as a deployer
## (`type_deploys_to` = the Headquarters), as tests/sim/test_deploy_state.gd does; nothing else
## about the tank changes. Each player starts with a Headquarters (so `had_producer` is 1); player
## 1's dies in the first step, leaving it one tank.

const Rig: GDScript = preload("res://tests/sim/support/production_worlds.gd")
const Worlds: GDScript = preload("res://tests/sim/support/building_worlds.gd")


## 24 x 12 open tiles: a Headquarters per player, player 1's at (2, 2) with 0 hp (REMOVE takes it in
## the first step), player 2's at (18, 6); a light tank of player 1 at (2.5, 10.5) and one of player
## 2 at (22.5, 1.5), out of range of each other and of any building. With `deployer` the light tank
## type deploys into the Headquarters.
func _world(deployer: bool) -> World:
	var world: World = Worlds.open(24, 12)
	var hq: int = Worlds.type_of(world, "headquarters")
	var tank: int = Worlds.type_of(world, "light_tank")
	if deployer:
		world.type_deploys_to[tank] = hq
	var own_hq: int = world.add_building(1, hq, 2, 2)
	world.add_building(2, hq, 18, 6)
	world.hp[world.index_of(own_hq)] = 0
	world.add_unit(1, tank, 2500, 10500)
	world.add_unit(2, tank, 22500, 1500)
	return world


## [defeated_tick of player 1, of player 2, match_end_tick, winner].
func _state(world: World) -> Array[int]:
	return [world.defeated_tick[1], world.defeated_tick[2], world.match_end_tick, world.winner]


## The row of `player`'s light tank.
func _tank(world: World, player: int) -> int:
	return Rig.rows_of(world, player, "light_tank")[0]


func test_a_player_with_only_an_hq_vehicle_stays_in_and_is_out_when_it_dies() -> void:
	var world: World = _world(true)
	Rig.run(world, 3)
	assert_int(world.had_producer[1]).is_equal(1)
	assert_array(Rig.rows_of(world, 1, "headquarters")).is_empty()
	assert_array(_state(world)).is_equal([0, 0, 0, 0])
	world.hp[_tank(world, 1)] = 0
	var stamp: int = world.tick + 1
	Rig.step(world)
	assert_array(_state(world)).is_equal([stamp, 0, stamp, 2])


func test_without_the_hq_vehicle_the_same_side_falls_in_the_first_step() -> void:
	var world: World = _world(false)
	Rig.step(world)
	assert_array(_state(world)).is_equal([1, 0, 1, 2])


func test_the_enemys_hq_vehicle_does_not_keep_a_player_in() -> void:
	var world: World = _world(true)
	world.hp[_tank(world, 1)] = 0
	Rig.step(world)
	assert_array(_state(world)).is_equal([1, 0, 1, 2])


## A row with a removal mark is no vehicle any more (it deployed, boarded, was sold, extracted or
## claimed), whatever its hp; any other mark of 0 or above, setting up included, counts.
func test_a_marked_row_does_not_count_and_a_setting_up_one_does() -> void:
	for mark: int in [
		Production.CANCELLED, Production.SOLD, Carry.BOARDED, -4, -5, Deploy.DEPLOYED
	]:
		var world: World = _world(true)
		Rig.step(world)
		world.build_left[_tank(world, 1)] = mark
		Outcome.run(world)
		assert_int(world.defeated_tick[1]).override_failure_message("mark %d" % mark).is_equal(
			world.tick + 1
		)
	var setting_up: World = _world(true)
	Rig.step(setting_up)
	setting_up.carry_mode[_tank(setting_up, 1)] = Deploy.DEPLOYING
	Outcome.run(setting_up)
	assert_array(_state(setting_up)).is_equal([0, 0, 0, 0])


## Outcome.run on its own: a dead row that REMOVE has not taken yet keeps nobody in, and a type
## that deploys into type index 0 is a deployer too (only -1 means none).
func test_a_dead_row_does_not_count_and_a_target_of_index_0_does() -> void:
	var dead: World = _world(true)
	Rig.step(dead)
	dead.hp[_tank(dead, 1)] = 0
	Outcome.run(dead)
	assert_int(dead.defeated_tick[1]).is_equal(dead.tick + 1)
	var first: World = _world(true)
	first.type_deploys_to[Worlds.type_of(first, "light_tank")] = 0
	Rig.step(first)
	assert_array(_state(first)).is_equal([0, 0, 0, 0])


## A vehicle in a queue is no vehicle: the queue is not scanned, only the rows are.
func test_a_queued_hq_vehicle_does_not_keep_a_player_in() -> void:
	var world: World = _world(true)
	world.hp[_tank(world, 1)] = 0
	var queue: int = Rig.queue_of(1, World.Tab.VEHICLES)
	world.queue_type[queue * world.queue_slots] = Worlds.type_of(world, "light_tank")
	world.queue_count[queue] = 1
	Rig.step(world)
	assert_int(world.defeated_tick[1]).is_equal(1)


## Both sides down to their HQ vehicles, which die on the same tick: a draw, as before.
func test_two_hq_vehicles_dying_on_the_same_tick_draw() -> void:
	var world: World = _world(true)
	world.hp[Rig.rows_of(world, 2, "headquarters")[0]] = 0
	Rig.run(world, 2)
	assert_array(_state(world)).is_equal([0, 0, 0, 0])
	world.hp[_tank(world, 1)] = 0
	world.hp[_tank(world, 2)] = 0
	var stamp: int = world.tick + 1
	Rig.step(world)
	assert_array(_state(world)).is_equal([stamp, stamp, stamp, 0])


## The same steps give the same state, hash for hash.
func test_two_runs_are_identical() -> void:
	var hashes: Array[int] = []
	for _run: int in 2:
		var world: World = _world(true)
		Rig.run(world, 4)
		world.hp[_tank(world, 1)] = 0
		Rig.run(world, 2)
		hashes.append(world.state_hash())
	assert_int(hashes[0]).is_equal(hashes[1])
