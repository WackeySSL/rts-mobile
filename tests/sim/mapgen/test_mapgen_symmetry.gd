extends GdUnitTestSuite
## The symmetric writer and the generated grids (ADR 0055 sections 8 and 12): whatever is written
## in one half appears mirrored in the other, cell by cell, under both symmetries and at every size.

const TYPES: Array[String] = ["kestrel_flats", "map_2", "map_3"]
const SIZES: Array[int] = [48, 56, 64]
const KINDS: Array[int] = [MapRelief.SYM_TRANSPOSE, MapRelief.SYM_HALF_TURN]


func test_partner_formulas_and_involution() -> void:
	# Transpose: (c, r) to (r, c). Half turn: (c, r) to (cols - 1 - c, rows - 1 - r).
	assert_int(MapSym.partner(2 * 6 + 5, 6, 6, MapRelief.SYM_TRANSPOSE)).is_equal(5 * 6 + 2)
	assert_int(MapSym.partner(1 * 6 + 4, 6, 6, MapRelief.SYM_HALF_TURN)).is_equal(4 * 6 + 1)
	assert_int(MapSym.partner(0, 6, 4, MapRelief.SYM_HALF_TURN)).is_equal(3 * 6 + 5)
	for kind: int in KINDS:
		for i: int in 36:
			assert_int(MapSym.partner(MapSym.partner(i, 6, 6, kind), 6, 6, kind)).is_equal(i)


func test_set_byte_writes_both_cells() -> void:
	for kind: int in KINDS:
		var grid: PackedByteArray = PackedByteArray()
		grid.resize(48 * 48)
		MapSym.set_byte(grid, 48, 48, kind, 10, 3, 7)
		var other: int = MapSym.partner(3 * 48 + 10, 48, 48, kind)
		assert_int(grid[3 * 48 + 10]).is_equal(7)
		assert_int(grid[other]).is_equal(7)
		var count: int = 0
		for b: int in grid:
			count += 1 if b == 7 else 0
		assert_int(count).is_equal(2)


func test_mirror_copies_the_canonical_half_over_the_other() -> void:
	for kind: int in KINDS:
		var rng: DetRandom = DetRandom.create(9, DetRandom.STREAM_MAPGEN)
		var bytes: PackedByteArray = PackedByteArray()
		var ints: PackedInt32Array = PackedInt32Array()
		bytes.resize(56 * 56)
		ints.resize(56 * 56)
		for i: int in bytes.size():
			bytes[i] = rng.next_int(250)
			ints[i] = rng.next_int(1001)
		var keep_b: PackedByteArray = bytes.duplicate()
		var keep_i: PackedInt32Array = ints.duplicate()
		MapSym.mirror_bytes(bytes, 56, 56, kind)
		MapSym.mirror_ints(ints, 56, 56, kind)
		assert_bool(MapSym.is_symmetric(bytes, 56, 56, kind)).is_true()
		assert_int(_field_mismatches(ints, 56, kind)).is_equal(0)
		var moved: int = 0
		for i: int in bytes.size():
			# The canonical half (index not above its partner's) is untouched.
			if (
				i <= MapSym.partner(i, 56, 56, kind)
				and (bytes[i] != keep_b[i] or ints[i] != keep_i[i])
			):
				moved += 1
		assert_int(moved).is_equal(0)


func test_a_lopsided_grid_is_not_symmetric() -> void:
	var grid: PackedByteArray = PackedByteArray()
	grid.resize(36)
	grid[1 * 6 + 4] = 1
	assert_bool(MapSym.is_symmetric(grid, 6, 6, MapRelief.SYM_TRANSPOSE)).is_false()
	assert_bool(MapSym.is_symmetric(grid, 6, 6, MapRelief.SYM_HALF_TURN)).is_false()


func test_generated_grids_are_symmetric_for_both_kinds_at_every_size() -> void:
	for type: String in TYPES:
		var preset: MapGenPresetDef = load("res://data/mapgen/%s.tres" % type).duplicate()
		for kind: int in KINDS:
			preset.symmetry = kind
			for size: int in SIZES:
				var spec: MapSpec = MapGen.spec_for(size * 3 + kind, StringName(type), size)
				var rng: DetRandom = DetRng.create(spec.map_seed, DetRandom.STREAM_MAPGEN)
				var result: MapGen.Result = MapGen.generate(spec, preset, rng)
				assert_bool(result.ok).is_true()
				assert_bool(MapSym.is_symmetric(result.mask, size, size, kind)).is_true()
				assert_int(_field_mismatches(result.field, size, kind)).is_equal(0)


## Cells whose noise value differs from their partner's (one count, so a broken writer fails once).
func _field_mismatches(field: PackedInt32Array, size: int, kind: int) -> int:
	var count: int = 0
	for i: int in size * size:
		if field[i] != field[MapSym.partner(i, size, size, kind)]:
			count += 1
	return count
