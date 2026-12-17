extends GdUnitTestSuite
## MapGen core (ADR 0055 section 12): the same spec gives the same map byte for byte, the map
## seed is its own stream, an old generator version is refused, and the cell-visit budget bounds
## the work.

const TYPES: Array[String] = ["kestrel_flats", "map_2", "map_3"]
## The pinned cell visits per size and seed: a pure function of the spec (the ramp scans follow the
## plateaus, so the count depends on the seed as well as the size and the preset's passes).
const VISITS_FLATS: Dictionary[int, int] = {48: 68810, 56: 130317, 64: 164947}
const VISITS_HIGHLANDS: Dictionary[int, int] = {48: 159596, 56: 144125, 64: 266247}
const VISITS_HIGHLANDS_5: Dictionary[int, int] = {48: 167891, 56: 235885, 64: 242198}


func _preset(type: String) -> MapGenPresetDef:
	return load("res://data/mapgen/%s.tres" % type).duplicate()


func _run(type: String, size: int, map_seed: int) -> MapGen.Result:
	var spec: MapSpec = MapGen.spec_for(map_seed, StringName(type), size)
	return MapGen.generate(spec, _preset(type), DetRng.create(map_seed, DetRandom.STREAM_MAPGEN))


func test_the_three_presets_are_valid_and_keep_the_catalog_ids() -> void:
	var titles: Dictionary[String, String] = {
		"kestrel_flats": "Open Plains", "map_2": "River Valley", "map_3": "High Ground"
	}
	for type: String in TYPES:
		var preset: MapGenPresetDef = _preset(type)
		assert_array(preset.problems()).is_empty()
		assert_str(String(preset.id)).is_equal(type)
		assert_str(preset.title).is_equal(titles[type])
		assert_array(preset.sizes).is_equal(PackedInt32Array([48, 56, 64]))
		# River Valley turns half (row 247): a transpose mirrors each crossing across its own river
		# cells, an X.
		var symmetry: int = MapRelief.SYM_HALF_TURN if type == "map_2" else MapRelief.SYM_TRANSPOSE
		assert_int(preset.symmetry).is_equal(symmetry)


func test_a_broken_preset_reports_its_problems() -> void:
	var preset: MapGenPresetDef = MapGenPresetDef.new()
	preset.sizes = PackedInt32Array([4])
	preset.noise_step = 1
	preset.threshold = 0
	preset.smooth_passes = 9
	preset.visit_budget = 0
	preset.symmetry = 2
	assert_int(preset.problems().size()).is_equal(7)


func test_the_same_spec_gives_the_same_map_byte_for_byte() -> void:
	for type: String in TYPES:
		var a: MapGen.Result = _run(type, 56, 1234)
		var b: MapGen.Result = _run(type, 56, 1234)
		assert_bool(a.ok).is_true()
		assert_array(a.mask).is_equal(b.mask)
		assert_array(a.field).is_equal(b.field)
		assert_int(a.visits).is_equal(b.visits)


func test_the_map_seed_and_the_type_change_the_map() -> void:
	assert_bool(_run("map_2", 48, 1).mask == _run("map_2", 48, 2).mask).is_false()
	assert_bool(_run("map_2", 48, 1).mask == _run("map_3", 48, 1).mask).is_false()


func test_the_map_stream_is_not_the_sim_stream() -> void:
	var map_rng: DetRandom = DetRng.create(77, DetRandom.STREAM_MAPGEN)
	var sim_rng: DetRandom = DetRng.create(77, DetRandom.STREAM_SIM)
	assert_int(DetRandom.STREAM_MAPGEN).is_equal(2)
	assert_int(map_rng.next_u32()).is_not_equal(sim_rng.next_u32())


func test_mask_digests_are_pinned_per_seed() -> void:
	assert_int(MapNoise.digest_bytes(_run("kestrel_flats", 48, 7).mask)).is_equal(3708422118)
	assert_int(MapNoise.digest_bytes(_run("kestrel_flats", 48, 42).mask)).is_equal(1625954629)
	assert_int(MapNoise.digest_bytes(_run("map_3", 64, 42).mask)).is_equal(3202229952)


func test_cell_visits_are_pinned_per_size_and_far_under_the_budget() -> void:
	for size: int in [48, 56, 64]:
		assert_int(_run("kestrel_flats", size, 7).visits).is_equal(VISITS_FLATS[size])
		assert_int(_run("map_3", size, 42).visits).is_equal(VISITS_HIGHLANDS[size])
		assert_int(_run("map_3", size, 5).visits).is_equal(VISITS_HIGHLANDS_5[size])
		assert_int(_run("map_3", size, 5).visits).is_less(_preset("map_3").visit_budget)


func test_a_tight_budget_stops_the_work_and_is_never_passed() -> void:
	var preset: MapGenPresetDef = _preset("map_3")
	for limit: int in [1, 3000, 12000, 23075, 40000, 70000]:
		preset.visit_budget = limit
		var spec: MapSpec = MapGen.spec_for(5, &"map_3", 48)
		var result: MapGen.Result = MapGen.generate(spec, preset, DetRandom.create(5, 2))
		assert_bool(result.ok).is_false()
		assert_int(result.visits).is_less_equal(limit)


func test_the_budget_counter() -> void:
	var budget: MapBudget = MapBudget.make(10)
	assert_bool(budget.charge(6)).is_true()
	assert_bool(budget.charge(4)).is_true()
	assert_int(budget.visits).is_equal(10)
	assert_bool(budget.exceeded).is_false()
	assert_bool(budget.charge(1)).is_false()
	assert_bool(budget.exceeded).is_true()
	# Once out, nothing more fits, however small.
	assert_bool(budget.charge(0)).is_false()


func test_another_generator_version_is_refused() -> void:
	var preset: MapGenPresetDef = _preset("kestrel_flats")
	var old: MapSpec = MapSpec.make(MapGen.VERSION - 1, 7, &"kestrel_flats", 48)
	assert_array(MapGen.problems(old, preset)).contains([MapGen.REFUSE_VERSION])
	var result: MapGen.Result = MapGen.generate(old, preset, DetRandom.create(7, 2))
	assert_bool(result.ok).is_false()
	assert_bool(result.mask.is_empty()).is_true()
	assert_array(MapGen.problems(MapGen.spec_for(7, &"kestrel_flats", 48), preset)).is_empty()


func test_a_spec_the_preset_does_not_cover_is_refused() -> void:
	var preset: MapGenPresetDef = _preset("map_2")
	assert_int(MapGen.problems(MapGen.spec_for(1, &"map_3", 48), preset).size()).is_equal(1)
	assert_int(MapGen.problems(MapGen.spec_for(1, &"map_2", 50), preset).size()).is_equal(1)
	var spec: MapSpec = MapGen.spec_for(1, &"map_2", 48)
	spec.players = 3
	assert_int(MapGen.problems(spec, preset).size()).is_equal(1)
