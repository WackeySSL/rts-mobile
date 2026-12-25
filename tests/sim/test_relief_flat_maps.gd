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
## 31, which kept their index) are equal on `origin/main` at c0cb64e8 and on this tree, and the two
## new columns are all zeros. Re-taken for P852 (ADR 0063 section 12, exceptions 10 and 34): the
## row section `deploy_cell` joined after the exit pair and every later section moved up by one,
## so `REST` moved again; `ROWS` now spans the 32 row sections before it (indexes 2 to 33), taken
## on `origin/main` at 018eae4e and equal on this tree after 600 ticks of all seven scenarios.
## new columns are all zeros. P843 (exception 33 (a)) gave Basics player 1 a Signal Mast, a new
## row, so the Basics entries of `REST` and `ROWS` were re-taken on P843's tree (parent 018eae4e
## plus the mast; before: a0ab4069b9a5dead and ac841b6063e3f5e6); every other entry is unchanged.
## P852 merged with P843: the Basics entries re-taken on the merged tree (REST f644876f978ff43a,
## ROWS 2420eec6cb5725e7, equal on `origin/main` at a2443c9d with the mast).
## Re-taken for P812 (ADR 0061, exception 31): a mixed match starts its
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
## Re-pinned for P812 (exception 31, ADR 0061) on the tree with STATE_FORMAT 11 (P852). Before:
## REST perf_bases 24d59a00994f3ca9, kestrel 4ad5d8bc5c4bd446, curlew 4e8b3affdafdb0d2, heron
## 8f4037f825c7a4ce, tutorial_basics f644876f978ff43a; ROWS perf_bases 3f85d5d0c0e3ad6b, kestrel
## b1a6ff7964b02139, curlew 46227d7921778b12, heron e2ec44c7f28d3626, tutorial_basics
## 2420eec6cb5725e7.
## Re-pinned for P812 (exception 31, ADR 0061) on the tree with ECO2a. Before (main's): REST
## kestrel a0491564144c3f7a, curlew c6de008412fc8b60, heron 9558c5babdf124f2, tutorial_basics
## c3174dff59bb68ff; ROWS tutorial_basics 45dde4bd227b86e1 (the skirmish ROWS equal main's).
## Re-pinned for P825 (exception 36, ADR 0061 as amended 2026-12-01: whole fields, 100 %). The
## five cross scenarios' REST moved, perf_bases' and tutorial_basics' ROWS with it; the skirmish
## REST and Basics' ROWS are back at main's values before P812 (above), and perf_arena and perf_air
## (one kind) did not move. Before: REST perf_bases 188e3a7523eaa95f, kestrel 8105c4f8a0371526,
## curlew 15d0f94b3ce46d1c, heron 087dc88ba6a073b0, tutorial_basics 334c7709a052215f; ROWS
## perf_bases d45e55cb52d70249, tutorial_basics 33c6c632ab67aa26.
## Re-pinned for P697f (a layout re-pin, as P852's): STATE_FORMAT 12 adds the row sections
## "field_best", "field_stall" and "field_near" after "deploy_cell", so every later section's tag
## moved by three and REST moved on all seven maps. Each section's content hashed without its tag
## is equal to main's at 942d6ed85 at tick 600 on all seven, the header scalars and the map
## included; only the three new columns differ; ROWS did not move. Before: REST perf_arena
## 4f7769e243c7d81a, perf_bases 31b7836907aec081, perf_air 3f5a869996bf6e49, kestrel
## a0491564144c3f7a, curlew c6de008412fc8b60, heron 9558c5babdf124f2, tutorial_basics
## c3174dff59bb68ff.
## Re-pinned for P692 (exception 28, ADR 0055 section 15): `perf_bases` is no longer flat (a plateau
## with a ramp and woods a side). Its REST moved by the fog section alone (low ground does not see
## onto the plateaus); its ROWS did not move, so no run moved. Before: REST perf_bases
## 538252a54fc2c37b.

## Re-pinned for row 99 (FlowCache serves every working field an equal share of the slice; ADR 0008
## section 3's note), on top of the wall slide order: the three perf arenas and Heron Fords moved
## in both tables (REST and ROWS); the other two skirmish maps and Basics did not. Before, REST:
## perf_arena 7b73d34edcce6145, perf_bases d28002a269a3a938, perf_air 4d360f51ba7c8d9a, heron
## 3bc1100e14f7d2fa; ROWS: perf_arena aabfeb36b4f8b834, perf_bases 75767fbd51b0e729, perf_air
## 2afd004fd6f06d73, heron 6245bd2b42bc4131.
## Re-pinned for row 125 (neutral line-check stagger; STATE_FORMAT 13, line-check phase): the row
## column "stagger" joined the row sections after "field_near" and every later section is fed under
## an index one higher, so REST moved on all seven; ROWS moved on all seven too, because the
## DIRECT and engage line checks of every unit now fall on `(tick + stagger) % period` instead of
## `(tick + id) % period` (a run moved). The proof that the layout alone moves no row: with the
## three readers on the id again (a temporary switch) ROWS of all seven is the value it had before
## this note, and only REST differs. Before, REST: perf_arena 0a3ad051cc1cf5e6, perf_bases
## 83ab8d0d12c9d8ed, perf_air 7b287713fabac5dd, kestrel 1a98a8381ffef133, curlew
## 1200a87b9d91ba9c, heron 6b88841038d2f0ba, tutorial_basics f66f739842bda043; ROWS: perf_arena
## 8f1520a5d1f3923a, perf_bases 5bcd1ebc4b0df2a9, perf_air 895e668ce11afa77, kestrel
## 84d9427ef6d8f261, curlew 0ba24b0c62ea9653, heron 141440aa993009b9, tutorial_basics
## 45dde4bd227b86e1.
## Re-pinned for row 132 (retarget phase: the scan turn is `(tick + stagger) % period`, not the id):
## perf_arena, perf_bases, perf_air, Kestrel Flats and Basics moved in both tables (REST and ROWS:
## the runs moved); Curlew Crags and Heron Fords did not. Before, REST: perf_arena 6fc90c4a6830e7b6,
## perf_bases b770d3872fcea155, perf_air b390dff634e24f4f (main's, after row 131), kestrel
## 1afd6287a0c05441, tutorial_basics e705c103a5f13be5; ROWS: perf_arena a7bf710a23c81c49, perf_bases
## 1d44fda566c4ce72, perf_air 6502847b7c00ef6c (main's, after row 131), kestrel ae5a91e2d0504f82,
## tutorial_basics d8bb5173686dec90.
## Re-pinned for row 141 (the air arena's structural premise: a second Flight Yard per side at
## (14, 30) and (47, 30), a Torchjet queued per side at tick 420 and an attack-move at tick 730 in
## perf_air.tres, scenario data only, no rule change): only `perf_air` moved, REST
## bf11d5ce4d3124ca -> 791892e32669e91f and ROWS c8d25b9ccf152ee9 -> 33d8678bafaad9bf (the rows of
## the two yards, the two new Torchjets and everything the run does after them); the other six did
## not move.
## Re-pinned for row 136 (Harvest and Mend turns on `(tick + stagger) % period`, not the id): only
## `perf_bases` and `tutorial_basics` moved in both tables (the runs with harvesters and mending
## buildings); the other five did not. Before, REST: perf_bases 5ba7700016aa3f5d, tutorial_basics
## 2edd1d4de32422cf; ROWS: perf_bases 9637212abd1ba5f0, tutorial_basics b923636e0ad21341.
## Re-pinned for row 245 (the halls require the refinery): only `tutorial_basics` moved, a relabel
## of its type indices (test_mission_no_drift says why; only the `type_index` section differs).
## REST b193967d302438b9 -> c991bbf8d1355323, ROWS e1260a95d9eb249f -> e292fb84c601baa9.
## Re-pinned for row 255 (tread contact on, exception 37): only `tutorial_basics` moved; the march
## to the centre runs squads over. REST c991bbf8d1355323 -> 95e3742fe36766b6, ROWS e292fb84c601baa9
## -> 5b0ab9d47667b897.
const SEED: int = 42
## The row sections P791 added: all zeros on these maps.
const EXIT_COLUMNS: Array[StringName] = [&"exit_left", &"exit_dir"]
## The row section P852 added: all zeros on these maps (with the exit pair, it must stay so).
const DEPLOY_COLUMNS: Array[StringName] = [&"exit_left", &"exit_dir", &"deploy_cell"]
const TICKS: int = 600
## path -> the first 8 bytes of the SHA-256 of the int64 parts of sections 2 to the last (every
## section after the header and the map), as 16 hex digits, on the base commit.
const REST: Dictionary[String, String] = {
	"res://data/scenarios/perf_arena.tres": "763a9306196a6707",
	"res://data/scenarios/perf_bases.tres": "6873e27ce9bb5e91",
	"res://data/scenarios/perf_air.tres": "791892e32669e91f",
	"res://data/scenarios/skirmish_kestrel_flats.tres": "5f00a9da33966a05",
	"res://data/scenarios/skirmish_curlew_crags.tres": "d5fb596bbeb94680",
	"res://data/scenarios/skirmish_heron_fords.tres": "5fdcf0c32bdb2c46",
	"res://data/scenarios/tutorial_basics.tres": "95e3742fe36766b6",
}
## path -> the same digest of the parts of sections 2 to 33 only (the 32 row columns before P852,
## the exit pair included), equal on `origin/main` at 018eae4e and on P852's tree: the proof that
## no run moved. ECO2a (Facet data: the Linemen's own rifle hits 15, Torque 600 hp) re-took both
## digests of the three skirmish maps and Basics, where Facet units fight; the perf arenas held.
## Re-pinned for the wall slide order (2026-12-09, ADR 0008 section 4 note): only `perf_air` moved,
## REST 0d2cb2fc820d7e47 -> 4d360f51ba7c8d9a and ROWS 14b8f2cca9de0d62 -> 2afd004fd6f06d73 (a unit
## at a convex corner keeps the axis crossed first, a tie stays); the other six did not move.
## Re-pinned for row 131 (the air arena's premise: its two Burst Stacks stand at (28, 33) and
## (35, 33) in perf_air.tres, scenario data only, no rule change): only `perf_air` moved, REST
## 3dc2439d267fe84a -> b390dff634e24f4f and ROWS 3730927a089b5639 -> 6502847b7c00ef6c (the rows
## of the two stacks and everything the run does after them); the other six did not move.
## Re-pinned for row 145 (coincident tie: two units on one point split by the stagger, turned over
## in the far half of a half-turn map, not by the row): only `perf_bases` moved, REST
## 859e7f24d3194e7f -> 6873e27ce9bb5e91 and ROWS 1563ec684c5ec268 -> a0b8ae5443033fc8 (a tanker pair
## on a refinery's dock in the far half); the other six did not move. With the tie put back on the
## row, both are the Before values again.
const ROWS: Dictionary[String, String] = {
	"res://data/scenarios/perf_arena.tres": "5d0e080ee948755d",
	"res://data/scenarios/perf_bases.tres": "a0b8ae5443033fc8",
	"res://data/scenarios/perf_air.tres": "33d8678bafaad9bf",
	"res://data/scenarios/skirmish_kestrel_flats.tres": "977c3bad19a1b897",
	"res://data/scenarios/skirmish_curlew_crags.tres": "cdfea9804893c9d4",
	"res://data/scenarios/skirmish_heron_fords.tres": "3b7bce440d6ae6fc",
	"res://data/scenarios/tutorial_basics.tres": "5b0ab9d47667b897",
}


func test_every_section_but_the_header_and_the_map_is_what_the_base_commit_gave() -> void:
	for path: String in REST:
		var world: World = _play(path)
		assert_int(world.tick).override_failure_message(path).is_equal(TICKS)
		assert_str(_rest(world)).override_failure_message(path).is_equal(REST[path])
		assert_str(_digest(world, 2, 34)).override_failure_message(path).is_equal(ROWS[path])
		for column: StringName in DEPLOY_COLUMNS:
			var values: PackedInt32Array = world.get(column)
			assert_int(values.count(0)).override_failure_message(path).is_equal(values.size())


func test_the_header_and_the_map_part_moved_with_the_format_and_the_height_array() -> void:
	# What the re-pin changes: STATE_FORMAT is in the header, `height` and the terrain tables are
	# in the map digest. A flat map's height is all zeros, but the array is hashed all the same.
	var world: World = _play("res://data/scenarios/perf_arena.tres")
	assert_int(World.STATE_FORMAT).is_equal(13)  # 8 P681, 9 P791, ...; 13 row 125.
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
