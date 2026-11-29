extends GdUnitTestSuite
## The ramp placement of the generator (ADR 0055 amendment R8) on crafted plateaus: the site order
## (class 0 before class 1), the narrow band, the flattening of a plateau no site fits, and the
## preset fields against the rules. The wide band and the corner wraps come with P693c.

const Maps: GDScript = preload("res://tests/sim/support/mapgen_maps.gd")
const ReliefMaps: GDScript = preload("res://tests/sim/support/relief_maps.gd")
const SIZE: int = 16
const HIGH: int = MapRelief.HIGH


## A 16 x 16 grid of LOW with a HIGH square from (first, first) to (last, last).
func _load(type: String) -> MapGenPresetDef:
	return load("res://data/mapgen/%s.tres" % type).duplicate()


func _square(first: int, last: int) -> PackedByteArray:
	var levels: PackedByteArray = PackedByteArray()
	levels.resize(SIZE * SIZE)
	for y: int in range(first, last + 1):
		for x: int in range(first, last + 1):
			levels[y * SIZE + x] = HIGH
	return levels


func _preset(corner_percent: int, climbs: int) -> MapGenPresetDef:
	var preset: MapGenPresetDef = _load("map_3")
	preset.start_clear = 0
	preset.ramp_two_cells = 4096
	preset.ramp_corner_percent = corner_percent
	preset.ramp_corner_climbs = climbs
	return preset


func _place(levels: PackedByteArray, preset: MapGenPresetDef) -> MapRamps:
	var water: PackedByteArray = PackedByteArray()
	water.resize(SIZE * SIZE)
	var rng: DetRandom = DetRandom.create(5, DetRandom.STREAM_MAPGEN)
	var ramps: MapRamps = MapRamps.make(levels, water, SIZE, preset, rng, MapBudget.make(1000000))
	assert_bool(ramps.run()).is_true()
	return ramps


func _list(ramps: MapRamps) -> PackedInt32Array:
	return MapRelief.ramps(ramps.levels, SIZE, SIZE)


func _dirs(list: PackedInt32Array) -> Array[int]:
	var out: Array[int] = []
	for i: int in list.size() / MapRelief.RAMP_STRIDE:
		out.append(list[i * MapRelief.RAMP_STRIDE + 4])
	out.sort()
	return out


func _valid(ramps: MapRamps) -> Array:
	var rows: Array[String] = ReliefMaps.grass(SIZE, SIZE)
	var chars: String = "0r1"
	var heights: Array[String] = []
	for y: int in SIZE:
		var line: String = ""
		for x: int in SIZE:
			line += chars[ramps.levels[y * SIZE + x]]
		heights.append(line)
	return Array(ReliefMaps.map(rows, heights, true, MapRelief.SYM_TRANSPOSE).validate())


func test_a_free_plateau_gets_class_zero_ramps_and_their_mirror() -> void:
	var ramps: MapRamps = _place(_square(4, 11), _preset(0, 7))
	# N climbs from the south edge, W from the east edge: the transpose pair of class 0.
	assert_array(_dirs(_list(ramps))).is_equal([MapRelief.DIR_N, MapRelief.DIR_W])
	assert_array(_valid(ramps)).is_empty()
	assert_int(ramps.ramp_log.size()).is_equal(MapRamps.LOG_STRIDE)
	assert_int(ramps.ramp_log[0]).is_equal(MapRelief.SHAPE_STRAIGHT)
	assert_int(ramps.ramp_log[1]).is_equal(0)


func test_class_one_is_taken_only_when_no_class_zero_site_exists() -> void:
	# The plateau runs to the map's south and east edges: no foot, so no N or W climb.
	var levels: PackedByteArray = _square(4, 15)
	var ramps: MapRamps = _place(levels, _preset(0, 7))
	assert_array(_dirs(_list(ramps))).is_equal([MapRelief.DIR_E, MapRelief.DIR_S])
	assert_int(ramps.ramp_log[1]).is_equal(1)
	assert_array(_valid(ramps)).is_empty()


func test_widths_and_depth_stay_in_the_narrow_band() -> void:
	var preset: MapGenPresetDef = _preset(0, 7)
	for map_seed: int in 12:
		var rng: DetRandom = DetRandom.create(map_seed, DetRandom.STREAM_MAPGEN)
		var water: PackedByteArray = PackedByteArray()
		water.resize(SIZE * SIZE)
		var ramps: MapRamps = MapRamps.make(
			_square(2, 13), water, SIZE, preset, rng, MapBudget.make(1000000)
		)
		assert_bool(ramps.run()).is_true()
		var list: PackedInt32Array = _list(ramps)
		assert_int(list.size()).is_greater(0)
		for i: int in list.size() / MapRelief.RAMP_STRIDE:
			var at: int = i * MapRelief.RAMP_STRIDE
			var across: int = list[at + 2] if list[at + 4] % 2 == 0 else list[at + 3]
			assert_int(across).is_between(preset.ramp_narrow_min, preset.ramp_narrow_max)
			assert_int(list[at + 6]).is_equal(preset.ramp_depth)
		assert_array(_valid(ramps)).is_empty()


func test_ramps_keep_their_spacing_on_a_wide_plateau() -> void:
	var preset: MapGenPresetDef = _preset(0, 7)
	preset.ramp_two_cells = 10
	preset.ramp_spacing = 5
	var ramps: MapRamps = _place(_square(1, 14), preset)
	var list: PackedInt32Array = _list(ramps)
	assert_int(list.size() / MapRelief.RAMP_STRIDE).is_equal(4)
	assert_array(_valid(ramps)).is_empty()
	# The two N ramps of the south edge (one of them the mirror of a W ramp) lie `ramp_spacing`
	# apart.
	var columns: Array[int] = []
	for i: int in list.size() / MapRelief.RAMP_STRIDE:
		if list[i * MapRelief.RAMP_STRIDE + 4] == MapRelief.DIR_N:
			columns.append(list[i * MapRelief.RAMP_STRIDE])
	assert_int(columns.size()).is_equal(2)
	assert_int(absi(columns[0] - columns[1])).is_greater_equal(preset.ramp_spacing)


func test_a_pinch_is_mended_without_touching_the_cells_a_ramp_keeps() -> void:
	var cells: Dictionary[String, int] = {"a": 5 * SIZE + 5, "d": 6 * SIZE + 6}
	var pinch: PackedByteArray = PackedByteArray()
	pinch.resize(SIZE * SIZE)
	pinch[cells["a"]] = HIGH
	pinch[cells["d"]] = HIGH
	var water: PackedByteArray = PackedByteArray()
	water.resize(SIZE * SIZE)
	var rng: DetRandom = DetRandom.create(5, DetRandom.STREAM_MAPGEN)
	var preset: MapGenPresetDef = _preset(0, 7)
	var ramps: MapRamps = MapRamps.make(
		pinch.duplicate(), water, SIZE, preset, rng, MapBudget.make(100000)
	)
	# A ramp keeps the first cell: the second is lowered.
	ramps._keep[cells["a"]] = 1
	assert_int(ramps.unpinch()).is_equal(0)
	assert_array([ramps.levels[cells["a"]], ramps.levels[cells["d"]]]).is_equal([HIGH, 0])
	# It keeps both: a low cell is raised instead (with its mirror), and the pinch is gone.
	var both: MapRamps = MapRamps.make(
		pinch.duplicate(), water, SIZE, preset, rng, MapBudget.make(100000)
	)
	both._keep[cells["a"]] = 1
	both._keep[cells["d"]] = 1
	assert_int(both.unpinch()).is_equal(0)
	assert_array([both.levels[cells["a"]], both.levels[cells["d"]]]).is_equal([HIGH, HIGH])
	assert_int(both.levels.count(HIGH)).is_equal(4)
	# It keeps all four cells: the pinch stays, and is counted.
	var stuck: MapRamps = MapRamps.make(
		pinch.duplicate(), water, SIZE, preset, rng, MapBudget.make(100000)
	)
	for cell: int in [5 * SIZE + 5, 6 * SIZE + 6, 5 * SIZE + 6, 6 * SIZE + 5]:
		stuck._keep[cell] = 1
	assert_int(stuck.unpinch()).is_equal(1)


func test_a_plateau_too_small_for_a_ramp_is_flattened() -> void:
	var ramps: MapRamps = _place(_square(5, 9), _preset(0, 7))
	assert_array(_list(ramps)).is_empty()
	assert_int(ramps.levels.count(HIGH)).is_equal(0)


func test_the_presets_ramp_mix_is_the_adr_table_inside_the_rules() -> void:
	var rules: RulesDef = load("res://data/rules.tres")
	var table: Dictionary[String, Array] = {
		"map_3": [2, 3, 5, 6, 20, 15, 3, 5],
		"map_2": [2, 4, 5, 7, 45, 25, 3, 6],
		"kestrel_flats": [3, 4, 5, 8, 70, 40, 4, 8],
	}
	for type: String in table:
		var preset: MapGenPresetDef = _load(type)
		var want: Array = table[type]
		var got: Array = [
			preset.ramp_narrow_min,
			preset.ramp_narrow_max,
			preset.ramp_wide_min,
			preset.ramp_wide_max,
			preset.ramp_wide_percent,
			preset.ramp_corner_percent,
			preset.ramp_corner_arm_min,
			preset.ramp_corner_arm_max,
		]
		assert_array(got).is_equal(want)
		assert_int(preset.ramp_corner_climbs).is_equal(7)
		assert_array(preset.problems()).is_empty()
		assert_int(preset.ramp_depth).is_between(rules.ramp_corner_depth_min, rules.ramp_length_max)
		assert_int(preset.ramp_narrow_min).is_greater_equal(rules.ramp_width_min)
		assert_int(preset.ramp_wide_max).is_less_equal(rules.ramp_width_max)
		assert_int(preset.ramp_corner_arm_min).is_greater_equal(
			maxi(rules.ramp_width_min, preset.ramp_depth + 1)
		)
		assert_int(preset.ramp_corner_arm_max).is_less_equal(rules.ramp_width_max)


func test_a_ramp_field_outside_the_rules_is_a_preset_problem() -> void:
	var cases: Dictionary[String, int] = {
		"ramp_depth": 3,
		"ramp_narrow_min": 1,
		"ramp_wide_min": 3,
		"ramp_wide_max": 9,
		"ramp_corner_arm_min": 2,
		"ramp_corner_arm_max": 9,
		"ramp_wide_percent": 101,
		"ramp_corner_percent": -1,
		"ramp_corner_climbs": 16,
	}
	for field: String in cases:
		var preset: MapGenPresetDef = _load("map_3")
		preset.set(field, cases[field])
		assert_int(preset.problems().size()).override_failure_message(field).is_greater(0)
	var silent: MapGenPresetDef = _load("map_3")
	silent.ramp_corner_climbs = 0
	assert_int(silent.problems().size()).is_equal(1)
	silent.ramp_corner_percent = 0
	assert_array(silent.problems()).is_empty()
