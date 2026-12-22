extends GdUnitTestSuite
## Row 267 (Michael, 2026-12-22): a plateau the fog cuts shows a closing rock face toward the high
## ground that is still hidden, as a ridge does (row 265), until that ground is explored. On the
## walls sandbox (`data/maps/walls_sandbox.tres`: plateaus, cliffs, ramps) with the real kit and a
## fog that is opened cell by cell.

const FogRig: GDScript = preload("res://tests/view/support/fog_rig.gd")
const KIT: String = "res://assets/art/terrain/kit.tres"
const SANDBOX: String = "res://data/maps/walls_sandbox.tres"
const COLS: int = 32
const ROWS: int = 38
## Inside plateau A ((3, 3)-(11, 11)): high, with high ground on every side.
const INSIDE: Vector2i = Vector2i(6, 6)
const EAST: Vector2i = Vector2i(7, 6)
const WEST: Vector2i = Vector2i(6, 7)
## Woods on plateau A's east cliff, with high ground to the sw.
const WOODED_CLIFF: Vector2i = Vector2i(11, 4)
## A walk over plateau A, off it, and over plateau B: circles of sight, centre and radius.
const WALK: Array[Vector3i] = [
	Vector3i(7, 13, 3), Vector3i(7, 9, 3), Vector3i(5, 5, 3), Vector3i(12, 6, 4), Vector3i(20, 8, 4)
]

var _runner: MatchRunner
var _sort: WorldSort
var _fog: FogLayer
var _walls: WallLayer


func test_a_high_cell_closes_toward_hidden_high_ground_and_opens_as_it_is_explored() -> void:
	_build()
	assert_int(_walls.drawn_at(_cell(INSIDE))).is_equal(WallLayer.DRAWN_HIGH)
	assert_str(_face(INSIDE)).is_empty()  # Itself hidden.
	_flip([INSIDE], true)
	assert_str(_face(INSIDE)).is_equal("s")
	_flip([INSIDE], false)  # Explored, out of sight: dim, as the cell.
	assert_str(_face(INSIDE)).is_equal("s")
	assert_that(_walls.pieces_of(_cell(INSIDE))[-1]["colour"]).is_equal(
		IsoAtlas.state_colour(true, _sort.wall_shade, _fog.fog_rgb)
	)
	_flip([EAST], true)
	assert_str(_face(INSIDE)).is_equal("sw")
	_flip([EAST], false)
	assert_str(_face(INSIDE)).is_equal("sw")
	_flip([WEST], true)
	assert_str(_face(INSIDE)).is_empty()


## Along a whole walk, every seen or explored high or cliff cell has the face its hidden high
## neighbours call for and no other; a ramp calls for none and has none. A face hangs with its
## diagonal's ground, so the trees of its cell and a building on the plateau draw over it (B33), and
## lies over the cell, from the sorted page. The mask and the walls are as without it.
func test_every_step_of_a_walk_closes_exactly_the_cut_cells() -> void:
	_build()
	var bare: int = _walls.piece_count()
	var most: int = 0
	var both: bool = false  # Some step cuts inner and edge cells.
	var seen: Array[Vector2i] = []
	for sight: Vector3i in WALK:
		_flip(seen, false)
		seen = _circle(sight)
		_flip(seen, true)
		var shown: Dictionary[int, int] = {WallLayer.DRAWN_HIGH: 0, WallLayer.DRAWN_CLIFF: 0}
		for cell: int in COLS * ROWS:
			var wanted: String = _wanted(cell)
			var at: Vector2i = Vector2i(cell % COLS, cell / COLS)
			assert_str(_face(at)).override_failure_message("%s %s" % [sight, at]).is_equal(wanted)
			var hides: bool = _walls.state_of(cell) != WallLayer.State.HIDDEN and _raised(cell)
			assert_int(_walls.cover_byte(cell)).is_equal(255 if hides else 0)
			assert_bool(_walls.is_wall(cell)).is_equal(
				_walls.drawn_at(cell) == WallLayer.DRAWN_ROCK
			)
			if wanted.is_empty() or not _is_high(cell):
				continue
			shown[_walls.drawn_at(cell)] += 1
			var face: Dictionary = _walls.pieces_of(cell)[-1]
			var row: Node2D = _walls.row_node(at.x + at.y)
			var y: float = row.position.y - WallLayer.GROUND_SINK_PX
			assert_float(face["row"].position.y).is_equal(y)
			var point: Vector2 = face["row"].position + face["position"]
			assert_that(point).is_equal(IsoProjection.cell_centre_px(at.x, at.y))
			assert_that(face["region_rect"]).is_equal(Rect2(_sort.atlas.wall_region(face["key"])))
		var now: int = shown[WallLayer.DRAWN_HIGH] + shown[WallLayer.DRAWN_CLIFF]
		most = maxi(most, now)
		both = both or shown.values().min() > 0
	assert_int(most).is_greater(5)
	assert_bool(both).is_true()
	# The faces that went serve the next ones: far fewer pieces than the cells that had one.
	assert_int(_walls.piece_count() - bare).is_between(most, 3 * most)


## Woods on a cliff cell: its trees stand before its closing face, not behind it.
func test_the_trees_of_a_cut_cliff_cell_draw_over_its_closing_face() -> void:
	_build()
	assert_int(_walls.drawn_at(_cell(WOODED_CLIFF))).is_equal(WallLayer.DRAWN_CLIFF)
	_flip([WOODED_CLIFF], true)
	assert_str(_face(WOODED_CLIFF)).is_equal("sw")
	var pieces: Array[Dictionary] = _walls.pieces_of(_cell(WOODED_CLIFF))
	var face: float = pieces[-1]["row"].position.y
	var trees: int = 0
	for piece: Dictionary in pieces:
		if String(piece["key"]).begins_with("scrub/tree/"):
			trees += 1
			assert_float(piece["row"].position.y).is_greater(face)
	assert_int(trees).is_greater(0)


## Ground that is all explored at the build, or explored at once, makes no face, not even for a
## moment: a face reads its neighbours only once every state is written.
func test_ground_explored_at_once_makes_no_piece() -> void:
	_build()
	var bare: int = _walls.piece_count()
	_flip(_circle(Vector3i(7, 7, 8)), true)  # The whole of plateau A.
	assert_int(_walls.piece_count()).is_equal(bare)
	var snap: MatchSnapshot = _snapshot(2)
	snap.fog.explored.fill(1)
	_runner.snapshot = snap
	_runner.ticked.emit(0)
	_walls._process(0.0)
	assert_int(_walls.piece_count()).is_equal(bare)


func test_a_new_match_starts_with_no_face_of_the_last_one() -> void:
	_build()
	var bare: int = _walls.piece_count()
	_flip(_circle(WALK[1]), true)
	assert_int(_walls.piece_count()).is_greater(bare)
	_runner.snapshot = _snapshot(2)
	_runner.ticked.emit(0)
	_walls._process(0.0)
	assert_int(_walls.piece_count()).is_equal(bare)
	for cell: int in COLS * ROWS:
		assert_str(_face(Vector2i(cell % COLS, cell / COLS))).is_empty()
	_flip([INSIDE], true)
	assert_str(_face(INSIDE)).is_equal("s")
	assert_int(_walls.piece_count()).is_equal(bare + 1)  # Its own piece, none taken over.


## The walls may be built for a new match before the fog has painted it: the last match's faces are
## gone with their pieces then too.
func test_a_match_built_before_its_fog_takes_over_no_old_piece() -> void:
	_build()
	_flip(_circle(WALK[1]), true)
	_runner.snapshot = _snapshot(2)
	_walls._process(0.0)
	_runner.ticked.emit(0)
	for cell: int in COLS * ROWS:
		assert_str(_face(Vector2i(cell % COLS, cell / COLS))).is_empty()
	_flip([INSIDE], true)
	assert_str(_face(INSIDE)).is_equal("s")


# --- helpers ---------------------------------------------------------------------------------


## The face mask high or cliff cell `cell` must close with, "" for none: worked out from the fog's
## explored bytes and what each cell is.
func _wanted(cell: int) -> String:
	if not _is_high(cell) or _runner.snapshot.fog.explored[cell] == 0:
		return ""
	var cut: Array[bool] = []
	for step: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
		var at: Vector2i = Vector2i(cell % COLS, cell / COLS) + step
		var on_map: bool = at.x < COLS and at.y < ROWS
		var next: int = _cell(at)
		cut.append(on_map and _is_high(next) and _runner.snapshot.fog.explored[next] == 0)
	if not cut[0] and not cut[1]:
		return ""
	return "s" if cut[0] and cut[1] else ("se" if cut[0] else "sw")


func _is_high(cell: int) -> bool:
	return _walls.drawn_at(cell) in [WallLayer.DRAWN_HIGH, WallLayer.DRAWN_CLIFF]


func _raised(cell: int) -> bool:
	return _is_high(cell) or _walls.drawn_at(cell) == WallLayer.DRAWN_ROCK


## The mask of the closing face cell `at` shows, "" for none. A closing face is the last piece of a
## high or cliff cell, after its top, rim and props; a cliff's own face is its first.
func _face(at: Vector2i) -> String:
	var pieces: Array[Dictionary] = _walls.pieces_of(_cell(at))
	if not _is_high(_cell(at)) or pieces.size() < 2:
		return ""
	var last: Dictionary = pieces[-1]
	if not String(last["key"]).begins_with("rock/wall_face/") or not last["visible"]:
		return ""
	if _walls.drawn_at(_cell(at)) == WallLayer.DRAWN_CLIFF and last == pieces[0]:
		return ""
	return String(last["key"]).get_file()


func _cell(at: Vector2i) -> int:
	return at.y * COLS + at.x


func _circle(sight: Vector3i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for row: int in ROWS:
		for col: int in COLS:
			var off: Vector2i = Vector2i(col - sight.x, row - sight.y)
			if off.length_squared() <= sight.z * sight.z:
				cells.append(Vector2i(col, row))
	return cells


func _flip(cells: Array[Vector2i], seen: bool) -> void:
	FogRig.flip(_runner.snapshot, 1, cells, seen)
	_runner.ticked.emit(_runner.snapshot.tick)


func _snapshot(serial: int) -> MatchSnapshot:
	var map: MapDef = _runner.scenario.map
	var snap: MatchSnapshot = MatchSnapshot.new()
	snap.match_serial = serial
	snap.map_cols = COLS
	snap.map_rows = ROWS
	var symbols: String = ""
	for def: TerrainDef in map.terrain.terrains:
		snap.terrain_ids.append(def.id)
		symbols += def.symbol
	for row: String in map.rows:
		for symbol: String in row:
			snap.terrain.append(symbols.find(symbol))
	snap.height = MapRelief.derive(MapRelief.levels(map), COLS, ROWS)
	snap.fog.configure(COLS, ROWS, 1)
	return snap


func _build() -> void:
	_runner = auto_free(MatchRunner.new())
	_runner.scenario = ScenarioDef.new()
	_runner.scenario.map = load(SANDBOX) as MapDef
	_runner.snapshot = _snapshot(1)
	_sort = auto_free(WorldSort.new())
	_sort.runner = _runner
	add_child(_sort)
	_fog = auto_free(FogLayer.new())
	_fog.runner = _runner
	add_child(_fog)
	_fog.set_process(false)
	_walls = auto_free(WallLayer.new())
	_walls.runner = _runner
	_walls.world_sort = _sort
	_walls.fog = _fog
	_walls.kit = load(KIT) as TerrainKitDef
	_walls.walls_enabled = true
	add_child(_walls)
	_walls.set_process(false)
	_fog._process(0.0)
	_walls._process(0.0)
