extends GdUnitTestSuite
## Plan row 154: what `MapPockets` makes of an unreachable pocket (plateau, woods, water, then woods
## as the last resort since ADR 0071, in
## that order, never over a start, ore or keep-clear cell), that both mirror halves get the same
## decision, rock never left between water and land, and that `outline_misses` is the count of
## tests/sim/mapgen/support/kit_fallbacks.gd.

const KitFallbacks: GDScript = preload("res://tests/sim/mapgen/support/kit_fallbacks.gd")
const SIZE: int = 32
const TYPES: Array[String] = ["kestrel_flats", "map_2", "map_3"]

## The symmetry of the crafted maps (half turn unless a test makes it the transpose).
var _sym: int = MapRelief.SYM_HALF_TURN


func _terrain() -> TerrainSetDef:
	return load("res://data/terrain/standard.tres")


func _rules() -> RulesDef:
	return load("res://data/rules.tres")


func _preset() -> MapGenPresetDef:
	var preset: MapGenPresetDef = load("res://data/mapgen/kestrel_flats.tres").duplicate()
	preset.symmetry = _sym
	preset.outline = preset.outline.duplicate()
	preset.outline.run_max = 12  # The crafted shapes are bigger than the shipped runs.
	preset.outline.stair_max = 12
	return preset


## A 32 x 32 low grass map with the starts far from the crafted shapes.
func _map() -> MapGen.Result:
	var r: MapGen.Result = MapGen.Result.new()
	r.cols = SIZE
	r.rows = SIZE
	r.ground.resize(SIZE * SIZE)
	r.ground.fill(MapFeatures.GRASS)
	r.levels.resize(SIZE * SIZE)
	r.water.resize(SIZE * SIZE)
	r.kept.resize(SIZE * SIZE)
	r.starts = PackedInt32Array([30 * SIZE + 1, SIZE + 30])
	return r


func _put(grid: PackedByteArray, x: int, y: int, value: int) -> void:
	MapSym.set_byte(grid, SIZE, SIZE, _sym, x, y, value)


## A plateau of x, y 4..13 without its corners (mirrored), and a lake of x, y 2..11 beyond.
func _plateau(r: MapGen.Result) -> void:
	for y: int in range(4, 14):
		for x: int in range(4, 14):
			if not ((x == 4 or x == 13) and (y == 4 or y == 13)):
				_put(r.levels, x, y, MapRelief.HIGH)


func _lake(r: MapGen.Result) -> void:
	for y: int in range(2, 12):
		for x: int in range(2, 12):
			if not ((x == 2 or x == 11) and (y == 2 or y == 11)):
				_put(r.water, x, y, 1)
				_put(r.ground, x, y, MapFeatures.WATER)


## Runs one fill of the pocket `cells` (and mirrors) as a class `move` pocket; `keep` marks cells.
func _fill(
	r: MapGen.Result,
	preset: MapGenPresetDef,
	cells: Array[Vector2i],
	move: int = World.MoveClass.FOOT,
	keep: Array[Vector2i] = []
) -> PackedStringArray:
	var open: PackedByteArray = PackedByteArray()
	open.resize(SIZE * SIZE)
	open.fill(1)
	var reached: PackedInt32Array = PackedInt32Array()
	reached.resize(SIZE * SIZE)
	for cell: int in SIZE * SIZE:  # What shuts the class is neither open nor reached.
		var ground: int = r.ground[cell]
		var shut: bool = ground == MapFeatures.ROCK or ground == MapFeatures.HOUSE
		shut = shut or ground == MapFeatures.WATER
		shut = shut or (ground == MapFeatures.WOODS and move == World.MoveClass.TRACKED)
		if shut:
			open[cell] = 0
			reached[cell] = -1
	var held: PackedByteArray = PackedByteArray()
	held.resize(SIZE * SIZE)
	for at: Vector2i in cells:
		var cell: int = at.y * SIZE + at.x
		reached[cell] = -1
		reached[MapSym.partner(cell, SIZE, SIZE, preset.symmetry)] = -1
	for at: Vector2i in keep:
		held[at.y * SIZE + at.x] = 1
		held[MapSym.partner(at.y * SIZE + at.x, SIZE, SIZE, preset.symmetry)] = 1
	var top: PackedByteArray = MapRelief.derive(r.levels, SIZE, SIZE)
	var out: PackedStringArray = PackedStringArray()
	var foot: PackedInt32Array = PackedInt32Array()  # Foot reach, for a tracked fill.
	if move == World.MoveClass.TRACKED:
		var walk: PackedByteArray = MapCheck.walk(r, top, _terrain(), World.MoveClass.FOOT)
		foot = MapCheck.distance(walk, SIZE, r.starts[0])
	var budget: MapBudget = MapBudget.make(1000000)
	var cache: MapPockets.Cache = MapPockets.Cache.new()
	cache.keep = held
	MapPockets.fill(r, preset, open, reached, move, top, cache, foot, budget, out)
	return out


func _mirrored(r: MapGen.Result) -> bool:
	var same: bool = true
	for grid: PackedByteArray in [r.ground, r.levels, r.water]:
		same = same and MapSym.is_symmetric(grid, SIZE, SIZE, _sym)
	return same


func _at(grid: PackedByteArray, x: int, y: int) -> int:
	return grid[y * SIZE + x]


func test_a_pocket_beside_a_plateau_grows_the_plateau() -> void:
	var r: MapGen.Result = _map()
	_plateau(r)
	_fill(r, _preset(), [Vector2i(14, 8), Vector2i(14, 9)])
	assert_int(_at(r.levels, 14, 8)).is_equal(MapRelief.HIGH)
	assert_int(_at(r.levels, 14, 9)).is_equal(MapRelief.HIGH)
	assert_int(_at(r.ground, 14, 8)).is_equal(MapFeatures.GRASS)  # Not rock.
	assert_int(_at(r.levels, SIZE - 15, SIZE - 9)).is_equal(MapRelief.HIGH)  # The mirror too.
	assert_bool(_mirrored(r)).is_true()


func test_a_one_cell_bump_that_would_leave_the_patterns_is_woods_instead() -> void:
	var r: MapGen.Result = _map()
	_plateau(r)
	_fill(r, _preset(), [Vector2i(14, 8)])
	assert_int(_at(r.levels, 14, 8)).is_equal(MapRelief.LOW)
	assert_int(_at(r.ground, 14, 8)).is_equal(MapFeatures.WOODS)
	assert_bool(_mirrored(r)).is_true()


func test_a_keep_clear_cell_or_a_big_pocket_falls_through_to_woods() -> void:
	var r: MapGen.Result = _map()
	_plateau(r)
	_fill(r, _preset(), [Vector2i(14, 8), Vector2i(14, 9)], World.MoveClass.FOOT, [Vector2i(14, 9)])
	assert_int(_at(r.levels, 14, 8)).is_equal(MapRelief.LOW)
	assert_int(_at(r.ground, 14, 9)).is_equal(MapFeatures.WOODS)
	var big: MapGen.Result = _map()
	_plateau(big)
	var preset: MapGenPresetDef = _preset()
	preset.outline.pocket_cells_max = 3  # Two cells and their mirrors are four.
	_fill(big, preset, [Vector2i(14, 8), Vector2i(14, 9)])
	assert_int(_at(big.ground, 14, 8)).is_equal(MapFeatures.WOODS)
	assert_int(_at(big.levels, 14, 8)).is_equal(MapRelief.LOW)


func test_a_tracked_pocket_walled_in_by_woods_and_a_foot_pocket_both_become_woods() -> void:
	for move: int in [World.MoveClass.TRACKED, World.MoveClass.FOOT]:
		var r: MapGen.Result = _map()
		_put(r.ground, 21, 20, MapFeatures.WOODS)
		_fill(r, _preset(), [Vector2i(20, 20)], move)
		var want: int = MapFeatures.WOODS if move == World.MoveClass.TRACKED else MapFeatures.WOODS
		assert_int(_at(r.ground, 20, 20)).is_equal(want)  # Woods only shut tracked units.
		assert_int(_at(r.ground, SIZE - 21, SIZE - 21)).is_equal(want)
		assert_bool(_mirrored(r)).is_true()


func test_a_pocket_by_a_lake_becomes_water_when_the_shore_stays_exact() -> void:
	var r: MapGen.Result = _map()
	_lake(r)
	_fill(r, _preset(), [Vector2i(12, 6), Vector2i(12, 7)])
	assert_int(_at(r.ground, 12, 6)).is_equal(MapFeatures.WATER)
	assert_int(_at(r.water, 12, 7)).is_equal(1)
	assert_int(_at(r.ground, SIZE - 13, SIZE - 7)).is_equal(MapFeatures.WATER)
	assert_bool(_mirrored(r)).is_true()
	var one: MapGen.Result = _map()
	_lake(one)
	_fill(one, _preset(), [Vector2i(12, 6)])  # A one-cell bump is outside the 37: woods.
	assert_int(_at(one.ground, 12, 6)).is_equal(MapFeatures.WOODS)
	assert_int(_at(one.water, 12, 6)).is_equal(0)


func test_a_lone_pocket_is_woods_and_a_house_it_shuts_in_stays() -> void:
	var r: MapGen.Result = _map()
	_put(r.ground, 20, 20, MapFeatures.HOUSE)
	for y: int in range(18, 23):  # A wall of rock two cells off the house: nothing reaches inside.
		for x: int in range(18, 23):
			if maxi(absi(x - 20), absi(y - 20)) == 2:
				_put(r.ground, x, y, MapFeatures.ROCK)
	var ring: Array[Vector2i] = []
	for step: Vector2i in MapOutline._RING:
		ring.append(Vector2i(20, 20) + step)
	_fill(r, _preset(), ring)
	assert_int(_at(r.ground, 21, 20)).is_equal(MapFeatures.WOODS)
	# The house and its mirror stay in the woods (ADR 0071).
	assert_int(_at(r.ground, 20, 20)).is_equal(MapFeatures.HOUSE)
	assert_int(_at(r.ground, SIZE - 21, SIZE - 21)).is_equal(MapFeatures.HOUSE)
	assert_bool(_mirrored(r)).is_true()
	# A house that has a reachable cell beside it stays.
	var edge: MapGen.Result = _map()
	_put(edge.ground, 20, 20, MapFeatures.HOUSE)
	_fill(edge, _preset(), [Vector2i(19, 20)])
	assert_int(_at(edge.ground, 20, 20)).is_equal(MapFeatures.HOUSE)


func test_trees_that_foot_units_can_walk_stay_when_a_tracked_pocket_turns_to_woods() -> void:
	var r: MapGen.Result = _map()
	for y: int in range(17, 24):  # Woods three cells thick round the pocket cell (20, 20).
		for x: int in range(17, 24):
			if x != 20 or y != 20:
				_put(r.ground, x, y, MapFeatures.WOODS)
	var terrain: TerrainSetDef = _terrain()
	var top: PackedByteArray = MapRelief.derive(r.levels, SIZE, SIZE)
	var open: PackedByteArray = MapCheck.walk(r, top, terrain, World.MoveClass.FOOT)
	var before: PackedInt32Array = MapCheck.distance(open, SIZE, r.starts[0])
	# Held by a keep-clear cell, so the pocket falls through to woods.
	_fill(r, _preset(), [Vector2i(20, 20)], World.MoveClass.TRACKED, [Vector2i(20, 20)])
	assert_int(_at(r.ground, 20, 20)).is_equal(MapFeatures.WOODS)
	for at: Vector2i in [Vector2i(19, 20), Vector2i(18, 20), Vector2i(19, 19), Vector2i(21, 21)]:
		assert_int(_at(r.ground, at.x, at.y)).is_equal(MapFeatures.WOODS)  # Foot units walk it.
	var after: PackedInt32Array = MapCheck.distance(
		MapCheck.walk(r, top, terrain, World.MoveClass.FOOT), SIZE, r.starts[0]
	)
	for cell: int in SIZE * SIZE:
		if cell != 20 * SIZE + 20 and cell != 11 * SIZE + 11 and before[cell] >= 0:
			assert_int(after[cell]).is_greater_equal(0)  # Foot reach is the same.


func test_a_keep_clear_tree_or_house_is_never_absorbed() -> void:
	var r: MapGen.Result = _map()
	_put(r.ground, 20, 20, MapFeatures.HOUSE)
	for y: int in range(18, 23):
		for x: int in range(18, 23):
			if maxi(absi(x - 20), absi(y - 20)) == 2:
				_put(r.ground, x, y, MapFeatures.ROCK)
	var ring: Array[Vector2i] = []
	for step: Vector2i in MapOutline._RING:
		ring.append(Vector2i(20, 20) + step)
	_fill(r, _preset(), ring, World.MoveClass.FOOT, [Vector2i(20, 20)])
	assert_int(_at(r.ground, 20, 20)).is_equal(MapFeatures.HOUSE)


func test_a_preset_without_an_outline_still_generates_every_map() -> void:
	var terrain: TerrainSetDef = _terrain()
	var rules: RulesDef = _rules()
	for type: String in TYPES:
		var preset: MapGenPresetDef = load("res://data/mapgen/%s.tres" % type).duplicate()
		preset.outline = null
		var spec: MapSpec = MapGen.spec_for(5, preset.id, 48)
		var rng: DetRandom = DetRandom.create(5, DetRandom.STREAM_MAPGEN)
		var result: MapGen.Result = MapGen.generate(spec, preset, rng, terrain, rules)
		assert_bool(result.ok).is_true()
		assert_int(result.outline_misses).is_equal(0)


func test_the_transpose_pockets_are_decided_with_their_mirror_across_the_diagonal() -> void:
	_sym = MapRelief.SYM_TRANSPOSE
	var woods: MapGen.Result = _map()
	_put(woods.ground, 21, 10, MapFeatures.WOODS)
	_fill(woods, _preset(), [Vector2i(20, 10)], World.MoveClass.TRACKED)
	assert_int(_at(woods.ground, 20, 10)).is_equal(MapFeatures.WOODS)
	assert_int(_at(woods.ground, 10, 20)).is_equal(MapFeatures.WOODS)  # The partner (y, x).
	assert_bool(_mirrored(woods)).is_true()
	var axis: MapGen.Result = _map()  # A pocket across the diagonal is its own mirror.
	_fill(axis, _preset(), [Vector2i(8, 8), Vector2i(9, 8), Vector2i(9, 9)])
	for at: Vector2i in [Vector2i(8, 8), Vector2i(9, 8), Vector2i(8, 9), Vector2i(9, 9)]:
		assert_int(_at(axis.ground, at.x, at.y)).is_equal(MapFeatures.WOODS)
	assert_bool(_mirrored(axis)).is_true()


func test_a_pocket_with_ore_or_a_start_is_reported_and_left_alone() -> void:
	var r: MapGen.Result = _map()
	_put(r.ground, 20, 20, MapFeatures.ORE)
	var out: PackedStringArray = _fill(r, _preset(), [Vector2i(20, 20)])
	assert_int(out.size()).is_equal(1)
	assert_int(_at(r.ground, 20, 20)).is_equal(MapFeatures.ORE)


func test_a_pocket_with_a_start_is_reported_and_left_alone() -> void:
	var r: MapGen.Result = _map()
	r.starts = PackedInt32Array([20 * SIZE + 20, SIZE + 30])
	var out: PackedStringArray = _fill(r, _preset(), [Vector2i(20, 20)])
	assert_int(out.size()).is_equal(1)
	assert_int(_at(r.ground, 20, 20)).is_equal(MapFeatures.GRASS)  # Not rock.
	assert_int(_at(r.ground, SIZE - 21, SIZE - 21)).is_equal(MapFeatures.GRASS)


func test_a_pocket_of_exactly_the_cap_is_still_filled_as_a_plateau() -> void:
	var r: MapGen.Result = _map()
	_plateau(r)
	var preset: MapGenPresetDef = _preset()
	preset.outline.pocket_cells_max = 4  # Two cells and their mirrors are four: at the cap.
	_fill(r, preset, [Vector2i(14, 8), Vector2i(14, 9)])
	assert_int(_at(r.levels, 14, 8)).is_equal(MapRelief.HIGH)
	assert_int(_at(r.ground, 14, 8)).is_equal(MapFeatures.GRASS)


## The fill order (mutation testing): a pocket that water or woods would also take goes to the
## plateau first.
func test_a_plateau_beats_water_and_woods_for_a_pocket_all_three_would_take() -> void:
	var wet: MapGen.Result = _map()
	_lake(wet)
	_fill(wet, _preset(), [Vector2i(12, 6), Vector2i(12, 7)])
	assert_int(_at(wet.ground, 12, 6)).is_equal(MapFeatures.WATER)  # Water alone takes it.
	var both: MapGen.Result = _map()
	_lake(both)
	for y: int in range(2, 12):  # A plateau east of the pocket, beside the lake.
		for x: int in range(13, 21):
			if not ((x == 13 or x == 20) and (y == 2 or y == 11)):
				_put(both.levels, x, y, MapRelief.HIGH)
	_fill(both, _preset(), [Vector2i(12, 6), Vector2i(12, 7)])
	assert_int(_at(both.levels, 12, 6)).is_equal(MapRelief.HIGH)
	assert_int(_at(both.water, 12, 6)).is_equal(0)
	var woods: MapGen.Result = _map()
	_plateau(woods)
	for y: int in range(7, 11):
		_put(woods.ground, 15, y, MapFeatures.WOODS)
	_put(woods.ground, 14, 7, MapFeatures.WOODS)
	_put(woods.ground, 14, 10, MapFeatures.WOODS)
	_fill(woods, _preset(), [Vector2i(14, 8), Vector2i(14, 9)], World.MoveClass.TRACKED)
	assert_int(_at(woods.levels, 14, 8)).is_equal(MapRelief.HIGH)
	assert_int(_at(woods.ground, 14, 8)).is_equal(MapFeatures.GRASS)


## B's water-clean check (mutation testing): a lone rock cell on the shore whose water would be a
## one-cell bump outside the 37 patterns stays rock.
func test_a_shore_rock_whose_water_would_break_the_patterns_stays_rock() -> void:
	var r: MapGen.Result = _map()
	_lake(r)
	_put(r.ground, 12, 6, MapFeatures.ROCK)
	MapOutline.repair_pockets(r, _preset(), MapBudget.make(1000000))
	assert_int(_at(r.ground, 12, 6)).is_equal(MapFeatures.ROCK)
	assert_int(_at(r.water, 12, 6)).is_equal(0)
	assert_bool(_mirrored(r)).is_true()


func test_a_rock_cell_between_water_and_land_is_found_and_turned_to_water() -> void:
	var preset: MapGenPresetDef = _preset()
	var r: MapGen.Result = _map()
	_lake(r)
	for y: int in range(6, 8):  # A 3 x 2 rock block on the shore: exact, but no rock piece.
		for x: int in range(12, 15):
			_put(r.ground, x, y, MapFeatures.ROCK)
	var grid: PackedByteArray = MapPockets.drawn(r)
	assert_bool(MapPockets.rock_missing(grid, SIZE, 12, 6)).is_true()
	assert_bool(MapPockets.rock_missing(grid, SIZE, 13, 6)).is_false()  # Land on its water-free side.
	var before: int = _missing(r)
	assert_int(before).is_greater(0)
	MapOutline.repair_pockets(r, preset, MapBudget.make(1000000))
	# The two rock cells on the shore (a 2-cell bump, exact) are water now.
	assert_int(_at(r.ground, 12, 6)).is_equal(MapFeatures.WATER)
	assert_int(_at(r.ground, 12, 7)).is_equal(MapFeatures.WATER)
	assert_int(_missing(r)).is_less_equal(before)
	assert_bool(_mirrored(r)).is_true()


## The rock cells that touch water and land and have no rock piece in the kit.
func _missing(r: MapGen.Result) -> int:
	var grid: PackedByteArray = MapPockets.drawn(r)
	var total: int = 0
	for cell: int in SIZE * SIZE:
		if grid[cell] == MapFeatures.ROCK:
			total += int(MapPockets.rock_missing(grid, SIZE, cell % SIZE, cell / SIZE))
	return total


func test_the_count_is_both_halves_and_the_kit_counters() -> void:
	var kit: TerrainKitDef = KitFallbacks.kit()
	var terrain: TerrainSetDef = _terrain()
	var rules: RulesDef = _rules()
	var seen: int = 0
	for type: String in TYPES:
		var preset: MapGenPresetDef = load("res://data/mapgen/%s.tres" % type)
		for map_seed: int in [1, 2, 3]:
			var spec: MapSpec = MapGen.spec_for(map_seed, preset.id, 48)
			var rng: DetRandom = DetRandom.create(map_seed, DetRandom.STREAM_MAPGEN)
			var result: MapGen.Result = MapGen.generate(spec, preset, rng, terrain, rules)
			if result.fallback:
				continue
			var found: Dictionary[String, int] = KitFallbacks.count(
				result, terrain, kit, preset.symmetry
			)
			assert_int(result.outline_misses).is_equal(found["ground"])
			seen += found["ground"]
	assert_int(seen).is_greater(0)  # These seeds do leave fallbacks, so the equality is not empty.
