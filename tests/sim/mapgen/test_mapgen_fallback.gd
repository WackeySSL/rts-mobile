extends GdUnitTestSuite
## The fallback recipe never returns no map (B11). Built with woods and hamlets, its checks could
## fail: a tree or a house put a safe ore field past `ore_safe_dist`, or walled a cell into ring 1.
## Before B11, kestrel_flats with the transpose at 48 and seed 42 came back with "a seat has too few
## safe ore fields", and a scan of 3,600 fallbacks (3 types, both symmetries, 3 sizes, seeds 0-199)
## found 173 such; B11 built those again bare: the starts and the ore only.
## B11b places the ore after the woods and hamlets, measured over them. A scan of 1,800 fallbacks
## (3 types, both symmetries, 3 sizes, seeds 0-99) found no bare build left (before: 12 of the 300
## at 48 and seeds 0-49, 9 short of safe ore and 3 in ring 1). The bare build stays as a stopgap:
## a preset with four times the woods still needs it.

## The first builds that fail on the small grid below, which go bare. Counted, not assumed: a
## change that brings one back fails here and names it.
const BARE_MAX: int = 0


func _terrain() -> TerrainSetDef:
	return load("res://data/terrain/standard.tres")


func _rules() -> RulesDef:
	return load("res://data/rules.tres")


func _preset(type: String, symmetry: int) -> MapGenPresetDef:
	var preset: MapGenPresetDef = load("res://data/mapgen/%s.tres" % type).duplicate()
	preset.symmetry = symmetry
	return preset


func _fallback(preset: MapGenPresetDef, size: int, map_seed: int) -> MapGen.Result:
	var spec: MapSpec = MapGen.spec_for(map_seed, preset.id, size)
	var rng: DetRandom = DetRandom.create(map_seed, DetRandom.STREAM_MAPGEN)
	return MapGen._fallback(spec, preset, rng, _terrain(), _rules())


## The first build of the fallback alone (before any bare one), from the same stream.
func _first(preset: MapGenPresetDef, size: int, map_seed: int) -> MapGen.Result:
	var spec: MapSpec = MapGen.spec_for(map_seed, preset.id, size)
	var rng: DetRandom = DetRandom.create(map_seed, DetRandom.STREAM_MAPGEN)
	return MapGen._flat(spec, preset, rng, _terrain(), _rules())


## Re-pinned for B11b: seed 9 at the shipped woods passes now; twelve clusters (four times the
## shipped three) and seed 0 still crowd the safe ore out, so the bare build is reached.
## Re-pinned for P697c: every safe field now tries each tile of its reach, so twelve and twenty
## clusters leave every seat its ore; thirty (ten times the shipped three) and seed 0 wall the
## starts apart, so the bare build is still reached.
func test_a_fallback_its_woods_break_is_built_again_bare_and_valid() -> void:
	var preset: MapGenPresetDef = _preset("kestrel_flats", MapRelief.SYM_TRANSPOSE)
	preset.wood_clusters = 30
	assert_bool(_first(preset, 48, 0).ok).is_false()
	var result: MapGen.Result = _fallback(preset, 48, 0)
	assert_bool(result.ok).is_true()
	assert_bool(result.fallback).is_true()
	assert_array(result.problems).is_empty()
	assert_int(result.ground.count(MapFeatures.WOODS)).is_equal(0)
	assert_int(result.ground.count(MapFeatures.HOUSE)).is_equal(0)
	assert_int(result.starts.size()).is_equal(2)
	assert_int(result.ground.count(MapFeatures.ORE)).is_greater(0)
	var map: MapDef = MapCheck.map_of(result, preset, _terrain())
	assert_array(map.validate(_rules(), result.starts)).is_empty()
	var again: MapGen.Result = _fallback(preset, 48, 0)
	assert_array(again.ground).is_equal(result.ground)


func test_a_fallback_that_passes_keeps_its_woods_and_hamlets() -> void:
	# Seed 9 went bare before B11b; with the ore after the decor it passes and keeps its woods.
	var result: MapGen.Result = _fallback(_preset("kestrel_flats", MapRelief.SYM_TRANSPOSE), 48, 9)
	assert_bool(result.ok).is_true()
	assert_int(result.ground.count(MapFeatures.WOODS)).is_greater(0)
	assert_int(result.ground.count(MapFeatures.HOUSE)).is_greater(0)


func test_every_fallback_of_a_small_grid_is_valid() -> void:
	var failed: Array[String] = []
	for type: String in ["kestrel_flats", "map_2", "map_3"]:
		for symmetry: int in [MapRelief.SYM_TRANSPOSE, MapRelief.SYM_HALF_TURN]:
			for map_seed: int in [9, 34, 42, 53, 59, 108]:
				var result: MapGen.Result = _fallback(_preset(type, symmetry), 48, map_seed)
				if not result.ok:
					failed.append("%s/%d seed %d: %s" % [type, symmetry, map_seed, result.problems])
	assert_array(failed).is_empty()


## B11b: the decor no longer pushes a safe field out. On the shipped presets no first build of the
## grid fails short of safe ore, and the bare builds are counted against `BARE_MAX`.
func test_the_decor_leaves_every_seat_its_safe_ore() -> void:
	var short: Array[String] = []
	var bare: Array[String] = []
	for type: String in ["kestrel_flats", "map_2", "map_3"]:
		for symmetry: int in [MapRelief.SYM_TRANSPOSE, MapRelief.SYM_HALF_TURN]:
			for map_seed: int in 20:
				var first: MapGen.Result = _first(_preset(type, symmetry), 48, map_seed)
				var label: String = "%s/%d seed %d" % [type, symmetry, map_seed]
				if not first.ok:
					bare.append("%s: %s" % [label, first.problems])
				if first.problems.has("a seat has too few safe ore fields"):
					short.append(label)
	assert_array(short).is_empty()
	assert_int(bare.size()).override_failure_message("\n".join(bare)).is_less_equal(BARE_MAX)


## The ore is measured over the woods: a wood wall across the way home is walked round, so a field
## placed behind it is still within `ore_safe_dist` by the ground distance MapCheck takes.
func test_ore_is_placed_by_the_distance_over_the_woods() -> void:
	var preset: MapGenPresetDef = _preset("kestrel_flats", MapRelief.SYM_TRANSPOSE)
	preset.wood_clusters = 12
	for map_seed: int in [1, 2, 3, 4, 5]:
		var result: MapGen.Result = _first(preset, 48, map_seed)
		assert_int(result.ground.count(MapFeatures.WOODS)).is_greater(0)
		assert_array(result.problems).is_empty()
