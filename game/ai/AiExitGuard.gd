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
## once per `key` (the own building count, the count of other owners' known buildings, seen or
## last seen, and the anchor; a count is the key, not a layout, as row 134's lane is) and kept, so
## a building newly seen on the corridor makes them again (row 152). A footprint that touches no
## corridor cell leaves one shortest walk whole, so it cannot cut anything and needs no flood; one
## that does is closed in the known costs and the walk is taken again, per fielded class whose base
## walk reached.

## The producers' exits (P1215-2, `AiDifficultyDef.exit_guard_producers`): with `producers` on,
## the guard also keeps the exit cell of every own building that makes ground units
## (`AiSiteMath.exit_cell`: barracks, factories) walkable to the enemy base estimate, for each class
## whose base walk reached it, and refuses a new producer whose own exit has no walk there at all.
## A smoke probe found barracks squads born into a pocket of 4 to 24 tiles that the base's own
## footprints had closed against the map's corner: they never left, every wave order gave each a
## field of its own and the flow cache filled. The walk is symmetric, so with `producers` on a
## check floods once from the estimate and reads the ring and every exit off that one walk. Each
## exit adds its corridor (every cell on a shortest walk from it to the estimate) when the base is
## made, one flood per exit and class per base key, so a footprint off every corridor still needs
## no flood.

## True when the guard is on (`exit_guard` above 0).
var on: bool = false
## True when it also guards the producers' exits (`exit_guard_producers` above 0).
var producers: bool = false
## Tiles the current head was refused for; once a whole dense set's worth, the head is placed where
## it can be, so a base never stops building. `AiEconomy` sets it to 0 per head.
var skips: int = 0
## Probes for the tests: bases made (rings, floods and corridors), and floods run by checks.
var bases_made: int = 0
var floods: int = 0

var _for: Vector4i = Vector4i(-1, -1, -1, -1)
## The other owners' known building count, counted once per view (`_others_of`).
var _others: int = 0
var _others_view: int = 0
var _home: PackedInt32Array = PackedInt32Array()
var _away: PackedInt32Array = PackedInt32Array()
## The fielded classes whose base walk reached, their known costs (one array each) and the corridor
## of all of them, one byte a cell.
var _classes: PackedInt32Array = PackedInt32Array()
var _costs: Array[PackedByteArray] = []
## Per class (as `_classes`): the walk from the estimate and the guarded exit cells (P1215-2).
var _far: Array[PackedInt32Array] = []
var _exits: Array[PackedInt32Array] = []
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
			costs, move_class, cols, lines, _away if producers else _home
		)
		for index: int in _cells.size():
			costs[base + _cells[index]] = _saved[index]
		if _reach(ground, _home if producers else _away) < 0:
			cut = true
			break
		if producers and _loses_exit(ground, _exits[at]):
			cut = true
			break
	if cut:
		skips += 1
	return cut


## True when `head` (a building that makes ground units) on the footprint origin `tile` would have
## its exit cell (`AiSiteMath.exit_cell`) with no walk to the enemy base estimate for any fielded
## class whose base walk reached: a producer placed into a pocket (P1215-2). An exit that is closed
## for a class (rock, a building) passes when a ring tile walks, as `ProductionSpawn` then takes
## one. It reads the base's walk from the estimate, so it floods nothing; a footprint that closes
## its own exit's last way is `cuts`'s when it touches a corridor. A refusal counts in `skips`, as
## in `cuts`. False while `producers` is off, for a head that makes no ground unit, and once `skips`
## reaches `limit`.
func seals(
	view: PlayerView,
	head: int,
	tile: Vector2i,
	anchor: Vector2i,
	hq_size: Vector2i,
	fielded: PackedInt32Array,
	count: int,
	limit: int
) -> bool:
	if not on or not producers or skips >= limit:
		return false
	var tab: int = view.type_produces[head] if head < view.type_produces.size() else -1
	if tab != PlayerView.Tab.INFANTRY and tab != PlayerView.Tab.VEHICLES:
		return false  # No ground unit: nothing leaves by an exit.
	var exit: int = AiSiteMath.exit_cell(view, head, tile)
	_make(view, anchor, hq_size, fielded, count)
	if _classes.is_empty():
		return false
	if exit >= 0:
		var cells: int = view.map_cols * view.map_rows
		var ring: PackedInt32Array = PackedInt32Array()
		for at: int in _classes.size():
			if _far[at][exit] >= 0:
				return false
			if _costs[at][_classes[at] * cells + exit] != 0:
				continue  # An open exit with no walk: the squads are born in the pocket.
			if ring.is_empty():
				var size: Vector2i = Vector2i(view.type_foot_w[head], view.type_foot_h[head])
				ring = ring_cells(tile, size, view.map_cols, view.map_rows)
			if _reach(_far[at], ring) >= 0:
				return false  # A closed exit: a unit takes another ring tile, which walks.
	skips += 1
	return true


## True when an exit of `exits` that the base walk reached has no walk on `ground`.
static func _loses_exit(ground: PackedInt32Array, exits: PackedInt32Array) -> bool:
	for cell: int in exits:
		if ground[cell] < 0:
			return true
	return false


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
	var key: Vector4i = Vector4i(count, _others_of(view), anchor.x, anchor.y)
	if key == _for:
		return
	_for = key
	bases_made += 1
	var cols: int = view.map_cols
	var lines: int = view.map_rows
	_classes = PackedInt32Array()
	_costs = []
	_far = []
	_exits = []
	var exit_cells: PackedInt32Array = _exit_cells(view) if producers else PackedInt32Array()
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
		var guarded: PackedInt32Array = PackedInt32Array()
		for exit: int in exit_cells:
			if far[exit] < 0 or guarded.has(exit):
				continue  # Already no walk (or a second producer on it): nothing to keep.
			guarded.append(exit)
			var single: PackedInt32Array = PackedInt32Array([exit])
			var out: PackedInt32Array = KnownGround.walk_from_cells(
				costs, move_class, cols, lines, single
			)
			for cell: int in out.size():
				if out[cell] >= 0 and far[cell] >= 0 and out[cell] + far[cell] == far[exit]:
					_corridor[cell] = 1
		_classes.append(move_class)
		_costs.append(costs)
		_far.append(far)
		_exits.append(guarded)


## The exit cells of the player's own buildings that make ground units (`AiSiteMath.exit_cell` of
## each own building row's footprint origin), sites included, in row order.
@warning_ignore("integer_division")
func _exit_cells(view: PlayerView) -> PackedInt32Array:
	var cells: PackedInt32Array = PackedInt32Array()
	var columns: Array[PackedInt32Array] = view.columns()
	var types: PackedInt32Array = columns[PlayerView.Column.TYPE]
	var xs: PackedInt32Array = columns[PlayerView.Column.X]
	var ys: PackedInt32Array = columns[PlayerView.Column.Y]
	for row: int in view.own_rows:
		var type: int = types[row]
		if type < 0 or type >= view.type_foot_w.size() or view.type_foot_w[type] <= 0:
			continue
		var origin: Vector2i = Vector2i(
			(xs[row] - view.type_foot_w[type] * PlayerView.TILE_CENTRE) / PlayerView.MILLI_PER_TILE,
			(ys[row] - view.type_foot_h[type] * PlayerView.TILE_CENTRE) / PlayerView.MILLI_PER_TILE
		)
		var cell: int = AiSiteMath.exit_cell(view, type, origin)
		if cell >= 0:
			cells.append(cell)
	return cells


## The buildings of other owners the player knows: seen rows with a footprint and last-seen
## records of other owners (a building both seen and last seen counts twice; it is a key, not a
## census). Counted once per view: a view lives one think.
func _others_of(view: PlayerView) -> int:
	var id: int = view.get_instance_id()
	if id == _others_view:
		return _others
	_others_view = id
	_others = 0
	var foot_w: PackedInt32Array = view.type_foot_w
	var type_col: PackedInt32Array = view.columns()[PlayerView.Column.TYPE]
	for row: int in view.seen_rows:
		var type: int = type_col[row]
		if type >= 0 and type < foot_w.size() and foot_w[type] > 0:
			_others += 1
	for record: int in view.ghost_count:
		var type: int = view.ghost_type[record]
		if view.ghost_owner[record] != view.player and type >= 0 and type < foot_w.size():
			_others += 1 if foot_w[type] > 0 else 0
	return _others
