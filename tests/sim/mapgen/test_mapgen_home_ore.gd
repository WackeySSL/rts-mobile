extends GdUnitTestSuite
## The home ore field (plan row P697c): each seat's first safe field lies within the preset's
## `ore_home_dist` of its start, near enough for a refinery beside the Headquarters (the AI on
## generated maps fell short of a second refinery where the nearest field lay 10 or more tiles
## out). MapCheck refuses a map without one; every safe field is drawn from all the tiles of its
## reach that fit, and the home field may clear woods and houses.


func _terrain() -> TerrainSetDef:
	return load("res://data/terrain/standard.tres")


func _rules() -> RulesDef:
	return load("res://data/rules.tres")


func _preset(type: String, symmetry: int = -1) -> MapGenPresetDef:
	var preset: MapGenPresetDef = load("res://data/mapgen/%s.tres" % type).duplicate()
	if symmetry >= 0:
		preset.symmetry = symmetry
	return preset


## A flat, valid result to break: the fallback recipe of the kestrel preset.
func _flat(map_seed: int = 7) -> MapGen.Result:
	var preset: MapGenPresetDef = _preset("kestrel_flats")
	var spec: MapSpec = MapGen.spec_for(map_seed, preset.id, 48)
	var rng: DetRandom = DetRandom.create(map_seed, DetRandom.STREAM_MAPGEN)
	return MapGen._fallback(spec, preset, rng, _terrain(), _rules())


func _check(result: MapGen.Result, preset: MapGenPresetDef) -> PackedStringArray:
	var budget: MapBudget = MapBudget.make(preset.visit_budget)
	return MapCheck.run(result, preset, _terrain(), _rules(), budget)


func _has(problems: PackedStringArray, part: String) -> bool:
	for text: String in problems:
		if part in text:
			return true
	return false


## P697c: a map whose nearest field lies past `ore_home_dist` is refused, the same map passes with
## the shipped distance, and a preset whose home distance is above its safe distance is unusable.
func test_mapcheck_refuses_a_map_with_no_home_field() -> void:
	var preset: MapGenPresetDef = _preset("kestrel_flats")
	var result: MapGen.Result = _flat()
	assert_array(_check(result, preset)).is_empty()
	preset.ore_home_dist = 10  # One step: no field lies that near a start.
	assert_bool(_has(_check(result, preset), "no ore field within ore_home_dist")).is_true()
	var bad: MapGenPresetDef = _preset("kestrel_flats")
	bad.ore_home_dist = bad.ore_safe_dist + 1
	assert_bool(_has(bad.problems(), "ore_home_dist")).is_true()


## P697c: every safe field is drawn from all the tiles of its reach that fit, and the home field may
## clear woods and houses, so a fallback with seven times the shipped woods still gives every seat
## its safe ore (before P697c, seeds 1 and 11 at twelve clusters fell short).
func test_heavy_woods_leave_every_seat_its_safe_ore() -> void:
	var preset: MapGenPresetDef = _preset("kestrel_flats", MapRelief.SYM_TRANSPOSE)
	preset.wood_clusters = 20
	for map_seed: int in 12:
		var spec: MapSpec = MapGen.spec_for(map_seed, preset.id, 48)
		var rng: DetRandom = DetRandom.create(map_seed, DetRandom.STREAM_MAPGEN)
		var result: MapGen.Result = MapGen._flat(spec, preset, rng, _terrain(), _rules())
		assert_array(result.problems).override_failure_message("seed %d" % map_seed).is_empty()
		assert_int(result.ground.count(MapFeatures.WOODS)).is_greater(0)
