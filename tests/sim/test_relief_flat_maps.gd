extends GdUnitTestSuite
## Flat maps behave exactly as before P681 (plan row P681, ADR 0055 section 15, exception 27): the
## seven existing scenarios are played for 600 ticks (the three perf arenas on their own orders, the
## three skirmish maps and the first tutorial with every mobile row of both players sent to the map
## centre at tick 0), and every section of the state hash but the header and the map is the digest
## that the base commit (before `height`, the two terrains and STATE_FORMAT 8) gave. So no row, rule
## or run moved: the re-pin of every golden is the header (the format number) and the map digest
## (the `height` array and the two longer terrain tables) and nothing else. `REST` was taken on
## `origin/main` at 7c33895d and the same run on this tree gives the same digests.

const SEED: int = 42
const TICKS: int = 600
## path -> the first 8 bytes of the SHA-256 of the int64 parts of sections 2 to the last (every
## section after the header and the map), as 16 hex digits, on the base commit.
const REST: Dictionary[String, String] = {
	"res://data/scenarios/perf_arena.tres": "34634c45655357f0",
	"res://data/scenarios/perf_bases.tres": "09ed90b88450de94",
	"res://data/scenarios/perf_air.tres": "d83eb8e3ed515133",
	"res://data/scenarios/skirmish_kestrel_flats.tres": "c1d47149a0e8545d",
	"res://data/scenarios/skirmish_curlew_crags.tres": "046da23a25af4977",
	"res://data/scenarios/skirmish_heron_fords.tres": "97f1e441d8d84cb5",
	"res://data/scenarios/tutorial_basics.tres": "4a910ca68d475133",
}


func test_every_section_but_the_header_and_the_map_is_what_the_base_commit_gave() -> void:
	for path: String in REST:
		var world: World = _play(path)
		assert_int(world.tick).override_failure_message(path).is_equal(TICKS)
		assert_str(_rest(world)).override_failure_message(path).is_equal(REST[path])


func test_the_header_and_the_map_part_moved_with_the_format_and_the_height_array() -> void:
	# What the re-pin changes: STATE_FORMAT is in the header, `height` and the terrain tables are
	# in the map digest. A flat map's height is all zeros, but the array is hashed all the same.
	var world: World = _play("res://data/scenarios/perf_arena.tres")
	assert_int(World.STATE_FORMAT).is_equal(9)  # 8 at P681; 9 since P701 (the section `mission`).
	assert_array(World.MAP_ARRAYS.slice(-1)).is_equal([&"height"])
	assert_int(world.height.size()).is_equal(world.map_cols * world.map_rows)
	for level: int in world.height:
		assert_int(level).is_equal(MapRelief.LOW)
	assert_int(world.terrain_ids.size()).is_equal(8)


## The sha-256 digest of the parts of sections 2 to the one before "mission" (P701 appended it;
## test_mission_no_drift pins it), first 16 hex digits.
func _rest(world: World) -> String:
	var ctx: HashingContext = HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(world.hash_parts().slice(2, -1).to_byte_array())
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
