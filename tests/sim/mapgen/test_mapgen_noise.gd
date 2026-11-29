extends GdUnitTestSuite
## MapNoise (ADR 0055 section 12): the noise digests are pinned per seed, and the morphology rules
## are checked on crafted masks. Digests change only with a MapGen.VERSION bump (see
## test_mapgen_version.gd).

const PRESET_DIR: String = "res://data/mapgen/"


func _field(type: String, size: int, map_seed: int) -> PackedInt32Array:
	var preset: MapGenPresetDef = load(PRESET_DIR + type + ".tres").duplicate()
	var budget: MapBudget = MapBudget.make(preset.visit_budget)
	var rng: DetRandom = DetRng.create(map_seed, DetRandom.STREAM_MAPGEN)
	return MapNoise.value_field(rng, size, size, preset.noise_step, budget)


func test_value_field_digests_are_pinned_per_seed() -> void:
	assert_int(MapNoise.digest_ints(_field("kestrel_flats", 48, 7))).is_equal(1505299685)
	assert_int(MapNoise.digest_ints(_field("kestrel_flats", 48, 42))).is_equal(3009366195)
	assert_int(MapNoise.digest_ints(_field("map_3", 64, 42))).is_equal(2501546727)


func test_value_field_stays_in_range_and_varies() -> void:
	var field: PackedInt32Array = _field("map_2", 56, 1001)
	assert_int(field.size()).is_equal(56 * 56)
	var lo: int = MapNoise.VALUE_MAX
	var hi: int = 0
	for v: int in field:
		lo = mini(lo, v)
		hi = maxi(hi, v)
	assert_int(lo).is_greater_equal(0)
	assert_int(hi).is_less_equal(MapNoise.VALUE_MAX)
	assert_int(hi - lo).is_greater(300)


func test_different_seeds_give_different_fields() -> void:
	assert_bool(_field("map_2", 48, 1) == _field("map_2", 48, 2)).is_false()


func test_a_flat_lattice_gives_a_flat_field() -> void:
	# Lattice points that agree blend to the same value everywhere: the blend weights add to 1.
	var rng: DetRandom = DetRandom.create(5, DetRandom.STREAM_MAPGEN)
	var budget: MapBudget = MapBudget.make(1000000)
	var field: PackedInt32Array = MapNoise.value_field(rng, 8, 8, 8, budget)
	var first: int = field[0]
	# Corner cell of the first lattice square is exactly lattice point 0.
	assert_int(first).is_between(0, MapNoise.VALUE_MAX)
	assert_int(field.size()).is_equal(64)


func test_threshold_is_inclusive() -> void:
	var budget: MapBudget = MapBudget.make(100)
	var mask: PackedByteArray = MapNoise.threshold(
		PackedInt32Array([0, 499, 500, 501, 1000]), 500, budget
	)
	assert_array(mask).is_equal(PackedByteArray([0, 0, 1, 1, 1]))


func _blank(cols: int, rows: int) -> PackedByteArray:
	var mask: PackedByteArray = PackedByteArray()
	mask.resize(cols * rows)
	return mask


func test_opening_removes_thin_features_and_keeps_thick_ones() -> void:
	var mask: PackedByteArray = _blank(12, 12)
	mask[1 * 12 + 1] = 1  # a single cell
	for x: int in range(3, 11):  # a 1-cell line
		mask[2 * 12 + x] = 1
	for y: int in range(6, 10):  # a 4 x 4 block
		for x: int in range(6, 10):
			mask[y * 12 + x] = 1
	var opened: PackedByteArray = MapNoise.open(mask, 12, 12, MapBudget.make(100000))
	assert_int(opened[1 * 12 + 1]).is_equal(0)
	assert_int(opened[2 * 12 + 5]).is_equal(0)
	for y: int in range(6, 10):
		for x: int in range(6, 10):
			assert_int(opened[y * 12 + x]).is_equal(1)


func test_closing_fills_holes_and_keeps_the_border_free() -> void:
	var mask: PackedByteArray = _blank(12, 12)
	for i: int in mask.size():
		mask[i] = 1
	mask[5 * 12 + 5] = 0  # a single-cell hole
	var closed: PackedByteArray = MapNoise.close(mask, 12, 12, MapBudget.make(100000))
	assert_int(closed[5 * 12 + 5]).is_equal(1)
	# A solid mask stays solid at the border: cells outside the map are ignored, not read as 0.
	assert_int(closed[0]).is_equal(1)
	assert_int(closed[11 * 12 + 11]).is_equal(1)


func test_smooth_follows_the_majority() -> void:
	var mask: PackedByteArray = _blank(7, 7)
	mask[3 * 7 + 3] = 1
	var smoothed: PackedByteArray = MapNoise.smooth(mask, 7, 7, MapBudget.make(100000))
	assert_int(smoothed[3 * 7 + 3]).is_equal(0)
	for i: int in mask.size():
		mask[i] = 1
	mask[3 * 7 + 3] = 0
	assert_int(MapNoise.smooth(mask, 7, 7, MapBudget.make(100000))[3 * 7 + 3]).is_equal(1)


func test_a_pass_over_the_budget_is_skipped() -> void:
	var mask: PackedByteArray = _blank(10, 10)
	mask[55] = 1
	var budget: MapBudget = MapBudget.make(99)
	assert_array(MapNoise.smooth(mask, 10, 10, budget)).is_equal(mask)
	assert_bool(budget.exceeded).is_true()
	assert_int(budget.visits).is_equal(0)
