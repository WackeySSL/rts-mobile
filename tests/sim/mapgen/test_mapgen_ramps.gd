extends GdUnitTestSuite
## The ramp placement of the generator (ADR 0055 amendment R8) on crafted plateaus: the site order
## (class 0 before class 1), the narrow band, the flattening of a plateau no site fits, and the
## preset fields against the rules, the wide band, the corner wraps (R2, R8), the straightening at
## a chosen corner and the guard against a cut onto a cell another ramp keeps.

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
	preset.ramp_wide_percent = 0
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
		assert_int(preset.ramp_corner_climbs).is_equal(15)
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
		"ramp_fix": 25,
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


## A 16 x 16 grid with the HIGH rectangle (x0..x1, y0..y1) and its transpose image, so the grid is
## symmetric and the rectangle's corners are off the axis.
func _pair(x0: int, y0: int, x1: int, y1: int) -> PackedByteArray:
	var levels: PackedByteArray = PackedByteArray()
	levels.resize(SIZE * SIZE)
	for y: int in range(y0, y1 + 1):
		for x: int in range(x0, x1 + 1):
			levels[y * SIZE + x] = HIGH
			levels[x * SIZE + y] = HIGH
	return levels


func _corner_preset(arm_min: int, arm_max: int, fix: int) -> MapGenPresetDef:
	var preset: MapGenPresetDef = _preset(100, 1)
	preset.ramp_corner_arm_min = arm_min
	preset.ramp_corner_arm_max = arm_max
	preset.ramp_fix = fix
	return preset


func _corners(ramps: MapRamps) -> Array[int]:
	var out: Array[int] = []
	var list: PackedInt32Array = _list(ramps)
	for i: int in list.size() / MapRelief.RAMP_STRIDE:
		if list[i * MapRelief.RAMP_STRIDE + 5] == MapRelief.SHAPE_CORNER:
			out.append(list[i * MapRelief.RAMP_STRIDE + 4])
	return out


func test_a_corner_wraps_the_front_corner_of_a_plateau_and_passes_the_relief_rules() -> void:
	# Arms of exactly depth + 1: the diagonal cell behind the top cell must be HIGH, or the top
	# cell becomes a cliff (R2) and the relief validation refuses the corner.
	for arm: int in [3, 4, 5]:
		var ramps: MapRamps = _place(_pair(9, 2, 14, 7), _corner_preset(arm, arm, 0))
		assert_array(_corners(ramps)).is_equal([MapRelief.CORNER_NW, MapRelief.CORNER_NW])
		assert_array(_valid(ramps)).is_empty()
		assert_int(ramps.ramp_log[0]).is_equal(MapRelief.SHAPE_CORNER)
		assert_int(ramps.ramp_log[1]).is_equal(0)
		assert_int(ramps.ramp_log[2]).is_equal(arm)
		var list: PackedInt32Array = _list(ramps)
		assert_int(list[6]).is_equal(_preset(0, 7).ramp_depth)


func test_a_corner_percent_of_zero_or_a_closed_climb_bit_makes_no_corner() -> void:
	for pair: Array in [[0, 7], [100, 0b1010]]:
		var preset: MapGenPresetDef = _corner_preset(3, 5, 0)
		preset.ramp_corner_percent = pair[0]
		preset.ramp_corner_climbs = pair[1]
		var ramps: MapRamps = _place(_pair(9, 2, 14, 7), preset)
		assert_array(_corners(ramps)).is_empty()
		assert_int(_list(ramps).size()).is_greater(0)


func test_an_organic_edge_is_straightened_up_to_ramp_fix_cells() -> void:
	# Two cells of the corner's high ring are low: the frame needs two changes.
	var dented: PackedByteArray = _pair(9, 2, 14, 7)
	for cell: Array in [[14, 4], [11, 7]]:
		dented[cell[1] * SIZE + cell[0]] = 0
		dented[cell[0] * SIZE + cell[1]] = 0
	var refused: MapRamps = _place(dented.duplicate(), _corner_preset(3, 3, 1))
	assert_array(_corners(refused)).is_empty()
	var fixed: MapRamps = _place(dented.duplicate(), _corner_preset(3, 3, 2))
	assert_array(_corners(fixed)).is_equal([MapRelief.CORNER_NW, MapRelief.CORNER_NW])
	assert_array(_valid(fixed)).is_empty()
	# The ring is high again, with its mirror.
	assert_int(fixed.levels[4 * SIZE + 14]).is_equal(HIGH)
	assert_int(fixed.levels[14 * SIZE + 4]).is_equal(HIGH)


func test_the_diagonal_cell_behind_the_top_cell_is_kept_high() -> void:
	# With arms of depth + 1 the cell diagonally behind the top cell ends the frame: a later
	# mend or flattening must not lower it, or the top cell would become a cliff (R2).
	var ramps: MapRamps = _place(_pair(9, 2, 14, 7), _corner_preset(3, 3, 0))
	assert_array(_corners(ramps)).is_equal([MapRelief.CORNER_NW, MapRelief.CORNER_NW])
	for cell: int in [4 * SIZE + 11, 11 * SIZE + 4]:
		assert_bool(ramps._kept(cell)).is_true()
		assert_int(ramps.levels[cell]).is_equal(HIGH)


func test_the_south_corner_is_class_two_and_taken_only_where_no_straight_ramp_fits() -> void:
	# A plateau of 7 columns takes no 7-wide straight ramp (it needs 9), so only a corner can open
	# it; the s corner (bit 8) wraps its north-west corner and is class 2.
	var preset: MapGenPresetDef = _corner_preset(3, 3, 0)
	preset.ramp_narrow_min = 7
	preset.ramp_narrow_max = 7
	preset.ramp_corner_climbs = 8
	var ramps: MapRamps = _place(_pair(9, 1, 15, 6), preset)
	assert_array(_corners(ramps)).is_equal([MapRelief.CORNER_SE, MapRelief.CORNER_SE])
	assert_int(ramps.ramp_log[1]).is_equal(2)
	assert_array(_valid(ramps)).is_empty()
	# With only the n bit open (n cannot wrap that corner) the plateau is flattened.
	preset.ramp_corner_climbs = 1
	assert_array(_list(_place(_pair(9, 1, 15, 6), preset))).is_empty()


func test_a_wide_ramp_is_drawn_from_the_wide_band() -> void:
	var preset: MapGenPresetDef = _preset(0, 7)
	preset.ramp_wide_percent = 100
	var ramps: MapRamps = _place(_pair(8, 1, 15, 6), preset)
	assert_int(ramps.ramp_log.size()).is_greater(0)
	for r: int in ramps.ramp_log.size() / MapRamps.LOG_STRIDE:
		assert_int(ramps.ramp_log[r * MapRamps.LOG_STRIDE + 2]).is_between(
			preset.ramp_wide_min, preset.ramp_wide_max
		)
	assert_array(_valid(ramps)).is_empty()


func test_a_cut_onto_a_cell_a_placed_ramp_keeps_is_refused() -> void:
	var water: PackedByteArray = PackedByteArray()
	water.resize(SIZE * SIZE)
	var rng: DetRandom = DetRandom.create(5, DetRandom.STREAM_MAPGEN)
	var free: MapRamps = MapRamps.make(
		_square(4, 11), water, SIZE, _preset(0, 7), rng, MapBudget.make(1000)
	)
	# A straight N frame at the south edge cuts rows 11 and 10 of columns 6 to 8.
	var frame: PackedInt32Array = free._straight(MapRelief.DIR_N, 6, 11, 3)
	assert_int(free._cost(frame)).is_equal(0)
	# A high cell a placed ramp keeps (a corner's notch) inside the cut: the frame would merge the
	# two ramps, so it never fits. A kept cell beyond the cut (the high rows behind) is no harm.
	free._keep[10 * SIZE + 7] = 1
	assert_int(free._cost(frame)).is_equal(-1)
	free._keep[10 * SIZE + 7] = 0
	free._keep[9 * SIZE + 7] = 1
	assert_int(free._cost(frame)).is_equal(0)


func test_no_ramp_of_a_generated_map_merges_with_another() -> void:
	# Every placed ramp (canonical half) and its mirror is its own component: no cut ever lands on
	# a cell a placed ramp keeps.
	for i: int in 24:
		var preset: MapGenPresetDef = _load(["kestrel_flats", "map_2", "map_3"][i % 3])
		var result: MapGen.Result = Maps.run(preset, [48, 56, 64][i % 3], 40 + i * 997)
		var list: PackedInt32Array = MapRelief.ramps(result.levels, result.cols, result.rows)
		assert_int(list.size() / MapRelief.RAMP_STRIDE).is_equal(
			result.ramp_log.size() / MapRamps.LOG_STRIDE * 2
		)
