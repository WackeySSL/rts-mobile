class_name DockView
extends RefCounted
## The tanker at its refinery's bay (ADR 0060 section 10, plan P800): while a tanker is docked its
## rig is drawn at the bay point, at most `dock_view_milli` from where the sim has it, blended in
## and out over `dock_settle_ms` of match time (`LifeClock`), and its hull turns side-on to the
## wall. This is the one bounded case where life moves a rig's node (it amends ADR 0027 section 1).
## `reduced` keeps the sim's place and heading. View only: the sim's position, the cargo bar and
## the unload's ticks are untouched.
##
## Docked: the local player's own tanker in UNLOAD whose `home` is the refinery and whose dock
## tile is open for its move class (B40: with the tile blocked, P697e unloads it on a ring tile
## instead, plainly, with no snap, turn or arm; the view reads `move_cost` as the sim's `_dock`
## does); any other tanker
## only on public facts, standing still (`prev == cur`) within `dock_view_milli` of the bay of a
## refinery of its own owner, and only on a cell the local player sees now (P801). The bay point is
## the sheet's `dock` emitter (a ground point, z 0, on the art's south wall), turned with the
## building's facing like the sim's dock tile (`Buildings.turned`). The bays are cached per
## `rows_version`; a frame reads them and allocates nothing. `bay_busy` tells `BuildingDoors`
## which arms work (P801). A frame walks only the rows that can dock or still blend (plan P893a):
## those of a tanker type, or docked or blending as the tick began, listed once per tick; every
## other row is not docked and has no blend, so `touched` tells the unit layer which rows to ask.

const BAY_KIND: String = "dock"
const NO_BAY: int = -1

var dock_view_milli: int = 600
var dock_settle_ms: int = 200
## Per unit row: 1 for a row of the tick's list, the only rows `offset_px` and `heading` can move.
var touched: PackedByteArray = PackedByteArray()

var _serial: int = -1
var _rows_version: int = -1
## The bays, one per refinery row with a `dock` emitter: the building's id and owner, the bay's
## ground point in milli-tiles, and the side-on grid angle (0 or a quarter turn; plus PI is the same
## side-on).
var _bay_id: PackedInt32Array = PackedInt32Array()
var _bay_owner: PackedInt32Array = PackedInt32Array()
var _bay_x: PackedInt32Array = PackedInt32Array()
var _bay_y: PackedInt32Array = PackedInt32Array()
var _bay_angle: PackedFloat64Array = PackedFloat64Array()
## Per bay, the map cell of the refinery's sim dock tile (B40: open or blocked, read per frame).
var _bay_cell: PackedInt32Array = PackedInt32Array()
## Per bay, 1 while a tanker is docked at it this frame, `reduced` or not (the arm, P801).
var _bay_busy: PackedByteArray = PackedByteArray()
## Per unit row: its unit id, the bay it is (or was last) docked at (NO_BAY: never), and how far it
## is blended in, 0 to 1. Carried by unit id when the rows change.
var _ids: PackedInt32Array = PackedInt32Array()
var _at: PackedInt32Array = PackedInt32Array()
var _weight: PackedFloat64Array = PackedFloat64Array()
var _docked: PackedByteArray = PackedByteArray()
var _clock_ms: float = 0.0
## Where the local player's block starts in the fog's visible counts; -1 when the fog does not
## cover the player or the layer reveals enemies (then every tanker counts).
var _fog_at: int = -1
var _step: float = 0.0  ## The weight one frame may move by.
var _rows: PackedInt32Array = PackedInt32Array()  ## The tick's list, `_row_count` long.
var _row_count: int = 0
var _rows_tick: int = -1  ## The tick the list was made for; -1 after `_follow`.
var _lingers: bool = false  ## A listed row is no tanker type (blending out): list again next tick.


## Brings the bays and the rows up to `snap` and decides, for each tanker row, whether it is docked
## this frame, for `player` (the local player) at match time `now_ms`, with `settings`' numbers and
## its `reduced` flag.
func begin(
	snap: MatchSnapshot,
	sheets: WorldSort,
	player: int,
	now_ms: float,
	settings: LifeSettings,
	reveal_enemies: bool = false
) -> void:
	var fogged: bool = not reveal_enemies and FogLayer.covers(snap.fog, player)
	_fog_at = (player - 1) * snap.fog.cells if fogged else -1
	dock_view_milli = settings.dock_view_milli
	dock_settle_ms = settings.dock_settle_ms
	var reduced: bool = settings.reduced
	if snap.match_serial != _serial or snap.rows_version != _rows_version:
		if not _cut(snap):
			RowDrops.walks += 1
			_follow(snap, sheets)
	var elapsed: float = maxf(now_ms - _clock_ms, 0.0)
	_clock_ms = now_ms
	_step = 1.0 if dock_settle_ms <= 0 else elapsed / dock_settle_ms
	var harvest: PackedInt32Array = snap.type_harvest
	var types: PackedInt32Array = snap.type_index
	# The list holds the tanker types' rows, which change only with the rows (`_follow` clears
	# `_rows_tick`), plus a row that still blends out; so it is made again only for those (row 211).
	if _rows_tick < 0 or (_lingers and snap.tick != _rows_tick):
		_list_rows(harvest, types, snap.tick)
	_lingers = false
	var bays: bool = not _bay_id.is_empty()
	_bay_busy.fill(0)
	for at: int in _row_count:
		var row: int = _rows[at]
		var bay: int = NO_BAY
		_lingers = _lingers or harvest[types[row]] <= 0  # Not a tanker type: it may leave the list.
		if harvest[types[row]] > 0 and bays:
			bay = _bay_of(snap, row, player)
			if bay != NO_BAY:
				_bay_busy[bay] = 1  # The arm works under `reduced` too; only the snap stops.
		if reduced:
			bay = NO_BAY
		_docked[row] = 1 if bay != NO_BAY else 0
		if bay != NO_BAY:
			_at[row] = bay
		var want: float = 1.0 if bay != NO_BAY else 0.0
		if reduced:
			_weight[row] = 0.0
		elif _weight[row] != want:
			_weight[row] = move_toward(_weight[row], want, _step)


## Lists the rows a frame walks for tick `tick`: a tanker type's (`harvest` of its type in `types`
## above 0), or one docked or blending now. A row left out stays not docked at weight 0.
func _list_rows(harvest: PackedInt32Array, types: PackedInt32Array, tick: int) -> void:
	_rows_tick = tick
	_row_count = 0
	touched.fill(0)
	for row: int in _ids.size():
		if harvest[types[row]] > 0 or _weight[row] > 0.0 or _docked[row] != 0:
			_rows[_row_count] = row
			_row_count += 1
			touched[row] = 1


## The world px row `row`'s rig moves by from `at` (its ground point as drawn now, world px):
## toward its bay, at most `dock_view_milli`, times its blend. Zero for a row that is not docked
## and not blending out.
func offset_px(row: int, at: Vector2) -> Vector2:
	if row >= _weight.size() or _weight[row] <= 0.0 or _at[row] == NO_BAY:
		return Vector2.ZERO
	var bay: int = _at[row]
	var here: Vector2 = IsoProjection.px_to_tiles(at) * ViewScale.MILLI_PER_TILE
	var reach: Vector2 = Vector2(_bay_x[bay], _bay_y[bay]) - here
	return _ground_px(reach.limit_length(dock_view_milli) * _weight[row])


## The grid angle row `row`'s hull turns to while docked: side-on to its bay's wall, the one of the
## two side-on angles nearer `heading`. `heading` itself when the row is not docked.
func heading(row: int, heading_now: float) -> float:
	if row >= _docked.size() or _docked[row] == 0:
		return heading_now
	var side: float = _bay_angle[_at[row]]
	if absf(angle_difference(heading_now, side)) > PI * 0.5:
		side += PI
	return side


## Whether row `row` is docked this frame (a test hook and the bars' question).
func is_docked(row: int) -> bool:
	return row < _docked.size() and _docked[row] == 1


## Whether a tanker is docked at the bay of building `building_id` this frame (P801: the arm
## sequence in `BuildingDoors`). Unlike `is_docked`, `reduced` does not change it.
func bay_busy(building_id: int) -> bool:
	var bay: int = _bay_id.find(building_id)
	return bay != NO_BAY and _bay_busy[bay] == 1


## The map cell of bay `index`'s sim dock tile, -1 off the map (a test hook).
func dock_cell(index: int) -> int:
	return _bay_cell[index]


## The bay count (a test hook).
func bay_count() -> int:
	return _bay_id.size()


## The bay ground point of bay `index`, milli-tiles (a test hook).
func bay_point(index: int) -> Vector2i:
	return Vector2i(_bay_x[index], _bay_y[index])


## The ground point of a refinery's bay in milli-tiles: the footprint centre (`centre`) plus the
## sheet's `dock` emitter as a ground offset, turned with the facing `facing` (quarter turns
## clockwise from SOUTH, as `Buildings.turned` turns the dock tile). (0, 0) offset for no emitter.
static func bay_of(sheet: IsoSheetDef, centre: Vector2i, facing: int) -> Vector2i:
	var index: int = sheet.emitters.find(BAY_KIND) if sheet != null else -1
	if index < 0:
		return centre
	var offset: Vector2i = IsoProjection.px_to_ground(
		sheet.emitter_point(index, -1) * WorldSort.ART_SCALE
	)
	for _turn: int in facing % 4:
		offset = Vector2i(-offset.y, offset.x)
	return centre + offset


## The bay this tanker row is docked at, or NO_BAY.
func _bay_of(snap: MatchSnapshot, row: int, player: int) -> int:
	var owner_id: int = snap.owner[row]
	if owner_id == player:
		if snap.harvest_mode[row] != World.HarvestMode.UNLOAD:
			return NO_BAY
		var home: int = _bay_id.find(snap.home[row])
		if home == NO_BAY or _bay_owner[home] != owner_id:
			return NO_BAY
		var move_class: int = snap.type_move_class[snap.type_index[row]]
		return home if _dock_open(snap, home, move_class) else NO_BAY
	var x: int = snap.pos_x[row]
	var y: int = snap.pos_y[row]
	if x != snap.prev_pos_x[row] or y != snap.prev_pos_y[row]:
		return NO_BAY
	if _fog_at >= 0 and snap.fog.visible[_fog_at + snap.cell_of(x, y)] <= 0:
		return NO_BAY  # Life uses only what the player sees (ADR 0027 section 6).
	var best: int = NO_BAY
	var best_d2: int = dock_view_milli * dock_view_milli
	for bay: int in _bay_id.size():
		if _bay_owner[bay] != owner_id:
			continue
		var dx: int = _bay_x[bay] - x
		var dy: int = _bay_y[bay] - y
		if dx * dx + dy * dy <= best_d2:
			best = bay
			best_d2 = dx * dx + dy * dy
	return best


## When rows only went and no bay changed, takes them out of the tables and says so: what `_follow`
## and the list after it would leave.
func _cut(snap: MatchSnapshot) -> bool:
	if snap.match_serial != _serial or _rows_tick < 0:
		return false
	var went: PackedInt32Array = RowDrops.gone(_ids, snap.unit_id)
	if went.is_empty():
		return false
	for bay: int in _bay_id.size():
		var at: int = snap.index_of(_bay_id[bay])
		if at < 0 or snap.hp[at] <= 0 or snap.owner[at] != _bay_owner[bay]:
			return false
	_rows_version = snap.rows_version
	for list: Variant in [_ids, _at, _weight, _docked, touched]:
		RowDrops.cut(list, went)
	_rows.resize(_row_count)
	RowDrops.follow(_rows, went)
	_row_count = _rows.size()
	_rows.resize(_ids.size())
	return true


## Remakes the bays and carries the rows' dock state by unit id (rows compact on a death).
func _follow(snap: MatchSnapshot, sheets: WorldSort) -> void:
	var same: bool = snap.match_serial == _serial
	_serial = snap.match_serial
	_rows_version = snap.rows_version
	var old_bay_ids: PackedInt32Array = _bay_id.duplicate()
	_bay_id.clear()
	_bay_owner.clear()
	_bay_x.clear()
	_bay_y.clear()
	_bay_angle.clear()
	_bay_cell.clear()
	for row: int in snap.unit_id.size():
		var type: int = snap.type_index[row]
		if not WorldSort.is_building(snap, type) or snap.hp[row] <= 0:
			continue
		var sheet: IsoSheetDef = sheets.sheet(snap.type_ids[type]) if sheets != null else null
		if sheet == null or not sheet.emitters.has(BAY_KIND):
			continue
		var facing: int = Buildings.facing(
			snap.map_cols, snap.map_rows, snap.pos_x[row], snap.pos_y[row], snap.map_symmetry
		)
		var bay: Vector2i = bay_of(sheet, Vector2i(snap.pos_x[row], snap.pos_y[row]), facing)
		_bay_id.append(snap.unit_id[row])
		_bay_owner.append(snap.owner[row])
		_bay_x.append(bay.x)
		_bay_y.append(bay.y)
		_bay_angle.append(0.0 if facing % 2 == 0 else PI * 0.5)
		_bay_cell.append(_dock_cell(snap, row, facing))
	_bay_busy.resize(_bay_id.size())
	var old_ids: PackedInt32Array = _ids
	var old_at: PackedInt32Array = _at
	var old_weight: PackedFloat64Array = _weight
	_ids = snap.unit_id.duplicate()
	_at = PackedInt32Array()
	_at.resize(_ids.size())
	_at.fill(NO_BAY)
	_weight = PackedFloat64Array()
	_weight.resize(_ids.size())
	_docked = PackedByteArray()
	_docked.resize(_ids.size())
	touched.resize(_ids.size())
	_rows.resize(_ids.size())
	_rows_tick = -1  # The rows moved: list them again.
	if not same:
		return
	for row: int in _ids.size():
		var was: int = old_ids.find(_ids[row])
		if was < 0 or old_at[was] == NO_BAY:
			continue
		_at[row] = _bay_id.find(old_bay_ids[old_at[was]])  # NO_BAY when the refinery is gone.
		_weight[row] = old_weight[was] if _at[row] != NO_BAY else 0.0


## The map cell of building row `row`'s sim dock tile: its footprint's origin plus the type's dock
## offset turned to `facing` (`Harvest._dock_tile`); -1 off the map.
@warning_ignore("integer_division")
static func _dock_cell(snap: MatchSnapshot, row: int, facing: int) -> int:
	var type: int = snap.type_index[row]
	var size: int = snap.type_foot_w[type]
	var origin: Vector2i = Vector2i(
		(snap.pos_x[row] - size * World.TILE_CENTRE) / World.MILLI_PER_TILE,
		(snap.pos_y[row] - snap.type_foot_h[type] * World.TILE_CENTRE) / World.MILLI_PER_TILE
	)
	var dock: Vector2i = Vector2i(snap.type_dock_x[type], snap.type_dock_y[type])
	var tile: Vector2i = origin + Buildings.turned(dock, size, facing)
	if tile.x < 0 or tile.y < 0 or tile.x >= snap.map_cols or tile.y >= snap.map_rows:
		return -1
	return tile.y * snap.map_cols + tile.x


## Whether bay `bay`'s dock tile is open for `move_class` now, as `World.is_passable` reads it: no
## map or no costs count as open, so a hand-built snapshot docks as before; a dock tile off the map
## is closed, as the sim's `Harvest.dock_point` takes it (row 127), and so is a pocket no tanker can
## enter (row 133: none of its 4 neighbours is open).
## The pocket test passes the dock tile alone as the footprint (`origin` = `tile`, `size` 1x1),
## where the sim passes the refinery's footprint so that its own cells never count as a way in.
## The two agree because those cells are 0 in `move_cost` for as long as the refinery stands: a
## footprint turns passable only in `Buildings.unblock_dead`, the tick the building dies or is
## sold, and its row leaves `World.remove_dead` that same tick, so `_follow` (on the new
## `rows_version`, skipping rows of 0 hp) has dropped the bay before a snapshot shows the open
## cells. Only `World.set_terrain` on a standing refinery's cell (load and tests, never a running
## match) could open one under a live bay; this would then read it as a way in, the sim would not
## (row 153).
@warning_ignore("integer_division")
func _dock_open(snap: MatchSnapshot, bay: int, move_class: int) -> bool:
	var cell: int = _bay_cell[bay]
	var cols: int = snap.map_cols
	var cells: int = cols * snap.map_rows
	if cells == 0 or move_class < 0 or snap.move_cost.size() < (move_class + 1) * cells:
		return true
	if cell < 0 or snap.move_cost[move_class * cells + cell] <= 0:
		return false
	var tile: Vector2i = Vector2i(cell % cols, cell / cols)
	return Harvest.dock_enterable(
		tile, tile, Vector2i.ONE, snap.move_cost, move_class, cols, snap.map_rows
	)


## The world px of a ground offset `milli` in milli-tiles (fractions kept).
static func _ground_px(milli: Vector2) -> Vector2:
	return Vector2(
		(milli.x - milli.y) * IsoProjection.HALF_W / ViewScale.MILLI_PER_TILE,
		(milli.x + milli.y) * IsoProjection.HALF_H / ViewScale.MILLI_PER_TILE
	)
