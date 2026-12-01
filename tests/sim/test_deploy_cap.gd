extends GdUnitTestSuite
## CAP counts a vehicle in set-up (plan row P855b, review of #924, ADR 0063 sections 3 and 5): an
## own row with `deploy_cell` and `ready_tick` above 0 counts as a building for `building_cap` in
## `Placement._reach_and_cap`, as its Headquarters will, so the swap never takes a player past the
## cap; it gives no build reach. The sim's input (`PlacementInput.of_world`), the view's
## (`MatchSnapshot.placement_input`) and the known input (`PlayerView.deploy_placement`) agree. An
## enemy's set-up never counts. Fixture: `support/deploy_worlds.gd`.

const D: GDScript = preload("res://tests/sim/support/deploy_worlds.gd")
const CAP: int = Placement.Reason.CAP
const OK: int = Placement.Reason.OK
const TOO_FAR: int = Placement.Reason.TOO_FAR


## A world with cap 2 and one own Headquarters at (15, 15).
func _capped() -> World:
	var world: World = D.world()
	world.building_cap = 2
	Buildings.add(world, 1, D.type_of(world, "headquarters"), 15, 15)
	return world


## The Reason of a Power Plant for `player` at (col, line) by the sim's input.
func _place(world: World, player: int, col: int, line: int) -> int:
	return Placement.reason(
		PlacementInput.of_world(world), player, D.type_of(world, "power_plant"), col, line
	)


func _buildings(world: World, player: int) -> int:
	var count: int = 0
	for row: int in world.unit_id.size():
		var wide: int = Placement._entry(world.type_foot_w, world.type_index[row])
		count += int(world.owner[row] == player and wide > 0 and world.hp[row] > 0)
	return count


func test_a_place_during_the_set_up_is_cap_and_the_swap_keeps_the_cap() -> void:
	var world: World = _capped()
	assert_int(_place(world, 1, 12, 15)).is_equal(OK)  # One building, cap 2.
	var tank: int = D.arrived(world)
	var id: int = world.unit_id[tank]
	Deploy.run(world)
	assert_int(world.ready_tick[tank]).is_greater(0)  # The arrival counted 1 of 2.
	assert_int(_place(world, 1, 12, 15)).is_equal(CAP)  # The set-up holds the second place.
	for _tick: int in D.SETUP + 2:  # Bounded: a swap that never comes fails, not hangs.
		if world.index_of(id) < 0:
			break
		Sim.step(world, [])
	assert_int(world.index_of(id)).is_equal(-1)
	assert_int(_buildings(world, 1)).is_equal(2)
	assert_int(_place(world, 1, 12, 15)).is_equal(CAP)


func test_the_snapshot_and_the_known_input_count_the_set_up_too() -> void:
	var world: World = _capped()
	var tank: int = D.arrived(world)
	Deploy.run(world)
	var snap: MatchSnapshot = MatchSnapshot.new()
	snap.capture(world, null)
	var plant: int = D.type_of(world, "power_plant")
	assert_int(Placement.reason(snap.placement_input(), 1, plant, 12, 15)).is_equal(CAP)
	var copy: PlacementInput = PlacementInput.copy_of_world(world)
	assert_int(Placement.reason(copy, 1, plant, 12, 15)).is_equal(CAP)
	# A second own deployer judged by what player 1 knows: CAP as well.
	var second: int = D.unit(world, 1, "light_tank", 12, 12)
	var view: PlayerView = PlayerView.of(world, 1)
	assert_int(view.deploy_placement(view.row_of(world.unit_id[second]), 10, 10)).is_equal(CAP)
	assert_int(world.ready_tick[tank]).is_greater(0)


## Only a row with both set counts: a deployer still driving (`ready_tick` 0) does not, nor does
## a row whose `ready_tick` means something else (a minelayer laying, a strike charge: no cell).
func test_a_driving_deployer_or_another_ready_tick_does_not_count() -> void:
	var world: World = _capped()
	var driving: int = D.unit(world, 1, "light_tank", 8, 8)
	world.carry_mode[driving] = Deploy.DEPLOYING
	world.deploy_cell[driving] = 4 * D.SIZE + 4 + 1
	var laying: int = D.unit(world, 1, "rifle_squad", 9, 9)
	world.ready_tick[laying] = world.tick + 20
	assert_int(_place(world, 1, 12, 15)).is_equal(OK)


func test_an_enemys_set_up_does_not_count() -> void:
	var world: World = _capped()
	var tank: int = D.arrived(world)
	world.owner[tank] = 2
	Deploy.run(world)
	assert_int(world.ready_tick[tank]).is_greater(0)
	assert_int(_place(world, 1, 12, 15)).is_equal(OK)


func test_a_vehicle_in_set_up_gives_no_build_reach() -> void:
	var world: World = D.world()
	Buildings.add(world, 1, D.type_of(world, "headquarters"), 19, 19)  # Far from the spot.
	var tank: int = D.arrived(world)
	Deploy.run(world)
	assert_int(world.ready_tick[tank]).is_greater(0)
	assert_int(_place(world, 1, 4, 8)).is_equal(TOO_FAR)  # Right below the reserved 3x3.


func test_at_cap_less_one_the_arrival_is_ok_and_a_second_vehicle_is_refused_cap() -> void:
	var world: World = _capped()
	var first: int = D.arrived(world)
	var second: int = D.arrived(world, 10, 4)
	world.ready_tick[first] = 0
	Deploy.run(world)  # Rows ascending: the first starts its set-up, then the second sees it.
	assert_int(world.ready_tick[first]).is_greater(0)
	assert_int(world.ready_tick[second]).is_equal(0)
	var refused: Array[Array] = D.refusals(world)
	assert_int(refused.size()).is_equal(1)
	assert_int(refused[0][1]).is_equal(world.unit_id[second])
	assert_int(refused[0][2]).is_equal(CAP)
