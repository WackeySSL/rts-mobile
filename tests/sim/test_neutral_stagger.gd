extends GdUnitTestSuite
## Row 125 (ADR 0008 note 2026-12-09, "neutral line-check stagger"; STATE_FORMAT 13): a unit's
## line-check turn is `(tick + stagger) % line_check_period_ticks`, where `stagger` is its ordinal
## among its owner's spawns (`spawned[owner]`), not its global id. The seats of a mirrored setup so
## have the same phases, whatever the ids are. Fixed seed, integer ticks, literal numbers.

const GridWorld: GDScript = preload("res://tests/sim/support/grid_world.gd")
const Transpose: GDScript = preload("res://tests/sim/support/transpose_world.gd")

const PERIOD: int = 5
## The seats' goals, transposed tiles (29, 34) and (34, 29) in milli-tiles, on the central plateau.
const GOALS: Array[Vector2i] = [Vector2i(29500, 34500), Vector2i(34500, 29500)]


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
