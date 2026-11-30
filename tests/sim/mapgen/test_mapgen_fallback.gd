extends GdUnitTestSuite
## The fallback recipe never returns no map (B11). Built with woods and hamlets, its checks can
## fail: a tree or a house puts a safe ore field past `ore_safe_dist`, or walls a cell into ring 1.
## Before B11, kestrel_flats with the transpose at 48 and seed 42 came back with "a seat has too few
## safe ore fields", and a scan of 3,600 fallbacks (3 types, both symmetries, 3 sizes, seeds 0-199)
## found 173 such. It is now built again bare: the starts and the ore only. With P815's 4 x 3 fields
## seed 9 is such a case (its first build fails the same way).


func _terrain() -> TerrainSetDef:
	return load("res://data/terrain/standard.tres")


func _rules() -> RulesDef:
	return load("res://data/rules.tres")


func _fallback(type: String, symmetry: int, size: int, map_seed: int) -> MapGen.Result:
	var preset: MapGenPresetDef = load("res://data/mapgen/%s.tres" % type).duplicate()
	preset.symmetry = symmetry
	var spec: MapSpec = MapGen.spec_for(map_seed, preset.id, size)
	var rng: DetRandom = DetRandom.create(map_seed, DetRandom.STREAM_MAPGEN)
	return MapGen._fallback(spec, preset, rng, _terrain(), _rules())


func test_a_fallback_its_woods_break_is_built_again_bare_and_valid() -> void:
	var result: MapGen.Result = _fallback("kestrel_flats", MapRelief.SYM_TRANSPOSE, 48, 9)
	assert_bool(result.ok).is_true()
	assert_bool(result.fallback).is_true()
	assert_array(result.problems).is_empty()
	assert_int(result.ground.count(MapFeatures.WOODS)).is_equal(0)
	assert_int(result.ground.count(MapFeatures.HOUSE)).is_equal(0)
	assert_int(result.starts.size()).is_equal(2)
	assert_int(result.ground.count(MapFeatures.ORE)).is_greater(0)
	var preset: MapGenPresetDef = load("res://data/mapgen/kestrel_flats.tres").duplicate()
	preset.symmetry = MapRelief.SYM_TRANSPOSE
	var map: MapDef = MapCheck.map_of(result, preset, _terrain())
	assert_array(map.validate(_rules(), result.starts)).is_empty()
	var again: MapGen.Result = _fallback("kestrel_flats", MapRelief.SYM_TRANSPOSE, 48, 9)
	assert_array(again.ground).is_equal(result.ground)


func test_a_fallback_that_passes_keeps_its_woods_and_hamlets() -> void:
	# Seed 5 passes with its decor, so the bare build is never reached and its output is as before.
	var result: MapGen.Result = _fallback("kestrel_flats", MapRelief.SYM_HALF_TURN, 48, 5)
	assert_bool(result.ok).is_true()
	assert_int(result.ground.count(MapFeatures.WOODS)).is_greater(0)


func test_every_fallback_of_a_small_grid_is_valid() -> void:
	var failed: Array[String] = []
	for type: String in ["kestrel_flats", "map_2", "map_3"]:
		for symmetry: int in [MapRelief.SYM_TRANSPOSE, MapRelief.SYM_HALF_TURN]:
			for map_seed: int in [9, 34, 42, 53, 59, 108]:
				var result: MapGen.Result = _fallback(type, symmetry, 48, map_seed)
				if not result.ok:
					failed.append("%s/%d seed %d: %s" % [type, symmetry, map_seed, result.problems])
	assert_array(failed).is_empty()
