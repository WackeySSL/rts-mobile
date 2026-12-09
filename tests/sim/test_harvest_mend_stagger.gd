extends GdUnitTestSuite
## Row 136 (ADR 0008 note 2026-12-09, follows rows 125 and 132; STATE_FORMAT 13 unchanged): the
## staggered turns of Harvest (the look of a harvester with no cell, MINE, UNLOAD, the IDLE resume)
## and of Mend are `(tick + stagger) % period`, `stagger` being the ordinal among the owner's
## spawns, not the global id. Two rows of different owners with the same stagger act on the same
## tick whatever their ids, and two rows of one owner with staggers 0 and 1 act on ticks one apart
## in the turn. Literal numbers; nothing here draws, so no seed.

const Worlds: GDScript = preload("res://tests/sim/support/harvest_worlds.gd")
const SiteRig: GDScript = preload("res://tests/sim/support/site_rig.gd")

const PERIOD: int = 5
const MEND_PERIOD: int = 15
const ORE_AT: Vector2i = Vector2i(3500, 2500)
const KINDS: Array[String] = ["look", "mine", "unload", "resume"]


## A 20 x 12 world with one ore cell at (3, 2) and every harvest period 5, the ore never regrowing.
func _world() -> World:
	var world: World = Worlds.world(Worlds.grass(20, 12, [Vector2i(3, 2)]))
	world.ore_cell_max = 0
	world.harvest_ticks_per_ore = PERIOD
	world.unload_ticks_per_ore = PERIOD
	world.harvest_retry_ticks = PERIOD
	world.harvest_resume_ticks = PERIOD
	return world


## Adds a harvester of `owner` in the state `kind` probes, with `decoys` rifle squads of the owner
## added first, so that its stagger is `decoys` and its id is whatever the other rows made it.
func _harvester(world: World, kind: String, owner: int, decoys: int) -> int:
	for _decoy: int in decoys:
		world.add_unit(owner, Worlds.type_of(world, "rifle_squad"), 15500, 10500)
	var mode: int = World.HarvestMode.MINE
	var slot: int = 0
	var cargo: int = 0
	match kind:
		"look":
			mode = World.HarvestMode.SEEK
			slot = -1
		"unload":
			mode = World.HarvestMode.UNLOAD
			cargo = 150
		"resume":
			mode = World.HarvestMode.IDLE
	return Worlds.add_harvester(world, owner, ORE_AT.x, ORE_AT.y, mode, slot, 0, cargo)


## True when the row of `id` took its turn in the step that has just run (`before` was read first).
func _acted(world: World, kind: String, id: int, before: int) -> bool:
	var row: int = world.index_of(id)
	match kind:
		"look":
			world.order[row] = World.Order.IDLE
			var found: bool = world.harvest_slot[row] != -1
			world.harvest_slot[row] = -1  # Start again, so that every turn shows.
			return found
		"resume":
			var resumed: bool = world.harvest_mode[row] != World.HarvestMode.IDLE
			world.harvest_mode[row] = World.HarvestMode.IDLE
			world.order[row] = World.Order.IDLE
			return resumed
		"unload":
			var paid: bool = world.cargo[row] != before
			world.cargo[row] = 150
			world.harvest_mode[row] = World.HarvestMode.UNLOAD
			return paid
	var mined: bool = world.cargo[row] != before
	world.cargo[row] = 0
	world.harvest_mode[row] = World.HarvestMode.MINE
	world.ore_amount[0] = 20
	return mined


## The ticks (`world.tick` during the step) on which the rows of `ids` acted, over `ticks` steps.
func _turns(world: World, kind: String, ids: Array[int], ticks: int) -> Array[Array]:
	var found: Array[Array] = []
	for _id: int in ids:
		found.append([])
	for _step: int in ticks:
		var tick: int = world.tick
		var before: Array[int] = []
		for id: int in ids:
			before.append(world.cargo[world.index_of(id)])
		Worlds.step(world)
		for at: int in ids.size():
			if _acted(world, kind, ids[at], before[at]):
				found[at].append(tick)
	return found


func test_harvest_turns_of_two_owners_with_the_same_stagger_share_the_ticks_whatever_the_ids(
) -> void:
	for kind: String in KINDS:
		var world: World = _world()
		# Owner 1's harvester is id 2 (one decoy before it), owner 2's id 4: staggers 1 and 1, ids two
		# apart, which at period 5 are two different phases.
		var first: int = _harvester(world, kind, 1, 1)
		var second: int = _harvester(world, kind, 2, 1)
		assert_array([first, second]).is_equal([2, 4])
		var staggers: Array[int] = [world.stagger[1], world.stagger[3]]
		assert_array(staggers).override_failure_message(kind).is_equal([1, 1])
		var found: Array[Array] = _turns(world, kind, [first, second], 12)
		# (tick + 1) % 5 == 0: ticks 4 and 9. On the id the turns would be 3, 8 and 1, 6, 11.
		assert_array(found[0]).override_failure_message(kind).is_equal([4, 9])
		assert_array(found[1]).override_failure_message(kind).is_equal([4, 9])


func test_harvest_turns_of_one_owner_with_staggers_0_and_1_are_one_tick_apart() -> void:
	for kind: String in KINDS:
		var world: World = _world()
		var first: int = _harvester(world, kind, 1, 0)  # Stagger 0, id 1.
		var second: int = _harvester(world, kind, 1, 0)  # Stagger 1, id 2.
		assert_array([world.stagger[0], world.stagger[1]]).is_equal([0, 1])
		# A decoy of owner 2 first would move ids but not staggers: test that on the ids as well.
		var found: Array[Array] = _turns(world, kind, [first, second], 12)
		assert_array(found[0]).override_failure_message(kind).is_equal([0, 5, 10])
		assert_array(found[1]).override_failure_message(kind).is_equal([4, 9])


func test_harvest_turns_follow_the_stagger_when_the_ids_are_shifted_by_the_other_seat() -> void:
	var world: World = _world()
	for _decoy: int in 3:
		world.add_unit(2, Worlds.type_of(world, "rifle_squad"), 15500, 10500)  # Ids 1 to 3, owner 2.
	var mine: int = _harvester(world, "mine", 1, 0)  # Id 4, but stagger 0 of owner 1.
	assert_int(mine).is_equal(4)
	assert_int(world.stagger[world.index_of(mine)]).is_equal(0)
	var found: Array[Array] = _turns(world, "mine", [mine], 12)
	assert_array(found[0]).is_equal([0, 5, 10])  # The id would give 1, 6, 11.


func _hurt(made: World, id: int) -> int:
	var row: int = made.index_of(id)
	made.hp[row] -= 200
	made.cargo[row] = 1
	return row


## The ticks on which each of `ids` gained hit points over `ticks` steps; every step the building
## is hurt again, so that it keeps mending.
func _mend_turns(made: World, ids: Array[int], ticks: int) -> Array[Array]:
	var found: Array[Array] = []
	var rows: Array[int] = []
	for id: int in ids:
		found.append([])
		rows.append(_hurt(made, id))
	for _step: int in ticks:
		var tick: int = made.tick
		var before: Array[int] = []
		for row: int in rows:
			before.append(made.hp[row])
		SiteRig.step(made)
		for at: int in rows.size():
			if made.hp[rows[at]] != before[at]:
				found[at].append(tick)
			made.hp[rows[at]] = before[at]
			made.cargo[rows[at]] = 1
	return found


func _mend_world() -> World:
	var made: World = SiteRig.world()
	made.mend_hp = 10
	made.mend_period_ticks = MEND_PERIOD
	made.mend_cost_percent = 30
	made.credits[1] = 100000
	made.credits[2] = 100000
	return made


func test_mend_turns_of_two_owners_with_the_same_stagger_share_the_ticks_whatever_the_ids() -> void:
	var made: World = _mend_world()
	# The Headquarters of player 1 (id 1) and of player 2 (id 5) are each its owner's first spawn.
	assert_array([made.stagger[0], made.stagger[4]]).is_equal([0, 0])
	var found: Array[Array] = _mend_turns(made, [1, 5], 32)
	assert_array(found[0]).is_equal([0, 15, 30])  # On the id: 14, 29 and 10, 25.
	assert_array(found[1]).is_equal([0, 15, 30])


func test_mend_turns_of_one_owner_with_staggers_0_and_1_are_one_tick_apart() -> void:
	var made: World = _mend_world()
	assert_array([made.stagger[0], made.stagger[1]]).is_equal([0, 1])  # Headquarters, Power Plant.
	var found: Array[Array] = _mend_turns(made, [1, 2], 32)
	assert_array(found[0]).is_equal([0, 15, 30])
	assert_array(found[1]).is_equal([14, 29])


## The ticks on which a RETURN harvester with no refinery chosen (`home` 0) picks its own, over
## `ticks` steps: each pick is undone, so that every turn shows.
func _return_turns(world: World, ids: Array[int], ticks: int) -> Array[Array]:
	var found: Array[Array] = []
	for _id: int in ids:
		found.append([])
	for _step: int in ticks:
		var tick: int = world.tick
		Worlds.step(world)
		for at: int in ids.size():
			var row: int = world.index_of(ids[at])
			if world.home[row] != 0:
				found[at].append(tick)
			world.home[row] = 0
			world.order[row] = World.Order.IDLE
			world.harvest_mode[row] = World.HarvestMode.RETURN
	return found


func _returner(world: World, owner: int) -> int:
	return Worlds.add_harvester(
		world, owner, ORE_AT.x, ORE_AT.y, World.HarvestMode.RETURN, 0, 0, 150
	)


func test_the_search_for_a_refinery_follows_the_stagger_too() -> void:
	var world: World = _world()
	Worlds.add_refinery(world, 1, 12, 1)  # Id 1, stagger 0 of owner 1.
	var first: int = _returner(world, 1)  # Id 2, stagger 1.
	Worlds.add_refinery(world, 2, 12, 7)  # Id 3, stagger 0 of owner 2.
	var second: int = _returner(world, 2)  # Id 4, stagger 1.
	var third: int = _returner(world, 1)  # Id 5, stagger 2 of owner 1.
	assert_array([first, second, third]).is_equal([2, 4, 5])
	var staggers: Array[int] = []
	for id: int in [first, second, third]:
		staggers.append(world.stagger[world.index_of(id)])
	assert_array(staggers).is_equal([1, 1, 2])
	var found: Array[Array] = _return_turns(world, [first, second, third], 12)
	assert_array(found[0]).is_equal([4, 9])  # On the id: 3, 8, and 1, 6, 11.
	assert_array(found[1]).is_equal([4, 9])
	assert_array(found[2]).is_equal([3, 8])
