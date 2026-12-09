extends GdUnitTestSuite
## World v9, the drive-out's state (plan row P791, ADR 0060 section 2, exceptions 10 and 32): the
## row columns `exit_left` and `exit_dir` end ROW_ARRAYS, sit in no other shape list, start at 0
## on every new row, feed the state hash, and are copied into the view's snapshot. Nothing writes
## them yet (P792 does), so a whole arena match keeps them at 0. Compaction and the snapshot's
## column-by-column equality are proven for every column in test_removal and
## test_match_snapshot. Numbers are literals, so no data file can agree with a wrong rule.

const ARENA_PATH: String = "res://data/scenarios/perf_arena.tres"
const SEED: int = 42
const COLUMNS: Array[StringName] = [&"exit_left", &"exit_dir"]


func test_the_layout_version_and_the_two_columns_are_the_contract() -> void:
	# 9 at P791; 10 at P701 (`mission`); 11 at P852; 12 since P697f (`field_best`, `field_stall`,
	# `field_near`).
	assert_int(World.STATE_FORMAT).is_equal(13)
	assert_int(World.ROW_ARRAYS.size()).is_equal(37)
	assert_array(World.ROW_ARRAYS.slice(-8, -5)).is_equal([&"stance", &"exit_left", &"exit_dir"])
	var names: PackedStringArray = World.hash_section_names()
	assert_array(names.slice(-15, -13)).is_equal(["exit_left", "exit_dir"])
	assert_int(names.size()).is_equal(World.ROW_ARRAYS.size() + World.HASH_OTHER_SECTIONS)
	var lists: Array = [World.TYPE_ARRAYS, World.WEAPON_ARRAYS, World.PROJECTILE_ARRAYS]
	lists.append_array([World.MAP_ARRAYS, World.SCRATCH_ARRAYS, World.RUNTIME_ARRAYS])
	lists.append_array([World.PLAYER_ARRAYS, World.ORE_ARRAYS, World.GHOST_ARRAYS])
	lists.append_array([World.DERIVED_ARRAYS, World.SETUP_ARRAYS, World.PAD_ARRAYS])
	lists.append_array([World.UPGRADE_ARRAYS, World.PASSENGER_ARRAYS, World.MINE_ARRAYS])
	lists.append_array([World.MINE_SEEN_ARRAYS])
	for column: StringName in COLUMNS:
		for list: Array in lists:
			assert_bool(list.has(column)).override_failure_message(column).is_false()
		assert_int(typeof(World.new().get(column))).is_equal(TYPE_PACKED_INT32_ARRAY)
		assert_bool(MatchSnapshot.COPIED.has(column)).override_failure_message(column).is_true()


## Every new row starts free with a shut door, one entry per row in step with `unit_id`.
func test_a_new_row_starts_at_zero_in_both_columns() -> void:
	var world: World = World.new()
	world.prepare()
	for _i: int in 3:
		world.add_unit(0, 0, 2000, 2000)
	for column: StringName in COLUMNS:
		assert_array(world.get(column)).override_failure_message(column).is_equal([0, 0, 0])


## A change in either column alone changes the state hash, and its own section's digest only.
func test_each_column_feeds_the_state_hash() -> void:
	var world: World = World.new()
	world.prepare()
	world.add_unit(0, 0, 2000, 2000)
	world.add_unit(0, 0, 4000, 2000)
	var base: int = world.state_hash()
	var sections: PackedStringArray = World.hash_section_names()
	var before: PackedInt64Array = WorldHash.hash_parts(world)
	for column: StringName in COLUMNS:
		var values: PackedInt32Array = world.get(column)
		values[1] = 3
		world.set(column, values)
		assert_int(world.state_hash()).override_failure_message(column).is_not_equal(base)
		var after: PackedInt64Array = WorldHash.hash_parts(world)
		var moved: PackedStringArray = PackedStringArray()
		for at: int in sections.size():
			if after[at] != before[at]:
				moved.append(sections[at])
		assert_array(moved).is_equal([str(column)])
		values[1] = 0
		world.set(column, values)
		assert_int(world.state_hash()).is_equal(base)


## The snapshot copies both columns as they are, not views of the World's arrays.
func test_the_snapshot_copies_both_columns() -> void:
	var world: World = World.new()
	world.prepare()
	world.add_unit(0, 0, 2000, 2000)
	world.add_unit(0, 0, 4000, 2000)
	world.exit_left[0] = 5
	world.exit_dir[0] = 2
	world.exit_left[1] = 1
	var snap: MatchSnapshot = MatchSnapshot.new()
	snap.capture(world, null)
	assert_array(snap.exit_left).is_equal([5, 1])
	assert_array(snap.exit_dir).is_equal([2, 0])
	world.exit_left[0] = 0
	assert_array(snap.exit_left).is_equal([5, 1])


## Nothing writes the columns before P792: the arena's 300 ticks of fighting leave every row at 0.
func test_the_arena_keeps_both_columns_at_zero_for_300_ticks() -> void:
	var scenario: ScenarioDef = load(ARENA_PATH) as ScenarioDef
	var world: World = World.from_scenario(scenario, DetRandom.create(SEED, DetRandom.STREAM_SIM))
	var loop: MatchLoop = MatchLoop.create(scenario, ARENA_PATH, SEED, world)
	var none: Array[Command] = []
	for _tick: int in 300:
		loop.step(world, none)
		for column: StringName in COLUMNS:
			var values: PackedInt32Array = world.get(column)
			assert_int(values.count(0)).override_failure_message(column).is_equal(values.size())
