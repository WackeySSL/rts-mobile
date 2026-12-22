class_name WallLayer
extends Node
## The raised rock walls in the sorted world (ADR 0053 section 7, amendment A1 to A6, plan P656d2).
## With `walls_enabled` and a look whose kit has every wall piece, each rock cell is a raised prism:
## up to three pieces (face, top, rim: `WallKit`) of the wall band of `IsoAtlas` on `PAGE_SORTED`,
## drawn with no material, so they batch with the units and the buildings. One `Node2D` per diagonal
## row d = c + r that holds a wall is a child of `WorldSort`, at y = (d + 1) * 16, the centre y of
## every cell on the row. Its pieces are `RenderingServer` canvas items under its canvas item
## (`WallPieces`, P741), not nodes, at draw indices in the order face, top, rim.
## So a wall cell sorts as a 1 x 1 footprint does (the centre key, ADR 0023 section 2) and the
## engine sorts at most cols + rows - 1 more items. A cell's pieces stand at its ground centre; the
## prism's rise is inside the piece (`TerrainKitDef.WALL_ORIGIN`).
## Fog (A6): the fog lies under the sorted world, so a wall shows one of three states from the
## local player's fog at its cell: lit, dim (a copy of the pieces baked with the fog's black) or
## hidden. `FogLayer.painted` hands over each cell it paints; a state change is a command set per
## piece of that cell (at most 3), a cell that is no wall costs one byte read, nothing runs per
## frame. The walls are rebuilt on a new match and when the set of rock cells changes.
## Rock whose front neighbour is rock the fog still hides (row 265) shows a closing face there, or
## the ridge would end as a slab in the air; the face goes when that cell is explored, and no
## explored cell is hidden again. A ridge look has no such face: its pieces step with the levels.
## A plateau the fog cuts (row 267) closes the same way: a high or cliff cell shows the rock face
## toward high ground that is still hidden. A plateau has many such cells and few at the fog's edge,
## so its faces are made when they are needed and taken over by the next (`_fronts`, `_spare`).
## A look without wall pieces (the kit lacks any of them) draws no wall: rock stays flat.
## Relief (ADR 0055 section 9, plan P686): on a map whose `MapDef.relief` is set the same row nodes
## also hold the high ground. An interior `HIGH` cell is its ordinary base and blend piece 32 px up
## (`Relief.LIFT_PX`); a `CLIFF` cell is a crest top of its own terrain with the rock face on each
## front edge whose neighbour is lower and a crest rim on each back edge (`WallKit`); the foam at a
## cliff's foot is `GroundLayer`'s. A ramp cell (P686b, amendment R6) draws one piece of `RampKit`
## at its ground centre, the slope's rise inside the piece; the ground layer's flat tile lies
## under it. A look's relief comes
## from its kit when the kit has it all, else from the standard kit's (`relief_kit_for`). The mask
## of the silhouettes follows the fog for every drawn cell, rock and plateau alike. Nothing here
## runs per frame: the pieces are made on a new match and when the drawn set changes.
## `walls_enabled` is on in the main scene with `relief_only` (P691): a match takes the walls only
## when its map has `MapDef.relief`, so every flat map keeps its rock flat and its band unbaked. It
## is on in the perf arena without `relief_only`. With it on, P656d3's silhouettes show the units
## hidden behind a wall (plan risk 18); `UnitLayer` and `PlayerController` read this layer.

enum State { HIDDEN, DIM, LIT }
## What the perf arena lets this layer draw (P893c, a dev and perf switch only; the game never
## sets it): everything, everything but the props (trees and houses), or nothing. The sim, the
## silhouette mask and the fog states run as ever; only the drawing of the pieces is held back, so
## one perf card each isolates the view cost of the props and of the whole relief.
enum PerfShow { ALL, NO_PROPS, NONE }

const KIT_PATH: String = "res://assets/art/terrain/kit.tres"
const LOOK_KIT_PATH: String = "res://assets/art/terrain/looks/%s/kit.tres"
const ROCK: StringName = &"rock"
## What a drawn cell is (`_drawn`); 0 is nothing.
const DRAWN_ROCK: int = 1
const DRAWN_HIGH: int = 2
const DRAWN_CLIFF: int = 3
const DRAWN_RAMP: int = 4  ## A ramp cell of a ramp the view lifts (`RampKit` picks its piece).
const DRAWN_PROP: int = 5  ## A low woods or house cell: its props alone (P689b).
## How far an interior high cell's ground sorts behind its diagonal (B33): its base and blend hang
## from a ground node `GROUND_SINK_PX` above the row's, so the plateau's ground lies under what
## stands on it. A building sorts at its footprint centre plus `Relief.SORT_PAD_PX`, which is
## (n - 2) diagonals before its front cell's row for an n x n footprint: 16 px for a 3 x 3, the
## largest (`test_relief_ground_sort`). The sink stays under 32, so the plateau's top still covers
## a low unit beside the back of its rim, as it did. A ramp cell's piece hangs from a slope node at
## `_slope_key` (row 246, `test_ramp_sort`). Props and the cliff pieces keep the row's key: they
## stand up, and a cliff's crest is what hides the low ground behind it.
const GROUND_SINK_PX: int = 24
const SURFACE: int = 1  ## `_high`: the high ground's surface.
const SHADE: int = 2  ## `_high`: a crest's shadow.

@export var runner: MatchRunner
@export var world_sort: WorldSort
@export var fog: FogLayer  ## The fog whose cells the states follow; all lit without one.
@export var walls_enabled: bool = false
## With `walls_enabled`: a match turns the walls on only when its map has relief (`MapDef.relief`).
@export var relief_only: bool = false
@export var kit: TerrainKitDef  ## The standard kit when unset.
## How a plateau's back crest is boosted (row 241b); the data file when unset.
@export var relief_look: ReliefLook
## look -> the wall pieces (piece key -> image); `load_pieces` when unset. Tests replace it.
var loader: Callable = Callable()
## Whether this match raises its walls, the one answer every reader takes (`UnitLayer`'s
## silhouettes): with a runner, the match's own (`relief_only` and a ridge look applied) even before
## `_process` has resolved `walls_enabled` for it this frame; without one, the flag as set.
var raises_walls: bool:
	get:
		return _raises(_look_of_runner()) if runner != null else walls_enabled
## Whether this match draws its rock cells as raised pieces: it raises its walls and the sorted page
## holds them (a kit that lacks one leaves rock flat). The ground layer lays grass under them then.
var lifts_rock: bool:
	get:
		if not raises_walls or world_sort == null:
			return false
		world_sort.sync()
		return world_sort.atlas != null and world_sort.atlas.wall_band_rows() > 0
## Perf arena only (P893c): what this layer draws, a `PerfShow`. It holds through a rebuild.
var perf_show: int = PerfShow.ALL:
	set = _set_perf_show

var _serial: int = -1
var _version: int = -1
var _cols: int = 0
var _symmetry: int = 0  ## The map's symmetry, for a ridge look's mirror-safe piece choice.
var _walls_base: bool = false  ## The scene's own `walls_enabled`, before a ridge look turns it on.
var _ridge: PackedByteArray = PackedByteArray()  ## A ridge look's levels (`WallKit.ridge_levels`).
var _raised: PackedByteArray = PackedByteArray()  ## A byte per cell, 1 for a rock wall.
## A byte per cell, what is drawn there (`DRAWN_ROCK`, `DRAWN_HIGH`, `DRAWN_CLIFF`); empty for none.
var _drawn: PackedByteArray = PackedByteArray()
## A byte per cell, 1 where the faces and rims see a raised neighbour: rock, high, cliff and ramp.
var _solid: PackedByteArray = PackedByteArray()
## `_solid` without the low rock: what a cliff's back crest reads (row 241b). Low rock is LOW in
## the sim, below the plateau, so a back edge onto a rock field shows its crest like any other and
## the field reads lower (Michael, 2026-12-16: the crest toward rock fields stays).
var _crest_solid: PackedByteArray = PackedByteArray()
var _terrain: PackedByteArray = PackedByteArray()  ## The snapshot's terrain, by cell.
var _ids: Array[StringName] = []  ## The snapshot's terrain ids.
## The raised mask (`WallCover.cover_bytes`): the walls and the high and cliff cells. It hides
## units and answers the taps; only `_drawn` is drawn.
var _covers: PackedByteArray = PackedByteArray()
var _height: PackedByteArray = PackedByteArray()  ## The snapshot's height layer.
var _ramps: PackedInt32Array = PackedInt32Array()  ## `Relief.ramp_list` of it.
## `Relief.ramp_index` of `_ramps`, built once per match: pass it as `by_cell`.
var _ramp_index: PackedInt32Array = PackedInt32Array()
var _fallbacks: int = 0  ## Ramp cells that drew a substitute or nothing for a missing piece.
var _cover: int = 0  ## Counts the near-wall sets made: a rig reads its cell again when it moves.
var _mask: PackedByteArray = PackedByteArray()  ## The silhouette shader's mask, a byte per cell.
var _mask_size: Vector2i = Vector2i.ONE
var _mask_tex: ImageTexture = null
var _mask_dirty: bool = false
var _uploads: int = 0  ## Mask texture writes since the last build.
var _near: PackedByteArray = PackedByteArray()  ## A byte per cell, 1 near a wall.
var _state: PackedByteArray = PackedByteArray()  ## The State each wall cell shows.
var _first: PackedInt32Array = PackedInt32Array()  ## Cell -> its first piece in `_pieces`.
var _count: PackedByteArray = PackedByteArray()  ## Cell -> how many pieces it has.
## Piece -> `SURFACE` when it is the high ground's surface (row 254: a high cell's base and blend, a
## cliff cell's top, which `ReliefLook.high_tint` multiplies), `SHADE` for a crest's shadow, which
## lies under the fog and so is drawn white (the fog dims it as the low ground it falls on).
var _high: PackedByteArray = PackedByteArray()
## Cell -> its face piece where a front neighbour is rock (`_close_face`), -1 for every other cell.
var _closing: PackedInt32Array = PackedInt32Array()
## High or cliff cell -> the piece of the closing face it shows; and the hidden pieces of faces that
## went, for the next ones.
var _fronts: Dictionary[int, int] = {}
var _spare: PackedInt32Array = PackedInt32Array()
## The pieces as canvas items under their row nodes (P741), not `Sprite2D` nodes.
var _pieces: WallPieces = WallPieces.new()
var _rows: Dictionary[int, Node2D] = {}  ## Diagonal -> its row node.
var _shades: Node2D = null  ## The crests' shadows (row 254), made on demand: `_shade_group`.
## Diagonal -> the node of its interior high cells' ground, `GROUND_SINK_PX` above the row's (B33).
var _grounds: Dictionary[int, Node2D] = {}
## Sort key -> the node of the ramp slopes that sort there (`_slope_key`, row 246).
var _slopes: Dictionary[int, Node2D] = {}
var _writes: int = 0
var _atlas: IsoAtlas
var _kit: TerrainKitDef = null  ## The kit the walls were built from (its stone rule).
var _relief_kit: TerrainKitDef = null  ## The kit the relief pieces were chosen from.
var _prop_kit: TerrainKitDef = null  ## The kit the props were chosen from.
## A byte per cell, 1 for a woods cell and 2 for a house cell when the band holds the props.
var _props: PackedByteArray = PackedByteArray()
var _prop_count: int = 0  ## Prop sprites made in the last build.


func _enter_tree() -> void:
	_walls_base = walls_enabled
	# Wired whatever the flag: `load_pieces` gives nothing for a look that raises no walls, so the
	# sorted page of such a map is what it was; a ridge look (`raised_walls`) gets its pieces.
	if world_sort != null:
		world_sort.wall_loader = loader if loader.is_valid() else load_pieces
		world_sort.wall_shade = fog.explored_alpha if fog != null else world_sort.wall_shade


func _ready() -> void:
	if fog != null:
		fog.painted.connect(_on_painted)


## Canvas items are not nodes: they are freed here, or the engine reports them leaked at exit.
func _exit_tree() -> void:
	_pieces.clear()
	_high.clear()


func _process(_delta: float) -> void:
	var snap: MatchSnapshot = runner.snapshot if runner != null else null
	if snap != null and snap.match_serial != _serial:
		walls_enabled = _raises(_look_of_runner())  # Per match: the scene's flag or a ridge look.
	if not walls_enabled or snap == null or world_sort == null:
		return
	if snap.match_serial != _serial or snap.map_version != _version:
		_sync(snap)


## The wall pieces of `look` from its kit (the look's own `kit.tres` when it has one, else the
## standard one): every key of `WallKit.all_keys`, each a `WALL_CANVAS` image (a ridge look's may be
## cut from the top, as the bake trims its low pieces). Empty when any is missing or of another
## size, so a kit without walls (or only some) leaves rock flat. The relief
## keys (`WallKit.relief_keys` of `relief_kit_for`) follow, each at its own size: pieces vary.
func load_pieces(look: StringName) -> Dictionary[StringName, Image]:
	var pieces: Dictionary[StringName, Image] = {}
	if runner != null and not _raises(look):
		return pieces  # In a match, the flag off and no ridge look: rock stays flat, as before.
	var def: TerrainKitDef = kit_for(look)
	for key: StringName in WallKit.all_keys(def):
		var image: Image = _image_of(def, key)
		if image == null or not _fits_canvas(image, def.raised_walls):
			return {}
		pieces[key] = image
	# A map without relief needs no ramp or crest (the band's room, P656c2b), and a ridge look
	# (`raised_walls`) never loads them: its band holds its own raised rock (ADR 0053 §7).
	if _map_has_relief() and not def.raised_walls:
		var relief: TerrainKitDef = relief_kit_for(look)
		for key: StringName in WallKit.relief_keys(relief):
			var image: Image = _image_of(relief, key)
			if image != null and String(key).get_slice("/", 1) == String(WallKit.RIM):
				image = CrestBoost.apply(image, _relief_look())  # The back crest reads (row 241b).
			if image != null:
				pieces[key] = image
	var props: TerrainKitDef = prop_kit_for(look)
	for key: StringName in PropKit.sorted_keys(props):
		var image: Image = _image_of(props, key)
		if image != null:
			pieces[key] = image
	return pieces


## The look of the back crests (`CrestBoost`): `relief_look`, else the data file.
func _relief_look() -> ReliefLook:
	if relief_look == null:
		relief_look = ReliefLook.load_default()
	return relief_look


## The kit whose trees and houses `look` draws: its own kit when that has any, else the standard.
func prop_kit_for(look: StringName) -> TerrainKitDef:
	var own: TerrainKitDef = kit_for(look)
	if not PropKit.sorted_keys(own).is_empty():
		return own
	return kit if kit != null else load(KIT_PATH)


## The kit whose relief pieces `look` draws: its own kit when that has all of them, else the
## standard kit (ADR 0055 section 9: a relief look never falls back to flat).
func relief_kit_for(look: StringName) -> TerrainKitDef:
	var own: TerrainKitDef = kit_for(look)
	if WallKit.has_relief(own):
		return own
	return kit if kit != null else load(KIT_PATH)


## Whether `image` is a wall piece's canvas: the whole of it, or for a ridge look (`trimmed`) the
## canvas cut from the top.
static func _fits_canvas(image: Image, trimmed: bool) -> bool:
	var size: Vector2i = image.get_size()
	var canvas: Vector2i = TerrainKitDef.WALL_CANVAS
	return size == canvas or (trimmed and size.x == canvas.x and size.y <= canvas.y)


func _image_of(def: TerrainKitDef, key: StringName) -> Image:
	var path: String = def.dir.path_join(def.pieces.get(key, "")) if def.pieces.has(key) else ""
	if path == "" or not ResourceLoader.exists(path):
		return null
	var texture: Texture2D = load(path) as Texture2D
	return texture.get_image() if texture != null else null


## The kit of `look`: the look's own `kit.tres` when it has one, else the standard one.
func kit_for(look: StringName) -> TerrainKitDef:
	if kit != null:
		return kit
	var look_kit: String = LOOK_KIT_PATH % look
	return load(look_kit if look != &"" and ResourceLoader.exists(look_kit) else KIT_PATH)


## Whether `look` raises its rock: the scene's `walls_enabled`, or the look's kit is a ridge look
## (`TerrainKitDef.raised_walls`, P656c2b).
func _raises(look: StringName) -> bool:
	return (_walls_base and (not relief_only or _map_has_relief())) or kit_for(look).raised_walls


## Whether the match's map has relief (`MapDef.relief`); true without a runner (tests and tools
## load every piece, as before).
func _map_has_relief() -> bool:
	var scenario: ScenarioDef = runner.played() if runner != null else null
	if scenario == null or scenario.map == null:
		return true
	return scenario.map.relief


func _look_of_runner() -> StringName:
	var scenario: ScenarioDef = runner.played() if runner != null else null
	return scenario.map.ground_look if scenario != null and scenario.map != null else &""


## Wall nodes alive (row nodes, one per diagonal that holds a drawn cell; the ground nodes of B33
## are not counted): 0 with the flag off and for a look without pieces.
func row_count() -> int:
	return _rows.size()


## The row node of diagonal `d`, null when it holds no wall.
func row_node(d: int) -> Node2D:
	return _rows.get(d)


## Pieces written (a state change of a cell) since the last `rebuild`: the write bound's reading.
func write_count() -> int:
	return _writes


## The state cell `cell` shows; HIDDEN for a cell that draws nothing.
func state_of(cell: int) -> int:
	return (
		_state[cell] if cell >= 0 and cell < _state.size() and _drawn[cell] != 0 else State.HIDDEN
	)


## What cell `cell` draws: `DRAWN_ROCK`, `DRAWN_HIGH`, `DRAWN_CLIFF`, 0 for nothing.
func drawn_at(cell: int) -> int:
	return _drawn[cell] if cell >= 0 and cell < _drawn.size() else 0


## The ramp cells whose wanted piece the kit lacks (`RampKit.is_fallback`) in the last build: 0 on
## a generated map and a kit with every piece.
func ramp_fallbacks() -> int:
	return _fallbacks


## `Relief.ramp_index` of the map's ramps: pass it to `Relief.lift_px` and `ramp_at` as `by_cell`.
func ramp_index() -> PackedInt32Array:
	return _ramp_index


## The sort key of ramp cell (`col`, `row`)'s piece (row 246): 1 px before the lowest key a unit on
## the cell can have. A unit sorts at its ground y plus `Relief.pad_px` of its lift; across a cell
## the y grows 16 px a tile either way and the pad falls at most that, so the lowest is at the
## cell's back corner. So every unit on the slope draws over it, and the slope still covers what
## stands behind it by as much as it is raised there: a low unit beside a high span, as a cliff
## does. With the row's key (the cell's centre) a unit in the back half drew under the slope.
func _slope_key(col: int, row: int) -> int:
	var lift: int = Relief.lift_px(
		_height,
		_cols,
		_ramps,
		col * ViewScale.MILLI_PER_TILE,
		row * ViewScale.MILLI_PER_TILE,
		_ramp_index
	)
	return (col + row) * IsoProjection.HALF_H + Relief.pad_px(lift) - 1


## The prop sprites (trees and houses) made in the last build.
func prop_count() -> int:
	return _prop_count


## The pieces made (canvas items), all cells: the sandbox's count pin.
func piece_count() -> int:
	return _pieces.count()


## The pieces of cell `cell` in draw order (face, top, rim; a missing piece leaves none), each as
## `WallPieces.describe` gives it. Tests and the sandbox; it allocates.
func pieces_of(cell: int) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	if cell >= 0 and cell < _first.size() and _first[cell] >= 0:
		for at: int in range(_first[cell], _first[cell] + _count[cell]):
			found.append(_pieces.describe(at))
	if _fronts.has(cell):
		found.append(_pieces.describe(_fronts[cell]))
	return found


## Which near-wall set `is_near` answers from: it changes when the walls are rebuilt.
func cover_version() -> int:
	return _cover


## Whether a unit standing in cell `cell` may be hidden by a wall: the near-wall byte (A7).
func is_near(cell: int) -> bool:
	return cell >= 0 and cell < _near.size() and _near[cell] != 0


## The ground point, in milli-tiles, that a tap at the world px `p` means (A8): a wall's cell
## centre where `p` is on a wall's top or face, else the flat ground (`WallCover.ground_at`).
func ground_at(p: Vector2) -> Vector2i:
	return WallCover.ground_at(_covers, _cols, p, _height, _ramps)


## Whether cell `cell` is a wall.
func is_wall(cell: int) -> bool:
	return cell >= 0 and cell < _raised.size() and _raised[cell] != 0


func _sync(snap: MatchSnapshot) -> void:
	var serial_new: bool = snap.match_serial != _serial
	_serial = snap.match_serial
	_version = snap.map_version
	world_sort.sync()
	_atlas = world_sort.atlas
	var map: MapDef = runner.played().map if runner.played() != null else null
	var raised: PackedByteArray = PackedByteArray()
	var rock: int = snap.terrain_ids.find(ROCK)
	var banded: bool = _atlas.wall_band_rows() > 0
	if rock >= 0 and banded:
		raised.resize(snap.terrain.size())
		for cell: int in snap.terrain.size():
			raised[cell] = 1 if snap.terrain[cell] == rock else 0
	var relief: bool = (
		banded
		and map != null
		and map.relief
		and not snap.height.is_empty()
		and snap.height.size() == snap.terrain.size()
	)
	var levels: PackedByteArray = snap.height if relief else PackedByteArray()
	var ramps: PackedInt32Array = _ramps
	var by_cell: PackedInt32Array = _ramp_index
	if serial_new or snap.height != _height or by_cell.size() != snap.terrain.size():
		ramps = Relief.ramp_list(snap.height, snap.map_cols, snap.map_rows)
		by_cell = Relief.ramp_index(ramps, snap.map_cols, snap.map_rows)
	var look: StringName = map.ground_look if map != null else &""
	var props: PackedByteArray = (
		_prop_bytes(snap, prop_kit_for(look)) if banded else PackedByteArray()
	)
	var drawn: PackedByteArray = _drawn_bytes(raised, levels, by_cell, props)
	var covers: PackedByteArray = WallCover.cover_bytes(
		snap.terrain, rock if not raised.is_empty() else -1, snap.height
	)
	if not serial_new and drawn == _drawn and covers == _covers and snap.map_cols == _cols:
		return  # A building changed the map version, not the rock.
	_clear()
	_kit = kit_for(look)
	_relief_kit = relief_kit_for(look)
	_prop_kit = prop_kit_for(look)
	_props = props
	_cols = snap.map_cols
	_symmetry = snap.map_symmetry
	_raised = raised
	_drawn = drawn
	_terrain = snap.terrain
	_ids = snap.terrain_ids
	_solid = _solid_bytes(drawn, levels)
	_crest_solid = _crest_bytes(_solid, drawn, levels)
	_ridge = PackedByteArray()
	if _kit != null and _kit.raised_walls and _cols > 0:
		_ridge = WallKit.ridge_levels(_solid, _cols, _solid.size() / _cols, _symmetry)
	_covers = covers
	_height = snap.height
	_ramps = ramps
	_ramp_index = by_cell
	world_sort.set_relief(
		ReliefField.make(levels, snap.map_cols, snap.map_rows) if relief else ReliefField.new()
	)
	_publish_cover(snap.map_rows)
	if drawn.is_empty():
		return
	_build(snap.map_rows)


## The props byte of each cell (1 woods, 2 house), empty when the band lacks the props of `def`.
func _prop_bytes(snap: MatchSnapshot, def: TerrainKitDef) -> PackedByteArray:
	var bytes: PackedByteArray = PackedByteArray()
	var keys: Array[StringName] = PropKit.sorted_keys(def)
	if keys.is_empty() or _atlas.wall_region(keys[0]).size == Vector2i.ZERO:
		return bytes
	var woods: int = snap.terrain_ids.find(PropKit.WOODS)
	var house: int = snap.terrain_ids.find(PropKit.HOUSE)
	if woods < 0 and house < 0:
		return bytes
	bytes.resize(snap.terrain.size())
	for cell: int in snap.terrain.size():
		var kind: int = snap.terrain[cell]
		bytes[cell] = 1 if kind == woods else (2 if kind == house else 0)
	return bytes


## What each cell draws: rock where `raised`, and with a `height` layer its high and cliff cells and
## the cells of the ramps `by_cell` (a `Relief.ramp_index`) names; a low cell with `props` its
## props. Empty when nothing is drawn.
func _drawn_bytes(
	raised: PackedByteArray,
	height: PackedByteArray,
	by_cell: PackedInt32Array,
	props: PackedByteArray = PackedByteArray()
) -> PackedByteArray:
	var drawn: PackedByteArray = PackedByteArray()
	var size: int = maxi(maxi(raised.size(), height.size()), props.size())
	for cell: int in size:
		var kind: int = 0
		if not raised.is_empty() and raised[cell] != 0:
			kind = DRAWN_ROCK
		elif not height.is_empty() and height[cell] == MapRelief.HIGH:
			kind = DRAWN_HIGH
		elif not height.is_empty() and height[cell] == MapRelief.CLIFF:
			kind = DRAWN_CLIFF
		elif not height.is_empty() and height[cell] == MapRelief.RAMP and by_cell[cell] >= 0:
			kind = DRAWN_RAMP
		elif (
			not props.is_empty()
			and props[cell] != 0
			and (height.is_empty() or height[cell] == MapRelief.LOW)
		):
			kind = DRAWN_PROP
		if kind != 0:
			if drawn.is_empty():
				drawn.resize(size)
			drawn[cell] = kind
	return drawn


## The mask the faces and rims read: the drawn cells and the ramps of `height`.
func _solid_bytes(drawn: PackedByteArray, height: PackedByteArray) -> PackedByteArray:
	var solid: PackedByteArray = drawn.duplicate()
	for cell: int in solid.size():
		var ramp: bool = not height.is_empty() and height[cell] == MapRelief.RAMP
		solid[cell] = 1 if (drawn[cell] != 0 and drawn[cell] != DRAWN_PROP) or ramp else 0
	return solid


## `solid` with each low rock cell of a relief map open (row 241b); `solid` itself on a flat map.
func _crest_bytes(
	solid: PackedByteArray, drawn: PackedByteArray, height: PackedByteArray
) -> PackedByteArray:
	if height.is_empty():
		return solid
	var out: PackedByteArray = solid.duplicate()
	for cell: int in out.size():
		if drawn[cell] == DRAWN_ROCK and height[cell] == MapRelief.LOW:
			out[cell] = 0
	return out


## Makes the near-wall bytes and gives the silhouettes' material the wall mask: one byte per cell,
## 255 for a wall (a 1 x 1 empty mask when there is none, so the shader covers nothing).
func _publish_cover(map_rows: int) -> void:
	_cover += 1
	_near = WallCover.near_bytes(_covers, _cols)
	_mask_size = Vector2i(_cols, map_rows) if not _covers.is_empty() else Vector2i.ONE
	_mask = PackedByteArray([0])
	if not _covers.is_empty():
		_mask = _covers.duplicate()
		for at: int in _mask.size():
			_mask[at] = 255 if _mask[at] != 0 else 0
	_mask_tex = ImageTexture.create_from_image(
		Image.create_from_data(_mask_size.x, _mask_size.y, false, Image.FORMAT_R8, _mask)
	)
	var material: ShaderMaterial = world_sort.silhouette_material()
	material.set_shader_parameter("wall_mask", _mask_tex)
	material.set_shader_parameter("grid_size", _mask_size)
	_mask_dirty = false
	_uploads = 0


## How often the mask texture was written since the last build: once per batch with a change.
func mask_uploads() -> int:
	return _uploads


## The cover mask byte of cell `cell`: 255 for a wall that shows (lit or dim), 0 for open ground and
## for a wall the local player has never explored, which draws nothing and so hides nothing.
func cover_byte(cell: int) -> int:
	return _mask[cell] if cell >= 0 and cell < _mask.size() and _covers.size() > 0 else 0


## Writes the mask to its texture once, when a state change touched it: once per batch of painted
## cells, never per frame.
func _flush_mask() -> void:
	if _mask_dirty:
		_mask_dirty = false
		_uploads += 1
		_mask_tex.update(
			Image.create_from_data(_mask_size.x, _mask_size.y, false, Image.FORMAT_R8, _mask)
		)


func _clear() -> void:
	_pieces.clear()  # Before the rows: each item hangs from a row's canvas item.
	_fronts.clear()
	_spare.clear()
	_high.clear()
	for row: Node2D in _rows.values() + _grounds.values() + _slopes.values():
		row.get_parent().remove_child(row)
		row.queue_free()
	_rows.clear()
	_grounds.clear()
	_slopes.clear()
	_fallbacks = 0
	_prop_count = 0
	_props = PackedByteArray()
	_raised = PackedByteArray()
	_drawn = PackedByteArray()
	_solid = PackedByteArray()
	_crest_solid = PackedByteArray()
	_writes = 0


func _set_perf_show(mode: int) -> void:
	if mode == perf_show:
		return
	perf_show = mode
	_apply_perf_show()


## Whether piece `at` is a prop (a tree or a house), told by its key.
func _is_prop_piece(at: int) -> bool:
	var key: String = String(_pieces.key(at))
	return (
		key.begins_with(String(PropKit.WOODS) + "/") or key.begins_with(String(PropKit.HOUSE) + "/")
	)


## The rows and grounds shown or hidden (NONE), and each prop piece hidden (NO_PROPS) or shown again
## as its cell's state says.
func _apply_perf_show() -> void:
	for node: Node2D in _rows.values() + _grounds.values() + _slopes.values():
		node.visible = perf_show != PerfShow.NONE
	if _shades != null:
		_shades.visible = perf_show != PerfShow.NONE
	for cell: int in _first.size():
		if _first[cell] < 0:
			continue
		for at: int in range(_first[cell], _first[cell] + _count[cell]):
			if not _is_prop_piece(at):
				continue
			if perf_show == PerfShow.NO_PROPS or _state[cell] == State.HIDDEN:
				_pieces.hide(at)
			else:
				_show_piece(at, _state[cell])


## The node every crest shadow hangs from (row 254): with the decals, over the ground and under the
## unit shadows, the rings, the markers and the fog (which dims and hides it as the ground it falls
## on), and drawn with nearest filtering. Linear filtering blended each shadow's apex column with
## the empty half of its canvas, a light 1 px seam at every join of the long shadow. One node, so
## the shadows draw in one batch.
func _shade_group() -> Node2D:
	if _shades == null:
		_shades = Node2D.new()
		_shades.name = "CrestShades"
		_shades.z_as_relative = false
		_shades.z_index = DecalLayer.Z_DECALS
		_shades.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		world_sort.add_child(_shades)
	return _shades


## A sort node of the sorted world at `y`, named `name`.
func _new_row(name: String, y: int) -> Node2D:
	var node: Node2D = Node2D.new()
	node.name = name
	node.position = Vector2(0.0, float(y))
	world_sort.add_child(node)
	return node


func _build(map_rows: int) -> void:
	_pieces.use_texture(_atlas.texture())
	_state.resize(_drawn.size())
	_first.resize(_drawn.size())
	_first.fill(-1)
	_count.resize(_drawn.size())
	_count.fill(0)
	_closing.resize(_drawn.size())
	_closing.fill(-1)
	for d: int in _cols + map_rows - 1:
		for col: int in range(maxi(0, d - map_rows + 1), mini(d, _cols - 1) + 1):
			var cell: int = (d - col) * _cols + col
			if _drawn[cell] != 0:
				_add_cell(cell, col, d - col, d)
	for cell: int in _drawn.size():  # The first state: from the fog as it is.
		if _drawn[cell] != 0:
			_state[cell] = 255  # Unset, so the first write happens.
			_set_state(cell, _fog_state(cell))
	for cell: int in _drawn.size():
		_close_face(cell)
	_flush_mask()
	if perf_show != PerfShow.ALL:
		_apply_perf_show()
	_writes = 0


## The ground node of diagonal `d` (B33), made on demand.
func _ground_node(d: int) -> Node2D:
	if not _grounds.has(d):
		var y: int = (d + 1) * IsoProjection.HALF_H - GROUND_SINK_PX
		_grounds[d] = _new_row("Ground%d" % d, y)
	return _grounds[d]


func _add_cell(cell: int, col: int, row: int, d: int) -> void:
	if not _rows.has(d):
		_rows[d] = _new_row("Row%d" % d, (d + 1) * IsoProjection.HALF_H)
	var centre: Vector2 = IsoProjection.cell_centre_px(col, row) - _rows[d].position
	_first[cell] = _pieces.count()
	if _drawn[cell] == DRAWN_HIGH:
		_ground_node(d)
		var top: Vector2 = IsoProjection.cell_centre_px(col, row) - Vector2(0.0, Relief.LIFT_PX)
		for key: StringName in _cell_keys(cell, col, row):
			_add_piece(cell, d, key, top - _grounds[d].position, _grounds[d])
	elif _drawn[cell] == DRAWN_RAMP:
		var at: int = _slope_key(col, row)
		if not _slopes.has(at):
			_slopes[at] = _new_row("Slope%d" % at, at)
		for key: StringName in _cell_keys(cell, col, row):
			var slope: Node2D = _slopes[at]
			_add_piece(cell, d, key, IsoProjection.cell_centre_px(col, row) - slope.position, slope)
	elif _drawn[cell] != DRAWN_PROP:
		var keys: Array[StringName] = _cell_keys(cell, col, row)
		if _drawn[cell] == DRAWN_ROCK and _ridge.is_empty() and _joined_front(cell, false) != 0:
			_closing[cell] = _pieces.count()
			if keys[0] == &"":
				keys[0] = WallKit.face_key(_joined_front(cell, false))
		for key: StringName in keys:
			_add_piece(cell, d, key, centre)
			if _drawn[cell] == DRAWN_CLIFF and key.get_slice("/", 1) == String(WallKit.RIM):
				var shade: String = key.replace("/%s/" % WallKit.RIM, "/%s/" % WallKit.RIM_SHADE)
				var at: Vector2 = IsoProjection.cell_centre_px(col, row)
				_add_piece(cell, d, StringName(shade), at, _shade_group())
	if _props.is_empty() or _props[cell] == 0 or _drawn[cell] == DRAWN_RAMP:
		return  # No props on a ramp's slope.
	var top: Vector2 = (
		centre - Vector2(0.0, float(0 if _drawn[cell] == DRAWN_PROP else Relief.LIFT_PX))
	)
	if _props[cell] == 2:
		_prop_count += int(_add_piece(cell, d, PropKit.house_key(_prop_kit, col, row), top))
		return
	var open: Array[Vector2i] = []
	for step: Vector2i in TerrainKit.EDGE_STEPS:
		var id: StringName = _id_at(col + step.x, row + step.y)
		if id != &"" and id != PropKit.WOODS:
			open.append(step)
	for tree: Vector3i in PropKit.trees(_prop_kit, col, row, open):
		var key: StringName = TerrainKitDef.key(
			PropKit.WOODS, PropKit.TREE, StringName(str(tree.x))
		)
		_prop_count += int(
			_add_piece(cell, d, key, top + IsoProjection.ground_to_px(tree.y, tree.z))
		)


## Adds piece `key` of cell `cell` at `at`, in px local to `holder` (the row node of diagonal `d`
## when null), hidden until its first state; false when the band does not hold the piece, which
## draws nothing.
func _add_piece(cell: int, d: int, key: StringName, at: Vector2, holder: Node2D = null) -> bool:
	var size: Vector2i = _atlas.wall_region(key).size if key != &"" else Vector2i.ZERO
	if size == Vector2i.ZERO:
		return false
	_pieces.add(
		holder if holder != null else _rows[d], key, at, -Vector2(WallKit.origin(key, size))
	)
	_count[cell] += 1
	var shade: bool = key.get_slice("/", 1) == String(WallKit.RIM_SHADE)
	_high.append(SHADE if shade else (SURFACE if is_high_surface(_drawn[cell], key) else 0))
	return true


## Whether piece `key` of a cell drawn as `kind` is the high ground's surface (row 254): every
## piece of a high cell but its props (by piece kind: a woods cell's ground and blends are surface,
## its trees and a house are not) and its closing face (row 267), and a cliff cell's top (not its
## face or its crest).
static func is_high_surface(kind: int, key: StringName) -> bool:
	var piece_kind: String = String(key).get_slice("/", 1)
	if kind == DRAWN_HIGH:
		return not piece_kind in [String(PropKit.TREE), String(PropKit.RUIN), String(WallKit.FACE)]
	return kind == DRAWN_CLIFF and piece_kind == String(WallKit.TOP)


## A ridge look's cell hash for its wall pieces' variants (`TerrainKitDef.raised_walls`): the hash
## of the canonical one of the cell and its mirror partner, so both halves show the same ridges; -1
## for every other kit (its variants as before).
func _ridge_hash(cell: int) -> int:
	if _kit == null or not _kit.raised_walls or _cols <= 0:
		return -1
	var rows: int = _solid.size() / _cols
	var canonical: int = mini(cell, MapSym.partner(cell, _cols, rows, _symmetry))
	return TerrainKit.cell_hash(canonical % _cols + 5003, canonical / _cols + 77)


## The piece keys of drawn cell `cell` in draw order: face, top, rim for rock and cliff; base then
## blend for an interior high cell; the one `RampKit` piece for a ramp cell.
func _cell_keys(cell: int, col: int, row: int) -> Array[StringName]:
	var kind: int = _drawn[cell]
	if kind == DRAWN_ROCK:
		if not _ridge.is_empty():
			return WallKit.ridge_pieces(_ridge, _cols, col, row, _kit, _ridge_hash(cell))
		return WallKit.pieces(_solid, _cols, col, row, _kit)
	if kind == DRAWN_RAMP:
		var index: int = _ramp_index[cell]
		_fallbacks += int(RampKit.is_fallback(_relief_kit, _ramps, index, col, row, _height, _cols))
		return [RampKit.piece(_relief_kit, _ramps, index, col, row, _height, _cols)]
	var own: StringName = _ground_id(_ids[_terrain[cell]] if _terrain[cell] < _ids.size() else &"")
	if kind == DRAWN_CLIFF:
		var crest: StringName = WallKit.crest_terrain(_relief_kit, own)
		var keys: Array[StringName] = WallKit.pieces(_solid, _cols, col, row, _relief_kit, crest)
		keys[2] = WallKit.rim_key(WallKit.back_mask(_crest_solid, _cols, col, row), crest)
		return keys
	var edges: Array[StringName] = []
	var diagonals: Array[StringName] = []
	for step: Vector2i in TerrainKit.EDGE_STEPS:
		edges.append(_id_at(col + step.x, row + step.y))
	for step: Vector2i in TerrainKit.DIAGONAL_STEPS:
		diagonals.append(_id_at(col + step.x, row + step.y))
	return WallKit.plateau_pieces(_relief_kit, own, col, row, edges, diagonals)


## The terrain id of cell (`col`, `row`), `&""` off the map.
func _id_at(col: int, row: int) -> StringName:
	var at: int = row * _cols + col
	if col < 0 or col >= _cols or row < 0 or at >= _terrain.size() or _terrain[at] >= _ids.size():
		return &""
	return _ground_id(_ids[_terrain[at]])


## The terrain whose ground a cell of `id` draws: a house stands on grass (P689b).
static func _ground_id(id: StringName) -> StringName:
	return PropKit.ground_of(id)


func _fog_state(cell: int) -> int:
	if fog == null:
		return State.LIT
	var alpha: int = fog.target_alpha(cell)
	if alpha == 0:
		return State.LIT
	return State.HIDDEN if alpha >= FogLayer.UNEXPLORED_ALPHA else State.DIM


## The front mask (`WallKit.front_mask`'s bits) of the neighbours of `cell` that it is one piece of
## ground with (rock and rock, or high ground and high ground; a ramp is neither); with `hidden`
## only of those the fog hides.
func _joined_front(cell: int, hidden: bool) -> int:
	var mask: int = 0
	for bit: int in [1, 2]:
		var other: int = cell + (1 if bit == 1 else _cols)
		if other >= _drawn.size() or (bit == 1 and other % _cols == 0):
			continue
		var joined: bool = _is_high(other) if _is_high(cell) else _drawn[other] == DRAWN_ROCK
		if joined and (not hidden or _state[other] == State.HIDDEN):
			mask |= bit
	return mask


func _is_high(cell: int) -> bool:
	return _drawn[cell] == DRAWN_HIGH or _drawn[cell] == DRAWN_CLIFF


## Gives cell `cell` the face its front edges call for now: the open ones, and those toward ground
## it is joined to that the fog hides.
func _close_face(cell: int) -> void:
	if cell < 0 or _state[cell] > State.LIT:
		return
	if _is_high(cell):
		_close_plateau(cell)
		return
	if _closing[cell] < 0:
		return
	var mask: int = WallKit.front_mask(_solid, _cols, cell % _cols, cell / _cols)
	mask |= _joined_front(cell, true)
	if mask == 0 or _state[cell] == State.HIDDEN:
		_pieces.hide(_closing[cell])
		return
	_pieces.rekey(_closing[cell], WallKit.face_key(mask))
	_show_piece(_closing[cell], _state[cell])


## The closing face of high or cliff cell `cell`: shown while the cell is seen
## or explored and high ground before it is hidden, handed to `_spare` when that ends. It has only
## the hidden edges: a cliff's own face stays as it is.
func _close_plateau(cell: int) -> void:
	var mask: int = _joined_front(cell, true) if _state[cell] != State.HIDDEN else 0
	if mask == 0:
		if _fronts.has(cell):
			_pieces.hide(_fronts[cell])
			_spare.append(_fronts[cell])
			_fronts.erase(cell)
			_writes += 1
		return
	var col: int = cell % _cols
	var row: int = cell / _cols
	var key: StringName = WallKit.face_key(mask)
	if not _fronts.has(cell):
		var size: Vector2i = _atlas.wall_region(key).size
		if size == Vector2i.ZERO:
			return
		# With the ground: under the trees and the buildings on the plateau (B33) and a cliff's top.
		var holder: Node2D = _ground_node(col + row)
		var at: Vector2 = IsoProjection.cell_centre_px(col, row) - holder.position
		if _spare.is_empty():
			_fronts[cell] = _pieces.add(holder, key, at, -Vector2(WallKit.origin(key, size)))
			_high.append(0)
		else:
			_fronts[cell] = _spare[_spare.size() - 1]
			_spare.resize(_spare.size() - 1)
			_pieces.reuse(_fronts[cell], holder, key, at)
	_pieces.rekey(_fronts[cell], key)
	_writes += int(_show_piece(_fronts[cell], _state[cell]))


## Shows `state` on the pieces of `cell`: one command set each, none when it already shows it. Its
## closing face is `_close_face`'s, called once the states around it are written.
func _set_state(cell: int, state: int) -> void:
	if _state[cell] == state:
		return
	_state[cell] = state
	if _drawn[cell] != DRAWN_RAMP and _drawn[cell] != DRAWN_PROP:  # Not in the raised mask (A7).
		_mask[cell] = 0 if state == State.HIDDEN else 255
		_mask_dirty = true
	for at: int in range(_first[cell], _first[cell] + _count[cell]):
		if state == State.HIDDEN or (perf_show == PerfShow.NO_PROPS and _is_prop_piece(at)):
			_pieces.hide(at)
		elif at != _closing[cell]:
			_show_piece(at, state)
		_writes += 1


func _show_piece(at: int, state: int) -> bool:
	var colour: Color = IsoAtlas.state_colour(
		state == State.DIM, world_sort.wall_shade, fog.fog_rgb if fog != null else Color.BLACK
	)
	if at < _high.size() and _high[at] == SURFACE:  # The high ground reads lighter (row 254).
		var tint: Color = _relief_look().high_tint
		colour = Color(colour.r * tint.r, colour.g * tint.g, colour.b * tint.b, colour.a)
	elif at < _high.size() and _high[at] == SHADE:
		colour = Color.WHITE
	return _pieces.show_region(at, Rect2(_atlas.wall_region(_pieces.key(at))), colour)


func _on_painted(cells: PackedInt32Array) -> void:
	if _drawn.is_empty():
		return  # The build reads the fog itself.
	for cell: int in cells:
		if cell < _drawn.size() and _drawn[cell] != 0:
			_set_state(cell, _fog_state(cell))
	for cell: int in cells:  # Once every state is written: a face reads its neighbours' too.
		if cell < _drawn.size() and _drawn[cell] != 0:
			_close_face(cell)
			_close_face(cell - 1 if cell % _cols > 0 else -1)
			_close_face(cell - _cols)
	_flush_mask()
