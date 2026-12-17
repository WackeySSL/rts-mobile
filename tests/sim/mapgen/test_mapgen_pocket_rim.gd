extends GdUnitTestSuite
## Plan row 155: the pocket fill's second round. A ramp frame keeps a ring of 1 from the pocket
## options (starts and ore keep 2), rock goes to water by a lake only when the rock left is no
## worse, a bridge may be covered by water, a pocket that cannot rise whole raises its rim, a raise
## may make tops that join a top, and the second pocket fill is skipped when nothing was repaired.

const TYPES: Array[String] = ["kestrel_flats", "map_2", "map_3"]
const SIZE: int = 32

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


func _mirrored(r: MapGen.Result) -> bool:
	var same: bool = true
	for grid: PackedByteArray in [r.ground, r.levels, r.water]:
		same = same and MapSym.is_symmetric(grid, SIZE, SIZE, _sym)
	return same


func _at(grid: PackedByteArray, x: int, y: int) -> int:
	return grid[y * SIZE + x]


## Runs `MapPockets.fill` on the pocket `cells` with the cache `keep` (empty: built from the map,
## as a check does).
func _run(
	r: MapGen.Result,
	preset: MapGenPresetDef,
	cells: Array[Vector2i],
	move: int = World.MoveClass.FOOT
) -> void:
	var open: PackedByteArray = PackedByteArray()
	open.resize(SIZE * SIZE)
	open.fill(1)
	var reached: PackedInt32Array = PackedInt32Array()
	reached.resize(SIZE * SIZE)
	for cell: int in SIZE * SIZE:
		var ground: int = r.ground[cell]
		var shut: bool = ground == MapFeatures.ROCK or ground == MapFeatures.HOUSE
		shut = shut or ground == MapFeatures.WATER
		shut = shut or (ground == MapFeatures.WOODS and move == World.MoveClass.TRACKED)
		if shut:
			open[cell] = 0
			reached[cell] = -1
	for at: Vector2i in cells:
		reached[at.y * SIZE + at.x] = -1
		reached[MapSym.partner(at.y * SIZE + at.x, SIZE, SIZE, preset.symmetry)] = -1
	var top: PackedByteArray = MapRelief.derive(r.levels, SIZE, SIZE)
	var foot: PackedInt32Array = PackedInt32Array()
	if move == World.MoveClass.TRACKED:
		var walk: PackedByteArray = MapCheck.walk(r, top, _terrain(), World.MoveClass.FOOT)
		foot = MapCheck.distance(walk, SIZE, r.starts[0])
	var cache: MapPockets.Cache = MapPockets.Cache.new()
	var budget: MapBudget = MapBudget.make(1000000)
	MapPockets.fill(r, preset, open, reached, move, top, cache, foot, budget, PackedStringArray())


func _around(r: MapGen.Result, x0: int, y0: int) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	for y: int in range(y0 - 1, y0 + 2):
		for x: int in range(x0 - 1, x0 + 2):
			out.append(_at(r.ground, x, y) + 256 * _at(r.levels, x, y))
	return out


func test_a_pocket_two_cells_from_a_frame_fills_and_the_frame_and_its_ring_stay() -> void:
	var r: MapGen.Result = _map()
	_put(r.kept, 10, 10, 1)  # A ramp frame cell.
	_put(r.ground, 13, 10, MapFeatures.WOODS)
	var frame: PackedInt32Array = _around(r, 10, 10)
	_run(r, _preset(), [Vector2i(12, 10)], World.MoveClass.TRACKED)
	assert_int(_at(r.ground, 12, 10)).is_equal(MapFeatures.WOODS)  # A frame keeps reach 1.
	assert_array(_around(r, 10, 10)).is_equal(frame)  # The frame and its ring are as they were.
	# One cell from the frame is inside the ring: the last resort, woods.
	var near: MapGen.Result = _map()
	_put(near.kept, 10, 10, 1)
	_put(near.ground, 12, 10, MapFeatures.WOODS)
	_run(near, _preset(), [Vector2i(11, 10)], World.MoveClass.TRACKED)
	assert_int(_at(near.ground, 11, 10)).is_equal(MapFeatures.WOODS)
	# The growth's keep is the same array as before (reach 2 everywhere): the cell is held there.
	assert_int(MapOutline.keep_clear(r, _preset())[10 * SIZE + 12]).is_equal(1)
	assert_int(MapOutline.keep_clear(r, _preset(), 1)[10 * SIZE + 12]).is_equal(0)


func test_rock_by_a_lake_goes_to_water_only_when_the_rock_left_is_no_worse() -> void:
	var cases: Dictionary[String, Array] = {
		"2x2": [[12, 6], [13, 6], [12, 7], [13, 7]],
		"3x2": [[12, 6], [13, 6], [14, 6], [12, 7], [13, 7], [14, 7]],
	}
	var got: Dictionary[String, int] = {}
	for name: String in cases:
		var r: MapGen.Result = _map()
		_lake(r)
		for at: Array in cases[name]:
			_put(r.ground, at[0], at[1], MapFeatures.ROCK)
		MapOutline.repair_pockets(r, _preset(), MapBudget.make(1000000))
		got[name] = _at(r.ground, 12, 6)
		assert_bool(_mirrored(r)).is_true()
	# Cutting the shore of a 2 x 2 block leaves a 2-cell bar: refused. A 3 x 2 block keeps a
	# 2 x 2 block, as good as it was: taken.
	assert_int(got["2x2"]).is_equal(MapFeatures.ROCK)
	assert_int(got["3x2"]).is_equal(MapFeatures.WATER)


func test_a_pocket_that_holds_a_bridge_becomes_water_by_a_lake() -> void:
	var r: MapGen.Result = _map()
	_lake(r)
	_put(r.ground, 12, 6, MapFeatures.BRIDGE)
	_run(r, _preset(), [Vector2i(12, 6), Vector2i(12, 7)])
	assert_int(_at(r.ground, 12, 6)).is_equal(MapFeatures.WATER)
	assert_int(_at(r.ground, 12, 7)).is_equal(MapFeatures.WATER)
	# By a plateau the pocket is woods, but never its crossing (row 247): the bridge goes back to
	# its river.
	var high: MapGen.Result = _map()
	_plateau(high)
	_put(high.ground, 14, 8, MapFeatures.BRIDGE)
	_run(high, _preset(), [Vector2i(14, 8), Vector2i(14, 9)])
	assert_int(_at(high.levels, 14, 8)).is_equal(MapRelief.LOW)
	assert_int(_at(high.ground, 14, 8)).is_equal(MapFeatures.WATER)  # The bridge cell itself.
	assert_int(_at(high.ground, 14, 9)).is_equal(MapFeatures.WOODS)


func test_when_the_whole_pocket_cannot_rise_the_cells_beside_the_plateau_do() -> void:
	var r: MapGen.Result = _map()
	_plateau(r)
	_put(r.levels, 9, 9, MapRelief.RAMP)  # The tops have a ramp.
	# Three cells on the edge and one in front: raised whole, the front cell is a 1-cell tip.
	_run(r, _preset(), [Vector2i(14, 8), Vector2i(14, 9), Vector2i(14, 10), Vector2i(15, 9)])
	for y: int in range(8, 11):
		assert_int(_at(r.levels, 14, y)).is_equal(MapRelief.HIGH)
	assert_int(_at(r.levels, 15, 9)).is_equal(MapRelief.LOW)
	# The inside becomes woods (ADR 0071).
	assert_int(_at(r.ground, 15, 9)).is_equal(MapFeatures.WOODS)
	assert_bool(_mirrored(r)).is_true()


func _ramps(r: MapGen.Result) -> int:
	return r.levels.count(MapRelief.RAMP)


func test_a_raise_may_make_a_top_that_joins_a_ramped_top_and_the_ramps_stay() -> void:
	var r: MapGen.Result = _map()
	_plateau(r)
	_put(r.levels, 9, 9, MapRelief.RAMP)  # A ramp cell inside: the tops round it have a ramp.
	var ramps: int = _ramps(r)
	assert_bool(MapPockets._top(r, 9 * SIZE + 13)).is_false()  # A cliff, beside the low cells.
	_run(r, _preset(), [Vector2i(14, 8), Vector2i(14, 9), Vector2i(14, 10)])
	assert_int(_at(r.levels, 14, 9)).is_equal(MapRelief.HIGH)
	assert_bool(MapPockets._top(r, 9 * SIZE + 13)).is_true()  # The raise made a top, joined.
	assert_int(_ramps(r)).is_equal(ramps)
	assert_bool(_mirrored(r)).is_true()


func test_a_raise_that_makes_a_top_joined_to_no_ramped_top_is_refused() -> void:
	# The same raise on a plateau whose tops have no ramp: the new top would join a group that is
	# already without one (and would be flagged by the relief check), so the pocket is woods.
	var r: MapGen.Result = _map()
	_plateau(r)
	_run(r, _preset(), [Vector2i(14, 8), Vector2i(14, 9), Vector2i(14, 10)])
	assert_int(_at(r.levels, 14, 9)).is_equal(MapRelief.LOW)
	assert_int(_at(r.ground, 14, 9)).is_equal(MapFeatures.WOODS)
	# A low hole in a 3 x 3 block: raised, its middle is a top with no top to join: woods.
	var block: MapGen.Result = _map()
	for y: int in range(7, 10):
		for x: int in range(6, 9):
			_put(block.levels, x, y, MapRelief.HIGH)
	_put(block.levels, 7, 8, MapRelief.LOW)
	_run(block, _preset(), [Vector2i(7, 8)])
	assert_int(_at(block.levels, 7, 8)).is_equal(MapRelief.LOW)
	assert_int(_at(block.ground, 7, 8)).is_equal(MapFeatures.WOODS)


func test_a_pocket_over_raise_cells_max_raises_only_its_rim_and_one_at_the_cap_rises_whole(
) -> void:
	# A 2 x 2 pocket and its mirror are 8 cells.
	var pocket: Array[Vector2i] = [
		Vector2i(14, 8), Vector2i(15, 8), Vector2i(14, 9), Vector2i(15, 9)
	]
	for cap: int in [8, 7]:
		var r: MapGen.Result = _map()
		_plateau(r)
		_put(r.levels, 9, 9, MapRelief.RAMP)
		var preset: MapGenPresetDef = _preset()
		preset.outline.raise_cells_max = cap
		_run(r, preset, pocket)
		for y: int in range(8, 10):
			assert_int(_at(r.levels, 14, y)).is_equal(MapRelief.HIGH)  # Beside the plateau: rises.
		var inside: int = _at(r.levels, 15, 8)
		assert_int(inside).is_equal(MapRelief.HIGH if cap == 8 else MapRelief.LOW)
		assert_int(_at(r.ground, 15, 9)).is_equal(
			MapFeatures.GRASS if cap == 8 else MapFeatures.WOODS
		)
		assert_bool(_mirrored(r)).is_true()


func test_a_cell_that_rises_loses_its_tree() -> void:
	var r: MapGen.Result = _map()
	_plateau(r)
	_put(r.ground, 14, 8, MapFeatures.WOODS)  # Foot units walk woods: the pocket holds it.
	_run(r, _preset(), [Vector2i(14, 8), Vector2i(14, 9)])
	assert_int(_at(r.levels, 14, 8)).is_equal(MapRelief.HIGH)
	assert_int(_at(r.ground, 14, 8)).is_equal(MapFeatures.GRASS)
	assert_int(_at(r.ground, SIZE - 15, SIZE - 9)).is_equal(MapFeatures.GRASS)


func test_the_second_pocket_fill_finds_nothing_when_the_repair_wrote_nothing() -> void:
	var terrain: TerrainSetDef = _terrain()
	var rules: RulesDef = _rules()
	var checked: int = 0
	for type: String in TYPES:
		var preset: MapGenPresetDef = load("res://data/mapgen/%s.tres" % type)
		for map_seed: int in [1, 2, 3, 4]:
			var spec: MapSpec = MapGen.spec_for(map_seed, preset.id, 48)
			var rng: DetRandom = DetRandom.create(map_seed, DetRandom.STREAM_MAPGEN)
			var result: MapGen.Result = MapGen.generate(spec, preset, rng, terrain, rules)
			if result.fallback or result.repairs != 0:
				continue
			checked += 1
			var was: PackedByteArray = result.ground.duplicate()
			var was_levels: PackedByteArray = result.levels.duplicate()
			var was_water: PackedByteArray = result.water.duplicate()
			var size: int = result.cols
			var top: PackedByteArray = MapRelief.derive(result.levels, size, size)
			var budget: MapBudget = MapBudget.make(10000000)
			var cache: MapPockets.Cache = MapPockets.Cache.new()
			var out: PackedStringArray = PackedStringArray()
			var done: bool = MapCheck._fill_pockets(
				result, preset, top, terrain, budget, out, true, cache
			)
			assert_bool(done).is_true()
			assert_array(result.ground).is_equal(was)  # The skipped call would have found nothing,
			assert_array(result.levels).is_equal(was_levels)
			assert_array(result.water).is_equal(was_water)
			assert_int(budget.visits).is_greater_equal(size * size * 4)  # and cost a round's walks.
	assert_int(checked).is_greater(0)


func test_the_rim_of_a_pocket_is_its_cells_with_a_plateau_cell_among_their_eight_neighbours(
) -> void:
	var r: MapGen.Result = _map()
	_plateau(r)  # x, y 4..13 without its corners.
	var low: PackedInt32Array = PackedInt32Array()
	for at: Vector2i in [
		Vector2i(13, 4), Vector2i(14, 4), Vector2i(14, 5), Vector2i(15, 5), Vector2i(16, 5)
	]:
		low.append(at.y * SIZE + at.x)
	var rim: PackedInt32Array = MapPockets._rim(r, low)
	# (13, 4): beside (12, 4) and (13, 5). (14, 4): the plateau cell (13, 5) is at a corner only.
	# (14, 5): beside (13, 5). (15, 5) and (16, 5) are two or more cells from the plateau.
	var want: PackedInt32Array = PackedInt32Array([4 * SIZE + 13, 4 * SIZE + 14, 5 * SIZE + 14])
	assert_array(rim).is_equal(want)


func test_the_keep_of_a_start_and_of_ore_reaches_two_cells_and_a_frame_one() -> void:
	var r: MapGen.Result = _map()
	_put(r.ground, 16, 16, MapFeatures.ORE)
	var preset: MapGenPresetDef = _preset()
	var reach: int = maxi(preset.outline.grow_clear, preset.build_reach)
	assert_int(reach).is_greater_equal(2)
	for frame: int in [-1, 1]:
		var keep: PackedByteArray = MapOutline.keep_clear(r, preset, frame)
		assert_int(keep[16 * SIZE + 16 + reach]).is_equal(1)  # Ore.
		assert_int(keep[(30 - reach) * SIZE + 1]).is_equal(1)  # A start.
		assert_int(keep[16 * SIZE + 16 + reach + 1]).is_equal(0)
	var framed: MapGen.Result = _map()
	_put(framed.kept, 16, 16, 1)
	assert_int(MapOutline.keep_clear(framed, preset, 1)[16 * SIZE + 17]).is_equal(1)
	assert_int(MapOutline.keep_clear(framed, preset, 1)[16 * SIZE + 18]).is_equal(0)


func _visits(repaired: bool) -> int:
	var r: MapGen.Result = _map()
	r.ore_kind.resize(SIZE * SIZE)
	_lake(r)
	for at: Array in [[12, 6], [13, 6], [14, 6], [12, 7], [13, 7], [14, 7]]:
		_put(r.ground, at[0], at[1], MapFeatures.ROCK)  # Rock by the lake: the repair makes water.
	r.repaired = repaired
	var budget: MapBudget = MapBudget.make(10000000)
	MapCheck.run(r, _preset(), _terrain(), _rules(), budget)
	assert_bool(r.repairs > 0).is_equal(not repaired)
	return budget.visits


func test_the_second_pocket_fill_runs_when_the_repair_wrote_something() -> void:
	# Without a repair the second fill is skipped; with one it costs at least a round's walks.
	var skipped: int = _visits(true)
	assert_int(_visits(false) - skipped).is_greater_equal(SIZE * SIZE * 4)


func test_a_tree_on_a_rim_cell_that_rises_goes_when_only_the_rim_rises() -> void:
	var r: MapGen.Result = _map()
	_plateau(r)
	_put(r.levels, 9, 9, MapRelief.RAMP)
	_put(r.ground, 14, 8, MapFeatures.WOODS)  # Foot units walk woods: the pocket holds it.
	var preset: MapGenPresetDef = _preset()
	preset.outline.raise_cells_max = 7  # The 8 cells are over the cap: only the rim rises.
	_run(r, preset, [Vector2i(14, 8), Vector2i(15, 8), Vector2i(14, 9), Vector2i(15, 9)])
	assert_int(_at(r.levels, 14, 8)).is_equal(MapRelief.HIGH)
	assert_int(_at(r.ground, 14, 8)).is_equal(MapFeatures.GRASS)
	assert_int(_at(r.levels, 15, 8)).is_equal(MapRelief.LOW)
	assert_int(_at(r.ground, 15, 8)).is_equal(MapFeatures.WOODS)


func test_a_house_inside_the_woods_of_a_rim_raise_stays() -> void:
	var r: MapGen.Result = _map()
	_plateau(r)
	_put(r.levels, 9, 9, MapRelief.RAMP)
	_put(r.ground, 15, 9, MapFeatures.HOUSE)  # Shut in by the pocket on every side.
	var preset: MapGenPresetDef = _preset()
	preset.outline.raise_cells_max = 7
	var pocket: Array[Vector2i] = []
	for y: int in range(8, 11):
		for x: int in range(14, 17):
			if x != 15 or y != 9:
				pocket.append(Vector2i(x, y))
	_run(r, preset, pocket)
	assert_int(_at(r.levels, 14, 9)).is_equal(MapRelief.HIGH)  # The rim rose.
	assert_int(_at(r.levels, 16, 9)).is_equal(MapRelief.LOW)
	assert_int(_at(r.ground, 16, 9)).is_equal(MapFeatures.WOODS)
	assert_int(_at(r.ground, 15, 9)).is_equal(MapFeatures.HOUSE)  # Woods may hold a house (ADR 0071).
	assert_bool(_mirrored(r)).is_true()


func test_the_rim_raise_under_the_transpose_symmetry() -> void:
	_sym = MapRelief.SYM_TRANSPOSE
	var r: MapGen.Result = _map()
	_plateau(r)
	_put(r.levels, 9, 9, MapRelief.RAMP)
	var preset: MapGenPresetDef = _preset()
	preset.outline.raise_cells_max = 7
	_run(r, preset, [Vector2i(14, 8), Vector2i(15, 8), Vector2i(14, 9), Vector2i(15, 9)])
	for at: Vector2i in [Vector2i(14, 8), Vector2i(14, 9), Vector2i(8, 14), Vector2i(9, 14)]:
		assert_int(_at(r.levels, at.x, at.y)).is_equal(MapRelief.HIGH)
	for at: Vector2i in [Vector2i(15, 8), Vector2i(15, 9), Vector2i(8, 15), Vector2i(9, 15)]:
		assert_int(_at(r.levels, at.x, at.y)).is_equal(MapRelief.LOW)
		assert_int(_at(r.ground, at.x, at.y)).is_equal(MapFeatures.WOODS)
	var mirrored: bool = _mirrored(r)
	_sym = MapRelief.SYM_HALF_TURN
	assert_bool(mirrored).is_true()
