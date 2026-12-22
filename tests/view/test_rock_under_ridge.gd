extends GdUnitTestSuite
## Row 265 (Michael, 2026-12-22: "under highland ligger det gamle sten stadig"): where the match
## raises its rock, the ground layer lays grass under it and no rock piece, so the flat rock of a
## cell the fog hides cannot show through the fog's soft edge; rock that stays flat keeps its
## pieces; and a ridge the fog cuts gets a closing face there until the next cell is explored. On
## the ground rig's and the wall rig's small maps, and on the start of the Basics tutorial, where he
## saw it, with the real kit and the real fog.

const GroundRig: GDScript = preload("res://tests/view/support/ground_rig.gd")
const WallRig: GDScript = preload("res://tests/view/support/wall_rig.gd")
const FogRig: GDScript = preload("res://tests/view/support/fog_rig.gd")
const KIT: String = "res://assets/art/terrain/kit.tres"
const BASICS: String = "res://data/scenarios/tutorial_basics.tres"
const CRAGS: String = "res://data/scenarios/skirmish_curlew_crags.tres"
const ROCK_AT: Vector2i = Vector2i(3, 0)  ## The ground rig's rock cell, between woods and water.
## Rock in the middle of water: its ring of water meets nothing else.
const ISLAND: PackedStringArray = ["......", ".~~~..", ".~#~..", ".~~~..", "......"]
const NONE: Vector2i = Vector2i(-1, -1)
## The wall rig's 2 x 2 block, 8 cells wide: its back cell and the two before it.
const BACK: Vector2i = Vector2i(1, 1)
const EAST: Vector2i = Vector2i(2, 1)
const WEST: Vector2i = Vector2i(1, 2)
const BACK_CELL: int = 9

var _runner: MatchRunner
var _sort: WorldSort
var _fog: FogLayer
var _walls: WallLayer
var _ground: GroundLayer


func after_test() -> void:
	CommandQueue.clear()


func test_raised_rock_lies_on_grass_and_flat_rock_keeps_its_pieces() -> void:
	_build(auto_free(GroundRig.runner(GroundRig.scenario())), true, _pieces)
	assert_bool(_walls.lifts_rock).is_true()
	assert_str(_piece(_ground.base_layer(), ROCK_AT)).starts_with("grass/base/")
	assert_int(_rock_pieces()).is_equal(0)
	_free_layers()
	_build(auto_free(GroundRig.runner(GroundRig.scenario())), false, _pieces)
	assert_bool(_walls.lifts_rock).is_false()
	assert_str(_piece(_ground.base_layer(), ROCK_AT)).starts_with("rock/base/")
	# Flat: cell for cell what a ground layer with no walls beside it draws.
	var alone: GroundLayer = auto_free(GroundLayer.new())
	alone.runner = _runner
	alone.kit = _ground.kit
	add_child(alone)
	for row: int in GroundRig.ROW_COUNT:
		for col: int in GroundRig.COLS:
			var cell: Vector2i = Vector2i(col, row)
			assert_that(_ground.base_layer().get_cell_atlas_coords(cell)).is_equal(
				alone.base_layer().get_cell_atlas_coords(cell)
			)
			assert_that(_ground.edge_layer().get_cell_atlas_coords(cell)).is_equal(
				alone.edge_layer().get_cell_atlas_coords(cell)
			)


## Raised or flat, water beside rock has the same shore: no bank of grass at the foot of a rock.
func test_water_keeps_its_shore_beside_raised_rock() -> void:
	var shores: Array[Array] = [[], []]
	for flat: int in 2:
		_build(auto_free(GroundRig.runner(GroundRig.scenario(ISLAND))), flat == 0, _pieces)
		assert_bool(_walls.lifts_rock).is_equal(flat == 0)
		for step: Vector2i in TerrainKit.EDGE_STEPS + TerrainKit.DIAGONAL_STEPS:
			shores[flat].append(_piece(_ground.edge_layer(), Vector2i(2, 2) + step))
		_free_layers()
	assert_str(String(shores[0][0])).starts_with("water/shore/")
	assert_array(shores[0]).is_equal(shores[1])


## A kit whose sorted page holds no wall piece leaves rock flat though the scene asks for walls.
func test_rock_stays_flat_where_the_page_holds_no_walls() -> void:
	_build(auto_free(GroundRig.runner(GroundRig.scenario())), true, _no_pieces)
	assert_bool(_walls.raises_walls).is_true()
	assert_bool(_walls.lifts_rock).is_false()
	assert_str(_piece(_ground.base_layer(), ROCK_AT)).starts_with("rock/base/")


func test_a_ridge_the_fog_cuts_has_a_closing_face_until_the_next_cell_is_explored() -> void:
	_runner = auto_free(MatchRunner.new())
	_runner.snapshot = WallRig.snapshot(false)
	_build(_runner, true, _pieces)
	assert_str(_face()).is_empty()  # Itself hidden: nothing shows.
	_flip(BACK, true)
	assert_str(_face()).is_equal("rock/wall_face/s")
	_flip(BACK, false)  # Explored and out of sight: the face is dim with its cell.
	assert_str(_face()).is_equal("rock/wall_face/s")
	assert_that(_walls.pieces_of(BACK_CELL)[0]["colour"]).is_not_equal(Color.WHITE)
	_flip(EAST, true)
	assert_str(_face()).is_equal("rock/wall_face/sw")
	_flip(EAST, false)  # Explored is enough: the face does not come back.
	assert_str(_face()).is_equal("rock/wall_face/sw")
	_flip(WEST, true)
	assert_str(_face()).is_empty()


## The closing face is a picture alone: the silhouette mask holds what each cell's own state says,
## and the walls are the same cells, with a face shown toward a hidden one or not.
func test_the_closing_face_leaves_the_mask_and_the_walls_alone() -> void:
	_runner = auto_free(MatchRunner.new())
	_runner.snapshot = WallRig.snapshot(false)
	_build(_runner, true, _pieces)
	_flip(BACK, true)
	assert_str(_face()).is_equal("rock/wall_face/s")
	for cell: int in WallRig.COLS * WallRig.ROWS:
		assert_int(_walls.cover_byte(cell)).is_equal(255 if cell == BACK_CELL else 0)
		assert_bool(_walls.is_wall(cell)).is_equal(_runner.snapshot.terrain[cell] == 1)


## A new match starts from its own fog: no face is left of the last one, and it closes again.
func test_a_new_match_starts_without_the_last_ones_closing_face() -> void:
	_runner = auto_free(MatchRunner.new())
	_runner.snapshot = WallRig.snapshot(false)
	_build(_runner, true, _pieces)
	_flip(BACK, true)
	assert_str(_face()).is_equal("rock/wall_face/s")
	_runner.snapshot = WallRig.snapshot(true, 2)  # Every cell seen.
	_next_match()
	assert_str(_face()).is_empty()
	_runner.snapshot = WallRig.snapshot(false, 3)
	_next_match()
	assert_str(_face()).is_empty()
	_flip(BACK, true)
	assert_str(_face()).is_equal("rock/wall_face/s")


## A block explored from the front: the back cell never shows a face.
func test_a_cell_explored_after_its_front_neighbours_needs_no_closing_face() -> void:
	_runner = auto_free(MatchRunner.new())
	_runner.snapshot = WallRig.snapshot(false)
	_build(_runner, true, _pieces)
	_flip(EAST, true)
	_flip(WEST, true)
	_flip(BACK, true)
	assert_str(_face()).is_empty()


## The start of Basics as he saw it: explored ridge cells beside hidden ones. No cell's ground is
## rock, and no shown ridge cell has a bare side toward a hidden one.
func test_the_start_of_basics_shows_no_flat_rock_and_no_open_end() -> void:
	_runner = auto_free(GroundRig.runner(load(BASICS) as ScenarioDef))
	_build(_runner, true)
	assert_int(_rock_pieces()).is_equal(0)
	var cols: int = _runner.snapshot.map_cols
	var cuts: int = 0
	for cell: int in _runner.snapshot.terrain.size():
		if not _walls.is_wall(cell) or _walls.state_of(cell) == WallLayer.State.HIDDEN:
			continue
		for front: int in 2:
			var next: int = cell + (1 if front == 0 else cols)
			if not _walls.is_wall(next) or _walls.state_of(next) != WallLayer.State.HIDDEN:
				continue
			cuts += 1
			var face: Dictionary = _walls.pieces_of(cell)[0]
			assert_bool(face["visible"]).override_failure_message("cell %d" % cell).is_true()
			var shown: String = String(face["key"]).get_file()
			assert_array(["s", "se" if front == 0 else "sw"]).contains([shown])
	assert_int(cuts).is_greater(0)  # The start's fog does cut the ridge.


## Curlew Crags' own ridge look raises its rock on a map without relief: grass under it too, and
## the shadow at its foot stays.
func test_a_ridge_look_lies_on_grass_and_keeps_its_cast_shadow() -> void:
	_runner = auto_free(GroundRig.runner(load(CRAGS) as ScenarioDef))
	_build(_runner, false)
	assert_bool(_walls.lifts_rock).is_true()
	assert_int(_rock_pieces()).is_equal(0)
	assert_int(_ground.shade_layer().get_used_cells().size()).is_greater(0)


# --- helpers ---------------------------------------------------------------------------------


## The sorted world, the fog, the walls and the ground on `runner`, as the main scene wires them. A
## `loader` stands for a small map with no unit to bake: its page holds the loader's pieces alone.
func _build(runner: MatchRunner, raised: bool, loader: Callable = Callable()) -> void:
	_runner = runner
	_sort = auto_free(WorldSort.new())
	_sort.runner = runner if not loader.is_valid() else null
	add_child(_sort)
	_fog = auto_free(FogLayer.new())
	_fog.runner = runner
	add_child(_fog)
	_fog.set_process(false)
	_walls = auto_free(WallLayer.new())
	_walls.runner = runner
	_walls.world_sort = _sort
	_walls.fog = _fog
	_walls.walls_enabled = raised
	_walls.loader = loader
	add_child(_walls)
	_walls.set_process(false)
	_ground = auto_free(GroundLayer.new())
	_ground.runner = runner
	_ground.walls = _walls
	_ground.kit = load(KIT) as TerrainKitDef
	if _sort.runner == null:
		_sort.bake(null)
	if runner.scenario != null:  # The wall rig's snapshot has no map for the ground to draw.
		add_child(_ground)
	_fog._process(0.0)
	_walls._process(0.0)


func _next_match() -> void:
	_runner.ticked.emit(_runner.snapshot.tick)
	_walls._process(0.0)


func _free_layers() -> void:
	for node: Node in [_ground, _walls, _fog, _sort]:
		node.free()


func _pieces(_look: StringName) -> Dictionary[StringName, Image]:
	return WallRig.pieces()


func _no_pieces(_look: StringName) -> Dictionary[StringName, Image]:
	return {}


func _flip(cell: Vector2i, seen: bool) -> void:
	var cells: Array[Vector2i] = [cell]
	FogRig.flip(_runner.snapshot, 1, cells, seen)
	_runner.ticked.emit(_runner.snapshot.tick)


## The key of the face the block's back cell shows, "" for none.
func _face() -> String:
	var face: Dictionary = _walls.pieces_of(BACK_CELL)[0]
	assert_str(String(face["key"])).starts_with("rock/wall_face/")
	if not face["visible"]:
		return ""
	assert_that(face["region_rect"]).is_equal(Rect2(_sort.atlas.wall_region(face["key"])))
	return String(face["key"])


## How many base and edge cells of the ground hold a rock piece.
func _rock_pieces() -> int:
	var found: int = 0
	for layer: TileMapLayer in [_ground.base_layer(), _ground.edge_layer()]:
		var rock: Dictionary[Vector2i, bool] = {}
		for key: StringName in _ground._used_kit.pieces:
			if String(key).begins_with("rock/base/") or String(key).begins_with("rock/edge/"):
				rock[_ground.atlas().kit_coords(key)] = true
		rock.erase(NONE)
		assert_int(rock.size()).is_greater(4)
		for cell: Vector2i in layer.get_used_cells():
			found += 1 if rock.has(layer.get_cell_atlas_coords(cell)) else 0
	return found


## The kit key of the piece on `cell` of `layer`, "" for none.
func _piece(layer: TileMapLayer, cell: Vector2i) -> String:
	var coords: Vector2i = layer.get_cell_atlas_coords(cell)
	if coords == NONE:
		return ""
	for key: StringName in _ground._used_kit.pieces:
		if _ground.atlas().kit_coords(key) == coords:
			return String(key)
	return "?"
