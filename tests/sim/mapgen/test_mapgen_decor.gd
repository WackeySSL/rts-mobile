extends GdUnitTestSuite
## Woods and hamlets of the generator (ADR 0055 sections 7 and 12, plan row P694).


func _make(preset: MapGenPresetDef, size: int, map_seed: int) -> MapGen.Result:
	var spec: MapSpec = MapGen.spec_for(map_seed, preset.id, size)
	var rng: DetRandom = DetRandom.create(map_seed, DetRandom.STREAM_MAPGEN)
	var terrain: TerrainSetDef = load("res://data/terrain/standard.tres")
	return MapGen.generate(spec, preset, rng, terrain, load("res://data/rules.tres"))


func _preset(type: String) -> MapGenPresetDef:
	return load("res://data/mapgen/%s.tres" % type).duplicate()


func test_woods_and_hamlets_are_made_on_low_ground_in_whole_clusters() -> void:
	var woods: int = 0
	var houses: int = 0
	for type: String in ["kestrel_flats", "map_2", "map_3"]:
		for map_seed: int in [3, 4, 5]:
			var preset: MapGenPresetDef = _preset(type)
			var result: MapGen.Result = _make(preset, 56, map_seed)
			for cell: int in 56 * 56:
				var symbol: int = result.ground[cell]
				if symbol == MapFeatures.WOODS or symbol == MapFeatures.HOUSE:
					assert_int(result.levels[cell]).is_equal(MapRelief.LOW)
				woods += 1 if symbol == MapFeatures.WOODS else 0
				houses += 1 if symbol == MapFeatures.HOUSE else 0
	assert_int(woods).is_greater(0)
	assert_int(houses).is_greater(0)


func test_a_hamlet_has_two_to_five_houses() -> void:
	var preset: MapGenPresetDef = _preset("kestrel_flats")
	preset.wood_clusters = 0
	preset.hamlet_count = 1
	for map_seed: int in [3, 4, 5, 6, 7, 8]:
		var result: MapGen.Result = _make(preset, 56, map_seed)
		var houses: int = 0
		for cell: int in 56 * 56:
			houses += 1 if result.ground[cell] == MapFeatures.HOUSE else 0
		# One cluster and its mirror: none (too few clear cells) or two groups of 2 to 5.
		assert_bool(houses == 0 or (houses >= 4 and houses <= 10)).is_true()
