extends GdUnitTestSuite
## A unit on a ramp draws over the ramp (row 246): a ramp cell's piece hangs from a slope node 1 px
## before the lowest key a unit on the cell can have (its back corner, padded by the lift there),
## so every point of the cell sorts after it, and a raised span still covers a low unit beside it.
## Before, the piece kept its row's key (the cell's centre), and a unit in the back half of a ramp
## cell sorted behind the piece of the cell it stood on: the ramp drew over it, and it blinked out
## once per cell as it walked. The map is
## `data/maps/walls_sandbox.tres` with the standard kit (ramps climbing N, E, S and W, and corners).

const SANDBOX: String = "res://data/maps/walls_sandbox.tres"
const COLS: int = 32
const ROWS: int = 38
const MILLI: int = 1000
const STEP: int = 25  ## Milli-tiles per step of a walk: well under a 15 Hz tick of any unit.
const GRID: int = 50  ## Milli-tiles between the sampled points of a ramp cell.
## The lanes across a ramp's width a walk takes, milli-tiles into each column: by both edges and
## the middle.
const LANES: Array[int] = [50, 500, 950]
const JUT_CELL: int = 6 * COLS + 24  ## North of ramp 0's back low cell (24, 7): a cliff, made low.

var _runner: MatchRunner
var _sort: WorldSort
var _fog: FogLayer
var _layer: WallLayer
var _ramps: PackedInt32Array


func before_test() -> void:
	_make()


func test_a_unit_crossing_a_ramp_either_way_sorts_after_the_ramp_under_it_at_every_step() -> void:
	var directions: Dictionary[int, bool] = {}
	var steps: int = 0
	for i: int in _ramps.size() / MapRelief.RAMP_STRIDE:
		var at: int = i * MapRelief.RAMP_STRIDE
		if _ramps[at + 5] != MapRelief.SHAPE_STRAIGHT:
			continue
		var dir: int = _ramps[at + 4]
		directions[dir] = true
		var along_x: bool = dir == MapRelief.DIR_E or dir == MapRelief.DIR_W
		var c0: int = _ramps[at]
		var r0: int = _ramps[at + 1]
		var lanes: int = _ramps[at + 3] if along_x else _ramps[at + 2]
		var length: int = _ramps[at + 2] if along_x else _ramps[at + 3]
		var start: int = ((c0 if along_x else r0) - 1) * MILLI
		var end: int = ((c0 if along_x else r0) + length + 1) * MILLI
		for lane: int in lanes:
			for into: int in LANES:
				var across: int = ((r0 if along_x else c0) + lane) * MILLI + into
				for way: int in [1, -1]:  # Up the ramp and down it again.
					var pos: int = start if way == 1 else end
					while (pos <= end) if way == 1 else (pos >= start):
						var x: int = pos if along_x else across
						var y: int = across if along_x else pos
						steps += _check(x, y, "ramp %d dir %d way %d" % [i, dir, way])
						pos += way * STEP
	assert_int(directions.size()).is_equal(4)
	assert_int(steps).is_greater(1000)


func test_every_point_of_every_ramp_cell_sorts_after_the_cells_piece() -> void:
	var cells: int = 0
	for cell: int in COLS * ROWS:
		if _layer.drawn_at(cell) != WallLayer.DRAWN_RAMP:
			continue
		cells += 1
		var x0: int = cell % COLS * MILLI
		var y0: int = cell / COLS * MILLI
		var lowest: float = INF
		for dy: int in range(0, MILLI, GRID):
			for dx: int in range(0, MILLI, GRID):
				_check(x0 + dx, y0 + dy, "grid")
				lowest = minf(lowest, _unit_key(x0 + dx, y0 + dy))
		# No lower than it has to be: just before the lowest unit, so it covers all it can.
		for sprite: Dictionary in _layer.pieces_of(cell):
			assert_float(_key_of(sprite)).is_greater_equal(lowest - 2.0)
	assert_int(cells).is_greater(0)


## A ramp that juts out of the plateau (`RampKit`) has low ground beside its low span. The sandbox's
## ramps are all recessed, so ramp 0 (climbing W, low span column 24) gets low ground north of its
## back cell. A low unit at the centre of a low cell beside a ramp cell's back corner, where a unit
## stands still, sorts behind the slope wherever that corner is raised. With the slope sunk as the
## plateau's ground is, it drew over the slope.
func test_a_ramp_still_covers_a_low_unit_beside_its_back() -> void:
	_make(JUT_CELL)
	var checked: int = 0
	for cell: int in COLS * ROWS:
		if _layer.drawn_at(cell) != WallLayer.DRAWN_RAMP:
			continue
		var col: int = cell % COLS
		var row: int = cell / COLS
		if Relief.pad_px(_sort.relief.lift_at(col * MILLI, row * MILLI)) < 2:
			continue  # Its back corner is at the low ground's level.
		for step: Vector2i in [Vector2i(-1, 0), Vector2i(0, -1)]:
			var c: int = col + step.x
			var r: int = row + step.y
			if c < 0 or r < 0 or not _is_low(c, r):
				continue
			var x: int = c * MILLI + MILLI / 2
			var y: int = r * MILLI + MILLI / 2
			for sprite: Dictionary in _layer.pieces_of(cell):
				checked += 1
				(
					assert_float(_unit_key(x, y))
					. override_failure_message(
						"a low unit at (%d, %d) draws over ramp cell (%d, %d)" % [x, y, col, row]
					)
					. is_less(_key_of(sprite))
				)
	assert_int(checked).is_greater(0)


func test_a_ramp_still_covers_the_low_ground_two_diagonals_behind_it() -> void:
	var checked: int = 0
	for cell: int in COLS * ROWS:
		if _layer.drawn_at(cell) != WallLayer.DRAWN_RAMP:
			continue
		var col: int = cell % COLS
		var row: int = cell / COLS
		for sprite: Dictionary in _layer.pieces_of(cell):
			for b: int in range(0, 4):
				for a: int in range(0, 4):
					var c: int = col - a
					var r: int = row - b
					if a + b < 2 or c < 0 or r < 0 or not _is_low(c, r):
						continue
					checked += 1
					var behind: Vector2 = IsoProjection.ground_to_px(
						c * MILLI + MILLI / 2, r * MILLI + MILLI / 2
					)
					assert_float(behind.y).is_less(_key_of(sprite))
	assert_int(checked).is_greater(0)


# --- Helpers ---


## Checks the unit standing at (`x`, `y`) against the pieces of the ramp cell under it: 1 when the
## point is on a ramp cell, else 0.
func _check(x: int, y: int, what: String) -> int:
	var col: int = x / MILLI
	var row: int = y / MILLI
	if col < 0 or row < 0 or col >= COLS or row >= ROWS:
		return 0
	var cell: int = row * COLS + col
	if _layer.drawn_at(cell) != WallLayer.DRAWN_RAMP:
		return 0
	var unit: float = _unit_key(x, y)
	for sprite: Dictionary in _layer.pieces_of(cell):
		(
			assert_float(_key_of(sprite))
			. override_failure_message(
				(
					"%s: a unit at (%d, %d) on ramp cell (%d, %d) sorts at %.1f, its piece at %.1f"
					% [what, x, y, col, row, unit, _key_of(sprite)]
				)
			)
			. is_less(unit)
		)
	return 1


## The sort key of a unit at (`x`, `y`): `UnitLayer` stands its rig at the ground point moved down
## by `Relief.pad_px` of its lift.
func _unit_key(x: int, y: int) -> float:
	return IsoProjection.ground_to_px(x, y).y + Relief.pad_px(_sort.relief.lift_at(x, y))


## The sort key of the node a piece hangs from.
func _key_of(sprite: Dictionary) -> float:
	return (sprite["row"] as Node2D).position.y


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


## The sandbox's layers; `low` >= 0 is a cell made low ground first.
func _make(low: int = -1) -> void:
	_runner = auto_free(MatchRunner.new())
	_runner.scenario = ScenarioDef.new()
	_runner.scenario.map = (load(SANDBOX) as MapDef).duplicate()
	_runner.scenario.map.relief = true
	_runner.snapshot = _snapshot()
	if low >= 0:
		_runner.snapshot.height[low] = MapRelief.LOW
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
	_ramps = Relief.ramp_list(_runner.snapshot.height, COLS, ROWS)
