extends "res://tests/ai/support/intel_suite.gd"
## The AI copes with an enemy that has only its HQ vehicle left (plan row P866, ADR 0063 section
## 11): `AiIntel` offers a seen enemy deployer as the base estimate when no producer is known,
## `AiMemory` keeps the last seen vehicle (id, tile, tick) until an own row looks at the spot and
## finds it gone, and `AiSearch` then re-sweeps the map's sectors nearest that tile; a second enemy
## Headquarters is a producer like any other. The rig plays the frozen arena rosters, which have no
## deployer, so the fixture marks the fossil light tank as one (`type_deploys_to` = the
## Headquarters), as tests/sim/test_outcome_deployer.gd does; the AI reads nothing of a deployer but
## that table, and a test holds the shipped Spudder and Hubcar (P859) to it. The rig's map is 40 x
## 40 tiles in sectors of 8 (5 x 5), player 1's Headquarters on tile (7, 7); player 2's base is
## hidden.

## A tile the Headquarters sees and one far out of any own row's sight.
const NEAR: Vector2i = Vector2i(10, 11)
const AWAY: Vector2i = Vector2i(24, 4)
## A spot out of the own base's sight, in sector (2, 2), and the looker's tile beside it.
const SPOT: Vector2i = Vector2i(20, 19)
const SPOT_SECTOR: int = 12
const BESIDE: Vector2i = Vector2i(19, 19)


func before_test() -> void:
	super()
	var tank: int = _type("light_tank")
	_world.type_deploys_to[tank] = _type("headquarters")


## An enemy HQ vehicle (the marked light tank) at `tile`; returns its id.
func _vehicle(tile: Vector2i) -> int:
	return AiRig.add_unit_of(_world, 2, "light_tank", tile.x * 1000 + 500, tile.y * 1000 + 500)


## Puts the enemy row `id` on `tile` and lets the fog follow.
func _drive(id: int, tile: Vector2i) -> void:
	var row: int = _row_in_world(id)
	_world.pos_x[row] = tile.x * 1000 + 500
	_world.pos_y[row] = tile.y * 1000 + 500
	_settle()


func _base() -> Vector2i:
	return Vector2i(_memory.base_x, _memory.base_y)


func _kept() -> Array[int]:
	return [_memory.vehicle_id, _memory.vehicle_x, _memory.vehicle_y]


## Every sector's centre explored, so the P250c search has nothing left to pick.
func _explore_all() -> void:
	AiRig.explore_all(_world)


## The own row `id` stands on `tile`; the fog follows.
func _put(id: int, tile: Vector2i) -> void:
	var row: int = _row_in_world(id)
	_world.pos_x[row] = tile.x * 1000 + 500
	_world.pos_y[row] = tile.y * 1000 + 500
	_settle()


## A looker beside SPOT sees the vehicle there (tick 10), the map is explored, the vehicle is gone
## and the looker, still there, finds the spot empty (tick 20); then it steps off to the corner,
## out of reach of every sector centre. Returns the looker's id.
func _lose_the_vehicle() -> int:
	_strip_the_enemy()
	var id: int = _vehicle(SPOT)
	var looker: int = _looker(BESIDE)
	_settle()
	_run(10)
	assert_int(_memory.vehicle_id).is_equal(id)
	_explore_all()
	AiRig.kill(_world, _loop, _row_in_world(id))  # Gone for good: no later sighting resets it.
	_settle()
	_run(20)
	_put(looker, Vector2i.ZERO)
	return looker


## Player 2's start (its Headquarters and squads, never seen) is gone: a real last stand, where
## the vehicle is all it has, so no sighting of a producer pauses the re-sweep.
func _strip_the_enemy() -> void:
	for row: int in range(_world.unit_count() - 1, -1, -1):
		if _world.owner[row] == 2:
			AiRig.kill(_world, _loop, row)
	_settle()


## An own rifle squad on `tile`; returns its id.
func _looker(tile: Vector2i) -> int:
	return AiRig.add_unit_of(_world, 1, "rifle_squad", tile.x * 1000 + 500, tile.y * 1000 + 500)


func test_a_seen_vehicle_is_the_estimate_when_no_producer_is_known() -> void:
	var id: int = _vehicle(NEAR)
	_settle()
	assert_int(_view().row_of(id)).is_greater_equal(0)
	_run(10)
	assert_array([_base()]).is_equal([NEAR])
	assert_array(_kept()).is_equal([id, NEAR.x, NEAR.y])
	assert_int(_memory.vehicle_tick).is_equal(10)


func test_a_known_producer_beats_a_nearer_seen_vehicle() -> void:
	_vehicle(NEAR)
	_remember_barracks(20, 20)
	_settle()
	_run(10)
	var producer: Vector2i = _base()
	assert_bool(producer != NEAR).is_true()
	assert_bool(producer != MIRROR).is_true()
	# The vehicle is still remembered for when the producers are gone.
	assert_int(_memory.vehicle_id).is_not_equal(AiMemory.NONE)


func test_of_two_seen_vehicles_the_nearer_wins_and_a_tie_goes_to_the_lower_id() -> void:
	var far: int = _vehicle(Vector2i(13, 7))
	var near: int = _vehicle(Vector2i(7, 11))
	_settle()
	_run(10)
	assert_int(_memory.vehicle_id).is_equal(near)
	# (11, 7) and (7, 11) are as far from (7, 7): the lower id.
	_drive(far, Vector2i(11, 7))
	_run(20)
	assert_int(_memory.vehicle_id).is_equal(mini(far, near))


func test_a_vehicle_out_of_sight_keeps_its_last_seen_tile_as_the_estimate() -> void:
	var id: int = _vehicle(NEAR)
	_settle()
	_run(10)
	_drive(id, AWAY)
	assert_int(_view().row_of(id)).is_less(0)
	_run(20)
	assert_array([_base()]).is_equal([NEAR])
	assert_array(_kept()).is_equal([id, NEAR.x, NEAR.y])
	assert_int(_memory.vehicle_tick).is_equal(10)


func test_looking_at_the_spot_and_finding_it_gone_clears_the_memory() -> void:
	var id: int = _vehicle(Vector2i(20, 12))
	var looker: int = _looker(Vector2i(19, 12))
	_settle()
	_run(10)
	assert_int(_memory.vehicle_id).is_equal(id)
	# The looker walks off, the vehicle drives away: kept.
	_world.pos_x[_row_in_world(looker)] = 7500
	_drive(id, AWAY)
	_run(20)
	assert_int(_memory.vehicle_id).is_equal(id)
	# Back within `search_visit_tiles` (4 on Normal) of the spot, which is empty: cleared.
	_world.pos_x[_row_in_world(looker)] = 23500
	_settle()
	_run(30)
	assert_int(_memory.vehicle_id).is_equal(AiMemory.NONE)
	assert_int(_memory.vehicle_tick).is_equal(10)


func test_the_re_sweep_goes_nearest_the_last_seen_tile_then_on_and_round_again() -> void:
	var looker: int = _lose_the_vehicle()
	assert_int(_memory.vehicle_id).is_equal(AiMemory.NONE)
	# Every sector is explored, so the re-sweep names the sector holding the spot: (2, 2).
	assert_int(_intel.sector_at(_base().x, _base().y)).is_equal(SPOT_SECTOR)
	assert_int(_intel.search.sweeps).is_equal(1)
	# Kept until an own row comes within reach of its centre (the looker is in the corner).
	_run(30)
	assert_int(_memory.sweep_sector).is_equal(SPOT_SECTOR)
	# Then each sector once: the looker walks to each goal's centre in turn (a goal beside the own
	# start's squads is swept as soon as it is named).
	var order: Array[int] = []
	var step: int = 0
	while order.size() < 25 and step < 40:
		var sector: int = _memory.sweep_sector
		if not order.has(sector):
			order.append(sector)
		_put(looker, _intel.centre_of(_view(), sector))
		_run(40 + step * 10)
		step += 1
	assert_int(order[0]).is_equal(SPOT_SECTOR)
	assert_int(order.size()).is_equal(25)
	# The last one was swept too: all 25 swept, a new round starts at the nearest again.
	assert_int(_memory.sweep_sector).is_equal(SPOT_SECTOR)
	assert_int(_memory.search_swept.count(1)).is_equal(0)


func test_the_sweep_hold_gives_up_a_sector_the_wave_does_not_reach() -> void:
	_lose_the_vehicle()
	var first: int = _memory.sweep_sector
	_memory.squad_role[AiArmy.WAVE] = AiArmy.ROLE_WAVE
	_memory.squad_state[AiArmy.WAVE] = AiMemory.SquadState.WAVE
	# Picked at tick 20; the wave marches from then on.
	var hold: int = Rig.level_of("normal").sweep_hold_ticks
	_run(20 + hold - 1)
	assert_int(_memory.sweep_sector).is_equal(first)
	_run(20 + hold)
	assert_int(_memory.search_swept[first]).is_equal(1)
	assert_int(_memory.sweep_sector).is_not_equal(first)


## M3 of lens-2: the hold runs only while the wave marches; with no wave out the sector is kept.
func test_the_sweep_hold_does_not_run_while_no_wave_is_out() -> void:
	_lose_the_vehicle()
	var first: int = _memory.sweep_sector
	var hold: int = Rig.level_of("normal").sweep_hold_ticks
	_run(20 + hold)
	_run(20 + 2 * hold)
	assert_int(_memory.sweep_sector).is_equal(first)
	assert_int(_memory.sweep_spent).is_equal(0)
	assert_int(_memory.search_swept[first]).is_equal(0)


## M2 of lens-2: a new sighting after a part of a round starts the re-sweep afresh, so the sectors
## swept before are open again and the next loss starts at the sector nearest the new spot.
func test_a_new_sighting_after_part_of_a_round_starts_the_sweep_afresh() -> void:
	var looker: int = _lose_the_vehicle()
	for step: int in 3:
		_put(looker, _intel.centre_of(_view(), _memory.sweep_sector))
		_run(30 + step * 10)
	assert_int(_memory.search_swept.count(1)).is_greater_equal(3)
	assert_int(_memory.search_swept[SPOT_SECTOR]).is_equal(1)
	# The vehicle is back at the spot and seen.
	var id: int = _vehicle(SPOT)
	_put(looker, BESIDE)
	_run(70)
	assert_int(_memory.vehicle_id).is_equal(id)
	assert_int(_memory.search_swept.count(1)).is_equal(0)
	assert_int(_memory.sweep_sector).is_equal(AiMemory.NONE)
	# Gone again, the spot looked at: the round starts at the spot's sector, swept before.
	AiRig.kill(_world, _loop, _row_in_world(id))
	_settle()
	_run(80)
	assert_int(_memory.vehicle_id).is_equal(AiMemory.NONE)
	assert_int(_memory.sweep_sector).is_equal(SPOT_SECTOR)


## Nit (c) of lens-2: a producer seen in the middle of a re-sweep drops the held sector, so the
## sweep resumes with a fresh pick and hold once the producer is gone, not with a stale clock.
func test_a_producer_seen_mid_sweep_lets_the_sweep_resume_with_a_fresh_hold() -> void:
	_lose_the_vehicle()
	var first: int = _memory.sweep_sector
	_memory.squad_role[AiArmy.WAVE] = AiArmy.ROLE_WAVE
	_memory.squad_state[AiArmy.WAVE] = AiMemory.SquadState.WAVE
	var hold: int = Rig.level_of("normal").sweep_hold_ticks
	_run(20 + hold - 10)
	assert_int(_memory.sweep_sector).is_equal(first)
	var barracks: int = AiRig.give(_world, 2, "barracks", 11, 9)
	_settle()
	_run(20 + hold)
	assert_bool(_base() != _intel.centre_of(_view(), first)).is_true()
	assert_int(_memory.sweep_sector).is_equal(AiMemory.NONE)
	AiRig.kill(_world, _loop, _row_in_world(barracks))
	_settle()
	_run(20 + hold + 5)
	assert_int(_memory.sweep_sector).is_equal(first)
	assert_int(_memory.search_swept[first]).is_equal(0)
	assert_int(_memory.sweep_spent).is_equal(0)


func test_with_no_vehicle_ever_seen_there_is_no_re_sweep() -> void:
	_settle()
	_explore_all()
	_run(10)
	assert_array([_base()]).is_equal([MIRROR])
	assert_int(_memory.vehicle_tick).is_equal(AiMemory.NONE)
	assert_int(_memory.sweep_sector).is_equal(AiMemory.NONE)
	assert_int(_intel.search.sweeps).is_equal(0)


func test_a_second_enemy_headquarters_is_a_target_and_the_next_when_the_first_falls() -> void:
	var first: int = AiRig.give(_world, 2, "headquarters", 12, 10)
	var second: int = AiRig.give(_world, 2, "headquarters", 12, 16)
	_looker(Vector2i(14, 14))
	_settle()
	_run(10)
	assert_array([_base()]).is_equal([_enemy_tile(first)])
	AiRig.kill(_world, _loop, _row_in_world(first))
	_settle()
	_run(20)
	assert_array([_base()]).is_equal([_enemy_tile(second)])


## The tile of the World row with `id` (any owner).
func _enemy_tile(id: int) -> Vector2i:
	var row: int = _row_in_world(id)
	return Vector2i(_world.pos_x[row] / 1000, _world.pos_y[row] / 1000)


func test_mirrored_seats_chase_and_sweep_mirrored() -> void:
	var id: int = _vehicle(NEAR)
	_settle()
	_run(10)
	_explore_all()
	_drive(id, AWAY)
	_looker(NEAR)
	_settle()
	_run(20)
	var first: int = _memory.sweep_sector
	# Player 2 on the point mirror of this, with player 1's tank as the HQ vehicle it saw.
	var mirrored: World = FactionRig.start("fossil", "fossil")
	var loop: MatchLoop = AiRig.loop_of(mirrored)
	mirrored.type_deploys_to[AiRig.type_of(mirrored, "light_tank")] = AiRig.type_of(
		mirrored, "headquarters"
	)
	var theirs: int = AiRig.add_unit_of(
		mirrored, 1, "light_tank", (39 - NEAR.x) * 1000 + 500, (39 - NEAR.y) * 1000 + 500
	)
	AiRig.settle(mirrored, loop)
	var def: OpponentDef = Rig.def_of("fossil")
	var intel2: AiIntel = AiIntel.create(def, Rig.level_of("normal"), 2)
	var memory2: AiMemory = AiMemory.create(def)
	var out2: Array[Command] = []
	mirrored.tick = 10
	memory2.commands_left = 8
	intel2.run(PlayerView.of(mirrored, 2), memory2, _rng, out2)
	assert_array([Vector2i(memory2.vehicle_x, memory2.vehicle_y)]).is_equal(
		[Vector2i(39, 39) - NEAR]
	)
	AiRig.explore_all(mirrored)
	var row: int = -1
	for at: int in mirrored.unit_count():
		if mirrored.unit_id[at] == theirs:
			row = at
	mirrored.pos_x[row] = (39 - AWAY.x) * 1000 + 500
	mirrored.pos_y[row] = (39 - AWAY.y) * 1000 + 500
	AiRig.add_unit_of(
		mirrored, 2, "rifle_squad", (39 - NEAR.x) * 1000 + 500, (39 - NEAR.y) * 1000 + 500
	)
	AiRig.settle(mirrored, loop)
	mirrored.tick = 20
	memory2.commands_left = 8
	intel2.run(PlayerView.of(mirrored, 2), memory2, _rng, out2)
	assert_int(first + memory2.sweep_sector).is_equal(24)
	assert_bool(first != memory2.sweep_sector).is_true()


func test_a_whole_think_chases_the_vehicle_with_commands_only_and_twice_alike() -> void:
	var first: Array = _think_match()
	var second: Array = _think_match()
	assert_array([first[0]]).is_equal([NEAR])
	assert_str(str(first[1])).is_equal(str(second[1]))
	# The memory's arrays keep their sizes from the first think on: no array is grown per think.
	assert_array(first[2]).is_equal(first[3])


func test_the_new_code_makes_no_array_per_think() -> void:
	var code: String = FileAccess.get_file_as_string("res://game/ai/AiSearch.gd")
	for made: String in ["PackedInt32Array(", "PackedByteArray(", "Array[", ".duplicate("]:
		assert_bool(code.contains(made)).override_failure_message(made).is_false()
	var intel: String = FileAccess.get_file_as_string("res://game/ai/AiIntel.gd")
	for name: String in ["func _offer_ride(", "func _keep_ride("]:
		var body: String = intel.substr(intel.find(name))
		body = body.substr(0, body.find("\n\n\n"))
		for made: String in ["PackedInt32Array(", "Array[", ".duplicate(", ".new("]:
			assert_bool(body.contains(made)).override_failure_message(name + made).is_false()


func test_the_levels_and_off_keeps_the_last_tile_for_good_and_never_sweeps() -> void:
	(
		assert_array(
			[
				Rig.level_of("easy").search_visit_tiles,
				Rig.level_of("normal").search_visit_tiles,
				Rig.level_of("hard").search_visit_tiles,
			]
		)
		. is_equal([6, 4, 4])
	)
	for level: String in Rig.LEVELS:
		assert_int(Rig.level_of(level).sweep_hold_ticks).is_greater(0)
	for frozen: String in ["easy", "normal", "hard"]:
		var path: String = "res://data/dev/arena/ai_4b/difficulty/%s.tres" % frozen
		var copy: AiDifficultyDef = load(path) as AiDifficultyDef
		assert_int(copy.search_visit_tiles).is_equal(0)
		assert_int(copy.sweep_hold_ticks).is_equal(0)
	# 0: the vehicle is offered, its tile kept although a looker stands on it, and nothing swept.
	var off: AiDifficultyDef = Rig.level_of("normal").duplicate() as AiDifficultyDef
	off.search_visit_tiles = 0
	_intel = AiIntel.create(Rig.def_of("fossil"), off, 1)
	var id: int = _vehicle(NEAR)
	_settle()
	_run(10)
	_explore_all()
	_drive(id, AWAY)
	_looker(NEAR)
	_settle()
	_run(20)
	assert_array(_kept()).is_equal([id, NEAR.x, NEAR.y])
	assert_array([_base()]).is_equal([NEAR])
	_run(600)
	assert_int(_memory.vehicle_id).is_equal(id)
	assert_int(_intel.search.sweeps).is_equal(0)


## A fresh rig with a seen vehicle and a whole OpponentAi through ECONOMY, ARMY and INTEL: [the base
## estimate, the Commands sent (type and unit ids), the memory's array sizes after the first think
## and after the last].
func _think_match() -> Array:
	before_test()
	_vehicle(NEAR)
	_settle()
	var ai: OpponentAi = Rig.opponent("fossil", "normal", 1)
	var sent: Array[Command] = []
	var sizes_first: Array[int] = []
	for tick: int in [1800, 1805, 1810, 1815, 1820, 1825]:
		_world.tick = tick
		ai.think(PlayerView.of(_world, 1), sent)
		if tick == 1810:  # The first INTEL slot has fitted every array.
			sizes_first = _sizes(ai.memory)
	var own: PackedInt32Array = PackedInt32Array()
	for row: int in _view().own_rows:
		own.append(_world.unit_id[row])
	var written: Array = []
	for command: Command in sent:
		written.append([command.type, Array(command.unit_ids)])
		for unit: int in command.unit_ids:
			assert_bool(own.has(unit)).is_true()
	return [Vector2i(ai.memory.base_x, ai.memory.base_y), written, sizes_first, _sizes(ai.memory)]


func _sizes(memory: AiMemory) -> Array[int]:
	return [
		memory.search_swept.size(),
		memory.search_skipped.size(),
		memory.sector_own.size(),
		memory.seen_count.size(),
	]


## The fixture's mark matches the shipped rosters (P859): in a World of both, the types the AI
## offers as a ride (`type_deploys_to` >= 0, read through PlayerView) are exactly the Spudder and
## the Hubcar, each deploying to its own faction's Headquarters, as the marked tank does here.
func test_the_shipped_hq_vehicles_are_the_deployers_the_ai_reads() -> void:
	var scenario: ScenarioDef = load("res://data/scenarios/skirmish_kestrel_flats.tres")
	var world: World = World.from_scenario(scenario)
	var view: PlayerView = PlayerView.of(world, 1)
	var found: Dictionary[String, String] = {}
	for type: int in view.type_deploys_to.size():
		if view.type_deploys_to[type] >= 0:
			found[String(world.type_ids[type])] = String(world.type_ids[view.type_deploys_to[type]])
	assert_dict(found).is_equal(
		{"fossil_hq_vehicle": "headquarters", "renew_hq_vehicle": "renew_hq"}
	)
	assert_int(_world.type_deploys_to[_type("light_tank")]).is_equal(_type("headquarters"))


## SHOULD 1 and M1 of lens-2: on a transpose map the two seats sweep transposed sectors in the same
## order, ties included. Seat A at (7, 32), seat B at (32, 7), the last seen tiles (16, 23) and
## (23, 16): both pick sector (2, 2) first, then A takes (1, 2) and (2, 3) at an equal distance,
## B their transposes (2, 1) and (3, 2), in the same order. The key without the reflect gave B
## (3, 2) before (2, 1).
func test_on_a_transpose_map_both_seats_sweep_transposed_sectors_in_one_order() -> void:
	_run(10)
	var seat_a: Array[int] = _sweep_order(Vector2i(7, 32), Vector2i(16, 23))
	var seat_b: Array[int] = _sweep_order(Vector2i(32, 7), Vector2i(23, 16))
	assert_array(seat_a.slice(0, 3)).is_equal([12, 11, 17])
	assert_array(seat_b.slice(0, 3)).is_equal([12, 7, 13])
	var transposed: Array[int] = []
	for sector: int in seat_a:
		transposed.append(sector % 5 * 5 + sector / 5)
	assert_array(seat_b).is_equal(transposed)


## The 25 sectors in the order `_pick_sweep` takes them on this map read as a transpose map, for a
## seat at `home` whose enemy's HQ vehicle was last seen on `last`.
func _sweep_order(home: Vector2i, last: Vector2i) -> Array[int]:
	var view: PlayerView = _view()
	view.map_symmetry = MapRelief.SYM_TRANSPOSE
	var mirror: Vector2i = AiMemory.mirror(home, view.map_cols, view.map_rows, view.map_symmetry)
	assert_int(_memory.search_swept.size()).is_greater_equal(25)
	_memory.search_swept.fill(0)
	var order: Array[int] = []
	for step: int in 25:
		var best: int = _intel.search._pick_sweep(view, _memory, home, mirror, last, _intel)
		order.append(best)
		_memory.search_swept[best] = 1
	return order
