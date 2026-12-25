extends GdUnitTestSuite
## A World without a mission behaves exactly as before P701 (plan row P701, ADR 0056 section 9,
## exceptions 10 and 29): the seven existing scenarios are played for 600 ticks (the three perf
## arenas on their own orders, the three skirmish maps and the first tutorial with every mobile row
## of both players sent to the map centre at tick 0), and every section of the state hash but the
## header and the new section `mission` is the digest that the base commit (before the mission
## tables and STATE_FORMAT 10) gave. So no row, rule or run moved: the re-pin of every golden is the
## header (the format number) and the `mission` section, and nothing else. `BEFORE` was taken on
## `origin/main` at 7e9afeba (sections 1 to the last there, after P791's exit columns, STATE_FORMAT
## 9), and the same run on this tree gives the same digests (first taken at 397f96f9 and 64dc19e9,
## before P791). Re-taken for P852 (exceptions 10 and 34, STATE_FORMAT 11): `deploy_cell` joined the
## row sections and every later section is fed under an index one higher, so `BEFORE` moved; that no
## run moved is test_relief_flat_maps' `ROWS`, equal on `origin/main` at 018eae4e.
## before P791). P843 (plan 2026-11-30-radar-and-satellite, exception 33 (a)) gave Basics player 1
## a Signal Mast, a new row, so the Basics entry was re-taken on P843's tree (parent 018eae4e plus
## the mast; before: cbdaf54f79b7a1cc); every other entry is unchanged. P852 merged with P843:
## the Basics entry re-taken on the merged tree (97ad5558ec8adda8 before).
## Re-pinned for P812 (plan exception 31, ADR 0061 sections 3 and 4): the five cross-match scenarios
## (perf_bases, the three skirmish maps and tutorial_basics) have their ore at 40 a cell and each
## tanker takes only its own kind, so their economy and the digest moved; the perf arena and the
## air arena (one kind) did not. Before: perf_bases 06e4fdeeb10dbf84, kestrel 0cc94f9e1eb440ff,
## curlew 011f6a044e978af8, heron f6049753519e5bd6, tutorial_basics cbdaf54f79b7a1cc.
## Re-pinned for P812 (exception 31, ADR 0061) on the tree with P796 and P843. Before:
## perf_bases 06e4fdeeb10dbf84, kestrel 0cc94f9e1eb440ff, curlew 011f6a044e978af8, heron
## f6049753519e5bd6, tutorial_basics 2f1cbbaebf17fc34.
## Re-pinned for P812 (exception 31, ADR 0061) on the tree with STATE_FORMAT 11 (P852). Before:
## perf_bases a74f85d74d556525,
## kestrel 3b5ef71f54b92812, curlew 664d16725df3722d, heron f8ac1dc72413965a, tutorial_basics
## acd96011236018ad.
## Linemen's own rifle hits 15, Torque 600 hp) re-took the four entries with Facet units in them
## (before: 3b5ef71f54b92812, 664d16725df3722d, f8ac1dc72413965a, acd96011236018ad); the three
## perf arenas, which read `data/dev/arena/`, did not move.
## Re-pinned for P812 (exception 31, ADR 0061) on the tree with ECO2a. Before (main's): kestrel
## 2ddaa31d1a3138d5, curlew e47d84f5e338d787, heron 3442a3ba8b5bd627, tutorial_basics
## 3796468faaf0e4de.
## Re-pinned for P825 (exception 36, ADR 0061 as amended 2026-12-01: whole fields, 100 %): the
## five cross scenarios moved; the skirmish maps and Basics are back at main's values before P812
## (above), and the perf arena and the air arena (one kind) did not move. Before: perf_bases
## 7bbf6f035c1392b0, kestrel 9f0b73a31c47e494, curlew d9e96c40b13b8160, heron d6b3b0e8f50c7827,
## tutorial_basics 3c9a4e349289f558.

## Re-taken for P697f (STATE_FORMAT 12): "field_best", "field_stall" and "field_near" joined the
## row sections after "deploy_cell" and every later section is fed under an index three higher, so
## `BEFORE` moved on all seven; that no run moved is test_relief_flat_maps' `ROWS` and its note
## (every old section's content equal to main's at 942d6ed85). Before: perf_arena cf9904460b68a99d,
## perf_bases 3e21c82519633d08, perf_air aecb7d8112dcd0c9, kestrel 2ddaa31d1a3138d5, curlew
## e47d84f5e338d787, heron 3442a3ba8b5bd627, tutorial_basics 3796468faaf0e4de.
## Re-pinned for the wall slide order (2026-12-09, ADR 0008 section 4 note): only perf_air moved,
## 24470511e683414b -> 127bc2b2bf46ba28; the other six entries did not move.
## Re-pinned for row 99 (FlowCache serves every working field an equal share of the slice; ADR 0008
## section 3's note), on top of the wall slide order: the three perf arenas and Heron Fords moved,
## the other two skirmish maps and Basics did not. Before: perf_arena a848fcdf0261df36, perf_bases
## 021ee985fcab7a28, perf_air 127bc2b2bf46ba28, heron 2eed109aa3116f31.
## Re-pinned for row 125 (neutral line-check stagger; STATE_FORMAT 13, line-check phase): the row
## column "stagger" and the player array "spawned" joined the hash, and every unit's line checks
## moved to `(tick + stagger) % period` (the runs moved: test_relief_flat_maps' ROWS), so `BEFORE`
## moved on all seven. Before: perf_arena ba24f6b4a781220c, perf_bases f4c65dfa1ab3e449, perf_air
## cd022089d95551e6, kestrel 79dc883f5c3e3022, curlew fbf7acc9c7075c75, heron 224675c45c7ab9a1,
## tutorial_basics 1b0c83cf0d519802.
## Re-pinned for row 131 (the air arena's premise: its two Burst Stacks stand at (28, 33) and
## (35, 33) in perf_air.tres, scenario data only): only perf_air moved, 7d6a8eed378dd295 ->
## 8df2aa3ae411478a.
const SEED: int = 42
const TICKS: int = 600
## Re-pinned for P692 (exception 28, ADR 0055 section 15): `perf_bases` has relief, so its map and
## fog sections moved and no row did (test_relief_flat_maps' ROWS). Before: perf_bases
## 94ea80cbc61e1d8f.
## Re-pinned for row 132 (retarget phase: the scan turn is the stagger, not the id): perf_arena,
## perf_bases, perf_air, Kestrel Flats and Basics moved (the runs: test_relief_flat_maps' ROWS moved
## with them); Curlew Crags and Heron Fords did not. Before: perf_arena 015d1e9b2b9aa6a0, perf_bases
## 6d841d4f23cfbaf0, perf_air 8df2aa3ae411478a (main's, after row 131), kestrel
## 7495fadfb98d3164, tutorial_basics 22c3a46a2f50bb99.
## Re-pinned for row 141 (the air arena's structural premise: two more Flight Yards, two queued
## Torchjets and a second attack-move in perf_air.tres, scenario data only): only perf_air moved,
## f9a3796f83770cd2 -> 496f727fee193bde.
## Re-pinned for row 136 (Harvest and Mend turns on the stagger, not the id): perf_bases and
## tutorial_basics moved (the runs: test_relief_flat_maps' tables moved with them); the other five
## did not. Before: perf_bases 0f31f9bfa95f10fa, tutorial_basics c767a901218a926d.
## Re-pinned for row 145 (coincident tie on the stagger, not the row): only perf_bases moved (the
## run: test_relief_flat_maps' tables moved with it), 0fc756fad1057db0 -> 03e1d529870a3393.
## Re-pinned for row 245 (the halls require the refinery): only tutorial_basics moved, a relabel:
## the Crew Hall that Basics spawns for player 2 now requires the Salt Hall, so the loader adds the
## Salt Hall right after it and later types load one place on. Only the `type_index` section moves;
## every row's type by name, position and hp after the 600 ticks are equal. d3969a4430df05eb ->
## 709f36653517b0fb.
## Re-pinned for row 255 (tread contact on, exception 37): only tutorial_basics moved; this test
## marches every unit into the centre, where vehicles run squads over. 709f36653517b0fb ->
## 240abeb168bc1815.
## path -> the first 8 bytes of the SHA-256 of the int64 parts of sections 1 (the map) to "mines",
## as 16 hex digits, on the base commit.
const BEFORE: Dictionary[String, String] = {
	"res://data/scenarios/perf_arena.tres": "f28168c64e96feb9",
	"res://data/scenarios/perf_bases.tres": "03e1d529870a3393",
	"res://data/scenarios/perf_air.tres": "496f727fee193bde",
	"res://data/scenarios/skirmish_kestrel_flats.tres": "0fef7c8c24a3955f",
	"res://data/scenarios/skirmish_curlew_crags.tres": "4dec019311366745",
	"res://data/scenarios/skirmish_heron_fords.tres": "25bb4e3b5f34e6a2",
	"res://data/scenarios/tutorial_basics.tres": "240abeb168bc1815",
}


func test_every_section_but_the_header_and_the_mission_is_what_the_base_commit_gave() -> void:
	for path: String in BEFORE:
		var world: World = _play(path)
		assert_int(world.tick).override_failure_message(path).is_equal(TICKS)
		assert_str(_middle(world)).override_failure_message(path).is_equal(BEFORE[path])
		assert_int(world.mission_period).override_failure_message(path).is_equal(0)


## What the re-pin changes: STATE_FORMAT is in the header, and "mission" is the one new section,
## last, after "mines"; without a mission it holds empty blocks and `mission_allowed`, all 1.
func test_the_header_and_the_mission_section_are_what_moved() -> void:
	assert_int(World.STATE_FORMAT).is_equal(13)  # 10 at P701; 11 P852; 12 P697f; 13 row 125.
	assert_int(World.HASH_OTHER_SECTIONS).is_equal(10)
	var names: PackedStringArray = World.hash_section_names()
	assert_array(names.slice(-2)).is_equal(["mines", "mission"])
	var world: World = _play("res://data/scenarios/perf_arena.tres")
	assert_int(world.mission_allowed.size()).is_equal(
		(world.player_count + 1) * world.type_ids.size()
	)
	assert_int(world.mission_allowed.count(1)).is_equal(world.mission_allowed.size())


## The sha-256 digest of the parts of sections 1 to "mines", first 16 hex digits.
func _middle(world: World) -> String:
	var ctx: HashingContext = HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(world.hash_parts().slice(1, -1).to_byte_array())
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
