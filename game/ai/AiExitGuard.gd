class_name AiExitGuard
extends RefCounted
## The exit guard (plan row 150, `AiDifficultyDef.exit_guard`): `AiEconomy` places no building other
## than a refinery where it would cut the walk from the own Headquarters' ring to the enemy base for
## a ground move class the player fields: from some walk to none (a full cut). The probe of row 149
## (a skirmish map, seed 2) had a power plant fill the only two-tile exit of a rock-walled pocket,
## so no unit of either side ever reached the other base again. A longer walk is not a cut: it
## passes.
##
## The enemy base is estimated as the mirror of the own Headquarters' ring under the map's symmetry
## (half turn: (W-1-x, H-1-y); transpose: (y, x)), which every player knows, so nothing is read
## from the fog. Costs are the player's known ground (`KnownGround.costs_of`: terrain and known
## buildings), the walk is `KnownGround.walk_from_cells`. It reads the match only through the
## `PlayerView`, keeps no Resource and draws no random number.
##
## The base walk and its corridor (every cell on a shortest walk, `home + away == base`) are made
## once per `key` (the own building count and the anchor; a count is the key, not a layout, as
## row 134's lane is) and kept. A footprint that touches no corridor cell leaves one shortest walk
## whole, so it cannot cut anything and needs no flood; one that does is closed in the known costs
## and the walk is taken again, per fielded class whose base walk reached.

## True when the guard is on (`exit_guard` above 0).
var on: bool = false
## Tiles the current head was refused for; once a whole dense set's worth, the head is placed where
## it can be, so a base never stops building. `AiEconomy` sets it to 0 per head.
var skips: int = 0
## Probes for the tests: bases made (rings, floods and corridors), and floods run by checks.
var bases_made: int = 0
var floods: int = 0

var _for: Vector3i = Vector3i(-1, -1, -1)
var _home: PackedInt32Array = PackedInt32Array()
var _away: PackedInt32Array = PackedInt32Array()
## The fielded classes whose base walk reached, their known costs (one array each) and the corridor
## of all of them, one byte a cell.
var _classes: PackedInt32Array = PackedInt32Array()
var _costs: Array[PackedByteArray] = []
var _corridor: PackedByteArray = PackedByteArray()
## Reused per check: the footprint's cells and their costs before the closing.
var _cells: PackedInt32Array = PackedInt32Array()
var _saved: PackedByteArray = PackedByteArray()


## True when `head` on the footprint origin `tile` would cut the walk from the ring of the
## Headquarters' footprint (origin `anchor`, size `hq_size`) to its mirror, for one of `fielded`
## (move classes). `count` is the census's own building count. A refusal counts in `skips`; once
## `skips` reaches `limit`, false for every tile.
func cuts(
	view: PlayerView,
	head: int,
	tile: Vector2i,
	anchor: Vector2i,
	hq_size: Vector2i,
	fielded: PackedInt32Array,
	count: int,
	limit: int
) -> bool:
	if not on or skips >= limit:
		return false
	_make(view, anchor, hq_size, fielded, count)
	if _classes.is_empty():
		return false
	var cols: int = view.map_cols
	var lines: int = view.map_rows
	_cells.clear()
	var touches: bool = false
	for dy: int in view.type_foot_h[head]:
		for dx: int in view.type_foot_w[head]:
			var x: int = tile.x + dx
			var y: int = tile.y + dy
			if x < 0 or y < 0 or x >= cols or y >= lines:
				continue
			_cells.append(y * cols + x)
			touches = touches or _corridor[y * cols + x] != 0
	if not touches:
		return false
	var cut: bool = false
	var cells: int = cols * lines
	for at: int in _classes.size():
		var move_class: int = _classes[at]
		var costs: PackedByteArray = _costs[at]
		var base: int = move_class * cells
		_saved.clear()
		for cell: int in _cells:
			_saved.append(costs[base + cell])
			costs[base + cell] = 0
		floods += 1
		var ground: PackedInt32Array = KnownGround.walk_from_cells(
			costs, move_class, cols, lines, _home
		)
		for index: int in _cells.size():
			costs[base + _cells[index]] = _saved[index]
		if _reach(ground, _away) < 0:
			cut = true
			break
	if cut:
		skips += 1
	return cut


## The mirror of the ring cells `ring` of the `cols` x `lines` map under `symmetry`; none when a
## transpose map is not square.
static func mirror(
	ring: PackedInt32Array, cols: int, lines: int, symmetry: int
) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	if symmetry == MapRelief.SYM_TRANSPOSE and cols != lines:
		return out
	for cell: int in ring:
		var x: int = cell % cols
		var y: int = cell / cols
		if symmetry == MapRelief.SYM_TRANSPOSE:
			out.append(x * cols + y)
		else:
			out.append((lines - 1 - y) * cols + (cols - 1 - x))
	return out


## The cells of the ring round the footprint at `origin` of `size`, on the map.
static func ring_cells(origin: Vector2i, size: Vector2i, cols: int, lines: int) -> PackedInt32Array:
	var ring: PackedInt32Array = PackedInt32Array()
	for at: int in ProductionSpawn.ring_length(size):
		var tile: Vector2i = ProductionSpawn.ring_tile(origin, size, at)
		if tile.x >= 0 and tile.y >= 0 and tile.x < cols and tile.y < lines:
			ring.append(tile.y * cols + tile.x)
	return ring


## The least walk of `ground` over the `cells`; -1 when none reaches.
static func _reach(ground: PackedInt32Array, cells: PackedInt32Array) -> int:
	var best: int = -1
	for cell: int in cells:
		if ground[cell] >= 0 and (best < 0 or ground[cell] < best):
			best = ground[cell]
	return best


## The rings, the base walks and the corridor, kept while `count` and the anchor hold.
func _make(
	view: PlayerView, anchor: Vector2i, hq_size: Vector2i, fielded: PackedInt32Array, count: int
) -> void:
	var key: Vector3i = Vector3i(count, anchor.x, anchor.y)
	if key == _for:
		return
	_for = key
	bases_made += 1
	var cols: int = view.map_cols
	var lines: int = view.map_rows
	_classes = PackedInt32Array()
	_costs = []
	_corridor = PackedByteArray()
	_corridor.resize(cols * lines)
	_home = ring_cells(anchor, hq_size, cols, lines)
	_away = mirror(_home, cols, lines, view.map_symmetry)
	if _home.is_empty() or _away.is_empty():
		return
	for move_class: int in fielded:
		var costs: PackedByteArray = KnownGround.costs_of(view, move_class)
		var near: PackedInt32Array = KnownGround.walk_from_cells(
			costs, move_class, cols, lines, _home
		)
		var base: int = _reach(near, _away)
		if base < 0:
			continue  # Already no walk: nothing to keep.
		var far: PackedInt32Array = KnownGround.walk_from_cells(
			costs, move_class, cols, lines, _away
		)
		for cell: int in near.size():
			if near[cell] >= 0 and far[cell] >= 0 and near[cell] + far[cell] == base:
				_corridor[cell] = 1
		_classes.append(move_class)
		_costs.append(costs)
