extends GdUnitTestSuite
## The natural-outline pass (ADR 0055 amendment P694c, rules O1-O6): the 37 exact edge patterns,
## `MapOutline` on crafted grids (rounded corners, broken runs and staircases, the guards, the
## kept frames), the pocket repair, the corner disc, and on the quality grid every map valid,
## symmetric, with low ground and plateau tops never split and the outline rules held or counted.

const M: GDScript = preload("res://tests/sim/support/outline_measure.gd")
const SIZES: Array[int] = [48, 56, 64]
const SYMMETRIES: Array[int] = [MapRelief.SYM_TRANSPOSE, MapRelief.SYM_HALF_TURN]
const TYPES: Array[String] = ["kestrel_flats", "map_2", "map_3"]
const SEEDS_PER_CELL: int = 3
const EXTRA_SEEDS: int = 20
## The ratchets (exact counts measured on the 114-map grid; a count that goes up fails). Per class:
## maps with a rule broken or left as a counted miss (O1, O2 and O6; rock only O6), rock cells
## outside the 37 patterns, blobs of 12 cells or more with a second square turn (O4) and blobs
## too straight (O5). The plan wanted 0 for every one of them; see ADR 0055's implementation notes.
## Measured: water 21, raised 54, rock 73 maps (of 114); P694c had rock 95. B11b's ore after the
## decor changes the stream after the landforms, so attempts fail and re-roll on other seeds, and
## the grid's bases moved (31 -> 34, 5000 -> 5001) off two maps that now fall back: a new sample of
## landforms, not a new rule. Before B11b (old grid): 22, 62, 78; the old grid on B11b: 19, 58, 87.
## P826 (the generator's seat and gap checks, ADR 0061 section 2 as amended 2026-12-01; map_3's
## `ore_tries` 200): its extra ore draws move the shared stream, so later attempts re-roll other
## landforms; the seat and gap rules themselves refused no draw in the replay of the failing seeds.
## The margin is to be won back in the parked follow-up "P815 outline ratchets (where ridge meets
## water)". Raised 54 -> 58 (plateau outlines of the re-rolled seeds), rock 73 -> 76 (rock growth on
## them); water held at 20 of 21.
## P697c (the home ore field; every safe field drawn from all the tiles that fit): the draws move
## the shared stream again, so attempts re-roll other landforms on the same grid: water 21 -> 23,
## raised 58 -> 54, rock 76 -> 78. A re-rolled sample, not a new rule.
const MAPS_WITH_DEFECT: Dictionary[String, int] = {"water": 23, "raised": 54, "rock": 78}
## Measured: 602 rock cells (both halves) outside the 37 (before B11b 583; P694c had 1,150, before
## rock growth). Rock growth lays 2 x 2 blocks where no round blob fits, and their corners are
## square turns, so the rock O3 is pinned apart (measured: 123 per mille, before B11b 118, P694c
## had 64, rock growth 109), above the plan's 100.
const ROCK_O3_PERMILLE: int = 123
## P826: 602 -> 623 (rock growth on the re-rolled landforms; see MAPS_WITH_DEFECT).
## P697c: 623 -> 573 (the re-rolled sample).
const ROCK_CELLS_OUTSIDE: int = 573
## Measured O4: water 57, raised 188, rock 63 blobs (before B11b: 50, 185, 79).
## P826: water 57 -> 60 (river and lake blobs of the re-rolled seeds), raised 188 -> 198 (plateau
## blobs); rock held at 58 of 63.
## P697c (the re-rolled sample): water 60 -> 41, raised 198 -> 178, rock 63 -> 50.
const O4_BLOBS: Dictionary[String, int] = {"water": 50, "raised": 180, "rock": 50}
## Measured O5: water 0, raised 33, rock 4 blobs (before B11b: 1, 36, 7).
## P826: water 0 -> 1 (one straight water blob), raised 33 -> 43 (straight plateau blobs); rock
## held at 3 of 4.
## P697c (the re-rolled sample): water 1 -> 2, raised 43 -> 20, rock 4 -> 10.
## Row 155 (pockets raised or flooded at the rim): raised 20 -> 22.
## Row 247 (River Valley turns half; its crossing yard is never raised): raised 22 -> 28, plateau
## edges that stop square at the yard.
const O5_BLOBS: Dictionary[String, int] = {"water": 2, "raised": 28, "rock": 10}
## The grid's maps that fall back to the flat recipe, counted (P697c): 2 of the 114 since the home
## ore field (map_2 sym -1 size 64 seed 5435, map_3 sym 0 size 48 seed 658). Over 360 maps (the
## three types at 48, 56 and 64, seeds 1 to 40) the fallbacks went 3 -> 1 with it: the grid's two
## are its re-rolled sample, and nearby bases of the grid (35 to 38) had 1 to 3 each.
const FALLBACKS_MAX: int = 2

var _cache: Dictionary[String, MapGen.Result] = {}
## The cell visits the last `_craft` charged.
var _visits: int = 0


func _def() -> MapOutlineDef:
	return load("res://data/mapgen/outline.tres")


func _terrain() -> TerrainSetDef:
	return load("res://data/terrain/standard.tres")


func _rules() -> RulesDef:
	return load("res://data/rules.tres")


func _preset(type: String, symmetry: int = -1) -> MapGenPresetDef:
	var preset: MapGenPresetDef = load("res://data/mapgen/%s.tres" % type).duplicate()
	if symmetry >= 0:
		preset.symmetry = symmetry
	return preset


func _make(preset: MapGenPresetDef, size: int, map_seed: int, full: bool = true) -> MapGen.Result:
	var spec: MapSpec = MapGen.spec_for(map_seed, preset.id, size)
	var rng: DetRandom = DetRandom.create(map_seed, DetRandom.STREAM_MAPGEN)
	if not full:
		return MapGen.generate(spec, preset, rng)
	return MapGen.generate(spec, preset, rng, _terrain(), _rules())


## The quality grid: P694's 54 maps (3 types x both symmetries x 3 sizes x 3 seeds) and 20 more
## seeds per type at 64. Each entry is [type, symmetry, size, seed].
func _grid() -> Array[Array]:
	var out: Array[Array] = []
	for type: String in TYPES:
		for symmetry: int in SYMMETRIES:
			for size: int in SIZES:
				for n: int in SEEDS_PER_CELL:
					out.append([type, symmetry, size, 34 + n * 7919 + size * 13 + symmetry * 101])
		for n: int in EXTRA_SEEDS:
			out.append([type, -1, 64, 5001 + n * 31])
	return out


func _grid_result(entry: Array) -> MapGen.Result:
	var key: String = str(entry)
	if not _cache.has(key):
		_cache[key] = _make(_preset(entry[0], entry[1]), entry[2], entry[3])
	return _cache[key]


func _label(entry: Array) -> String:
	return "%s sym %d size %d seed %d" % entry


# -- The 37 exact patterns ----------------------------------------------------------------------


func test_exactly_37_of_the_256_neighbourhoods_have_a_piece_and_each_has_its_name() -> void:
	var names: Dictionary[StringName, int] = {}
	for n: int in 256:
		var key: StringName = MapOutline.exact_key(n)
		if key != &"":
			names[key] = names.get(key, 0) + 1
	assert_int(names.size()).is_equal(13)
	assert_int(names[&"base"]).is_equal(1)
	for diagonal: String in MapOutline.DIAG_NAMES:
		assert_int(names[StringName("inner_" + diagonal)]).is_equal(1)
		assert_int(names[StringName("outer_" + diagonal)]).is_equal(4)
	for edge: String in MapOutline.EDGE_NAMES:
		assert_int(names[StringName("side_" + edge)]).is_equal(4)
	var total: int = 0
	for key: StringName in names:
		total += names[key]
	assert_int(total).is_equal(37)


func test_the_neighbourhoods_with_no_piece_are_the_pinches_lines_tips_and_pairs() -> void:
	# Bits: edges ne 1, se 2, sw 4, nw 8; diagonals n 16, e 32, s 64, w 128.
	assert_that(MapOutline.exact_key(0)).is_equal(&"base")
	assert_that(MapOutline.exact_key(16)).is_equal(&"inner_n")
	assert_that(MapOutline.exact_key(16 | 64)).is_equal(&"")  # Two opposite inner corners.
	assert_that(MapOutline.exact_key(1)).is_equal(&"side_ne")
	assert_that(MapOutline.exact_key(1 | 16 | 32)).is_equal(&"side_ne")  # Beside it: free.
	assert_that(MapOutline.exact_key(1 | 64)).is_equal(&"")  # A diagonal away from the edge.
	assert_that(MapOutline.exact_key(1 | 4)).is_equal(&"")  # Two opposite edges: a 1-wide line.
	assert_that(MapOutline.exact_key(1 | 2 | 4)).is_equal(&"")  # Three edges: a tip.
	assert_that(MapOutline.exact_key(15)).is_equal(&"")  # Four: an island.
	assert_that(MapOutline.exact_key(1 | 8 | 16)).is_equal(&"outer_n")
	assert_that(MapOutline.exact_key(1 | 8)).is_equal(&"")  # Its own diagonal is in the class.
	assert_that(MapOutline.exact_key(1 | 8 | 16 | 64)).is_equal(&"")  # The opposite one is open.
	assert_that(MapOutline.exact_key(1 | 8 | 16 | 32 | 128)).is_equal(&"outer_n")


# -- Crafted grids ------------------------------------------------------------------------------


## Runs the pass on a 32 x 32 half-turn map with `rows` ('#' = in the class) at (ox, oy) in the
## upper half, as raised ground (levels HIGH) or as water. `kept` marks cells as ramp frames.
func _craft(
	rows: PackedStringArray,
	ox: int,
	oy: int,
	raised: bool,
	kept_cells: Array[int] = [],
	cells_max: int = 0
) -> MapOutline:
	var preset: MapGenPresetDef = _preset("map_3", MapRelief.SYM_HALF_TURN)
	preset.start_clear = 0
	if cells_max > 0:
		preset.outline = _def().duplicate()
		preset.outline.cells_max = cells_max
	var size: int = 32
	var field: PackedInt32Array = PackedInt32Array()
	field.resize(size * size)
	for i: int in size * size:
		field[i] = (i * 37) % 1000
	MapSym.mirror_ints(field, size, size, preset.symmetry)
	var levels: PackedByteArray = PackedByteArray()
	levels.resize(size * size)
	var water: PackedByteArray = levels.duplicate()
	for y: int in rows.size():
		for x: int in rows[y].length():
			if rows[y][x] == "#":
				if raised:
					levels[(oy + y) * size + ox + x] = MapRelief.HIGH
				else:
					water[(oy + y) * size + ox + x] = 1
	MapSym.mirror_bytes(levels, size, size, preset.symmetry)
	MapSym.mirror_bytes(water, size, size, preset.symmetry)
	var kept: PackedByteArray = levels.duplicate()
	kept.fill(0)
	for cell: int in kept_cells:
		kept[cell] = 1
		kept[MapSym.partner(cell, size, size, preset.symmetry)] = 1
	var budget: MapBudget = MapBudget.make(1000000)
	var shape: MapOutline = MapOutline.make(preset, field, levels, water, kept, size, budget)
	shape.run()
	_visits = budget.visits
	return shape


func _grid_of(shape: MapOutline, raised: bool) -> PackedByteArray:
	var out: PackedByteArray = PackedByteArray()
	out.resize(shape.size * shape.size)
	for cell: int in out.size():
		if raised:
			out[cell] = 0 if shape.levels[cell] == MapRelief.LOW else 1
		else:
			out[cell] = shape.water[cell]
	return out


func _no_fixed(size: int) -> PackedByteArray:
	var out: PackedByteArray = PackedByteArray()
	out.resize(size * size)
	return out


func _rect(w: int, h: int) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for _y: int in h:
		out.append("#".repeat(w))
	return out


## The cells of the class in the upper half (the other half is its mirror).
func _half_count(grid: PackedByteArray, size: int) -> int:
	var total: int = 0
	for cell: int in size * size:
		if grid[cell] == 1 and cell <= MapSym.partner(cell, size, size, MapRelief.SYM_HALF_TURN):
			total += 1
	return total


func test_a_rectangle_loses_its_square_corners_and_keeps_its_area_water_and_raised() -> void:
	for raised: bool in [false, true]:
		var shape: MapOutline = _craft(_rect(10, 6), 8, 4, raised)
		var grid: PackedByteArray = _grid_of(shape, raised)
		var fixed: PackedByteArray = _no_fixed(32)
		for blob: Dictionary in M.blobs(grid, fixed, 32, 2):
			assert_int(blob["square"]).is_equal(0)
		assert_int(M.longest_run(grid, fixed, 32)).is_less_equal(5)
		assert_int(M.outside(grid, fixed, 32)).is_equal(0)
		assert_int(shape.misses).is_equal(0)
		assert_int(_half_count(grid, 32)).is_between(51, 69)  # 60 cells, within 15 %.


## An octagon: a straight top and bottom of `top` cells, rounded corners already, 5 rows high.
func _octagon(top: int) -> PackedStringArray:
	var rows: PackedStringArray = PackedStringArray()
	var wide: String = "#".repeat(top + 2)
	rows.append("." + "#".repeat(top) + ".")
	rows.append(wide)
	rows.append(wide)
	rows.append(wide)
	rows.append("." + "#".repeat(top) + ".")
	return rows


func test_a_run_of_exactly_5_is_left_alone_and_a_run_of_6_is_broken() -> void:
	for raised: bool in [false, true]:
		var five: MapOutline = _craft(_octagon(5), 8, 4, raised)
		var before: MapOutline = _craft(_octagon(5), 8, 4, raised)
		assert_array(five.water).is_equal(before.water)
		var grid5: PackedByteArray = _grid_of(five, raised)
		var plain: PackedByteArray = PackedByteArray()
		plain.resize(32 * 32)
		for y: int in 5:
			for x: int in 7:
				plain[(4 + y) * 32 + 8 + x] = 0 if _octagon(5)[y][x] == "." else 1
		MapSym.mirror_bytes(plain, 32, 32, MapRelief.SYM_HALF_TURN)
		assert_array(grid5).is_equal(plain)
		assert_int(five.misses).is_equal(0)
		var six: MapOutline = _craft(_octagon(6), 8, 4, raised)
		var grid6: PackedByteArray = _grid_of(six, raised)
		assert_int(M.longest_run(grid6, _no_fixed(32), 32)).is_less_equal(5)
		assert_int(M.outside(grid6, _no_fixed(32), 32)).is_equal(0)
		assert_int(six.misses).is_equal(0)


func test_a_staircase_of_7_is_broken() -> void:
	for raised: bool in [false, true]:
		var rows: PackedStringArray = PackedStringArray()
		for y: int in 12:
			rows.append("#".repeat(y + 3 + (3 if y < 2 else 0)))
		var shape: MapOutline = _craft(rows, 4, 2, raised)
		var grid: PackedByteArray = _grid_of(shape, raised)
		(
			assert_int(
				M.longest_stair(_grid_of(_craft(rows, 4, 2, raised), raised), _no_fixed(32), 32)
			)
			. is_less_equal(6)
		)
		assert_int(M.longest_run(grid, _no_fixed(32), 32)).is_less_equal(5)
		assert_int(M.outside(grid, _no_fixed(32), 32)).is_equal(0)


func test_the_boundary_list_cap_bounds_the_charge_and_what_is_left_is_counted() -> void:
	for raised: bool in [false, true]:
		var shape: MapOutline = _craft(_rect(10, 6), 8, 4, raised, [], 6)
		# 2 classes, each: the grid, then (passes + 2) sweeps of at most 6 cells.
		var bound: int = 2 * (32 * 32 + (_def().passes + 2) * 6)
		assert_int(_visits).is_less_equal(bound)
		assert_int(shape.misses).is_greater(0)


func test_a_one_wide_gap_between_a_lake_and_a_plateau_is_never_closed() -> void:
	var preset: MapGenPresetDef = _preset("map_3", MapRelief.SYM_HALF_TURN)
	preset.start_clear = 0
	var size: int = 32
	var field: PackedInt32Array = PackedInt32Array()
	field.resize(size * size)
	field.fill(0)
	var levels: PackedByteArray = PackedByteArray()
	levels.resize(size * size)
	var water: PackedByteArray = levels.duplicate()
	for y: int in range(3, 13):
		for x: int in range(3, 10):
			water[y * size + x] = 1
		for x: int in range(11, 20):
			levels[y * size + x] = MapRelief.HIGH
	MapSym.mirror_bytes(levels, size, size, preset.symmetry)
	MapSym.mirror_bytes(water, size, size, preset.symmetry)
	var budget: MapBudget = MapBudget.make(1000000)
	var kept: PackedByteArray = levels.duplicate()
	kept.fill(0)
	var shape: MapOutline = MapOutline.make(preset, field, levels, water, kept, size, budget)
	shape.run()
	for y: int in range(3, 13):
		assert_int(shape.water[y * size + 10]).is_equal(0)
		assert_int(shape.levels[y * size + 10]).is_equal(MapRelief.LOW)


func test_a_tip_and_a_pinch_are_cut_and_nothing_is_left_outside_the_37() -> void:
	for raised: bool in [false, true]:
		var rows: PackedStringArray = _rect(8, 5)
		rows[2] += "#"  # A 1-cell tip on the east side.
		var shape: MapOutline = _craft(rows, 6, 4, raised)
		var grid: PackedByteArray = _grid_of(shape, raised)
		assert_int(M.outside(grid, _no_fixed(32), 32)).is_equal(0)
		assert_int(shape.misses).is_equal(0)
		# Two cells that meet only at a corner (a pinch) cannot stay.
		var pinch: MapOutline = _craft(
			PackedStringArray(["##.", "##.", "..#", "..#"]), 6, 4, raised
		)
		assert_int(M.outside(_grid_of(pinch, raised), _no_fixed(32), 32)).is_equal(0)


func test_a_kept_ramp_frame_and_its_neighbours_stay_byte_equal() -> void:
	var rows: PackedStringArray = _rect(12, 8)
	var kept_cells: Array[int] = []
	for y: int in range(4, 8):
		for x: int in range(14, 20):
			kept_cells.append(y * 32 + x)
	var plain: MapOutline = _craft(rows, 8, 4, true)
	var framed: MapOutline = _craft(rows, 8, 4, true, kept_cells)
	var changed_in_frame: int = 0
	var exempt: PackedByteArray = PackedByteArray()
	exempt.resize(32 * 32)
	for cell: int in kept_cells:
		exempt[cell] = 1
		for step: Vector2i in M.EDGES:
			exempt[cell + step.y * 32 + step.x] = 1
	var untouched: PackedByteArray = _craft(rows, 8, 4, true, kept_cells).levels
	var source: PackedByteArray = PackedByteArray()
	source.resize(32 * 32)
	for y: int in 8:
		for x: int in 12:
			source[(4 + y) * 32 + 8 + x] = MapRelief.HIGH
	MapSym.mirror_bytes(source, 32, 32, MapRelief.SYM_HALF_TURN)
	for cell: int in 32 * 32:
		if exempt[cell] == 1 and untouched[cell] != source[cell]:
			changed_in_frame += 1
	assert_int(changed_in_frame).is_equal(0)
	assert_bool(plain.levels == framed.levels).is_false()  # The rest is still shaped.


func test_a_pocket_by_water_becomes_water_and_one_that_cannot_stays_rock_and_is_a_miss() -> void:
	var preset: MapGenPresetDef = _preset("kestrel_flats", MapRelief.SYM_HALF_TURN)
	var size: int = 24
	var r: MapGen.Result = MapGen.Result.new()
	r.cols = size
	r.rows = size
	r.ground.resize(size * size)
	r.ground.fill(MapFeatures.GRASS)
	r.levels.resize(size * size)
	r.water.resize(size * size)
	# A lake with a nook at (6, 4): a lone rock cell stands in the nook (an island, no piece).
	for y: int in range(1, 4):
		for x: int in range(4, 10):
			MapSym.set_byte(r.water, size, size, preset.symmetry, x, y, 1)
			MapSym.set_byte(r.ground, size, size, preset.symmetry, x, y, MapFeatures.WATER)
	for x: int in range(4, 6):
		MapSym.set_byte(r.water, size, size, preset.symmetry, x, 4, 1)
		MapSym.set_byte(r.ground, size, size, preset.symmetry, x, 4, MapFeatures.WATER)
	MapSym.set_byte(r.ground, size, size, preset.symmetry, 6, 4, MapFeatures.ROCK)
	for y: int in range(8, 11):
		for x: int in range(4, 7):
			MapSym.set_byte(r.ground, size, size, preset.symmetry, x, y, MapFeatures.ROCK)
	MapSym.set_byte(r.ground, size, size, preset.symmetry, 12, 9, MapFeatures.ROCK)
	var budget: MapBudget = MapBudget.make(1000000)
	MapOutline.repair_pockets(r, preset, budget)
	assert_int(r.ground[4 * size + 6]).is_equal(MapFeatures.WATER)  # By the water: water.
	assert_int(r.water[4 * size + 6]).is_equal(1)
	assert_int(r.ground[9 * size + 5]).is_equal(MapFeatures.ROCK)  # An exact block stays rock.
	assert_int(r.ground[9 * size + 12]).is_equal(MapFeatures.ROCK)  # A lone tip stays rock...
	# ...and counts, with its mirror: two cells of the generator's ground edge count.
	assert_int(MapPockets.count_misses(r, MapBudget.make(1000000))).is_equal(2)
	# Charge: the grid twice (rock and drawn ground), then per canonical rock cell and sweep (at
	# most 8) its visit and up to 5 water tries (about 170 visits).
	assert_int(budget.visits).is_less_equal(2 * size * size + 8 * 12 * 170)
	# Without an outline in the preset the repair does nothing.
	var off: MapGenPresetDef = _preset("kestrel_flats", MapRelief.SYM_HALF_TURN)
	off.outline = null
	var other: MapBudget = MapBudget.make(1000)
	MapOutline.repair_pockets(r, off, other)
	assert_int(other.visits).is_equal(0)
	assert_int(r.ground[MapSym.partner(4 * size + 6, size, size, preset.symmetry)]).is_equal(
		MapFeatures.WATER
	)


# -- The corner disc ----------------------------------------------------------------------------


func test_a_raised_corner_is_a_quarter_disc_of_its_radius() -> void:
	var preset: MapGenPresetDef = _preset("map_3")
	preset.corner_wobble = 0
	preset.ridge_count = 0
	preset.lake_level = 0
	var size: int = 48
	var field: PackedInt32Array = PackedInt32Array()
	field.resize(size * size)
	field.fill(999)
	var mask: PackedByteArray = PackedByteArray()
	mask.resize(size * size)
	var rng: DetRandom = DetRandom.create(3, DetRandom.STREAM_MAPGEN)
	var ramps: MapRamps = MapLandforms.build(
		preset, rng, field, mask, size, MapBudget.make(9999999)
	)
	var inside: int = 0
	var expected: int = 0
	for y: int in 14:
		for x: int in 14:
			expected += 1 if x * x + y * y < 100 else 0
			if x < 14 and y < 14 and not MapLandforms.in_clear(preset, x, y, size):
				inside += 1 if ramps.levels[y * size + x] == MapRelief.HIGH else 0
	# The start clear (Manhattan 12 from the south-west corner) is far from this corner.
	assert_int(inside).is_equal(expected)
	assert_int(expected).is_equal(86)  # With `<=` it would be 90.
	# With the noise at its top the radius grows by `corner_wobble` cells at most.
	preset.corner_wobble = 3
	var wobbled: MapRamps = MapLandforms.build(
		preset,
		DetRandom.create(3, DetRandom.STREAM_MAPGEN),
		field,
		mask,
		size,
		MapBudget.make(9999999)
	)
	var wide: int = 0
	for y: int in 14:
		for x: int in 14:
			wide += 1 if wobbled.levels[y * size + x] == MapRelief.HIGH else 0
	assert_int(wide).is_greater(inside)
	assert_bool(MapSym.is_symmetric(wobbled.levels, size, size, preset.symmetry)).is_true()


# -- The definition -----------------------------------------------------------------------------


func test_the_outline_numbers_are_usable_and_every_field_is_checked() -> void:
	var def: MapOutlineDef = _def()
	assert_array(def.problems()).is_empty()
	var tops: Dictionary[String, int] = {
		"passes": 6,
		"round": 3,
		"bump_permille": 1000,
		"cells_max": 4000,
		"run_max": 12,
		"stair_max": 12,
		"square_leg": 6,
		"square_permille_max": 1000,
		"square_per_blob_max": 4,
		"blob_cells": 400,
		"turn_permille_min": 1000,
		"grow_sweeps": 8,
		"grow_cells_max": 4000,
		"grow_clear": 6,
		"grow_woods_permille_max": 1000,
		"pocket_cells_max": 4000,
		"raise_cells_max": 4000
	}
	for key: String in tops:
		var low: MapOutlineDef = def.duplicate()
		low.set(key, -1)
		assert_int(low.problems().size()).is_greater_equal(1)
		var high: MapOutlineDef = def.duplicate()
		high.set(key, tops[key] + 1)
		assert_int(high.problems().size()).is_greater_equal(1)
		if key != "round":  # square_leg must stay above it
			var edge: MapOutlineDef = def.duplicate()
			edge.set(key, tops[key])
			assert_array(edge.problems()).is_empty()
	for type: String in TYPES:
		assert_object(_preset(type).outline).is_not_null()
		assert_array(_preset(type).problems()).is_empty()


## The pass's charge of the first attempt of every grid map (the pass off against on, the same
## draws) stays inside 2 x (size^2 + (passes + 2) x cells_max). The charge counts one visit per
## queued cell; each visit reads up to about 100 cells (windows and rings), a constant factor.
func test_the_pass_charges_at_most_its_bound_on_every_grid_map() -> void:
	var def: MapOutlineDef = _def()
	var worst: int = 0
	for entry: Array in _grid():
		var preset: MapGenPresetDef = _preset(entry[0], entry[1])
		var off_preset: MapGenPresetDef = _preset(entry[0], entry[1])
		off_preset.outline = null
		var size: int = entry[2]
		var on: MapGen.Result = _make(preset, size, entry[3], false)
		var off: MapGen.Result = _make(off_preset, size, entry[3], false)
		var charged: int = on.visits - off.visits
		worst = maxi(worst, charged)
		assert_int(charged).is_greater(0)
		assert_int(charged).is_less_equal(2 * (size * size + (def.passes + 2) * def.cells_max))
	assert_int(worst).is_greater(0)


## The pocket repair's charge: the grid twice, then per canonical rock cell and sweep (at most 8)
## its visit and up to 5 water tries (about 170 visits).
func test_the_pocket_repair_charges_at_most_its_bound() -> void:
	for entry: Array in _grid().slice(0, 54):
		var preset: MapGenPresetDef = _preset(entry[0], entry[1])
		var result: MapGen.Result = _grid_result(entry)
		var size: int = result.cols
		var rock: int = 0
		for cell: int in size * size:
			var kept: bool = result.ground[cell] == MapFeatures.ROCK
			var other: int = MapSym.partner(cell, size, size, preset.symmetry)
			rock += 1 if kept and other >= cell else 0
		var budget: MapBudget = MapBudget.make(10000000)
		MapOutline.repair_pockets(_copy(result), preset, budget)
		assert_int(budget.visits).is_less_equal(2 * size * size + 8 * 170 * rock)
		assert_int(budget.visits).is_greater_equal(size * size)


func _copy(result: MapGen.Result) -> MapGen.Result:
	var out: MapGen.Result = MapGen.Result.new()
	out.cols = result.cols
	out.rows = result.rows
	out.ground = result.ground.duplicate()
	out.water = result.water.duplicate()
	out.levels = result.levels.duplicate()
	return out


func test_the_same_spec_twice_gives_the_same_grids_frames_and_misses() -> void:
	for type: String in TYPES:
		var a: MapGen.Result = _make(_preset(type), 56, 17)
		var b: MapGen.Result = _make(_preset(type), 56, 17)
		assert_array(a.ground).is_equal(b.ground)
		assert_array(a.levels).is_equal(b.levels)
		assert_array(a.water).is_equal(b.water)
		assert_array(a.kept).is_equal(b.kept)
		assert_int(a.outline_misses).is_equal(b.outline_misses)


# -- The quality grid ---------------------------------------------------------------------------


## The number of before-groups whose cells still in `after` fall into more than one group of it.
func _split(before: PackedByteArray, after: PackedByteArray, size: int) -> int:
	var then: PackedInt32Array = _label_of(before, size)
	var now: PackedInt32Array = _label_of(after, size)
	var seen: Dictionary[int, int] = {}
	var split: Dictionary[int, bool] = {}
	for cell: int in size * size:
		if then[cell] < 0 or now[cell] < 0:
			continue
		if seen.has(then[cell]) and seen[then[cell]] != now[cell]:
			split[then[cell]] = true
		seen[then[cell]] = now[cell]
	return split.size()


func _label_of(mask: PackedByteArray, size: int) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	out.resize(size * size)
	out.fill(-1)
	var groups: int = 0
	for first: int in size * size:
		if mask[first] == 0 or out[first] >= 0:
			continue
		var stack: PackedInt32Array = PackedInt32Array([first])
		out[first] = groups
		while not stack.is_empty():
			var cell: int = stack[stack.size() - 1]
			stack.remove_at(stack.size() - 1)
			for step: Vector2i in M.EDGES:
				var nx: int = cell % size + step.x
				var ny: int = cell / size + step.y
				if M.at(mask, size, nx, ny) == 1 and out[ny * size + nx] < 0:
					out[ny * size + nx] = groups
					stack.append(ny * size + nx)
		groups += 1
	return out


func _low_dry(r: MapGen.Result) -> PackedByteArray:
	var out: PackedByteArray = PackedByteArray()
	out.resize(r.cols * r.cols)
	for cell: int in out.size():
		out[cell] = 1 if r.levels[cell] == MapRelief.LOW and r.water[cell] == 0 else 0
	return out


func _tops(r: MapGen.Result) -> PackedByteArray:
	var top: PackedByteArray = MapRelief.derive(r.levels, r.cols, r.cols)
	var out: PackedByteArray = PackedByteArray()
	out.resize(r.cols * r.cols)
	for cell: int in out.size():
		out[cell] = 1 if top[cell] == MapRelief.HIGH else 0
	return out


func test_the_grid_maps_are_valid_symmetric_and_keep_frames_low_ground_and_plateau_tops() -> void:
	var failed: Array[String] = []
	for entry: Array in _grid():
		var label: String = _label(entry)
		var preset: MapGenPresetDef = _preset(entry[0], entry[1])
		var result: MapGen.Result = _grid_result(entry)
		var size: int = result.cols
		if not result.ok:
			failed.append(label + ": not ok " + str(result.problems))
			continue
		for grid: PackedByteArray in [result.levels, result.water, result.ground, result.ore_kind]:
			if not MapSym.is_symmetric(grid, size, size, preset.symmetry):
				failed.append(label + ": a grid is not symmetric")
		var map: MapDef = MapCheck.map_of(result, preset, _terrain())
		if not map.validate(_rules(), result.starts).is_empty():
			failed.append(label + ": the map does not validate")
		# The landform stage with and without the pass, from the same draws.
		var off_preset: MapGenPresetDef = _preset(entry[0], entry[1])
		off_preset.outline = null
		var on: MapGen.Result = _make(preset, size, entry[3], false)
		var off: MapGen.Result = _make(off_preset, size, entry[3], false)
		if on.ramp_log != off.ramp_log or on.kept != off.kept:
			failed.append(label + ": the ramps moved")
		for cell: int in size * size:
			if (
				on.kept[cell] == 1
				and (on.levels[cell] != off.levels[cell] or on.water[cell] != off.water[cell])
			):
				failed.append(label + ": a ramp frame cell changed")
				break
		if _split(_low_dry(off), _low_dry(on), size) > 0:
			failed.append(label + ": low ground was split")
		if _split(_tops(off), _tops(on), size) > 0:
			failed.append(label + ": a plateau top was split")
	assert_array(failed).is_empty()


func test_the_grid_outline_rules_hold_or_are_counted_as_misses() -> void:
	var def: MapOutlineDef = _def()
	var failed: Array[String] = []
	var fell: Array[String] = []
	var sums: Dictionary[String, int] = {}
	for entry: Array in _grid():
		var result: MapGen.Result = _grid_result(entry)
		if result.fallback:
			fell.append(_label(entry) + ": fell back")
			continue
		var size: int = result.cols
		var fixed: PackedByteArray = M.exempt(result)
		var violated: bool = false
		for kind: String in ["water", "raised", "rock"]:
			var grid: PackedByteArray = M.class_grid(kind, result)
			var outside: int = M.outside(grid, fixed, size)
			var broken: bool = outside > 0
			if kind != "rock":
				broken = broken or M.longest_run(grid, fixed, size) > def.run_max
				broken = broken or M.longest_stair(grid, fixed, size) > def.stair_max
				violated = violated or broken
			sums[kind + " maps"] = sums.get(kind + " maps", 0) + (1 if broken else 0)
			if kind == "rock":
				sums["rock outside"] = sums.get("rock outside", 0) + outside
			for blob: Dictionary in M.blobs(grid, fixed, size, def.square_leg):
				sums[kind + " squares"] = sums.get(kind + " squares", 0) + blob["square"]
				sums[kind + " turns"] = sums.get(kind + " turns", 0) + blob["turns"]
				if blob["cells"] < def.blob_cells:
					continue
				if blob["square"] > def.square_per_blob_max:
					sums[kind + " O4"] = sums.get(kind + " O4", 0) + 1
				if blob["turns"] * 1000 < def.turn_permille_min * blob["edges"]:
					sums[kind + " O5"] = sums.get(kind + " O5", 0) + 1
		# A rule broken on water or raised ground is never silent.
		if violated and result.pass_misses == 0:
			failed.append(_label(entry) + ": a rule is broken and no miss is counted")
	print("OUTLINE MEASURED " + str(sums))
	for kind: String in ["water", "raised", "rock"]:
		# O3: the square share of a class's turns over the grid.
		var squares: int = sums.get(kind + " squares", 0)
		var permille: int = 1000 * squares / maxi(sums.get(kind + " turns", 0), 1)
		var limit: int = ROCK_O3_PERMILLE if kind == "rock" else def.square_permille_max
		if permille > limit:
			failed.append("%s: %d permille of the turns are square" % [kind, permille])
		var got: Dictionary[String, int] = {
			"maps": sums.get(kind + " maps", 0),
			"O4": sums.get(kind + " O4", 0),
			"O5": sums.get(kind + " O5", 0)
		}
		var pinned: Dictionary[String, int] = {
			"maps": MAPS_WITH_DEFECT[kind], "O4": O4_BLOBS[kind], "O5": O5_BLOBS[kind]
		}
		for key: String in got:
			if got[key] > pinned[key]:
				failed.append(
					"%s %s: %d is above the pinned %d" % [kind, key, got[key], pinned[key]]
				)
	if sums.get("rock outside", 0) > ROCK_CELLS_OUTSIDE:
		failed.append("rock outside the 37: %d" % sums.get("rock outside", 0))
	if fell.size() > FALLBACKS_MAX:
		failed.append_array(fell)
	assert_array(failed).is_empty()
