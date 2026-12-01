extends GdUnitTestSuite
## The fairness of the generator's ore (ADR 0061 sections 2 and 6): the presets' field size, the
## sizes' symmetry condition, `MapCheck`'s refusal of unbalanced kinds, the odd start of a field's
## long side, and on a grid of generated maps exact halves and a distance sum D of 0.

const TYPES: Array[String] = ["kestrel_flats", "map_2", "map_3"]
const SIZES: Array[int] = [48, 56, 64]
const SYMMETRIES: Array[int] = [MapRelief.SYM_TRANSPOSE, MapRelief.SYM_HALF_TURN]
const SEEDS_PER_CELL: int = 3


func _terrain() -> TerrainSetDef:
	return load("res://data/terrain/standard.tres")


func _rules() -> RulesDef:
	return load("res://data/rules.tres")


func _preset(type: String, symmetry: int = -1) -> MapGenPresetDef:
	var preset: MapGenPresetDef = load("res://data/mapgen/%s.tres" % type).duplicate()
	if symmetry >= 0:
		preset.symmetry = symmetry
	return preset


func _make(preset: MapGenPresetDef, size: int, map_seed: int) -> MapGen.Result:
	var spec: MapSpec = MapGen.spec_for(map_seed, preset.id, size)
	var rng: DetRandom = DetRandom.create(map_seed, DetRandom.STREAM_MAPGEN)
	return MapGen.generate(spec, preset, rng, _terrain(), _rules())


func _grid() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for type: String in TYPES:
		for symmetry: int in SYMMETRIES:
			for size: int in SIZES:
				for n: int in SEEDS_PER_CELL:
					var map_seed: int = 34 + n * 7919 + size * 13 + symmetry * 101
					var preset: MapGenPresetDef = _preset(type, symmetry)
					out.append(
						{
							"label": "%s/%d/%d seed %d" % [type, symmetry, size, map_seed],
							"result": _make(preset, size, map_seed)
						}
					)
	return out


func test_the_presets_set_a_field_with_a_side_of_two_squares() -> void:
	var square: int = _rules().ore_square_cells
	for type: String in TYPES:
		var preset: MapGenPresetDef = _preset(type)
		assert_bool(preset.ore_w % (2 * square) == 0 or preset.ore_h % (2 * square) == 0).is_true()
		assert_int(preset.ore_w * preset.ore_h).is_equal(12)


@warning_ignore("integer_division")
func test_the_generator_sizes_meet_the_symmetry_condition_of_the_block_chequer() -> void:
	var square: int = _rules().ore_square_cells
	for size: int in SIZES:
		# Transpose always holds; a half turn needs whole squares and W/S + H/S even.
		assert_int(size % square).is_equal(0)
		assert_int((size / square + size / square) % 2).is_equal(0)


@warning_ignore("integer_division")
func test_mapcheck_refuses_a_field_whose_kinds_differ() -> void:
	var preset: MapGenPresetDef = _preset("kestrel_flats")
	var spec: MapSpec = MapGen.spec_for(7, preset.id, 48)
	var rng: DetRandom = DetRandom.create(7, DetRandom.STREAM_MAPGEN)
	var result: MapGen.Result = MapGen._fallback(spec, preset, rng, _terrain(), _rules())
	assert_array(result.problems).is_empty()
	# A 3 x 3 block on the squares: 5 against 4.
	var cells: PackedInt32Array = PackedInt32Array()
	for row: int in range(10, 13):
		for col: int in range(10, 13):
			cells.append(row * 48 + col)
	assert_bool(MapCheck.kinds_balanced(cells, 48, 2)).is_false()
	# A tile and its mirror taken from a field leave 11 cells.
	var field: PackedInt32Array = MapCheck.fields(result.ground, 48)[0]
	var at_col: int = field[0] % 48
	var at_row: int = field[0] / 48
	MapSym.set_byte(result.ground, 48, 48, preset.symmetry, at_col, at_row, MapFeatures.GRASS)
	var budget: MapBudget = MapBudget.make(preset.visit_budget)
	var found: PackedStringArray = MapCheck.run(result, preset, _terrain(), _rules(), budget)
	assert_array(found).contains(["an ore field does not split its two kinds evenly"])


@warning_ignore("integer_division")
func test_every_field_of_the_grid_splits_exactly_with_its_long_side_on_an_odd_tile() -> void:
	var failed: Array[String] = []
	for entry: Dictionary in _grid():
		var result: MapGen.Result = entry["result"]
		var size: int = result.cols
		if not result.ok or result.fallback:
			failed.append(entry["label"] + ": not ok or fell back")
		for field: PackedInt32Array in MapCheck.fields(result.ground, size):
			if not MapCheck.kinds_balanced(field, size, _rules().ore_square_cells):
				failed.append(entry["label"] + ": a field is not balanced")
			var low_x: int = size
			var low_y: int = size
			var high_x: int = 0
			var high_y: int = 0
			for cell: int in field:
				low_x = mini(low_x, cell % size)
				high_x = maxi(high_x, cell % size)
				low_y = mini(low_y, cell / size)
				high_y = maxi(high_y, cell / size)
			var wide: int = high_x - low_x + 1
			var tall: int = high_y - low_y + 1
			if wide * tall != len(field):
				failed.append(entry["label"] + ": a field is not a block")
			elif (wide == 4 and low_x % 2 == 0) or (tall == 4 and wide != 4 and low_y % 2 == 0):
				failed.append(entry["label"] + ": a long side starts on an even tile")
	assert_array(failed).is_empty()


func test_the_snap_keeps_the_mirror_field_odd() -> void:
	# Half turn, W even: the mirror of a 4-wide field at c starts at W - 4 - c. Transpose: a 4-wide
	# field at an odd column is a 4-tall one at an odd row.
	for size: int in SIZES:
		for col: int in range(1, size - 4, 2):
			assert_int((size - 4 - col) % 2).is_equal(1)


@warning_ignore("integer_division")
func test_the_distance_sum_is_zero_per_field_and_start() -> void:
	var square: int = _rules().ore_square_cells
	var off: Array[String] = []
	for entry: Dictionary in _grid():
		var result: MapGen.Result = entry["result"]
		var size: int = result.cols
		for start: int in result.starts:
			for field: PackedInt32Array in MapCheck.fields(result.ground, size):
				var sum: int = 0
				var low_x: int = size
				var high_x: int = 0
				var low_y: int = size
				var high_y: int = 0
				for cell: int in field:
					var dist: int = (
						absi(cell % size - start % size) + absi(cell / size - start / size)
					)
					var kind: int = WorldLoad.cell_kind(cell % size, cell / size, square)
					sum += dist if kind == 0 else -dist
					low_x = mini(low_x, cell % size)
					high_x = maxi(high_x, cell % size)
					low_y = mini(low_y, cell / size)
					high_y = maxi(high_y, cell / size)
				# The ADR's proof gives 0 for a start outside the span of the field's long side
				# (its columns when it is 4 wide, else its rows). A start inside that span leaves a
				# residue; the bound here is 2 (the ADR's is 4 for a 4 x 3 field).
				var wide: bool = high_x - low_x == 3
				var at: int = start % size if wide else start / size
				var inside: bool = (
					(at >= low_x and at <= high_x) if wide else (at >= low_y and at <= high_y)
				)
				if (not inside and sum != 0) or absi(sum) > 2:
					off.append(
						"%s start %d field %d: D %d" % [entry["label"], start, field[0], sum]
					)
	assert_array(off).is_empty()


func test_mapcheck_reads_the_square_size_from_the_rules() -> void:
	var preset: MapGenPresetDef = _preset("kestrel_flats")
	var spec: MapSpec = MapGen.spec_for(7, preset.id, 48)
	var rng: DetRandom = DetRandom.create(7, DetRandom.STREAM_MAPGEN)
	var result: MapGen.Result = MapGen._fallback(spec, preset, rng, _terrain(), _rules())
	var rules: RulesDef = _rules().duplicate()
	rules.ore_square_cells = 5
	var budget: MapBudget = MapBudget.make(preset.visit_budget)
	var found: PackedStringArray = MapCheck.run(result, preset, _terrain(), rules, budget)
	assert_array(found).contains(["an ore field does not split its two kinds evenly"])
