extends GdUnitTestSuite
## The landforms and the ramp mix of the generator (ADR 0055 section 12 and amendment R8): every
## generated map passes the relief rules, is symmetric, is the same for the same seed, and puts
## class 0 ramps (climbing screen ne or nw) above class 1.

const Maps: GDScript = preload("res://tests/sim/support/mapgen_maps.gd")
const SIZES: Array[int] = [48, 56, 64]
const SYMMETRIES: Array[int] = [MapRelief.SYM_TRANSPOSE, MapRelief.SYM_HALF_TURN]
## 200 seeds: 3 types, both symmetries, 3 sizes, spread over the seed space.
const SEEDS: int = 200
## The digests of the levels and the water of each type at 56 and seed 42, in type order. Row 247:
## River Valley turns half and keeps its crossing yard low (755269239, 2598624887 before). Row 251:
## the yard is wider and longer at 56 (3844994709, 3519212851 at version 14).
const PINNED_LANDFORMS: Array[int] = [
	1979236135, 4012985648, 3966177781, 2201645535, 25048061, 2765374222
]

## How far (in percentage points) a measured share may sit from its preset target. Measured on
## these 36 maps per type the corner shares fall 1 to 4 points under the targets and the wide
## shares 10 to 20 under (a wide ramp needs a straight run of width + 2 cells); the bands leave room
## for a seed set that moves them by a few points and still catch a rule that stops placing a kind.
const CORNER_TOLERANCE: int = 10
const WIDE_TOLERANCE: int = 25


func _load(type: String) -> MapGenPresetDef:
	return load("res://data/mapgen/%s.tres" % type).duplicate()


func _result(type: String, size: int, map_seed: int, symmetry: int) -> MapGen.Result:
	var preset: MapGenPresetDef = _load(type)
	preset.symmetry = symmetry
	var spec: MapSpec = MapGen.spec_for(map_seed, StringName(type), size)
	return MapGen.generate(spec, preset, DetRandom.create(map_seed, DetRandom.STREAM_MAPGEN))


func test_two_hundred_seeds_pass_the_relief_rules() -> void:
	var rules: RulesDef = load("res://data/rules.tres")
	var failed: Array[String] = []
	for i: int in SEEDS:
		var type: String = Maps.TYPES[i % 3]
		var symmetry: int = SYMMETRIES[(i / 3) % 2]
		var map_seed: int = 17 + i * 7919
		var result: MapGen.Result = _result(type, SIZES[(i / 6) % 3], map_seed, symmetry)
		var problems: PackedStringArray = Maps.map_of(result, symmetry).validate(rules)
		if not result.ok or not problems.is_empty():
			var first: String = problems[0] if not problems.is_empty() else "not ok"
			failed.append("%s seed %d: %s" % [type, map_seed, first])
	assert_array(failed).is_empty()


func test_levels_and_water_are_symmetric_under_both_symmetries() -> void:
	for symmetry: int in SYMMETRIES:
		for type: String in Maps.TYPES:
			var result: MapGen.Result = _result(type, 56, 321, symmetry)
			assert_bool(MapSym.is_symmetric(result.levels, 56, 56, symmetry)).is_true()
			assert_bool(MapSym.is_symmetric(result.water, 56, 56, symmetry)).is_true()


func test_the_same_seed_gives_the_same_levels_and_the_seed_changes_them() -> void:
	for type: String in Maps.TYPES:
		var a: MapGen.Result = Maps.run(_load(type), 48, 99)
		var b: MapGen.Result = Maps.run(_load(type), 48, 99)
		assert_array(a.levels).is_equal(b.levels)
		assert_array(a.water).is_equal(b.water)
		assert_array(a.ramp_log).is_equal(b.ramp_log)
		assert_bool(a.levels == Maps.run(_load(type), 48, 100).levels).is_false()


func test_landform_digests_are_pinned_per_seed() -> void:
	var seen: Array[int] = []
	for type: String in Maps.TYPES:
		var result: MapGen.Result = Maps.run(_load(type), 56, 42)
		seen.append(MapNoise.digest_bytes(result.levels))
		seen.append(MapNoise.digest_bytes(result.water))
	assert_array(seen).is_equal(PINNED_LANDFORMS)


func test_each_type_has_its_landforms() -> void:
	var water: Dictionary[String, int] = {}
	var high: Dictionary[String, int] = {}
	for type: String in Maps.TYPES:
		for map_seed: int in [5, 6, 7]:
			var result: MapGen.Result = Maps.run(_load(type), 64, map_seed)
			for cell: int in result.levels.size():
				water[type] = water.get(type, 0) + result.water[cell]
				high[type] = high.get(type, 0) + (1 if result.levels[cell] == MapRelief.HIGH else 0)
	for type: String in Maps.TYPES:
		assert_int(water[type]).is_greater(0)
		assert_int(high[type]).is_greater(0)
	# The river valley's water lies along the axis: every wet cell is near it.
	var river: MapGen.Result = Maps.run(_load("map_2"), 64, 5)
	assert_int(river.water[32 * 64 + 32]).is_equal(1)


func test_water_and_start_corners() -> void:
	# Water and plateaus keep out of the two start corners; water stands on LOW cells only.
	for type: String in Maps.TYPES:
		var preset: MapGenPresetDef = _load(type)
		var result: MapGen.Result = Maps.run(_load(type), 48, 11)
		for y: int in 48:
			for x: int in 48:
				var cell: int = y * 48 + x
				if result.water[cell] == 1:
					assert_int(result.levels[cell]).is_equal(MapRelief.LOW)
				var near_a: bool = x + (47 - y) < preset.start_clear
				var near_b: bool = (47 - x) + y < preset.start_clear
				if near_a or near_b:
					assert_int(result.levels[cell]).is_equal(MapRelief.LOW)
					assert_int(result.water[cell]).is_equal(0)


func test_ramp_shares_per_type_put_class_zero_above_class_one() -> void:
	var report: Array[String] = []
	for type: String in Maps.TYPES:
		var preset: MapGenPresetDef = _load(type)
		# ramps, corners, class 0, 1, 2, wide straight, straight
		var tally: PackedInt32Array = PackedInt32Array([0, 0, 0, 0, 0, 0, 0])
		for i: int in 36:
			var result: MapGen.Result = Maps.run(_load(type), SIZES[i % 3], 3 + i * 101)
			for r: int in result.ramp_log.size() / MapRamps.LOG_STRIDE:
				var shape: int = result.ramp_log[r * MapRamps.LOG_STRIDE]
				var cls: int = result.ramp_log[r * MapRamps.LOG_STRIDE + 1]
				var width: int = result.ramp_log[r * MapRamps.LOG_STRIDE + 2]
				tally[0] += 1
				tally[1] += 1 if shape == MapRelief.SHAPE_CORNER else 0
				tally[2 + cls] += 1
				if shape == MapRelief.SHAPE_STRAIGHT:
					tally[5] += 1 if width >= preset.ramp_wide_min else 0
					tally[6] += 1
		var corner_share: int = tally[1] * 100 / tally[0]
		var wide_share: int = tally[5] * 100 / tally[6]
		var line: String = "%s: ramps %d, corners %d (%d%%, target %d), class 0/1/2 %d/%d/%d"
		report.append(
			(
				line
				% [
					type,
					tally[0],
					tally[1],
					corner_share,
					preset.ramp_corner_percent,
					tally[2],
					tally[3],
					tally[4]
				]
			)
		)
		report.append(
			(
				"  wide %d of %d straight (%d%%, target %d)"
				% [tally[5], tally[6], wide_share, preset.ramp_wide_percent]
			)
		)
		assert_int(tally[0]).is_greater(20)
		assert_int(tally[2]).is_greater(tally[3])
		assert_int(absi(corner_share - preset.ramp_corner_percent)).is_less_equal(CORNER_TOLERANCE)
		assert_int(absi(wide_share - preset.ramp_wide_percent)).is_less_equal(WIDE_TOLERANCE)
	prints("RAMP SHARES", "\n".join(report))


func test_every_corner_is_depth_two_with_arms_in_the_presets_band() -> void:
	var corners: int = 0
	for i: int in 18:
		var type: String = Maps.TYPES[i % 3]
		var preset: MapGenPresetDef = _load(type)
		var result: MapGen.Result = _result(type, SIZES[(i / 3) % 3], 9 + i * 313, i % 2)
		var list: PackedInt32Array = MapRelief.ramps(result.levels, result.cols, result.rows)
		for r: int in list.size() / MapRelief.RAMP_STRIDE:
			var at: int = r * MapRelief.RAMP_STRIDE
			if list[at + 5] != MapRelief.SHAPE_CORNER:
				continue
			corners += 1
			assert_int(list[at + 6]).is_equal(preset.ramp_depth)
			assert_int(list[at + 2]).is_between(
				preset.ramp_corner_arm_min, preset.ramp_corner_arm_max
			)
			assert_int(list[at + 3]).is_between(
				preset.ramp_corner_arm_min, preset.ramp_corner_arm_max
			)
	assert_int(corners).is_greater(0)


func test_generation_stays_inside_the_visit_budget() -> void:
	for type: String in Maps.TYPES:
		var preset: MapGenPresetDef = _load(type)
		var result: MapGen.Result = Maps.run(preset, 64, 7)
		assert_bool(result.ok).is_true()
		assert_int(result.visits).is_less(preset.visit_budget)
