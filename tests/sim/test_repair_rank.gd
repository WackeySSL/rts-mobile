extends GdUnitTestSuite
## Repair turns per owner (plan row 144): a repairer acts on ticks with `tick % period == rank %
## period`, its rank counted among its own owner's repairers (`repair_rank`, rebuilt with
## `repair_rows`), not its index in the global list. So two seats with mirrored repairers act on
## the same ticks, and one seat's extra repair rows never move the other seat's turns. The rig is
## `test_repair_run.gd`'s: a shed (2 x 2, 30 hp per 15 ticks, reach 2700, 2 slots, 25 percent) and
## a tank (100 hp, costs 100), with an HQ per player.

const Worlds: GDScript = preload("res://tests/sim/support/air_worlds.gd")
const Rig: GDScript = preload("res://tests/sim/support/targeting_rig.gd")
const SHED_1: Vector2i = Vector2i(2, 2)  # Footprint centre (3000, 3000).
const SHED_2: Vector2i = Vector2i(20, 2)  # Footprint centre (21000, 3000).


## Player 1's shed comes first in the rows, player 2's after both HQs: both have rank 0, so both
## repair on tick 0. Before row 144 player 2's shed had global index 1 and waited for tick 1.
func test_mirrored_sheds_of_two_seats_repair_on_the_same_tick() -> void:
	var world: World = _world()
	var one: int = _shed(world, 1, SHED_1)
	var two: int = _shed(world, 2, SHED_2)
	var tank_1: int = _tank(world, 1, Vector2i(4000, 5000))
	var tank_2: int = _tank(world, 2, Vector2i(22000, 5000))
	_step(world)  # Tick 0.
	assert_int(world.hp[world.index_of(tank_1)]).is_equal(80)
	assert_int(world.hp[world.index_of(tank_2)]).is_equal(80)
	assert_array(world.repair_rows).is_equal([world.index_of(one), world.index_of(two)])
	assert_array(world.repair_rank).is_equal([0, 0])


## Extra repairers of player 1, placed before player 2's shed in the rows, take ranks 1 and 2 of
## player 1 and leave player 2's shed at rank 0: it still repairs on tick 0.
func test_one_seats_extra_repairers_do_not_move_the_other_seats_turn() -> void:
	var world: World = _world()
	_shed(world, 1, SHED_1)
	_shed(world, 1, Vector2i(2, 8))
	_shed(world, 1, Vector2i(2, 12))
	_shed(world, 2, SHED_2)
	var tank_2: int = _tank(world, 2, Vector2i(22000, 5000))
	_step(world)  # Tick 0.
	assert_int(world.hp[world.index_of(tank_2)]).is_equal(80)
	assert_array(world.repair_rank).is_equal([0, 1, 2, 0])


## Within one owner the ranks still spread the turns: a second shed of player 1 acts on tick 1.
func test_an_owners_second_repairer_acts_on_the_next_tick() -> void:
	var world: World = _world()
	_shed(world, 1, SHED_1)
	_shed(world, 1, Vector2i(2, 6))  # Centre (3000, 7000).
	var tank: int = _tank(world, 1, Vector2i(4000, 5000))  # In reach of both.
	_step(world)  # Tick 0: rank 0 only.
	assert_int(world.hp[world.index_of(tank)]).is_equal(80)
	_step(world)  # Tick 1: rank 1.
	assert_int(world.hp[world.index_of(tank)]).is_equal(100)


func _world() -> World:
	var shed: BuildingDef = BuildingDef.new()
	shed.type_id = &"shed"
	shed.max_hp = 1000
	shed.armour = World.Armour.BUILDING
	shed.footprint = Vector2i(2, 2)
	shed.sight_range = 4000
	shed.repair_classes = 6
	shed.repair_hp = 30
	shed.repair_period_ticks = 15
	shed.repair_cost_percent = 25
	shed.repair_reach_milli = 2700
	shed.repair_slots = 2
	var hq: BuildingDef = BuildingDef.new()
	hq.type_id = &"hq"
	hq.max_hp = 1000
	hq.armour = World.Armour.BUILDING
	hq.footprint = Vector2i(3, 3)
	hq.sight_range = 4000
	var tank: UnitDef = Rig.unit(&"tank", 6000, 5000, 0, 0, [])
	tank.move_class = World.MoveClass.TRACKED
	tank.speed = 67
	tank.cost = 100
	var made: World = Rig.world_of([shed, hq, tank] as Array[UnitDef], 24, 16, true, 2)
	made.add_building(1, Worlds.type_of(made, "hq"), 10, 10)
	made.add_building(2, Worlds.type_of(made, "hq"), 16, 10)
	made.credits[1] = 1000
	made.credits[2] = 1000
	return made


## Adds a complete shed of `player` with its top-left tile at `tile`; returns its id.
func _shed(world: World, player: int, tile: Vector2i) -> int:
	return world.add_building(player, Worlds.type_of(world, "shed"), tile.x, tile.y)


## Adds a tank of `player` at `at` (milli-tiles) with 50 hp; returns its id.
func _tank(world: World, player: int, at: Vector2i) -> int:
	var row: int = Worlds.add(world, player, "tank", at.x, at.y)
	world.hp[row] = 50
	return world.unit_id[row]


func _step(world: World, ticks: int = 1) -> void:
	for _tick: int in ticks:
		Worlds.step(world)


## The ranks are rebuilt with the rows, not added to: when a repairer joins, `repair_rank` stays
## one entry per entry of `repair_rows`, each the rank among its owner's repairers.
func test_the_ranks_follow_the_rows_when_a_repairer_joins() -> void:
	var world: World = _world()
	_shed(world, 1, SHED_1)
	_shed(world, 2, SHED_2)
	_step(world)
	assert_array(world.repair_rank).is_equal([0, 0])
	_shed(world, 1, Vector2i(2, 8))
	_step(world)
	assert_int(world.repair_rank.size()).is_equal(world.repair_rows.size())
	assert_array(world.repair_rank).is_equal([0, 0, 1])
