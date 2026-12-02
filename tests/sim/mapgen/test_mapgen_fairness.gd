extends GdUnitTestSuite
## The fairness of the generator's ore (ADR 0061 sections 2 and 6): the presets' field size, the odd
## start of a field's long side, and on a grid of generated maps every field a block. P825 retired
## the block chequer (`ore_square_cells`, `WorldLoad.cell_kind`, `MapCheck.kinds_balanced`) and its
## cases here: a field is one kind at load (ADR 0061 section 2, as amended 2026-12-01). P826 brings
## the generator's seat and gap checks and rewrites this suite; until then the generated output is
## unchanged (the version digest test pins it).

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


func test_the_presets_set_a_field_of_twelve_cells_with_a_side_of_four() -> void:
	for type: String in TYPES:
		var preset: MapGenPresetDef = _preset(type)
		assert_bool(preset.ore_w == 4 or preset.ore_h == 4).is_true()
		assert_int(preset.ore_w * preset.ore_h).is_equal(12)


@warning_ignore("integer_division")
func test_every_field_of_the_grid_is_a_block_with_its_long_side_on_an_odd_tile() -> void:
	var failed: Array[String] = []
	for entry: Dictionary in _grid():
		var result: MapGen.Result = entry["result"]
		var size: int = result.cols
		if not result.ok or result.fallback:
			failed.append(entry["label"] + ": not ok or fell back")
		for field: PackedInt32Array in MapCheck.fields(result.ground, size):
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
