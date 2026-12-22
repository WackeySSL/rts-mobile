class_name GroundLayer
extends TileMapLayer
## The ground (ADR 0023 sections 1, 2 and 5, STYLE.md "Iso ground tiles", plan P116): one 64 x 32
## diamond tile per cell on an isometric `TileMapLayer` from the one page of `GroundAtlas`, the
## terrain's variant `a` or `b` by `(column + row) % 2` (a for 0). The node sits at
## `IsoProjection.TILE_LAYER_OFFSET`, so a tile is its cell's diamond. It fills the map once per
## match and, when `map_version` moves, writes only the cells whose tile changed. Its child
## `FieldLayer` draws the field stages and wellheads from the same page: one texture in all. At z 0
## after `MapView`, which stops drawing its bake while `covers_map()`. While in the tree it sets the
## clear colour to the off-map colour (STYLE.md). It reads `runner.snapshot` and the scenario's
## rules (`ore_cell_max`, which the snapshot does not carry).
##
## With a `kit` (P656d1, ADR 0053 section 7 and amendment A2) two child layers at scale 0.5 draw the
## pre-rendered 128 x 64 pieces from the kit page: `Base`, one flat piece per cell (a hashed
## variant, `TerrainKit`), and `Edge`, at most one blend or shore piece per cell. Nothing rises; no
## rock lip is drawn. A terrain the kit lacks (or a map look it has no kit for) keeps this layer's
## own SVG diamonds, so `covers_map()` holds. A map change rewrites the cells that changed and the
## edge pieces of their 8 neighbours; no frame writes anything.
## `Foam` (P686, ADR 0055 section 9) is a third kit layer, in the tree only on a map with `relief`
## (a flat map's layers are as they were): the water cell
## at a cliff's foot gets the kit's flat foam piece (`WallKit.foam_key`), over its shore piece.
## Bridges and houses (P689b, ADR 0055 section 9): a bridge cell draws water's ground and a house
## cell grass's (`PropKit.ground_of`; their neighbours read them so too). Two more kit layers over
## the edge layer hold each bridge cell's pier and deck (`PropKit.bridge_pieces`: the axis and one
## variant per whole bridge); they are rewritten only where a map change touches a bridge.
## Raised rock (row 265): where `walls` draws the rock cells as raised pieces, their ground is grass
## (`PropKit.RAISED_ROCK_GROUND`) and the land beside them reads them so; a water cell keeps the
## shore it has at rock. The raised pieces of a cell the fog still hides are not drawn, so its flat
## rock showed through the fog's soft edge at the foot of the ridge. Rock that stays flat keeps its
## rock pieces. `Shade` still follows the rock.
## Roads (P656f, ADR 0053 question 4) are a look's decoration, `<look>/decor.tres` beside its kit:
## a road cell's base piece is the road piece of its terrain instead (`TerrainKit.road_key`), the
## same one write; a cell whose terrain has no road piece keeps its base. Only the look; the sim has
## no road.
## `Shade` (P656c2b) is a kit layer over the edges, in the tree only for a ridge look
## (`raised_walls` with shadow pieces): a cell beside raised rock at its nw takes the rock's cast
## shadow (`_shade_coords`).

const OFF_MAP_COLOR: Color = Color("16191D")
const NO_COORDS: Vector2i = Vector2i(-1, -1)  ## What `GroundAtlas.coords` says for no tile.
const CLEAR_COLOR_SETTING: String = "rendering/environment/defaults/default_clear_color"
const KIT_SCALE: Vector2 = Vector2(0.5, 0.5)  ## The kit layers draw 128 x 64 pieces at half size.
const KIT_LOOK_ROOT: String = "res://assets/art/terrain/looks"  ## `<look>/kit.tres` per look.

@export var runner: MatchRunner
## The folder of the map looks; tests point it at a fixture.
@export var look_root: String = GroundAtlas.LOOK_ROOT
## The terrain kit. Empty: the SVG diamonds alone, as before the kit.
@export var kit: TerrainKitDef
## Where a map look's own kit lies (`<look>/kit.tres`); a look without one uses the SVG diamonds.
@export var kit_look_root: String = KIT_LOOK_ROOT
## Says whether this match raises its rock (`WallLayer.lifts_rock`); without one rock lies flat.
@export var walls: WallLayer
## Roads from code (a generated map's, plan P694): when set, they stand in for the look's
## `decor.tres` on every map the kit draws, a map with no look included. Read at a new match.
var decor: LookDecorDef = null

var _art: GroundAtlas
var _ids: Array[StringName] = []  ## The terrain ids `_art` was built for.
var _look: StringName = &""  ## The map's ground look `_art` was built for.
var _used_kit: TerrainKitDef = null  ## The kit `_art` was built with.
var _decor: LookDecorDef = null  ## The map look's decor: its roads. Null for none.
var _fields: FieldLayer = FieldLayer.new()
var _base: TileMapLayer = TileMapLayer.new()
var _edge: TileMapLayer = TileMapLayer.new()
var _foam: TileMapLayer = null  ## Made for a map with relief, freed for a flat one.
## A ridge look's cast shadows at the rock's foot (P656c2b); null for any other kit.
var _shade: TileMapLayer = null
var _rock: int = -1  ## The index of `rock` among the terrain ids.
var _pier: TileMapLayer = TileMapLayer.new()
var _deck: TileMapLayer = TileMapLayer.new()
var _ground: PackedInt32Array = PackedInt32Array()  ## Per terrain index, the index it draws.
var _bridge: int = -1  ## The index of `bridge` among the terrain ids.
var _bridges: Dictionary[int, Array] = {}  ## The bridge cells drawn: cell -> [deck, pier].
var _bridge_writes: int = 0
var _height: PackedByteArray = PackedByteArray()  ## The snapshot's height layer, kept with relief.
var _water: int = -1  ## The index of `water` among the terrain ids.
var _symmetry: int = -1  ## The map's `MapRelief.SYM_*`: a bridge and its mirror match (B23).
var _foam_writes: int = 0
var _serial: int = -1  ## match_serial of the fill.
var _version: int = -1  ## map_version of the fill.
var _cols: int = 0
## Per terrain index, a then b: the tile's coordinates, NO_COORDS for missing art.
var _tile_of: Array[Vector2i] = []
var _on_kit: Array[bool] = []  ## Per terrain index: the kit page draws it.
var _mixed: bool = false  ## Some terrains are on the kit and some are not.
var _seen: PackedByteArray = PackedByteArray()  ## The terrain the layers were last written for.
var _writes: int = 0
var _edge_writes: int = 0
var _covered: bool = false


func _init() -> void:
	position = IsoProjection.TILE_LAYER_OFFSET
	_base.name = "Base"
	_edge.name = "Edge"
	_fields.name = "Fields"
	_pier.name = "Pier"
	_deck.name = "Deck"
	for layer: TileMapLayer in [_base, _edge, _pier, _deck]:
		layer.scale = KIT_SCALE
		add_child(layer)
	add_child(_fields)


func _enter_tree() -> void:
	RenderingServer.set_default_clear_color(OFF_MAP_COLOR)


func _exit_tree() -> void:
	RenderingServer.set_default_clear_color(
		ProjectSettings.get_setting(CLEAR_COLOR_SETTING, Color(0.3, 0.3, 0.3))
	)


func _ready() -> void:
	_sync()


func _process(_delta: float) -> void:
	_sync()


## Whether every cell of the map has its tile, so `MapView`'s bake would be hidden under it: false
## before the first fill, with no map and when a terrain has no art.
func covers_map() -> bool:
	return _covered


## Ground tiles written so far (a kit base piece or an SVG diamond): every cell once per match,
## then the cells a map change touched.
func write_count() -> int:
	return _writes


## Edge pieces (blends and shores) written so far: at most 9 per changed cell after the first fill.
func edge_write_count() -> int:
	return _edge_writes


## The page the ground, the fields and the props draw from.
func atlas() -> GroundAtlas:
	return _art


## The kit's two layers: the flat base pieces, and the blends and shores over them.
func base_layer() -> TileMapLayer:
	return _base


func edge_layer() -> TileMapLayer:
	return _edge


## The foam layer: one piece per water cell at a cliff's foot of a map with relief; null for a
## flat map, which has no such layer.
func foam_layer() -> TileMapLayer:
	return _foam


## The shadow layer: a ridge look's cast shadow on the ground at its raised rock's foot, on the
## side away from the light; null for a kit that raises no rock.
func shade_layer() -> TileMapLayer:
	return _shade


## The bridge layers: each bridge cell's pier (under) and deck (over).
func pier_layer() -> TileMapLayer:
	return _pier


func deck_layer() -> TileMapLayer:
	return _deck


## Bridge pieces (decks and piers) written so far: each bridge cell's once per match, then only
## the bridges a map change touched.
func bridge_write_count() -> int:
	return _bridge_writes


## Foam pieces written so far.
func foam_write_count() -> int:
	return _foam_writes


func _sync() -> void:
	var snap: MatchSnapshot = runner.snapshot if runner != null else null
	if snap == null:
		return
	if snap.match_serial != _serial:
		_begin(snap)
	elif snap.map_version != _version:
		_fill(snap)
	_fields.update(snap)
	_fields.animate(LifeClock.ms(snap, runner.alpha()))


## The kit for a map look: the shared one for no look, the look's own when it has one, else none.
func _kit_for(look: StringName) -> TerrainKitDef:
	if kit == null or look == &"":
		return kit
	var path: String = "%s/%s/kit.tres" % [kit_look_root, look]
	return load(path) as TerrainKitDef if ResourceLoader.exists(path) else null


## The decor of a map the kit draws: `decor` when code set one, else the look's
## `<look>/decor.tres`, else none.
func _decor_for(look: StringName, chosen: TerrainKitDef) -> LookDecorDef:
	if chosen == null:
		return null
	if decor != null:
		return decor
	if look == &"":
		return null
	var path: String = "%s/%s/decor.tres" % [kit_look_root, look]
	return load(path) as LookDecorDef if ResourceLoader.exists(path) else null


## A new match: the page for its terrains (kept while they are the same), an empty layer, a full
## fill and its fields.
func _begin(snap: MatchSnapshot) -> void:
	_serial = snap.match_serial
	var map: MapDef = runner.played().map if runner.played() != null else null
	var look: StringName = map.ground_look if map != null else &""
	var chosen: TerrainKitDef = _kit_for(look)
	if _art == null or _ids != snap.terrain_ids or _look != look or _used_kit != chosen:
		_ids = snap.terrain_ids.duplicate()
		_look = look
		_used_kit = chosen
		_art = GroundAtlas.build(_ids, look, look_root, chosen)
	_decor = _decor_for(look, chosen)
	tile_set = _art.tile_set
	for layer: TileMapLayer in [_base, _edge, _pier, _deck]:
		layer.tile_set = _art.kit_tile_set
		layer.clear()
	clear()
	_bridges.clear()
	var relief: bool = map != null and map.relief and snap.height.size() == snap.terrain.size()
	_height = snap.height if relief else PackedByteArray()
	if relief and _foam == null:
		_foam = TileMapLayer.new()
		_foam.name = "Foam"
		_foam.scale = KIT_SCALE
		add_child(_foam)
		move_child(_foam, _fields.get_index())
	elif not relief and _foam != null:
		remove_child(_foam)
		_foam.free()
		_foam = null
	if _foam != null:
		_foam.tile_set = _art.kit_tile_set
		_foam.clear()
	_begin_shade(chosen)
	_water = _ids.find(WallKit.WATER)
	_bridge = _ids.find(PropKit.BRIDGE)
	_ground.clear()
	var lifted: bool = walls != null and walls.lifts_rock
	for id: StringName in _ids:
		var drawn: int = _ids.find(PropKit.ground_of(id, lifted))
		_ground.append(drawn if drawn >= 0 else _ground.size())
	_seen = PackedByteArray()
	_cols = snap.map_cols
	_symmetry = snap.map_symmetry
	_tile_of.clear()
	_on_kit.clear()
	_covered = not snap.terrain.is_empty()
	# A terrain no cell of the map uses needs no art (P681 appended `bridge` and `house`, whose
	# pieces come with the relief kit, ADR 0055 section 7): it counts for neither flag below.
	var in_use: PackedByteArray = PackedByteArray()
	in_use.resize(_ids.size())
	for kind: int in snap.terrain:
		if kind < in_use.size():
			in_use[kind] = 1
	var used_kit: bool = false
	var used_svg: bool = false
	for index: int in _ids.size():
		var pair: Array[Vector2i] = []
		for variant: String in ["a", "b"]:
			pair.append(_art.coords(StringName("%s_%s" % [_ids[index], variant])))
		_tile_of.append_array(pair)
		_on_kit.append(_art.kit_covers(_ids[_ground[index]]))
		if in_use[index] == 1:
			_covered = _covered and (_on_kit[-1] or not pair.has(NO_COORDS))
			used_kit = used_kit or _on_kit[-1]
			used_svg = used_svg or not _on_kit[-1]
	_mixed = used_kit and used_svg
	_fill(snap)
	# The snapshot's cap is the World's effective one (ADR 0061 section 5): a mixed match's cells
	# hold more than the rules' `ore_cell_max`.
	var kinds: PackedStringArray = map.field_kinds if map != null else PackedStringArray()
	_fields.begin(snap, _art, snap.ore_cell_max, kinds)


## Writes the cells whose tile differs from the one their terrain calls for: all of them at the
## first fill, then the cells whose terrain changed and, for the edge layer, their 8 neighbours.
@warning_ignore("integer_division")
func _fill(snap: MatchSnapshot) -> void:
	_version = snap.map_version
	var terrain: PackedByteArray = snap.terrain
	var first: bool = _seen.size() != terrain.size()
	var touched: Array[int] = []
	var bridged: bool = first and _bridge >= 0
	for cell: int in terrain.size():
		if first or terrain[cell] != _seen[cell]:
			touched.append(cell)
			_put_base(terrain, Vector2i(cell % _cols, cell / _cols))
			bridged = bridged or terrain[cell] == _bridge or (not first and _seen[cell] == _bridge)
	if _used_kit != null and _cols > 0:  # A snapshot with no map (tests, menus) has no columns.
		var rows: int = terrain.size() / _cols
		var near: Dictionary[int, bool] = {}
		for cell: int in touched:
			var at: Vector2i = Vector2i(cell % _cols, cell / _cols)
			for side: Vector2i in _around(at, rows):
				near[side.y * _cols + side.x] = true
		for cell: int in near:
			var at: Vector2i = Vector2i(cell % _cols, cell / _cols)
			if _put(_edge, at, _edge_coords(terrain, at)):
				_edge_writes += 1
			if _foam != null and _put(_foam, at, _foam_coords(terrain, at)):
				_foam_writes += 1
			if _shade != null:
				_put(_shade, at, _shade_coords(terrain, at, rows))
			bridged = bridged or terrain[cell] == _bridge
		if bridged:
			_put_bridges(terrain)
	_seen = terrain.duplicate()


## Rewrites the pier and deck of every bridge cell whose pieces changed, and clears the cells that
## are no bridge any more.
func _put_bridges(terrain: PackedByteArray) -> void:
	var now: Dictionary[int, Array] = PropKit.bridge_pieces(
		_used_kit, terrain, _cols, _bridge, _water, _symmetry
	)
	for cell: int in _bridges:
		if not now.has(cell):
			now[cell] = [&"", &""]
	for cell: int in now:
		if _bridges.get(cell, []) == now[cell]:
			continue
		var at: Vector2i = Vector2i(cell % _cols, cell / _cols)
		var pieces: Array = now[cell]
		for at_layer: int in 2:
			var key: StringName = pieces[1 - at_layer]
			var layer: TileMapLayer = _pier if at_layer == 0 else _deck
			if _put(layer, at, _art.kit_coords(key) if key != &"" else NO_COORDS):
				_bridge_writes += 1
	_bridges.clear()
	for cell: int in now:
		if now[cell][0] != &"" or now[cell][1] != &"":
			_bridges[cell] = now[cell]


## The cell and its 8 neighbours that lie on a map of `rows` rows.
func _around(at: Vector2i, rows: int) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			var side: Vector2i = at + Vector2i(dx, dy)
			if side.x >= 0 and side.x < _cols and side.y >= 0 and side.y < rows:
				found.append(side)
	return found


## The ground tile of a cell: the decor's road piece, the kit's hashed base piece, or its SVG
## diamond.
func _put_base(terrain: PackedByteArray, at: Vector2i) -> void:
	var index: int = terrain[at.y * _cols + at.x]
	if _on_kit[index]:
		var coords: Vector2i = _road_coords(index, at)
		if coords == NO_COORDS:
			coords = _art.kit_coords(
				TerrainKit.base_key(_used_kit, _ids[_ground[index]], at.x, at.y)
			)
		if _put(_base, at, coords):
			_writes += 1
		if _mixed:
			_put(self, at, NO_COORDS)
	else:
		if _put(self, at, _tile_of[index * 2 + ((at.x + at.y) & 1)]):
			_writes += 1
		if _mixed:
			_put(_base, at, NO_COORDS)


## The road piece the look's decor lays on cell `at` of terrain `index`, NO_COORDS for none (no
## decor, no road there, or no road piece for that terrain).
func _road_coords(index: int, at: Vector2i) -> Vector2i:
	if _decor == null or not _on_kit[index]:
		return NO_COORDS
	var key: StringName = TerrainKit.road_key(_used_kit, _ids[_ground[index]], _decor.road_at(at))
	return _art.kit_coords(key) if key != &"" else NO_COORDS


## The edge piece of a cell: a blend or a shore, NO_COORDS for none. A cell whose eight neighbours
## are its own terrain has none, so the common cell is a few byte compares.
func _edge_coords(terrain: PackedByteArray, at: Vector2i) -> Vector2i:
	var cell: int = terrain[at.y * _cols + at.x]
	var own: int = _ground[cell]
	if not _on_kit[own] or _road_coords(cell, at) != NO_COORDS:
		return NO_COORDS  # A road piece carries its own ground: no blend may cover the road.
	var edges: Array[StringName] = []
	var diagonals: Array[StringName] = []
	var differs: bool = false
	var shore: bool = own == _water
	for step: Vector2i in TerrainKit.EDGE_STEPS:
		edges.append(_id_at(terrain, at + step, shore))
	for step: Vector2i in TerrainKit.DIAGONAL_STEPS:
		diagonals.append(_id_at(terrain, at + step, shore))
	for id: StringName in edges + diagonals:
		differs = differs or (id != &"" and id != _ids[own])
	if not differs:
		return NO_COORDS
	return _art.kit_coords(TerrainKit.edge_key(_used_kit, _ids[own], edges, diagonals, at))


## The shadow layer for kit `chosen`: made, over the edges, for a ridge look whose kit has the
## shadow pieces (`TerrainKitDef.raised_walls`), freed for any other.
func _begin_shade(chosen: TerrainKitDef) -> void:
	var shades: bool = (
		chosen != null
		and chosen.raised_walls
		and chosen.has_piece(WallKit.TERRAIN, WallKit.SHADOW, &"nw")
	)
	if shades and _shade == null:
		_shade = TileMapLayer.new()
		_shade.name = "Shade"
		_shade.scale = KIT_SCALE
		add_child(_shade)
		move_child(_shade, _edge.get_index() + 1)
	elif not shades and _shade != null:
		remove_child(_shade)
		_shade.free()
		_shade = null
	if _shade != null:
		_shade.tile_set = _art.kit_tile_set
		_shade.clear()
	_rock = _ids.find(WallKit.TERRAIN)


## The shadow piece of a cell that is not rock on a map of `rows` rows: the sun casts towards +x
## (`ArtShadow.REACH`), so a raised rock neighbour at nw (x - 1) shades a band along this cell's nw
## edge, `nw_w` when the w diagonal is rock too (the band runs on to the w corner). NO_COORDS for
## none.
func _shade_coords(terrain: PackedByteArray, at: Vector2i, rows: int) -> Vector2i:
	if _rock < 0 or at.x == 0 or terrain[at.y * _cols + at.x] == _rock:
		return NO_COORDS
	if terrain[at.y * _cols + at.x - 1] != _rock:
		return NO_COORDS
	var w: bool = at.y + 1 < rows and terrain[(at.y + 1) * _cols + at.x - 1] == _rock
	return _art.kit_coords(
		TerrainKitDef.key(WallKit.TERRAIN, WallKit.SHADOW, &"nw_w" if w else &"nw")
	)


## The foam piece of a water cell: its ne and nw neighbours and the diagonal n are cliff cells.
func _foam_coords(terrain: PackedByteArray, at: Vector2i) -> Vector2i:
	if terrain[at.y * _cols + at.x] != _water:
		return NO_COORDS
	var key: StringName = WallKit.foam_key(
		_used_kit,
		_is_cliff(at + Vector2i(0, -1)),
		_is_cliff(at + Vector2i(-1, 0)),
		_is_cliff(at + Vector2i(-1, -1))
	)
	return _art.kit_coords(key) if key != &"" else NO_COORDS


func _is_cliff(at: Vector2i) -> bool:
	var cell: int = at.y * _cols + at.x
	return (
		at.x >= 0
		and at.x < _cols
		and at.y >= 0
		and cell < _height.size()
		and _height[cell] == MapRelief.CLIFF
	)


## The id of the ground a cell draws, "" off the map; with `rock_as_is` rock is rock though it is
## raised.
func _id_at(terrain: PackedByteArray, at: Vector2i, rock_as_is: bool) -> StringName:
	if at.x < 0 or at.x >= _cols or at.y < 0 or at.y * _cols >= terrain.size():
		return &""
	var kind: int = terrain[at.y * _cols + at.x]
	return _ids[kind if rock_as_is and kind == _rock else _ground[kind]]


## Sets `at` of `layer` to the tile `coords` (NO_COORDS erases); false when it already was.
func _put(layer: TileMapLayer, at: Vector2i, coords: Vector2i) -> bool:
	if coords == layer.get_cell_atlas_coords(at):
		return false
	if coords == NO_COORDS:
		layer.erase_cell(at)
	else:
		layer.set_cell(at, 0, coords)
	return true
