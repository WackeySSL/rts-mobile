extends GdUnitTestSuite
## Row 125 (ADR 0008 note 2026-12-09, "neutral line-check stagger"; STATE_FORMAT 13): a unit's
## line-check turn is `(tick + stagger) % line_check_period_ticks`, where `stagger` is its ordinal
## among its owner's spawns (`spawned[owner]`), not its global id. The seats of a mirrored setup so
## have the same phases, whatever the ids are. Fixed seed, integer ticks, literal numbers.

const GridWorld: GDScript = preload("res://tests/sim/support/grid_world.gd")
const Transpose: GDScript = preload("res://tests/sim/support/transpose_world.gd")
const Rig: GDScript = preload("res://tests/sim/support/targeting_rig.gd")
const SimImpls: GDScript = preload("res://tests/sim/support/sim_impls.gd")

const PERIOD: int = 5
## The seats' goals, transposed tiles (29, 34) and (34, 29) in milli-tiles, on the central plateau.
const GOALS: Array[Vector2i] = [Vector2i(29500, 34500), Vector2i(34500, 29500)]


func _both() -> Array[Array]:
	return SimImpls.CASES.duplicate(true)


func _fixture() -> World:
	return World.from_scenario(Transpose.scenario(), DetRandom.create(1, DetRandom.STREAM_SIM))


## The tick on which a unit of `player` first has a complete field, both seats sent to their goal on
## the first step; -1 when none has one within 60 ticks.
@warning_ignore("integer_division")
func _first_field(player: int) -> int:
	var scenario: ScenarioDef = Transpose.scenario()
	var world: World = World.from_scenario(scenario, DetRandom.create(1, DetRandom.STREAM_SIM))
	var loop: MatchLoop = MatchLoop.create(scenario, "", 1, world)
	var orders: Array[Command] = []
	for seat: int in [1, 2]:
		var ids: PackedInt32Array = PackedInt32Array()
		for row: int in world.unit_count():
			if world.owner[row] == seat and world.type_speed[world.type_index[row]] > 0:
				ids.append(world.unit_id[row])
		# Each seat's goal is the other's transpose, on the central plateau: two fields, one each.
		var goal: Vector2i = GOALS[seat - 1]
		orders.append(Command.move(seat, ids, goal.x, goal.y))
	for _step: int in 60:
		loop.step(world, orders if world.tick == 0 else ([] as Array[Command]))
		for row: int in world.unit_count():
			var slot: int = world.field[row]
			if world.owner[row] == player and slot >= 0 and world.flow.fields[slot].complete:
				return world.tick
	return -1


## F2 of row 125's probe: the tick (after its step) of the first complete field of each seat. With
## the id key the seats were out of phase (the ids of P2 start after P1's n, and n % 5 != 0) and
## F2 was 18 for P1 and 16 for P2; with the stagger both seats are ready on the same tick, 21.
func test_the_mirrored_group_move_has_both_seats_ready_on_the_same_tick() -> void:
	var ready: Array[int] = [_first_field(1), _first_field(2)]
	assert_array(ready).is_equal([21, 21])


func test_the_two_seats_of_a_mirrored_setup_have_the_same_staggers() -> void:
	var world: World = _fixture()
	var seats: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array()]
	for row: int in world.unit_count():
		seats[world.owner[row] - 1].append(world.stagger[row])
	assert_int(seats[0].size()).is_greater(1)
	assert_array(seats[0]).is_equal(seats[1])
	# Their ids are out of phase at this period: that was the problem.
	var second: int = world.unit_id[seats[0].size()]  # Rows ascend by id: P1's rows come first.
	assert_int(second % PERIOD).is_not_equal(world.unit_id[0] % PERIOD)


func test_a_crowd_of_ten_in_one_seat_spreads_its_line_checks_over_the_period() -> void:
	var world: World = GridWorld.from_rows(GridWorld.grass(20, 8))
	for index: int in 10:
		world.add_unit(1, 0, 1000 + index * 1000, 1000)
	var turns: PackedInt32Array = PackedInt32Array([0, 0, 0, 0, 0])
	for row: int in 10:
		assert_int(world.stagger[row]).is_equal(row)
		turns[(world.tick + world.stagger[row]) % PERIOD] += 1
	assert_array(turns).is_equal([2, 2, 2, 2, 2])


func test_a_neutral_unit_takes_its_stagger_from_its_own_counter_slot() -> void:
	var world: World = GridWorld.from_rows(GridWorld.grass(20, 8))
	world.player_count = 2
	world.add_unit(1, 0, 1000, 1000)
	world.add_unit(0, 0, 2000, 1000)
	world.add_unit(2, 0, 3000, 1000)
	world.add_unit(0, 0, 4000, 1000)
	world.add_unit(1, 0, 5000, 1000)
	assert_array(world.stagger).is_equal([0, 0, 0, 1, 1])
	assert_array(world.spawned.slice(0, 3)).is_equal([2, 2, 1])


func test_an_unprepared_world_grows_the_counter_to_any_owner() -> void:
	var world: World = World.new()
	world.add_unit(5, 0, 0, 0)
	world.add_unit(0, 0, 0, 0)
	world.add_unit(5, 0, 0, 0)
	assert_array(world.stagger).is_equal([0, 0, 1])
	assert_int(world.spawned.size()).is_equal(6)
	assert_int(world.spawned[5]).is_equal(2)


func test_a_new_spawn_after_a_freed_row_takes_the_next_ordinal_and_the_others_keep_theirs() -> void:
	var world: World = GridWorld.from_rows(GridWorld.grass(20, 8))
	for index: int in 4:
		world.add_unit(1, 0, 1000 + index * 1000, 1000)
	world.hp[1] = 0
	world.remove_dead()
	assert_int(world.unit_count()).is_equal(3)
	assert_array(world.stagger).is_equal([0, 2, 3])
	var id: int = world.add_unit(1, 0, 9000, 1000)
	assert_array(world.stagger).is_equal([0, 2, 3, 4])
	assert_int(world.stagger[world.index_of(id)]).is_equal(4)
	assert_int(world.spawned[1]).is_equal(5)


func test_the_hash_covers_the_column_and_the_counter() -> void:
	var world: World = GridWorld.from_rows(GridWorld.grass(20, 8))
	world.add_unit(1, 0, 1000, 1000)
	world.add_unit(1, 0, 2000, 1000)
	var base: int = world.state_hash()
	world.stagger[1] += 1
	assert_int(world.state_hash()).is_not_equal(base)
	world.stagger[1] -= 1
	assert_int(world.state_hash()).is_equal(base)
	world.spawned[1] += 1
	assert_int(world.state_hash()).is_not_equal(base)
	world.spawned[1] -= 1
	assert_int(world.state_hash()).is_equal(base)
	assert_bool(World.ROW_ARRAYS.has(&"stagger")).is_true()
	assert_bool(World.PLAYER_ARRAYS.has(&"spawned")).is_true()


## The format number is the first thing the hash feeds, so a state of format 12 has another header
## section: a replay or a resume file recorded on it fails at its first checkpoint (`Replay.play`
## returns that tick) or at its end hash (ResumeStore deletes it), and is never run as a match.
func test_a_state_of_format_12_hashes_to_another_header() -> void:
	assert_int(World.STATE_FORMAT).is_equal(13)
	var world: World = GridWorld.from_rows(GridWorld.grass(20, 8))
	var header: PackedInt64Array = PackedInt64Array([12])
	for scalar_name: StringName in World.HASHED_SCALARS:
		header.append(world.get(scalar_name))
	header.append_array(world.rng.state())
	var bytes: PackedByteArray = header.to_byte_array()
	var old: HashingContext = HashingContext.new()
	old.start(HashingContext.HASH_SHA256)
	old.update(PackedInt64Array([0, bytes.size()]).to_byte_array())
	old.update(bytes)
	assert_int(world.hash_parts()[0]).is_not_equal(old.finish().decode_s64(0))


## A fixture whose subject (id 2, a rifle squad) has stagger 1 after a filler of the same owner (id
## 1, stagger 0): its turn is `(tick + 1) % 5`, so ticks 4 and 9, not the id's 3 and 8. The enemy is
## 4800 away, inside the acquire range of 5000. The scan is off: `retarget_period_ticks` is huge,
## which leaves only the rows of stagger 0 (the filler and the enemy) due, on tick 0, and neither
## has a candidate in its reach (9800 and 4800 against weapon ranges of 4000), so the subject keeps
## the target it was given by hand.
func _subject_world(order: int) -> World:
	var world: World = Rig.data_world()
	world.retarget_period_ticks = 1000000
	world.add_unit(1, Rig.RIFLE, 1000, 1000)
	world.add_unit(1, Rig.RIFLE, 6000, 6000)
	world.add_unit(2, Rig.RIFLE, 10800, 6000)
	world.order[1] = order
	world.goal_x[1] = 14000
	world.goal_y[1] = 6000
	world.target[1] = 3
	assert_int(world.stagger[1]).is_equal(1)
	return world


## The DIRECT line check (Movement) and the engage line check (Targeting, twin and kernel) are on
## the same turn, the stagger's: a MOVE unit writes its cell on tick 4, an attack-moving unit with a
## target in reach starts to chase on tick 4, where the id would have had ticks 3 and 8 and 3.
func test_the_direct_and_the_engage_line_checks_share_the_stagger_turn(
	impl: int, _test_parameters := _both()
) -> void:
	for order: int in [World.Order.MOVE, World.Order.ATTACK_MOVE]:
		var world: World = _subject_world(order)
		assert_array(SimImpls.attach(world, impl, SimProbe.Phase.TARGETING)).is_empty()
		var checked_at: int = -1
		for _step: int in 10:
			Sim.step(world, [] as Array[Command])
			var done: bool = world.nav_cell[1] >= 0
			if order == World.Order.ATTACK_MOVE:
				done = world.nav_mode[1] == World.NavMode.CHASE
			if checked_at < 0 and done:
				checked_at = world.tick - 1
		assert_int(checked_at).override_failure_message("order %d" % order).is_equal(4)


## Row 132: a rifle squad pair of each seat faces its mirror image 4800 apart (out of weapon range
## 4000, inside acquire range 5000), three per seat, so the ids of seat 2 (4 to 6) are another
## residue of the period than those of seat 1 (1 to 3). Every row is attack-moving. The scan turn
## and the chase line-check turn are both `(tick + stagger) % 5`, so a unit takes its target and
## starts to chase in the same tick (a delay of 0), and the delay is the same for both seats; the
## scan on the id and the line check on the stagger gave seat 1 a delay of 4 and seat 2 one of 1
## (stagger minus id, modulo the period).
func _seat_world(impl: int) -> World:
	var world: World = Rig.data_world()
	for seat: int in [1, 2]:
		for lane: int in 3:
			var x: int = 6000 if seat == 1 else 10800
			world.add_unit(seat, Rig.RIFLE, x, 3000 + lane * 3000)
	for row: int in world.unit_count():
		world.order[row] = World.Order.ATTACK_MOVE
		world.goal_x[row] = 14000 if world.owner[row] == 1 else 2000
		world.goal_y[row] = world.pos_y[row]
	assert_array(world.stagger).is_equal([0, 1, 2, 0, 1, 2])
	assert_array(SimImpls.attach(world, impl, SimProbe.Phase.TARGETING)).is_empty()
	return world


func test_the_delay_from_acquiring_to_the_first_chase_line_check_is_the_same_for_both_seats(
	impl: int, _test_parameters := _both()
) -> void:
	var world: World = _seat_world(impl)
	var acquired: PackedInt32Array = PackedInt32Array([-1, -1, -1, -1, -1, -1])
	var chased: PackedInt32Array = PackedInt32Array([-1, -1, -1, -1, -1, -1])
	for _step: int in 12:
		Sim.step(world, [] as Array[Command])
		for row: int in 6:
			if acquired[row] < 0 and world.target[row] != 0:
				acquired[row] = world.tick - 1
			if chased[row] < 0 and world.nav_mode[row] == World.NavMode.CHASE:
				chased[row] = world.tick - 1
	for lane: int in 3:
		var one: int = lane
		var two: int = lane + 3
		assert_int(acquired[one]).is_greater(-1)
		assert_int(acquired[two]).is_equal(acquired[one])
		assert_int(chased[one]).is_greater(-1)
		assert_int(chased[two]).is_equal(chased[one])
		# Equal periods: the scan and the chase check share the tick.
		assert_int(chased[one]).is_equal(acquired[one])
		assert_int((acquired[one] + lane) % PERIOD).is_equal(0)


## Row 132: `size_match_state` (run by prepare) only grows the counter of spawns: a unit of an owner
## above `player_count` that spawned before prepare() keeps its count, and the next one gets the
## next ordinal (it used to cut the array to player_count + 1 and drop that count). A spawn raises
## `player_count` to its owner, so the setup lowers it again afterwards (a scenario with fewer
## players than the owners a hand-built World named).
func test_prepare_keeps_the_spawn_count_of_an_owner_above_the_player_count() -> void:
	var world: World = World.new()
	for _spawn: int in 3:
		world.add_unit(5, 0, 1000, 1000)
	world.player_count = 2
	assert_int(world.spawned[5]).is_equal(3)
	WorldLoad.size_match_state(world)
	assert_int(world.spawned.size()).is_greater(5)
	assert_int(world.spawned[5]).is_equal(3)
	world.add_unit(5, 0, 2000, 1000)
	assert_int(world.stagger[3]).is_equal(3)
	assert_array(world.spawned.slice(0, 3)).is_equal([0, 0, 0])
