extends GdUnitTestSuite
## Flat maps behave exactly as before P681 (plan row P681, ADR 0055 section 15, exception 27): the
## seven existing scenarios are played for 600 ticks (the three perf arenas on their own orders, the
## three skirmish maps and the first tutorial with every mobile row of both players sent to the map
## centre at tick 0), and every section of the state hash but the header and the map is the digest
## that the base commit (before `height`, the two terrains and STATE_FORMAT 8) gave. So no row, rule
## or run moved: the re-pin of every golden is the header (the format number) and the map digest
## (the `height` array and the two longer terrain tables) and nothing else. `REST` was taken on
## `origin/main` at 7c33895d and the same run on this tree gives the same digests. Re-taken for
## P791 (ADR 0060 section 2, exceptions 10 and 32): the two drive-out row sections joined, and every
## section after the rows is fed under an index two higher, so `REST` moved; it was taken on this
## tree. That P791 moved no run is `ROWS`: the parts of the 30 row sections before it (indexes 2 to
## new columns are all zeros. Re-taken for P812 (ADR 0061, exception 31): a mixed match starts its
## ore at 40 and harvests by kind, so `REST` of the five mixed scenarios moved (the ore section),
## and the rows of `perf_bases` (its fields are 4 x 3) and `tutorial_basics` (its harvesters work
## other cells) moved with it; `ROWS` of the three skirmish maps and both mirror-free arenas
## (`perf_arena`, `perf_air`: one kind, `ore_mixed` 0) are as before. P843 (exception 33 (a)) gave
## Basics player 1 a Signal Mast, a new row, so the Basics entries of `REST` and `ROWS` were
## re-taken on P843's tree (parent 018eae4e plus the mast; before: a0ab4069b9a5dead and
## ac841b6063e3f5e6); every other entry is unchanged.
## Re-pinned for P812 (exception 31, ADR 0061) on the tree with P796 and P843. Before: REST
## tutorial_basics dad59b5dcc457489 and ROWS tutorial_basics 692ad504a9b1b61d; the skirmish REST
## were 816c77bbd8e99a33, 9b5e4dc879a9d638 and 545f4cfd64ff332b (main's), now the P812 values above.

const SEED: int = 42
## The row sections P791 added: all zeros on these maps.
const EXIT_COLUMNS: Array[StringName] = [&"exit_left", &"exit_dir"]
const TICKS: int = 600
## path -> the first 8 bytes of the SHA-256 of the int64 parts of sections 2 to the last (every
## section after the header and the map), as 16 hex digits, on the base commit.
const REST: Dictionary[String, String] = {
	"res://data/scenarios/perf_arena.tres": "10244caf5d504167",
	"res://data/scenarios/perf_bases.tres": "7d64ef2f53c686d1",
	"res://data/scenarios/perf_air.tres": "d344ffa199ab5478",
	"res://data/scenarios/skirmish_kestrel_flats.tres": "6a3faa5412392c5b",
	"res://data/scenarios/skirmish_curlew_crags.tres": "82108be008ca226b",
	"res://data/scenarios/skirmish_heron_fords.tres": "6b5740642d731f45",
	"res://data/scenarios/tutorial_basics.tres": "b48ec3ab27087d6c",
}
## path -> the same digest of the parts of sections 2 to 31 only (the row columns before P791),
## equal on `origin/main` at c0cb64e8 and on P791's tree.
const ROWS: Dictionary[String, String] = {
	"res://data/scenarios/perf_arena.tres": "11a963df99c68803",
	"res://data/scenarios/perf_bases.tres": "0bfc92e4f0936377",
	"res://data/scenarios/perf_air.tres": "9d66cbcf826b225b",
	"res://data/scenarios/skirmish_kestrel_flats.tres": "f1d43a3a58137470",
	"res://data/scenarios/skirmish_curlew_crags.tres": "89ceaf78a58b1656",
	"res://data/scenarios/skirmish_heron_fords.tres": "5a668344a0c115ff",
	"res://data/scenarios/tutorial_basics.tres": "30324b43e3f8b21c",
}


func test_every_section_but_the_header_and_the_map_is_what_the_base_commit_gave() -> void:
	for path: String in REST:
		var world: World = _play(path)
		assert_int(world.tick).override_failure_message(path).is_equal(TICKS)
		assert_str(_rest(world)).override_failure_message(path).is_equal(REST[path])
		assert_str(_digest(world, 2, 32)).override_failure_message(path).is_equal(ROWS[path])
		for column: StringName in EXIT_COLUMNS:
			var values: PackedInt32Array = world.get(column)
			assert_int(values.count(0)).override_failure_message(path).is_equal(values.size())


func test_the_header_and_the_map_part_moved_with_the_format_and_the_height_array() -> void:
	# What the re-pin changes: STATE_FORMAT is in the header, `height` and the terrain tables are
	# in the map digest. A flat map's height is all zeros, but the array is hashed all the same.
	var world: World = _play("res://data/scenarios/perf_arena.tres")
	assert_int(World.STATE_FORMAT).is_equal(10)  # 8 at P681, 9 at P791; 10 since P701 (`mission`).
	assert_array(World.MAP_ARRAYS.slice(-1)).is_equal([&"height"])
	assert_int(world.height.size()).is_equal(world.map_cols * world.map_rows)
	for level: int in world.height:
		assert_int(level).is_equal(MapRelief.LOW)
	assert_int(world.terrain_ids.size()).is_equal(8)


## The sha-256 digest of the parts of sections 2 to the one before "mission" (P701 appended it;
## test_mission_no_drift pins it), first 16 hex digits.
func _rest(world: World) -> String:
	return _digest(world, 2, World.hash_section_names().size() - 1)


## The sha-256 digest of the parts of sections `from` to `to` - 1, first 16 hex digits.
func _digest(world: World, from: int, to: int) -> String:
	var ctx: HashingContext = HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(world.hash_parts().slice(from, to).to_byte_array())
	return ctx.finish().hex_encode().left(16)


@warning_ignore("integer_division")
func _play(path: String) -> World:
	var scenario: ScenarioDef = load(path) as ScenarioDef
	var world: World = World.from_scenario(scenario, DetRandom.create(SEED, DetRandom.STREAM_SIM))
	var loop: MatchLoop = MatchLoop.create(scenario, path, SEED, world)
	var queued: Array[Command] = []
	if path.contains("skirmish") or path.contains("tutorial"):
		for player: int in [1, 2]:
			var ids: PackedInt32Array = PackedInt32Array()
			for row: int in world.unit_count():
				if world.owner[row] == player and world.type_speed[world.type_index[row]] > 0:
					ids.append(world.unit_id[row])
			if not ids.is_empty():
				queued.append(Command.move(player, ids, world.map_w / 2, world.map_h / 2))
	for _tick: int in TICKS:
		loop.step(world, queued)
		queued = []
	return world
