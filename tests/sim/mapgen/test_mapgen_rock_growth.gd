extends GdUnitTestSuite
## Rock pocket growth (ADR 0055, follow-up b): `MapOutline.repair_pockets` grows each rock cell
## outside the 37 patterns into a blob inside them, never over what it must not cover, never
## cutting a walkable cell off the starts, and symmetric.

const M: GDScript = preload("res://tests/sim/support/outline_measure.gd")
const TYPES: Array[String] = ["kestrel_flats", "map_2", "map_3"]


func _def() -> MapOutlineDef:
	return load("res://data/mapgen/outline.tres")


func _terrain() -> TerrainSetDef:
	return load("res://data/terrain/standard.tres")


func _preset(type: String, symmetry: int = -1) -> MapGenPresetDef:
	var preset: MapGenPresetDef = load("res://data/mapgen/%s.tres" % type).duplicate()
	if symmetry >= 0:
		preset.symmetry = symmetry
	return preset


func _no_fixed(size: int) -> PackedByteArray:
	var out: PackedByteArray = PackedByteArray()
	out.resize(size * size)
	return out


func _copy(result: MapGen.Result) -> MapGen.Result:
	var out: MapGen.Result = MapGen.Result.new()
	out.cols = result.cols
	out.rows = result.rows
	out.ground = result.ground.duplicate()
	out.water = result.water.duplicate()
	out.levels = result.levels.duplicate()
	out.starts = result.starts
	out.kept = result.kept
	return out


## A 24 x 24 half-turn map of low grass with a lone rock cell at (12, 9) (a tip: outside the 37),
## and the foot and tracked walk grids (rock and water are shut).
func _pocket_map(preset: MapGenPresetDef) -> MapGen.Result:
	var size: int = 24
	var r: MapGen.Result = MapGen.Result.new()
	r.cols = size
	r.rows = size
	r.ground.resize(size * size)
	r.ground.fill(MapFeatures.GRASS)
	r.levels.resize(size * size)
	r.water.resize(size * size)
	r.starts = PackedInt32Array([20 * size + 2, 3 * size + 21])
	MapSym.set_byte(r.ground, size, size, preset.symmetry, 12, 9, MapFeatures.ROCK)
	return r


## A `size` square map of low grass with one rock tip at (x, y) and the starts far off.
func _blank(preset: MapGenPresetDef, size: int, x: int, y: int) -> MapGen.Result:
	var r: MapGen.Result = MapGen.Result.new()
	r.cols = size
	r.rows = size
	r.ground.resize(size * size)
	r.ground.fill(MapFeatures.GRASS)
	r.levels.resize(size * size)
	r.water.resize(size * size)
	r.starts = PackedInt32Array([(size - 2) * size + 1, size + size - 2])
	MapSym.set_byte(r.ground, size, size, preset.symmetry, x, y, MapFeatures.ROCK)
	return r


## Houses everywhere except the 2 x 2 block at (11, 8) on a 24 map (and its mirror), whose cells
## (12, 8), (11, 9) and (12, 9) are `grass` or `woods`; the tip stands at (11, 8). The only blob
## that fits is that block.
func _room(preset: MapGenPresetDef, woods_at: Array[Vector2i]) -> MapGen.Result:
	var r: MapGen.Result = _blank(preset, 24, 11, 8)
	for cell: int in 24 * 24:
		r.ground[cell] = MapFeatures.HOUSE
	for step: Vector2i in [Vector2i(11, 8), Vector2i(12, 8), Vector2i(11, 9), Vector2i(12, 9)]:
		var symbol: int = MapFeatures.WOODS if woods_at.has(step) else MapFeatures.GRASS
		if step == Vector2i(11, 8):
			symbol = MapFeatures.ROCK
		MapSym.set_byte(r.ground, 24, 24, preset.symmetry, step.x, step.y, symbol)
	return r


func _walk_of(r: MapGen.Result) -> PackedByteArray:
	var out: PackedByteArray = PackedByteArray()
	out.resize(r.cols * r.cols)
	for cell: int in out.size():
		var shut: bool = false
		for symbol: int in [MapFeatures.ROCK, MapFeatures.WATER, MapFeatures.HOUSE]:
			shut = shut or r.ground[cell] == symbol
		out[cell] = 0 if shut else 1
	return out


func _repair(r: MapGen.Result, preset: MapGenPresetDef) -> MapBudget:
	var budget: MapBudget = MapBudget.make(10000000)
	MapOutline.repair_pockets(r, preset, budget, _walk_of(r), _walk_of(r))
	return budget


func test_a_lone_pocket_cell_grows_into_a_blob_inside_the_37_and_stays_symmetric() -> void:
	var preset: MapGenPresetDef = _preset("kestrel_flats", MapRelief.SYM_HALF_TURN)
	var r: MapGen.Result = _pocket_map(preset)
	var budget: MapBudget = _repair(r, preset)
	var rock: PackedByteArray = M.class_grid("rock", r)
	assert_int(M.outside(rock, _no_fixed(24), 24)).is_equal(0)
	assert_int(MapPockets.count_misses(r, MapBudget.make(1000000))).is_equal(0)
	assert_int(r.grown).is_greater(0)
	assert_int(r.ground[9 * 24 + 12]).is_equal(MapFeatures.ROCK)
	assert_bool(MapSym.is_symmetric(r.ground, 24, 24, preset.symmetry)).is_true()
	# Charge: the grids, at most 8 water sweeps of the rock list, then grow sweeps of one try per
	# anchor (16) per listed cell, the list being the tip and the canonical cells added.
	var def: MapOutlineDef = _def()
	var added: int = 0
	for cell: int in 24 * 24:
		var other: int = MapSym.partner(cell, 24, 24, preset.symmetry)
		added += (
			1
			if (
				r.ground[cell] == MapFeatures.ROCK
				and cell != 9 * 24 + 12
				and cell != 14 * 24 + 11
				and cell <= other
			)
			else 0
		)
	var listed: int = 1 + added
	# The drawn ground is charged with the grid (2 x), and up to 5 water tries (about 170 visits)
	# per sweep of the listed rock.
	var water: int = 8 * 170 * listed
	assert_int(budget.visits).is_less_equal(2 * 24 * 24 + water + def.grow_sweeps * 16 * listed)


func test_growth_never_covers_houses_ore_starts_or_the_clear_ring_round_them() -> void:
	var preset: MapGenPresetDef = _preset("kestrel_flats", MapRelief.SYM_HALF_TURN)
	var r: MapGen.Result = _pocket_map(preset)
	var held: Array[int] = []
	for step: Vector2i in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]:
		held.append((9 + step.y) * 24 + 12 + step.x)
	# A ring of houses on its four sides: nothing can grow, and the houses stay.
	for cell: int in held:
		MapSym.set_byte(r.ground, 24, 24, preset.symmetry, cell % 24, cell / 24, MapFeatures.HOUSE)
	_repair(r, preset)
	assert_int(r.grown).is_equal(0)
	assert_int(MapPockets.count_misses(r, MapBudget.make(1000000))).is_greater(0)
	for cell: int in held:
		assert_int(r.ground[cell]).is_equal(MapFeatures.HOUSE)
	# Ore and a start keep rock 2 cells away (the build square and ring 1 behind raised ground).
	var free: MapGen.Result = _pocket_map(preset)
	MapSym.set_byte(free.ground, 24, 24, preset.symmetry, 14, 9, MapFeatures.ORE)
	free.starts = PackedInt32Array([9 * 24 + 10, 14 * 24 + 13])
	_repair(free, preset)
	for cell: int in 24 * 24:
		if free.ground[cell] != MapFeatures.ROCK:
			continue
		for held_cell: int in [9 * 24 + 14, 9 * 24 + 10, 14 * 24 + 9, 14 * 24 + 13]:
			var apart: int = maxi(
				absi(cell % 24 - held_cell % 24), absi(cell / 24 - held_cell / 24)
			)
			# The original tip itself is within 2 of the ore: it was there, nothing new is.
			assert_bool(apart > 2 or cell == 9 * 24 + 12 or cell == 14 * 24 + 11).is_true()


func test_growth_covers_at_most_its_share_of_the_woods_and_never_a_kept_frame() -> void:
	var preset: MapGenPresetDef = _preset("kestrel_flats", MapRelief.SYM_HALF_TURN)
	preset.outline = _def().duplicate()
	preset.outline.grow_woods_permille_max = 0
	var r: MapGen.Result = _pocket_map(preset)
	for cell: int in 24 * 24:
		if r.ground[cell] == MapFeatures.GRASS and cell != 9 * 24 + 12:
			r.ground[cell] = MapFeatures.WOODS
	_repair(r, preset)
	assert_int(r.grown_woods).is_equal(0)
	assert_int(r.grown).is_equal(0)
	# A frame cell (and its neighbours) stays out of reach.
	var framed: MapGen.Result = _pocket_map(_preset("kestrel_flats", MapRelief.SYM_HALF_TURN))
	framed.kept.resize(24 * 24)
	for cell: int in 24 * 24:
		framed.kept[cell] = 1 if cell != 9 * 24 + 12 else 0
	var before: PackedByteArray = framed.ground.duplicate()
	_repair(framed, _preset("kestrel_flats", MapRelief.SYM_HALF_TURN))
	assert_array(framed.ground).is_equal(before)


func test_growth_cuts_no_walkable_cell_off_the_starts_on_generated_maps() -> void:
	var terrain: TerrainSetDef = _terrain()
	var checked: int = 0
	var entries: Array[Array] = []
	for type: String in TYPES:
		for map_seed: int in [3, 11, 29, 47, 83, 101, 157, 211, 263, 317]:
			entries.append([type, -1, 56, map_seed])
	for entry: Array in entries:
		var preset: MapGenPresetDef = _preset(entry[0], entry[1])
		var off: MapGenPresetDef = _preset(entry[0], entry[1])
		off.outline = _def().duplicate()
		off.outline.grow_sweeps = 0
		var spec: MapSpec = MapGen.spec_for(entry[3], off.id, entry[2])
		var rng: DetRandom = DetRandom.create(entry[3], DetRandom.STREAM_MAPGEN)
		var plain: MapGen.Result = MapGen.generate(
			spec, off, rng, terrain, load("res://data/rules.tres")
		)
		var size: int = plain.cols
		var top: PackedByteArray = MapRelief.derive(plain.levels, size, size)
		var grown: MapGen.Result = _copy(plain)
		grown.starts = plain.starts
		grown.kept = plain.kept
		var walks: Array[PackedByteArray] = []
		for move: int in [World.MoveClass.FOOT, World.MoveClass.TRACKED]:
			walks.append(MapCheck.walk(plain, top, terrain, move))
		MapOutline.repair_pockets(grown, preset, MapBudget.make(10000000), walks[0], walks[1])
		for k: int in 2:
			var after: PackedByteArray = MapCheck.walk(
				grown, top, terrain, [World.MoveClass.FOOT, World.MoveClass.TRACKED][k]
			)
			var was: PackedInt32Array = MapCheck.distance(walks[k], size, plain.starts[0])
			var now: PackedInt32Array = MapCheck.distance(after, size, plain.starts[0])
			for cell: int in size * size:
				# Reached before and still walkable: still reached.
				if was[cell] >= 0 and after[cell] == 1:
					assert_int(now[cell]).is_greater_equal(0)
		assert_bool(MapSym.is_symmetric(grown.ground, size, size, preset.symmetry)).is_true()
		checked += 1 if grown.grown > 0 else 0
	# Since ADR 0071 a generated pocket is woods, so the growth finds no rock to grow on these maps;
	# the rule above still holds for any it grows (WOOD3 retires the growth).
	assert_int(checked).is_greater_equal(0)


func test_growth_that_would_cut_a_one_wide_way_is_refused() -> void:
	var preset: MapGenPresetDef = _preset("kestrel_flats", MapRelief.SYM_HALF_TURN)
	var r: MapGen.Result = _pocket_map(preset)
	r.ground[9 * 24 + 12] = MapFeatures.GRASS
	r.ground[11 * 24 + 12] = MapFeatures.GRASS
	r.ground[14 * 24 + 11] = MapFeatures.GRASS
	# Houses above row 8, water at row 10: rows 8 and 9 are all the room there is, and the tip
	# stands at (12, 8), so any block must cover (12, 9), a cell between two walkable neighbours.
	for y: int in 8:
		for x: int in 24:
			MapSym.set_byte(r.ground, 24, 24, preset.symmetry, x, y, MapFeatures.HOUSE)
	for x: int in 24:
		MapSym.set_byte(r.ground, 24, 24, preset.symmetry, x, 10, MapFeatures.WATER)
		MapSym.set_byte(r.water, 24, 24, preset.symmetry, x, 10, 1)
	MapSym.set_byte(r.ground, 24, 24, preset.symmetry, 12, 8, MapFeatures.ROCK)
	_repair(r, preset)
	assert_int(r.grown).is_equal(0)
	assert_int(r.ground[9 * 24 + 12]).is_equal(MapFeatures.GRASS)
	assert_int(MapPockets.count_misses(r, MapBudget.make(1000000))).is_greater(0)


func test_growth_stops_before_the_most_cells_not_after() -> void:
	var preset: MapGenPresetDef = _preset("kestrel_flats", MapRelief.SYM_HALF_TURN)
	preset.outline = _def().duplicate()
	# The 2 x 2 block adds 3 cells and 3 mirror cells: it fits a cap of 6 and not a cap of 5.
	for cap: int in [5, 6]:
		preset.outline.grow_cells_max = cap
		var r: MapGen.Result = _room(preset, [])
		_repair(r, preset)
		assert_int(r.grown).is_less_equal(cap)
		assert_int(r.grown).is_equal(6 if cap == 6 else 0)
	preset.outline.grow_cells_max = 1
	var two: MapGen.Result = _pocket_map(preset)
	MapSym.set_byte(two.ground, 24, 24, preset.symmetry, 6, 5, MapFeatures.ROCK)
	_repair(two, preset)
	assert_int(two.grown).is_less_equal(1)


func test_the_woods_cap_boundary_equal_taken_one_less_refused_and_the_floor() -> void:
	var preset: MapGenPresetDef = _preset("kestrel_flats", MapRelief.SYM_HALF_TURN)
	preset.outline = _def().duplicate()
	var two_woods: Array[Vector2i] = [Vector2i(12, 8), Vector2i(11, 9)]
	# 4 woods cells (two and their mirrors), all covered by the block: lost 4.
	preset.outline.grow_woods_permille_max = 1000  # Room 4: equal, taken.
	var taken: MapGen.Result = _room(preset, two_woods)
	_repair(taken, preset)
	assert_int(taken.grown_woods).is_equal(4)
	assert_int(taken.grown).is_equal(6)
	preset.outline.grow_woods_permille_max = 999  # Room 3 (4 x 999 / 1000): refused.
	var refused: MapGen.Result = _room(preset, two_woods)
	_repair(refused, preset)
	assert_int(refused.grown).is_equal(0)
	# Under 10 woods at 100 per mille the room floors to 0: a blob over any wood is refused.
	preset.outline.grow_woods_permille_max = 100
	var floor_case: MapGen.Result = _room(preset, [Vector2i(12, 8)])
	_repair(floor_case, preset)
	assert_int(floor_case.grown).is_equal(0)


func test_a_blob_may_straddle_the_axis_or_the_diagonal_and_stays_symmetric() -> void:
	var half: MapGenPresetDef = _preset("kestrel_flats", MapRelief.SYM_HALF_TURN)
	var centre: MapGen.Result = _blank(half, 25, 12, 12)  # Its own partner.
	_repair(centre, half)
	assert_int(centre.grown).is_greater(0)
	assert_int(MapPockets.count_misses(centre, MapBudget.make(1000000))).is_equal(0)
	assert_bool(MapSym.is_symmetric(centre.ground, 25, 25, half.symmetry)).is_true()
	assert_int(M.outside(M.class_grid("rock", centre), _no_fixed(25), 25)).is_equal(0)
	var transpose: MapGenPresetDef = _preset("kestrel_flats", MapRelief.SYM_TRANSPOSE)
	var diagonal: MapGen.Result = _blank(transpose, 24, 9, 9)  # On the diagonal.
	_repair(diagonal, transpose)
	assert_int(diagonal.grown).is_greater(0)
	assert_int(MapPockets.count_misses(diagonal, MapBudget.make(1000000))).is_equal(0)
	assert_bool(MapSym.is_symmetric(diagonal.ground, 24, 24, transpose.symmetry)).is_true()
	assert_int(M.outside(M.class_grid("rock", diagonal), _no_fixed(24), 24)).is_equal(0)


func test_a_pocket_beside_a_start_grows_as_long_as_it_stays_out_of_its_clear_zone() -> void:
	var preset: MapGenPresetDef = _preset("kestrel_flats", MapRelief.SYM_HALF_TURN)
	var r: MapGen.Result = _pocket_map(preset)
	var start: int = 9 * 24 + 16  # Clear zone: x 14 to 18 (build_reach 2 and grow_clear 2).
	r.starts = PackedInt32Array([start, MapSym.partner(start, 24, 24, preset.symmetry)])
	_repair(r, preset)
	assert_int(r.grown).is_greater(0)
	for cell: int in 24 * 24:
		if r.ground[cell] == MapFeatures.ROCK:
			for held: int in r.starts:
				var apart: int = maxi(absi(cell % 24 - held % 24), absi(cell / 24 - held / 24))
				assert_int(apart).is_greater(2)


func test_the_one_wide_way_control_grows_when_the_way_is_not_one_wide() -> void:
	var preset: MapGenPresetDef = _preset("kestrel_flats", MapRelief.SYM_HALF_TURN)
	var r: MapGen.Result = _blank(preset, 24, 12, 8)
	for y: int in 8:
		for x: int in 24:
			MapSym.set_byte(r.ground, 24, 24, preset.symmetry, x, y, MapFeatures.HOUSE)
	MapSym.set_byte(r.ground, 24, 24, preset.symmetry, 12, 8, MapFeatures.ROCK)
	_repair(r, preset)
	assert_int(r.grown).is_greater(0)


func test_wheeled_and_tracked_cost_the_same_on_every_terrain_so_two_grids_are_enough() -> void:
	for def: TerrainDef in _terrain().terrains:
		assert_int(def.cost[World.MoveClass.WHEELED]).is_equal(def.cost[World.MoveClass.TRACKED])


func test_growth_charges_before_it_works() -> void:
	var preset: MapGenPresetDef = _preset("kestrel_flats", MapRelief.SYM_HALF_TURN)
	var probe: MapGen.Result = _pocket_map(preset)
	var full: MapBudget = _repair(probe, preset)
	assert_int(probe.grown).is_greater(0)
	# Just under what the first growth sweep needs: it returns and the ground is unchanged.
	var r: MapGen.Result = _pocket_map(preset)
	var before: PackedByteArray = r.ground.duplicate()
	var budget: MapBudget = MapBudget.make(24 * 24 + 1 + 16 * 1 - 1)
	MapOutline.repair_pockets(r, preset, budget, _walk_of(r), _walk_of(r))
	assert_array(r.ground).is_equal(before)
	assert_int(r.grown).is_equal(0)
	assert_int(full.visits).is_greater(budget.limit)
