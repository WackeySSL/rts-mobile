extends GdUnitTestSuite
## Relief in the sorted world (ADR 0055 sections 9 and 10, plan P686): the piece tables per cell
## kind, the row nodes, the three fog states, the page pin, the sandbox's sprite count, nothing per
## frame, the flat maps as they were, and the foam at a cliff's foot. The kit is the standard one
## (P688's real pieces); the map is `data/maps/walls_sandbox.tres`, read as a snapshot.

const FogRig: GDScript = preload("res://tests/view/support/fog_rig.gd")
const MenuRig: GDScript = preload("res://tests/support/menu_rig.gd")
const KIT: String = "res://assets/art/terrain/kit.tres"
const SANDBOX: String = "res://data/maps/walls_sandbox.tres"
const SHADE: int = 140
const COLS: int = 32
const ROWS: int = 38
## The sandbox's pins: what its map draws. Plateau A 9 x 9 (3, 3)-(11, 11) with a ramp at
## (6, 10)-(8, 11), plateau B 9 x 6 (16, 5)-(24, 10) with a ramp at (23, 7)-(24, 9), plateau C
## (2, 24)-(13, 35) with an 8-wide and a 2-wide ramp and plateau D (16, 24)-(27, 35) with four
## corner ramps (P686b: `test_ramp_draw.gd` pins the ramps). Ramp cells are `DRAWN_RAMP`.
const HIGH_CELLS: int = 241
const CLIFF_CELLS: int = 102
const ROCK_CELLS: int = 5
## Relief pieces, 80 ramp cells (one piece each), the woods' 21 trees (P689b) and the crests' 52
## shadows (row 254: one per back crest, in their own group), and the one closing face of the rock
## cell with rock before it (row 265).
const SPRITES: int = 641
const ROW_NODES: int = 57  ## Diagonals d = c + r that hold a drawn cell.
const BAND_ROWS_MAX: int = 640

var _kit: TerrainKitDef
var _runner: MatchRunner
var _sort: WorldSort
var _fog: FogLayer
var _layer: WallLayer


func before_test() -> void:
	MenuRig.begin()
	_kit = load(KIT) as TerrainKitDef


func after_test() -> void:
	MenuRig.end()


# --- The sandbox ---


func test_the_sandbox_map_is_valid_and_draws_the_pinned_cells_and_sprites() -> void:
	assert_array(_map().validate()).is_empty()
	_make(true)
	var counts: Dictionary[int, int] = {}
	for cell: int in COLS * ROWS:
		counts[_layer.drawn_at(cell)] = counts.get(_layer.drawn_at(cell), 0) + 1
	assert_int(counts[WallLayer.DRAWN_HIGH] + counts[WallLayer.DRAWN_CLIFF]).is_equal(
		HIGH_CELLS + CLIFF_CELLS
	)
	assert_int(counts[WallLayer.DRAWN_HIGH]).is_equal(HIGH_CELLS)
	assert_int(counts[WallLayer.DRAWN_CLIFF]).is_equal(CLIFF_CELLS)
	assert_int(counts[WallLayer.DRAWN_ROCK]).is_equal(ROCK_CELLS)
	assert_int(_layer.piece_count()).is_equal(SPRITES)
	assert_int(_layer.row_count()).is_equal(ROW_NODES)


func test_every_drawn_cell_is_a_child_of_its_diagonals_row_node_at_the_centre_y() -> void:
	_make(true)
	for cell: int in COLS * ROWS:
		var sprites: Array[Dictionary] = _layer.pieces_of(cell)
		if _layer.drawn_at(cell) == 0:
			assert_array(sprites).is_empty()
			continue
		var d: int = cell % COLS + cell / COLS
		var row: Node2D = _layer.row_node(d)
		assert_object(row).is_not_null()
		assert_float(row.position.y).is_equal((d + 1) * 16.0)
		assert_bool(row.y_sort_enabled).is_false()
		for sprite: Dictionary in sprites:
			assert_object(sprite["texture"]).is_same(_sort.atlas.texture(IsoAtlas.PAGE_SORTED))
			var kind: int = _layer.drawn_at(cell)
			if kind == WallLayer.DRAWN_RAMP:
				continue  # A slope node of its own key (row 246): `test_ramp_sort.gd`.
			if String(sprite["key"]).get_slice("/", 1) == String(WallKit.RIM_SHADE):
				assert_str(String(sprite["row"].name)).is_equal("CrestShades")  # Row 254.
				continue
			if kind != WallLayer.DRAWN_HIGH or _is_prop(sprite):
				assert_object(sprite["row"]).is_same(row)
				continue
			# An interior high cell's ground hangs from its diagonal's ground node (B33), one per
			# diagonal, sunk under the row; its trees and houses stand in the row:
			# `test_relief_ground_sort.gd`.
			var ground: Node2D = sprite["row"]
			assert_object(ground).is_not_same(row)
			assert_object(ground.get_parent()).is_same(_sort)
			assert_float(ground.position.y).is_equal((d + 1) * 16.0 - WallLayer.GROUND_SINK_PX)
			assert_bool(ground.y_sort_enabled).is_false()


func test_a_high_cell_lies_32_px_up_and_a_cliff_cell_on_its_ground_centre() -> void:
	_make(true)
	var high: int = 6 * COLS + 5  # (5, 6) inside plateau A.
	var cliff: int = 3 * COLS + 3  # (3, 3), A's back corner.
	assert_int(_layer.drawn_at(high)).is_equal(WallLayer.DRAWN_HIGH)
	assert_int(_layer.drawn_at(cliff)).is_equal(WallLayer.DRAWN_CLIFF)
	for sprite: Dictionary in _layer.pieces_of(high):
		var at: Vector2 = sprite["row"].position + sprite["position"]
		assert_that(at).is_equal(IsoProjection.cell_centre_px(5, 6) - Vector2(0.0, 32.0))
		assert_that(sprite["offset"]).is_equal(-Vector2(64.0, 32.0))  # A 128 x 64 diamond's centre.
	for sprite: Dictionary in _layer.pieces_of(cliff):
		var at: Vector2 = sprite["row"].position + sprite["position"]
		assert_that(at).is_equal(IsoProjection.cell_centre_px(3, 3))
	var kinds: Array[String] = []
	for sprite: Dictionary in _layer.pieces_of(cliff):
		kinds.append(String(_key_of(sprite)).get_slice("/", 1))
	assert_array(kinds).contains(["wall_top"])
	# The back corner has the rim `n` of its terrain and no face (both front neighbours are high).
	assert_array(kinds).contains(["wall_rim"])
	assert_array(kinds).not_contains(["wall_face"])


func test_a_cliff_gets_a_face_only_on_an_edge_whose_neighbour_is_lower_not_at_a_ramp() -> void:
	_make(true)
	# (4, 11) is plateau A's front edge: both front neighbours are low, so the face `s`.
	var front: int = 11 * COLS + 4
	assert_str(_keys_of(front)).contains("rock/wall_face/s")
	# (5, 11) is next to the ramp at (6, 11): its se neighbour is a ramp, which counts as raised.
	assert_array(_keys_of(11 * COLS + 5).split(",")).contains(["rock/wall_face/sw"])
	assert_array(_keys_of(11 * COLS + 5).split(",")).not_contains(["rock/wall_face/s"])
	# An interior high cell has neither a face nor a rim.
	for sprite: Dictionary in _layer.pieces_of(6 * COLS + 5):
		assert_str(String(_key_of(sprite))).not_contains("wall_")


func test_ramp_cells_draw_one_piece_each_now() -> void:
	_make(true)
	for cell: int in [10 * COLS + 6, 11 * COLS + 7, 8 * COLS + 23]:
		assert_int(_layer.drawn_at(cell)).is_equal(WallLayer.DRAWN_RAMP)
		assert_int(_layer.pieces_of(cell).size()).is_equal(1)


# --- Fog ---


func test_every_relief_piece_has_the_three_fog_states_and_the_mask_follows() -> void:
	_make(true, false)  # Nothing seen: every drawn cell hidden.
	var high: int = 6 * COLS + 5
	var cliff: int = 3 * COLS + 3
	for cell: int in [high, cliff]:
		assert_int(_layer.state_of(cell)).is_equal(WallLayer.State.HIDDEN)
		assert_int(_layer.cover_byte(cell)).is_equal(0)  # Not the 255 P685 left there.
		for sprite: Dictionary in _layer.pieces_of(cell):
			assert_bool(sprite["visible"]).is_false()
	var one: Array[Vector2i] = [Vector2i(5, 6), Vector2i(3, 3)]
	FogRig.flip(_runner.snapshot, 1, one, true)
	_runner.ticked.emit(_runner.snapshot.tick)
	for cell: int in [high, cliff]:
		assert_int(_layer.state_of(cell)).is_equal(WallLayer.State.LIT)
		assert_int(_layer.cover_byte(cell)).is_equal(255)
		for sprite: Dictionary in _layer.pieces_of(cell):
			assert_that(sprite["region_rect"]).is_equal(
				Rect2(_sort.atlas.wall_region(_key_of(sprite)))
			)
			assert_that(sprite["colour"]).is_equal(_tinted(cell, sprite, Color.WHITE))
	FogRig.flip(_runner.snapshot, 1, one, false)
	_runner.ticked.emit(_runner.snapshot.tick)
	for cell: int in [high, cliff]:
		assert_int(_layer.state_of(cell)).is_equal(WallLayer.State.DIM)
		assert_int(_layer.cover_byte(cell)).is_equal(255)
		for sprite: Dictionary in _layer.pieces_of(cell):
			assert_that(sprite["region_rect"]).is_equal(
				Rect2(_sort.atlas.wall_region(_key_of(sprite)))
			)
			var dim: Color = IsoAtlas.state_colour(true, _sort.wall_shade, _fog.fog_rgb)
			assert_that(sprite["colour"]).is_equal(_tinted(cell, sprite, dim))
	assert_int(_layer.cover_byte(0)).is_equal(0)  # Open ground.


## `colour` times the high ground's tint when `sprite` of `cell` is the high surface, and white for
## a crest's shadow, which lies under the fog (row 254).
func _tinted(cell: int, sprite: Dictionary, colour: Color) -> Color:
	if String(sprite["key"]).get_slice("/", 1) == String(WallKit.RIM_SHADE):
		return Color.WHITE
	if not WallLayer.is_high_surface(_layer.drawn_at(cell), sprite["key"]):
		return colour
	var tint: Color = ReliefLook.load_default().high_tint
	return Color(colour.r * tint.r, colour.g * tint.g, colour.b * tint.b, colour.a)


# --- Nothing per frame, and the flat maps as they were ---


func test_a_frame_with_no_change_rebuilds_nothing_and_writes_nothing() -> void:
	_make(true)
	var row: Node2D = _layer.row_node(8)
	var sprites: int = _layer.piece_count()
	var writes: int = _layer.write_count()
	var children: int = _sort.get_child_count()
	for frame: int in 5:
		_layer._process(0.0)
	_runner.snapshot.map_version += 1  # A building: the map version moves, the relief does not.
	_layer._process(0.0)
	assert_object(_layer.row_node(8)).is_same(row)
	assert_int(_layer.piece_count()).is_equal(sprites)
	assert_int(_layer.write_count()).is_equal(writes)
	assert_int(_sort.get_child_count()).is_equal(children)


func test_a_map_without_the_relief_flag_draws_no_relief_and_keeps_its_rock() -> void:
	_make(true, true, false)
	for cell: int in COLS * ROWS:
		var drawn: int = _layer.drawn_at(cell)
		assert_bool(drawn in [0, WallLayer.DRAWN_ROCK, WallLayer.DRAWN_PROP]).is_true()
	assert_int(_layer.piece_count()).is_greater(0)  # The rock outcrops stay as today.
	# Rock does not read the height layer: its pieces are what they were without relief.
	var rock: int = 17 * COLS + 13
	assert_str(_keys_of(rock)).contains("rock/wall_top/")
	assert_str(_keys_of(rock)).contains("rock/wall_rim/n")


func test_the_flag_off_draws_neither_rock_nor_relief() -> void:
	_make(false)
	assert_int(_layer.row_count()).is_equal(0)
	assert_int(_layer.piece_count()).is_equal(0)


## P691: the main scene's flag is on with `relief_only`. A flat map then draws nothing of the walls
## (no rock prism, no prop, no relief, no band baked).
func test_with_relief_only_a_flat_map_draws_no_walls() -> void:
	_make(true, true, false, true)
	assert_bool(_layer.walls_enabled).is_false()
	assert_int(_layer.row_count()).is_equal(0)
	assert_int(_layer.piece_count()).is_equal(0)
	assert_int(_layer.prop_count()).is_equal(0)
	assert_bool(_sort.relief.flat()).is_true()


## The same flag on a map with relief draws its plateau and cliffs as without `relief_only`.
func test_with_relief_only_a_relief_map_draws_its_walls() -> void:
	_make(true, true, true, true)
	assert_bool(_layer.walls_enabled).is_true()
	assert_int(_layer.piece_count()).is_greater(0)
	var kinds: Dictionary[int, bool] = {}
	for cell: int in COLS * ROWS:
		kinds[_layer.drawn_at(cell)] = true
	assert_bool(kinds.has(WallLayer.DRAWN_HIGH)).is_true()
	assert_bool(kinds.has(WallLayer.DRAWN_CLIFF)).is_true()


func test_the_sandbox_adds_no_draw_call_one_page_and_no_material() -> void:
	_make(true)
	var textures: Dictionary[Texture2D, bool] = {}
	for cell: int in COLS * ROWS:
		for sprite: Dictionary in _layer.pieces_of(cell):
			textures[sprite["texture"]] = true
	assert_int(textures.size()).is_equal(1)  # The sorted page: one texture, one batch.


# --- The foam at a cliff's foot ---


func test_the_water_cell_at_a_cliffs_foot_gets_foam_on_a_relief_map_only() -> void:
	var ground: GroundLayer = _ground(true)
	var foam: TileMapLayer = ground.foam_layer()
	assert_object(foam.get_parent()).is_same(ground)
	assert_that(foam.scale).is_equal(Vector2(0.5, 0.5))
	var atlas: GroundAtlas = ground.atlas()
	# (16, 11): the cliff (16, 10) is its ne neighbour. (25, 10): (24, 10) is its nw neighbour.
	# (25, 11): only the diagonal (24, 10) is a cliff. (20, 4): water behind a cliff has none.
	var want: Dictionary[Vector2i, String] = {
		Vector2i(16, 11): "side_ne",
		Vector2i(20, 11): "side_ne",
		Vector2i(25, 10): "side_nw",
		Vector2i(25, 11): "inner_n",
		Vector2i(20, 4): "",
		Vector2i(20, 12): "",
	}
	for at: Vector2i in want:
		var coords: Vector2i = foam.get_cell_atlas_coords(at)
		if want[at] == "":
			assert_that(coords).is_equal(Vector2i(-1, -1))
		else:
			var key: StringName = StringName("water/foam/%s" % want[at])
			assert_that(coords).is_equal(atlas.kit_coords(key))
	assert_int(ground.foam_write_count()).is_greater(0)
	var flat: GroundLayer = _ground(false)
	assert_object(flat.foam_layer()).is_null()  # A flat map's layers are as before.
	assert_int(flat.foam_write_count()).is_equal(0)


# --- Helpers ---


func _map() -> MapDef:
	return load(SANDBOX) as MapDef


## A snapshot of the sandbox map: terrain, the derived height layer and a fog for player 1.
func _snapshot(seen: bool, relief: bool = true) -> MatchSnapshot:
	var map: MapDef = _map()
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
	if relief:
		snap.height = MapRelief.derive(MapRelief.levels(map), COLS, ROWS)
	snap.fog.configure(COLS, ROWS, 1)
	if seen:
		for cell: int in COLS * ROWS:
			snap.fog.visible[cell] = 1
			snap.fog.explored[cell] = 1
	return snap


func _scenario(relief: bool) -> ScenarioDef:
	var scenario: ScenarioDef = ScenarioDef.new()
	scenario.map = _map().duplicate()
	scenario.map.relief = relief
	return scenario


func _runner_of(seen: bool, relief: bool) -> MatchRunner:
	var runner: MatchRunner = auto_free(MatchRunner.new())
	runner.scenario = _scenario(relief)
	runner.snapshot = _snapshot(seen)
	return runner


## The wall layer on the sandbox with the real kit's pieces.
func _make(on: bool, seen: bool = true, relief: bool = true, relief_only: bool = false) -> void:
	_runner = _runner_of(seen, relief)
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
	_layer.walls_enabled = on
	_layer.relief_only = relief_only
	add_child(_layer)  # Its loader is the real one: the standard kit's PNGs.
	_fog._process(0.0)
	_layer._process(0.0)


func _layer_pieces() -> Dictionary[StringName, Image]:
	var layer: WallLayer = auto_free(WallLayer.new())
	return layer.load_pieces(&"")


func _ground(relief: bool) -> GroundLayer:
	var ground: GroundLayer = auto_free(GroundLayer.new())
	ground.runner = _runner_of(true, relief)
	ground.kit = _kit
	add_child(ground)
	return ground


## The keys of the sprites of `cell`, joined, for a contains check.
func _keys_of(cell: int) -> String:
	var names: Array[String] = []
	for sprite: Dictionary in _layer.pieces_of(cell):
		names.append(String(_key_of(sprite)))
	return ",".join(names)


## The kit key of the piece a sprite shows, found from its region on the band.
## Whether a piece is a prop (a tree or a house, P689b), not ground.
func _is_prop(sprite: Dictionary) -> bool:
	var key: String = String(sprite["key"])
	return (
		key.begins_with(String(PropKit.HOUSE) + "/")
		or key.get_slice("/", 1) == String(PropKit.TREE)
	)


func _key_of(sprite: Dictionary) -> StringName:
	var keys: Array[StringName] = WallKit.all_keys(_kit) + WallKit.relief_keys(_kit)
	for key: StringName in keys:
		if Rect2(_sort.atlas.wall_region(key)) == sprite["region_rect"]:
			return key
	return &""
