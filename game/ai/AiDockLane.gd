class_name AiDockLane
extends RefCounted
## No lane cut (plan row 134, `AiDifficultyDef.dock_cut_max`): `AiEconomy` places no building other
## than a refinery where it would cut an own refinery's dock off the known own-kind ore, or lengthen
## that walk by more than `cut_max` (10 a straight tile step, 14 a diagonal one). The probe of row
## 134 found AI bases that walled their own docks in: a power plant squeezed into the map corner
## beside the Headquarters, the first factory or barracks on the walk. It reads the match only
## through the `PlayerView`, over the ground the player knows (`KnownGround`, as P697i ranks a
## refinery's sites), keeps no Resource and draws no random number.
##
## The lane: per own refinery whose dock a walk from the known ore reaches, its walk, and every cell
## whose walk from the ore plus its walk to the refinery's ring is no more than that walk plus
## `cut_max`, and the ring itself. A footprint off the lane can lengthen no walk past `cut_max`,
## so it needs no walk of its own; one on it is closed in the known costs and the walks are taken
## again.
## The lane is kept while the own buildings, refineries and known ore cells keep their counts.

## The most the walk may grow, in tenths of a tile; 0 = off.
var cut_max: int = 0
## Tiles the current head passed over for the lane. Once a whole dense set's worth, the head is
## placed where it can be, so a base never stops building; `AiEconomy` sets it to 0 per head.
var skips: int = 0

var _for: Vector3i = Vector3i(-1, -1, -1)
## Per refinery on the lane: its type and footprint origin (three ints), and its walk.
var _refs: PackedInt32Array = PackedInt32Array()
var _walks: PackedInt32Array = PackedInt32Array()
var _costs: PackedByteArray = PackedByteArray()
var _ore: PackedInt32Array = PackedInt32Array()
var _lane: PackedByteArray = PackedByteArray()


## True when `head` on `tile` would cut an own refinery off `ore` or lengthen its walk by more than
## `cut_max`, for the tanker type `harvester`; `counts` is the census's own buildings and
## refineries. A refusal counts in `skips`; once `skips` reaches `limit`, false for every tile.
func cuts(
	view: PlayerView,
	head: int,
	tile: Vector2i,
	ore: PackedInt32Array,
	harvester: int,
	counts: Vector2i,
	limit: int
) -> bool:
	if cut_max <= 0 or skips >= limit:
		return false
	var move_class: int = view.type_move_class[harvester]
	_make(view, ore, move_class, counts)
	if _walks.is_empty():
		return false
	var cols: int = view.map_cols
	var lines: int = view.map_rows
	var foot: PackedInt32Array = PackedInt32Array()
	var on_lane: bool = false
	for dy: int in view.type_foot_h[head]:
		for dx: int in view.type_foot_w[head]:
			var x: int = tile.x + dx
			var y: int = tile.y + dy
			if x < 0 or y < 0 or x >= cols or y >= lines:
				continue
			foot.append(y * cols + x)
			on_lane = on_lane or _lane[y * cols + x] != 0
	if not on_lane:
		return false
	var costs: PackedByteArray = _costs.duplicate()
	var base: int = move_class * cols * lines
	for cell: int in foot:
		costs[base + cell] = 0
	var ground: PackedInt32Array = KnownGround.walk_from_cells(costs, move_class, cols, lines, _ore)
	for at: int in _walks.size():
		var origin: Vector2i = Vector2i(_refs[at * 3 + 1], _refs[at * 3 + 2])
		var walk: int = dock_walk(view, _refs[at * 3], origin, costs, ground, move_class)
		if walk < 0 or walk > _walks[at] + cut_max:
			skips += 1
			return true
	return false


## The walk from the ore to the dock point of a refinery `head` on `tile` (the sim's own rule,
## `Harvest.dock_point`, over the known `costs`), going round the footprint
## (`AiEconomy._ring_walk_to`) over `ground`, the walk from the ore over `costs` for `move_class`;
## -1 off the map or where no walk reaches. P697i's `_tile_walk` is this over its own arrays.
static func dock_walk(
	view: PlayerView,
	head: int,
	tile: Vector2i,
	costs: PackedByteArray,
	ground: PackedInt32Array,
	move_class: int
) -> int:
	var cols: int = view.map_cols
	var lines: int = view.map_rows
	var size: Vector2i = Vector2i(view.type_foot_w[head], view.type_foot_h[head])
	if tile.x < 0 or tile.y < 0 or tile.x + size.x > cols or tile.y + size.y > lines:
		return -1
	var facing: int = Buildings.facing(
		cols,
		lines,
		tile.x * PlayerView.MILLI_PER_TILE + size.x * PlayerView.TILE_CENTRE,
		tile.y * PlayerView.MILLI_PER_TILE + size.y * PlayerView.TILE_CENTRE,
		view.map_symmetry
	)
	var back: bool = (
		view.map_symmetry == MapRelief.SYM_TRANSPOSE
		and (facing == Buildings.Facing.EAST or facing == Buildings.Facing.NORTH)
	)
	var point: Vector3i = Harvest.dock_point(
		tile,
		size,
		Buildings.turned(view.dock_of(head), size.x, facing),
		back,
		costs,
		move_class,
		cols,
		lines
	)
	return AiEconomy._ring_walk_to(ground, tile, size, Vector2i(point.x, point.y), cols, lines)


## The lane for the own refineries and `ore` (see the file's comment), kept while `counts` and the
## number of ore cells hold. The key is counts, not a layout: a building lost and another built
## between two thinks leaves it, as P697i's `_dense_for` is kept; the next change of a count makes
## the lane again. A refinery whose dock no known ore reaches is left out: nothing can
## cut it.
@warning_ignore("integer_division")
func _make(view: PlayerView, ore: PackedInt32Array, move_class: int, counts: Vector2i) -> void:
	var key: Vector3i = Vector3i(counts.x, counts.y, ore.size())
	if key == _for:
		return
	_for = key
	_ore = ore
	_refs = PackedInt32Array()
	_walks = PackedInt32Array()
	var cols: int = view.map_cols
	var lines: int = view.map_rows
	_lane = PackedByteArray()
	_lane.resize(cols * lines)
	if ore.is_empty():
		return
	_costs = KnownGround.costs_of(view, move_class)
	var ground: PackedInt32Array = KnownGround.walk_from_cells(_costs, move_class, cols, lines, ore)
	var type_col: PackedInt32Array = view.columns()[PlayerView.Column.TYPE]
	for row: int in view.own_rows:
		var type: int = type_col[row]
		if not view.is_refinery(type):
			continue
		var at: Vector2i = view.row_pos(row)
		var size: Vector2i = Vector2i(view.type_foot_w[type], view.type_foot_h[type])
		var origin: Vector2i = Vector2i(
			(at.x - size.x * PlayerView.TILE_CENTRE) / PlayerView.MILLI_PER_TILE,
			(at.y - size.y * PlayerView.TILE_CENTRE) / PlayerView.MILLI_PER_TILE
		)
		var walk: int = dock_walk(view, type, origin, _costs, ground, move_class)
		if walk < 0:
			continue
		_refs.append_array(PackedInt32Array([type, origin.x, origin.y]))
		_walks.append(walk)
		var ring: PackedInt32Array = PackedInt32Array()
		for step: int in ProductionSpawn.ring_length(size):
			var tile: Vector2i = ProductionSpawn.ring_tile(origin, size, step)
			if tile.x >= 0 and tile.y >= 0 and tile.x < cols and tile.y < lines:
				ring.append(tile.y * cols + tile.x)
				_lane[tile.y * cols + tile.x] = 1
		var back: PackedInt32Array = KnownGround.walk_from_cells(
			_costs, move_class, cols, lines, ring
		)
		for cell: int in ground.size():
			if ground[cell] < 0 or back[cell] < 0:
				continue
			if ground[cell] + back[cell] <= walk + cut_max:
				_lane[cell] = 1


## Row 138 probe (not for merge): tick, type, tile, refineries, known ore, whether the footprint
## is on the lane, and the walks before and with the footprint closed. Builds this instance's lane.
func diagnose(
	view: PlayerView,
	head: int,
	tile: Vector2i,
	ore: PackedInt32Array,
	harvester: int,
	counts: Vector2i
) -> Dictionary:
	var move_class: int = view.type_move_class[harvester]
	_make(view, ore, move_class, counts)
	var cols: int = view.map_cols
	var lines: int = view.map_rows
	var on_lane: bool = false
	var costs: PackedByteArray = _costs.duplicate()
	var base: int = move_class * cols * lines
	for dy: int in view.type_foot_h[head]:
		for dx: int in view.type_foot_w[head]:
			var x: int = tile.x + dx
			var y: int = tile.y + dy
			if x < 0 or y < 0 or x >= cols or y >= lines:
				continue
			on_lane = on_lane or (_lane.size() > 0 and _lane[y * cols + x] != 0)
			if costs.size() > 0:
				costs[base + y * cols + x] = 0
	var after: Array = []
	if not _walks.is_empty():
		var ground: PackedInt32Array = KnownGround.walk_from_cells(
			costs, move_class, cols, lines, _ore
		)
		for at: int in _walks.size():
			var origin: Vector2i = Vector2i(_refs[at * 3 + 1], _refs[at * 3 + 2])
			after.append(dock_walk(view, _refs[at * 3], origin, costs, ground, move_class))
	return {
		"tick": view.tick,
		"type": head,
		"tile": [tile.x, tile.y],
		"refineries": counts.y,
		"ore_known": ore.size(),
		"on_lane": on_lane,
		"walks": Array(_walks),
		"walks_after": after,
	}
