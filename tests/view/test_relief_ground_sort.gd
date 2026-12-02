extends GdUnitTestSuite
## The plateau's ground under what stands on it (B33): an interior high cell's base and blend sort
## `WallLayer.GROUND_SINK_PX` before its diagonal, so a building on high ground keeps its whole
## base plate. Before, a 3 x 3 building's front cells drew their ground over its plate (a notch
## along the front) and a 2 x 2's tied with it. The map is `data/maps/walls_sandbox.tres` with the
## standard kit, as in `test_relief_draw.gd`.

const KIT: String = "res://assets/art/terrain/kit.tres"
const SANDBOX: String = "res://data/maps/walls_sandbox.tres"
const UNITS_DIR: String = "res://data/units"
const COLS: int = 32
const ROWS: int = 38
const MILLI: int = 1000
## The largest footprint the sink covers: a building sorts (n - 2) diagonals, 16 px each, before its
## front cell's row, and the sink is under 32 px.
const MAX_FOOTPRINT: int = 3

var _runner: MatchRunner
var _sort: WorldSort
var _fog: FogLayer
var _layer: WallLayer


func before_test() -> void:
	_make()


func test_a_building_on_high_ground_sorts_after_the_ground_of_its_whole_footprint() -> void:
	var placed: Dictionary[int, int] = {}
	for n: int in range(1, MAX_FOOTPRINT + 1):
		for r0: int in ROWS - n + 1:
			for c0: int in COLS - n + 1:
				if not _all_high(c0, r0, n):
					continue
				placed[n] = placed.get(n, 0) + 1
				var key: float = _building_key(c0, r0, n)
				for r: int in range(r0, r0 + n):
					for c: int in range(c0, c0 + n):
						for sprite: Dictionary in _ground_of(r * COLS + c):
							(
								assert_float(_key_of(sprite))
								. override_failure_message(
									(
										(
											"%dx%d at (%d, %d): the ground of (%d, %d) sorts at %.0f,"
											+ " the building at %.0f"
										)
										% [n, n, c0, r0, c, r, _key_of(sprite), key]
									)
								)
								. is_less(key)
							)
	# Plateaus A to D hold every size many times over.
	for n: int in range(1, MAX_FOOTPRINT + 1):
		assert_int(placed.get(n, 0)).is_greater(10)


func test_a_unit_on_high_ground_sorts_after_the_ground_it_stands_on_and_the_ground_behind() -> void:
	for cell: int in COLS * ROWS:
		if _layer.drawn_at(cell) != WallLayer.DRAWN_HIGH:
			continue
		var unit: float = _unit_key(cell % COLS, cell / COLS, Relief.LIFT_PX)
		for step: Vector2i in [Vector2i.ZERO, Vector2i(-1, 0), Vector2i(0, -1), Vector2i(-1, -1)]:
			var behind: int = (cell / COLS + step.y) * COLS + cell % COLS + step.x
			if _layer.drawn_at(behind) != WallLayer.DRAWN_HIGH:
				continue
			for sprite: Dictionary in _ground_of(behind):
				assert_float(_key_of(sprite)).is_less(unit)


func test_the_plateau_ground_still_covers_the_low_ground_behind_its_rim() -> void:
	var checked: int = 0
	for cell: int in COLS * ROWS:
		if _layer.drawn_at(cell) != WallLayer.DRAWN_HIGH:
			continue
		var col: int = cell % COLS
		var row: int = cell / COLS
		var ground: float = _key_of(_ground_of(cell)[0])
		for b: int in range(0, 4):
			for a: int in range(0, 4):
				var c: int = col - a
				var r: int = row - b
				if a + b < 2 or c < 0 or r < 0 or not _is_low(c, r):
					continue
				checked += 1
				# A low object behind sorts at its centre with no pad, before the plateau's ground.
				assert_float(_unit_key(c, r, 0)).is_less(ground)
	assert_int(checked).is_greater(0)


func test_no_building_has_a_footprint_larger_than_the_sink_covers() -> void:
	for file: String in DirAccess.get_files_at(UNITS_DIR):
		var def: BuildingDef = load(UNITS_DIR.path_join(file.trim_suffix(".remap"))) as BuildingDef
		if def == null:
			continue
		(
			assert_int(maxi(def.footprint.x, def.footprint.y))
			. override_failure_message("%s: raise WallLayer.GROUND_SINK_PX" % file)
			. is_less_equal(MAX_FOOTPRINT)
		)


# --- Helpers ---


## The ground pieces of a cell: all but its props (trees and houses stand in the row, P689b).
func _ground_of(cell: int) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for sprite: Dictionary in _layer.pieces_of(cell):
		var key: String = String(sprite["key"])
		if (
			not key.begins_with(String(PropKit.HOUSE) + "/")
			and key.get_slice("/", 1) != String(PropKit.TREE)
		):
			found.append(sprite)
	return found


## The sort key of the node a piece hangs from.
func _key_of(sprite: Dictionary) -> float:
	return (sprite["row"] as Node2D).position.y


## The sort key of a building `n` x `n` at (`c0`, `r0`) on a plateau: `BuildingLayer` stands its
## node at its footprint centre and `_lift_entry` moves it `Relief.pad_px` down.
func _building_key(c0: int, r0: int, n: int) -> float:
	var half: int = n * MILLI / 2
	var at: Vector2 = IsoProjection.ground_to_px(c0 * MILLI + half, r0 * MILLI + half)
	return at.y + Relief.pad_px(Relief.LIFT_PX)


## The sort key of a unit on cell (`col`, `row`) lifted by `lift` px.
func _unit_key(col: int, row: int, lift: int) -> float:
	var at: Vector2 = IsoProjection.ground_to_px(col * MILLI + MILLI / 2, row * MILLI + MILLI / 2)
	return at.y + Relief.pad_px(lift)


func _all_high(c0: int, r0: int, n: int) -> bool:
	for r: int in range(r0, r0 + n):
		for c: int in range(c0, c0 + n):
			if _layer.drawn_at(r * COLS + c) != WallLayer.DRAWN_HIGH:
				return false
	return true


func _is_low(col: int, row: int) -> bool:
	return _runner.snapshot.height[row * COLS + col] == MapRelief.LOW


func _snapshot() -> MatchSnapshot:
	var map: MapDef = load(SANDBOX) as MapDef
	var snap: MatchSnapshot = MatchSnapshot.new()
	snap.match_serial = 1
	snap.map_cols = COLS
	snap.map_rows = ROWS
	var symbols: String = ""
	for def: TerrainDef in map.terrain.terrains:
		snap.terrain_ids.append(def.id)
		symbols += def.symbol
	snap.terrain.resize(COLS * ROWS)
	for row: int in ROWS:
		for col: int in COLS:
			snap.terrain[row * COLS + col] = symbols.find(map.rows[row][col])
	snap.height = MapRelief.derive(MapRelief.levels(map), COLS, ROWS)
	snap.fog.configure(COLS, ROWS, 1)
	for cell: int in COLS * ROWS:
		snap.fog.visible[cell] = 1
		snap.fog.explored[cell] = 1
	return snap


func _make() -> void:
	_runner = auto_free(MatchRunner.new())
	_runner.scenario = ScenarioDef.new()
	_runner.scenario.map = (load(SANDBOX) as MapDef).duplicate()
	_runner.scenario.map.relief = true
	_runner.snapshot = _snapshot()
	_sort = auto_free(WorldSort.new())
	_sort.runner = _runner
	add_child(_sort)
	_fog = auto_free(FogLayer.new())
	_fog.runner = _runner
	add_child(_fog)
	_fog.set_process(false)
	_layer = auto_free(WallLayer.new())
	_layer.runner = _runner
	_layer.world_sort = _sort
	_layer.fog = _fog
	_layer.walls_enabled = true
	add_child(_layer)
	_fog._process(0.0)
	_layer._process(0.0)
