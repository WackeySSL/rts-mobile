class_name AiExitGuard
extends RefCounted
## The exit guard (plan row 150, `AiDifficultyDef.exit_guard`): `AiEconomy` places no building other
## than a refinery (with the pocket guard below on, a refinery too) where it would cut the walk from
## the own Headquarters' ring to the enemy base for a ground move class the player fields: from
## some walk to none (a full cut). The probe of row 149 (a skirmish map, seed 2) had a power plant
## fill the only two-tile exit of a rock-walled pocket, so no unit of either side ever reached the
## other base again. A longer walk is not a cut: it passes.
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
## the guard also keeps the spawn cell of every own building that makes ground units walkable to
## the enemy base estimate (`AiSiteMath.spawn_cell`: barracks, factories; the exit tile, or the ring
## tile `ProductionSpawn` takes when the exit is closed), for each class whose base walk reached it,
## and refuses a new producer whose spawn cell would have no walk there, its own footprint included.
## A smoke probe found barracks squads born into a pocket of 4 to 24 tiles that the base's own
## footprints had closed against the map's corner: they never left, every wave order gave each a
## field of its own and the flow cache filled. The walk is symmetric, so with `producers` on a
## check floods once from the estimate and reads the ring and every spawn cell off that one walk.
## The spawn cells' corridors (every cell on a shortest walk from one of them to the estimate) are
## made with the base in one walk per class (`_mark_exits`), so a footprint off every corridor still
## needs no flood. The key also holds the producers' layout, so a swap of buildings that keeps the
## count makes the base again.

## The pocket guard (plan row 210, `AiDifficultyDef.exit_guard_pockets`): with `pockets` above 0,
## no building, a refinery included, may close in a region of at most `pockets` tiles that holds
## the player's own ground units, its producers' spawn cells or the Headquarters' ring, each of
## them guarded while it walks to the enemy base estimate (with no walk there for any class, the
## guard has nothing to keep). A smoke probe after P1215-2 found units idle by the base walled in at
## the map's edge by a radar or a refinery. The local test comes first: a footprint whose open ring
## tiles are one run round it (`_one_arc`) splits nothing; else each run is filled from, four-way
## and stopped past `pockets` tiles, so the cost is bounded and no map walk is taken. The corridor
## check above runs as well, with the producers' spawn cells guarded.

## True when the guard is on (`exit_guard` above 0).
var on: bool = false
## True when it also guards the producers' exits (`exit_guard_producers` above 0).
var producers: bool = false
## The pocket guard (`exit_guard_pockets`, row 210): the largest region in tiles it counts as a
## pocket; 0 = off.
var pockets: int = 0
## Tiles the current head was refused for; once a whole dense set's worth, the head is placed where
## it can be, so a base never stops building. `AiEconomy` sets it to 0 per head.
var skips: int = 0
## Probes for the tests: bases made (rings, floods and corridors), and floods run by checks.
var bases_made: int = 0
var floods: int = 0
## Probe for the tests: region fills run by the pocket test.
var fills: int = 0

var _for: Vector4i = Vector4i(-1, -1, -1, -1)
var _layout: int = 0
## The own producers (type, origin x, origin y) and their layout key, taken once per view, and the
## own ground units (move class, cell).
var _sites: Array[Vector3i] = []
## The own ground units by cell: a bit per move class (`1 << class`).
var _unit_at: Dictionary[int, int] = {}
## The pocket test's fill marks, a cell each, and the current mark.
var _seen: PackedInt32Array = PackedInt32Array()
var _stamp: int = 0
var _sites_view: int = 0
## The other owners' known building count, counted once per view (`_others_of`).
var _others: int = 0
var _others_view: int = 0
var _home: PackedInt32Array = PackedInt32Array()
var _away: PackedInt32Array = PackedInt32Array()
## The fielded classes whose base walk reached, their known costs (one array each) and the corridor
## of all of them, one byte a cell.
var _classes: PackedInt32Array = PackedInt32Array()
var _costs: Array[PackedByteArray] = []
## Per class (as `_classes`): the walk from the estimate and the guarded spawn cells (P1215-2).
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
	var touches: bool = _take_cells(view, head, tile)
	if pockets > 0 and (_covers_guarded(view) or _encloses(view, head, tile)):
		skips += 1
		return true
	if not touches:
		return false
	var cols: int = view.map_cols
	var lines: int = view.map_rows
	var cut: bool = false
	for at: int in _classes.size():
		var move_class: int = _classes[at]
		var costs: PackedByteArray = _costs[at]
		_close(costs, move_class, cols * lines)
		floods += 1
		var ground: PackedInt32Array = KnownGround.walk_from_cells(
			costs, move_class, cols, lines, _away if _guards_exits() else _home
		)
		_reopen(costs, move_class, cols * lines)
		if _reach(ground, _home if _guards_exits() else _away) < 0:
			cut = true
			break
		if _guards_exits() and _loses_exit(ground, _exits[at]):
			cut = true
			break
	if cut:
		skips += 1
	return cut


## True when the footprint (`_cells`) covers, for a class, a guarded spawn cell or every open cell
## of the Headquarters' ring that walked to the estimate: closed outright, with no walk to take
## (row 210; the one-run shortcut of `_encloses` would pass it).
func _covers_guarded(view: PlayerView) -> bool:
	var cells: int = view.map_cols * view.map_rows
	for at: int in _classes.size():
		var base: int = _classes[at] * cells
		var open: int = 0
		var covered: int = 0
		for cell: int in _home:
			if _costs[at][base + cell] != 0 and _far[at][cell] >= 0:
				open += 1
				covered += int(_cells.has(cell))
		if open > 0 and covered == open:
			return true
		for cell: int in _cells:
			if _exits[at].has(cell):
				return true
	return false


## True when the producers' spawn cells are guarded (`producers` on, or `pockets` above 0).
func _guards_exits() -> bool:
	return producers or pockets > 0


## The pocket test of `cuts` (row 210): true when `head` at `tile` (its cells in `_cells`) closes,
## for a class, a region of at most `pockets` tiles that holds the Headquarters' ring, a guarded
## spawn cell or an own ground unit of that class that walked to the estimate. A footprint whose
## open ring tiles are one run closes nothing; else each run is filled from (`_fill`, four-way,
## stopped past `pockets` tiles: a larger region counts as open ground).
func _encloses(view: PlayerView, head: int, tile: Vector2i) -> bool:
	var cols: int = view.map_cols
	var lines: int = view.map_rows
	var size: Vector2i = Vector2i(view.type_foot_w[head], view.type_foot_h[head])
	_sites_of(view)
	if _seen.size() != cols * lines:
		_seen.resize(cols * lines)
		_seen.fill(0)
	for at: int in _classes.size():
		var move_class: int = _classes[at]
		var costs: PackedByteArray = _costs[at]
		if _one_arc(costs, move_class, tile, size, cols, lines):
			continue  # One run of open ring tiles: closing the footprint splits nothing.
		_close(costs, move_class, cols * lines)
		_stamp += 1
		var closed: bool = false
		for step: int in ProductionSpawn.ring_length(size):
			var start: int = _cell_of(ProductionSpawn.ring_tile(tile, size, step), cols, lines)
			if not ProductionSpawn.open_at(costs, move_class, cols, lines, start):
				continue
			if _seen[start] == _stamp:
				continue  # Already filled from another run: the same region.
			fills += 1
			closed = _holds_guarded(_fill(costs, move_class, cols, lines, start), at, move_class)
			if closed:
				break
		_reopen(costs, move_class, cols * lines)
		if closed:
			return true
	return false


## The region of open cells four-way joined to `start` in `costs` for `move_class`, marked in
## `_seen` with `_stamp`; empty when it grows past `pockets` tiles (open ground, not a pocket).
func _fill(
	costs: PackedByteArray, move_class: int, cols: int, lines: int, start: int
) -> PackedInt32Array:
	var region: PackedInt32Array = PackedInt32Array([start])
	_seen[start] = _stamp
	var head: int = 0
	while head < region.size():
		if region.size() > pockets:
			return PackedInt32Array()
		var cell: int = region[head]
		head += 1
		var x: int = cell % cols
		for side: int in 4:  # West, east, north, south.
			var next: int = cell + (side * 2 - 1 if side < 2 else (side * 2 - 5) * cols)
			if next < 0 or next >= cols * lines or absi(next % cols - x) > 1:
				continue
			if _seen[next] != _stamp and costs[move_class * cols * lines + next] != 0:
				_seen[next] = _stamp
				region.append(next)
	return region


## True when the closed `region` (a fill of class index `at`), unless it is the estimate's own,
## holds the Headquarters' ring, a guarded spawn cell or an own unit of `move_class`, any of them
## walking to the estimate before the closing (`_far`).
func _holds_guarded(region: PackedInt32Array, at: int, move_class: int) -> bool:
	var held: bool = false
	for cell: int in region:
		if _away.has(cell):
			return false  # The estimate itself: not a pocket.
		if _far[at][cell] < 0:
			continue
		var unit: bool = (int(_unit_at.get(cell, 0)) >> move_class) & 1 == 1
		held = held or unit or _home.has(cell) or _exits[at].has(cell)
	return held


## True when `head` (a building that makes ground units) on the footprint origin `tile` would have
## its spawn cell (`AiSiteMath.spawn_cell`, with its own footprint closed) with no walk to the enemy
## base estimate for some class it makes (`AiSiteMath.fields`) whose base walk reached: a producer
## placed into a pocket, or one that closes its own way out (P1215-2). The footprint cannot split
## the ground when its open ring tiles are one run round it (`_one_arc`), so the base's walk from
## the estimate answers with no flood; else the walk is taken from the spawn cell with the
## footprint closed. A refusal counts in `skips`, as in `cuts`. False while no spawn cell is
## guarded (`_guards_exits`: `producers` on or `pockets` above 0), for a head that makes no ground
## unit, and once `skips` reaches `limit`.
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
	if not on or not _guards_exits() or skips >= limit or not AiSiteMath.makes_ground(view, head):
		return false
	_make(view, anchor, hq_size, fielded, count)
	if _classes.is_empty():
		return false
	var cols: int = view.map_cols
	var lines: int = view.map_rows
	var size: Vector2i = Vector2i(view.type_foot_w[head], view.type_foot_h[head])
	_take_cells(view, head, tile)
	var sealed: bool = false
	for at: int in _classes.size():
		var move_class: int = _classes[at]
		if not AiSiteMath.fields(view, head, move_class):
			continue  # The producer makes no unit of this class.
		var costs: PackedByteArray = _costs[at]
		_close(costs, move_class, cols * lines)
		var spawn: int = AiSiteMath.spawn_cell(view, head, tile, costs, move_class)
		var walks: bool = spawn >= 0 and _far[at][spawn] >= 0
		if walks and not _one_arc(costs, move_class, tile, size, cols, lines):
			floods += 1
			var ground: PackedInt32Array = KnownGround.walk_from(
				costs, move_class, cols, lines, spawn
			)
			walks = _reach(ground, _away) >= 0
		_reopen(costs, move_class, cols * lines)
		if not walks:
			sealed = true
			break
	if not sealed:
		return false
	skips += 1
	return true


## `_cells`, the footprint cells of `head` at `tile` on the map; true when one is on the corridor.
func _take_cells(view: PlayerView, head: int, tile: Vector2i) -> bool:
	var cols: int = view.map_cols
	var touches: bool = false
	_cells.clear()
	for dy: int in view.type_foot_h[head]:
		for dx: int in view.type_foot_w[head]:
			var x: int = tile.x + dx
			var y: int = tile.y + dy
			if x < 0 or y < 0 or x >= cols or y >= view.map_rows:
				continue
			_cells.append(y * cols + x)
			touches = touches or _corridor[y * cols + x] != 0
	return touches


## Closes `_cells` in `costs`' plane of `move_class` (`cells` a plane), keeping the old costs.
func _close(costs: PackedByteArray, move_class: int, cells: int) -> void:
	_saved.clear()
	for cell: int in _cells:
		_saved.append(costs[move_class * cells + cell])
		costs[move_class * cells + cell] = 0


## Gives `_cells` back the costs `_close` kept.
func _reopen(costs: PackedByteArray, move_class: int, cells: int) -> void:
	for index: int in _cells.size():
		costs[move_class * cells + _cells[index]] = _saved[index]


## True when the open ring tiles round the footprint at `origin` of `size` (`ProductionSpawn`'s
## ring, open for `move_class` in `costs`) are at most one run: each ring tile is a side step from
## the next, so a walk through the footprint can go round it instead and closing it splits nothing.
static func _one_arc(
	costs: PackedByteArray, move_class: int, origin: Vector2i, size: Vector2i, cols: int, lines: int
) -> bool:
	var length: int = ProductionSpawn.ring_length(size)
	var runs: int = 0
	var last: Vector2i = ProductionSpawn.ring_tile(origin, size, length - 1)
	var was: bool = ProductionSpawn.open_at(
		costs, move_class, cols, lines, _cell_of(last, cols, lines)
	)
	for at: int in length:
		var tile: Vector2i = ProductionSpawn.ring_tile(origin, size, at)
		var open: bool = ProductionSpawn.open_at(
			costs, move_class, cols, lines, _cell_of(tile, cols, lines)
		)
		runs += int(open and not was)
		was = open
	return runs <= 1


## The cell of `tile`, -1 off the `cols` x `lines` map.
static func _cell_of(tile: Vector2i, cols: int, lines: int) -> int:
	if tile.x < 0 or tile.y < 0 or tile.x >= cols or tile.y >= lines:
		return -1
	return tile.y * cols + tile.x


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
	var layout: int = _sites_of(view) if _guards_exits() else 0
	if key == _for and layout == _layout:
		return
	_for = key
	_layout = layout
	bases_made += 1
	var cols: int = view.map_cols
	var lines: int = view.map_rows
	_classes = PackedInt32Array()
	_costs = []
	_far = []
	_exits = []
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
		if _guards_exits() and _reach(far, _home) < 0:
			continue  # No open ring cell walks: as `cuts` reads it, nothing to keep.
		for cell: int in near.size():
			if near[cell] >= 0 and far[cell] >= 0 and near[cell] + far[cell] == base:
				_corridor[cell] = 1
		var guarded: PackedInt32Array = PackedInt32Array()
		for site: Vector3i in _sites if _guards_exits() else []:
			if not AiSiteMath.fields(view, site.x, move_class):
				continue
			var spawn: int = AiSiteMath.spawn_cell(
				view, site.x, Vector2i(site.y, site.z), costs, move_class
			)
			if spawn >= 0 and far[spawn] >= 0 and not guarded.has(spawn):
				guarded.append(spawn)  # Already no walk (or a second producer on it): not kept.
		_mark_exits(costs, move_class, cols, lines, far, guarded)
		_classes.append(move_class)
		_costs.append(costs)
		_far.append(far)
		_exits.append(guarded)


## Marks the corridors of the spawn cells `guarded` (every cell on a shortest walk from one of them
## to the estimate, `far` the walk from it) in one walk: each starts `top - far[it]` ahead, so a
## cell's least `start + walk` plus its `far` is `top` exactly when it lies on some spawn cell's
## corridor (a walk from a spawn cell plus `far` is never below that cell's `far`).
func _mark_exits(
	costs: PackedByteArray,
	move_class: int,
	cols: int,
	lines: int,
	far: PackedInt32Array,
	guarded: PackedInt32Array
) -> void:
	if guarded.is_empty():
		return
	var top: int = 0
	for cell: int in guarded:
		top = maxi(top, far[cell])
	var ahead: PackedInt32Array = PackedInt32Array()
	for cell: int in guarded:
		ahead.append(top - far[cell])
	var out: PackedInt32Array = KnownGround.walk_from_cells(
		costs, move_class, cols, lines, guarded, ahead
	)
	for cell: int in out.size():
		if out[cell] >= 0 and far[cell] >= 0 and out[cell] + far[cell] == top:
			_corridor[cell] = 1


## `_sites`: the player's own buildings that make ground units (type, footprint origin), sites
## included, in row order, and `_unit_at`, its own moving units by cell (an aircraft's class has
## no walk, so no class of `_classes` matches it), taken once per view; returns the
## producers' layout key (a running sum of them).
@warning_ignore("integer_division")
func _sites_of(view: PlayerView) -> int:
	var id: int = view.get_instance_id()
	if id != _sites_view:
		_sites_view = id
		_sites = []
		var columns: Array[PackedInt32Array] = view.columns()
		var types: PackedInt32Array = columns[PlayerView.Column.TYPE]
		var xs: PackedInt32Array = columns[PlayerView.Column.X]
		var ys: PackedInt32Array = columns[PlayerView.Column.Y]
		_unit_at = {}
		for row: int in view.own_rows:
			var type: int = types[row]
			if type < 0 or type >= view.type_foot_w.size():
				continue
			if view.type_foot_w[type] <= 0 and view.type_speed[type] > 0:
				# The cell under the unit's position: one mid-step onto a closed cell is not kept.
				var cell: Vector2i = Vector2i(xs[row], ys[row]) / PlayerView.MILLI_PER_TILE
				var move_class: int = view.type_move_class[type]
				if xs[row] < 0 or ys[row] < 0 or move_class < 0:
					continue  # Off the map's top or left edge (no rounding onto it), or no class.
				if cell.x < view.map_cols and cell.y < view.map_rows:
					var at: int = cell.y * view.map_cols + cell.x
					_unit_at[at] = int(_unit_at.get(at, 0)) | (1 << move_class)
				continue
			if not AiSiteMath.makes_ground(view, type) or view.type_foot_w[type] <= 0:
				continue
			_sites.append(
				Vector3i(
					type,
					(
						(xs[row] - view.type_foot_w[type] * PlayerView.TILE_CENTRE)
						/ PlayerView.MILLI_PER_TILE
					),
					(
						(ys[row] - view.type_foot_h[type] * PlayerView.TILE_CENTRE)
						/ PlayerView.MILLI_PER_TILE
					)
				)
			)
	var key: int = _sites.size()
	for site: Vector3i in _sites:
		key = key * 31 + (site.x * 4096 + site.z) * 4096 + site.y
	return key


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
