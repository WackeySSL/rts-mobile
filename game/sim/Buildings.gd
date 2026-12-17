class_name Buildings
extends RefCounted
## Buildings as rows (ADR 0017 section 1), kept out of World.gd so that file stays under gdlint's
## 1,000 lines: static helpers over the World passed in. World.add_building() and
## World.footprint_origin() wrap add() and footprint_origin(), World.remove_dead() calls
## unblock_dead(), Power.run calls rebuild_lists(). A building is a row of a type with a footprint
## (`type_foot_w` and `type_foot_h` above 0) whose position is the footprint centre, `origin * 1000
## + foot * 500` on each axis, so the origin is derived and no column stores it. Event cadence
## throughout, but rebuild_lists(): one scan on a tick where `rows_version` moved.

## The side of a building a dock or an exit uses, as quarter turns clockwise from SOUTH, the side
## its data offsets are authored for (ADR 0033 section 1).
enum Facing { SOUTH = 0, WEST = 1, NORTH = 2, EAST = 3 }


## The facing of a building whose centre is (`x`, `y`) milli-tiles on a map of `map_cols` x
## `map_rows` tiles: the side whose outward direction is nearest to the way to the map's centre. A
## pure function of position, the same for every player and seat (no state, no player index). With
## `dx` and `dy` twice that vector (a half tile stays an integer): both 0 is SOUTH; the larger
## absolute value picks its axis (`dy` above 0 SOUTH, below NORTH; `dx` above 0 EAST, below WEST);
## a diagonal tie picks the side one quarter turn clockwise from the diagonal, (+, +) SOUTH,
## (-, +) WEST, (-, -) NORTH, (+, -) EAST (y grows downwards). A quarter turn of a square map or a
## half turn of any map turns the facing by the same number of quarter turns, ties included.
## `symmetry` is the map's own (`World.map_symmetry`). The transpose swaps SOUTH with EAST and NORTH
## with WEST, so on a transpose map the tie of the second seat, (-, +) on the anti-diagonal where
## the starts lie, is SOUTH (the transpose of (+, -)'s EAST), not the half turn's WEST: the two
## seats' buildings then face as mirror images (ADR 0055 section 8, P684). No other input differs.
static func facing(
	map_cols: int, map_rows: int, x: int, y: int, symmetry: int = MapRelief.SYM_HALF_TURN
) -> int:
	var dx: int = map_cols * World.MILLI_PER_TILE - 2 * x
	var dy: int = map_rows * World.MILLI_PER_TILE - 2 * y
	if absi(dy) > absi(dx):
		return Facing.SOUTH if dy > 0 else Facing.NORTH
	if absi(dx) > absi(dy):
		return Facing.EAST if dx > 0 else Facing.WEST
	if dx == 0:
		return Facing.SOUTH  # Both 0: the exact centre.
	if dx > 0:
		return Facing.SOUTH if dy > 0 else Facing.EAST
	if dy > 0:
		return Facing.SOUTH if symmetry == MapRelief.SYM_TRANSPOSE else Facing.WEST
	return Facing.NORTH


## `offset`, a tile offset from the origin of an `n` x `n` footprint authored for the SOUTH side,
## turned to `facing`: one clockwise quarter turn about the footprint is `(x, y) -> (n - 1 - y, x)`,
## applied `facing` times. A tile of the footprint's ring stays on the ring.
static func turned(offset: Vector2i, n: int, facing: int) -> Vector2i:
	var at: Vector2i = offset
	for _turn: int in facing % 4:
		at = Vector2i(n - 1 - at.y, at.x)
	return at


## The side an exit uses for a building facing `facing` (row 240, the ADR 0033 and ADR 0060
## amendment): the facing itself, except when `front` (`World.type_exit_front`) is above 0, where a
## NORTH facing uses EAST and a WEST facing uses SOUTH, the wall a quarter turn from the hidden one.
## A transpose (SOUTH with EAST, NORTH with WEST) maps NORTH to EAST as it maps WEST to SOUTH, so
## the mirror of a transpose map stays exact.
static func exit_facing(facing: int, front: int) -> int:
	if front <= 0:
		return facing
	if facing == Facing.NORTH:
		return Facing.EAST
	if facing == Facing.WEST:
		return Facing.SOUTH
	return facing


## The side building row `row`'s exit uses (`exit_facing` of its facing and type).
static func exit_side(world: World, row: int) -> int:
	return exit_facing(facing_of(world, row), world.type_exit_front[world.type_index[row]])


## `offset` (row `row`'s exit, authored for the south side) turned to `exit_side`.
static func exit_at(world: World, row: int, offset: Vector2i) -> Vector2i:
	return turned(offset, world.type_foot_w[world.type_index[row]], exit_side(world, row))


## `offset` (a dock or an exit of row `row`'s type, authored for the south side) turned to the
## facing of the building's position on this map. Footprints with a dock or an exit are square.
static func turned_at(world: World, row: int, offset: Vector2i) -> Vector2i:
	return turned(offset, world.type_foot_w[world.type_index[row]], facing_of(world, row))


## The facing of building row `row` on this map (`facing` over its position and the map's symmetry).
static func facing_of(world: World, row: int) -> int:
	return facing(
		world.map_cols, world.map_rows, world.pos_x[row], world.pos_y[row], world.map_symmetry
	)


## Whether a walk around building row `row`'s footprint goes counter-clockwise: only on a transpose
## map, and only for a building facing EAST or NORTH. A transpose reverses the sense of a ring, and
## it swaps SOUTH with EAST and WEST with NORTH, so the two seats' walks (an exit blocked by a
## cliff, say) then take mirror-image tiles: the clockwise walk of a SOUTH or WEST building and the
## counter-clockwise walk of its EAST or NORTH partner (ADR 0055 section 8, T108). A half turn
## keeps the sense of a ring, so a half turn map walks clockwise as ever.
static func walks_back(world: World, row: int) -> bool:
	if world.map_symmetry != MapRelief.SYM_TRANSPOSE:
		return false
	var side: int = facing(
		world.map_cols, world.map_rows, world.pos_x[row], world.pos_y[row], world.map_symmetry
	)
	return side == Facing.EAST or side == Facing.NORTH


## Appends a building of `type` for `owner` with its top-left tile at (col, line) and returns its
## id, or 0 when it is refused: a type with no footprint or one that is not wholly on the map (both
## counted in `spawn_refused`), or add_unit's own refusals. The row comes through add_unit (the
## SPAWNED event, `rows_version`, the row cap). Then every footprint tile costs 0 for every class,
## `map_version` goes up once, the flow cache is invalidated, and an owner whose building produces
## a tab has had a producer for good (`had_producer`, ADR 0018 section 7), a strike building starts
## its charge (`Strike.start_charge`; not with `complete` false, a site that `Production` finishes
## later, ADR 0026 section 1), and every ATTACK row whose goal tile is now inside the footprint
## re-picks its approach point. A world with a size but
## no grid yet gets the open grass prepare() would make. The ground is not checked: Placement
## judges that for a PLACE, and data keeps a scenario's buildings apart.
static func add(
	world: World, owner: int, type: int, col: int, line: int, complete: bool = true
) -> int:
	var width: int = _entry(world.type_foot_w, type, 0)
	var height: int = _entry(world.type_foot_h, type, 0)
	if world.map_cols == 0 and world.map_w > 0 and world.map_h > 0:
		WorldLoad.derive_open_grass(world)
	if (
		width <= 0
		or height <= 0
		or col < 0
		or line < 0
		or col + width > world.map_cols
		or line + height > world.map_rows
	):
		world.spawn_refused += 1
		return 0
	var id: int = world.add_unit(
		owner,
		type,
		col * World.MILLI_PER_TILE + width * World.TILE_CENTRE,
		line * World.MILLI_PER_TILE + height * World.TILE_CENTRE
	)
	if id == 0:
		return 0
	if complete:
		Strike.start_charge(world, world.unit_id.size() - 1)  # A strike building charges from now.
	if owner >= 1 and _entry(world.type_produces, type, -1) >= 0:
		if world.had_producer.size() <= owner:
			world.had_producer.resize(owner + 1)  # Before prepare() sizes it; the 1 survives.
		world.had_producer[owner] = 1
	block(world, col, line, width, height)
	return id


## Blocks the width x height tiles from (col, line) as a building's footprint: cost 0 for every
## ground class, the mines on it cleared, `map_version` up once with the flow cache invalidated,
## and every ATTACK row whose goal tile is now inside re-picks its approach point. `add()` ends with
## it, and a vehicle in set-up reserves its footprint with it (`Deploy.run`, ADR 0063 section 3).
## Event cadence: it runs once per building or arrival, never per tick.
static func block(world: World, col: int, line: int, width: int, height: int) -> void:
	_write_cost(world, col, line, width, height, false)
	Mines.clear_footprint(world, col, line, width, height)  # A placed building removes mines.
	world.map_version += 1
	world.flow.invalidate(world.map_version)
	_repick(world, col, line, width, height)


## The top-left tile of row `row`'s footprint; for a row with no footprint, the tile that holds it.
static func footprint_origin(world: World, row: int) -> Vector2i:
	var type: int = world.type_index[row]
	return _origin(
		world.pos_x[row],
		world.pos_y[row],
		_entry(world.type_foot_w, type, 0),
		_entry(world.type_foot_h, type, 0)
	)


## Gives the footprint tiles of every dead building (hp of 0 or less) the cost `set_terrain` would
## write for their terrain, and bumps `map_version` once, with the flow cache, when there was one.
## World.remove_dead() calls it before the rows leave, because the origin comes from the position.
## A dead vehicle in set-up (`Deploy.setting_up`) that did not deploy (no `Deploy.DEPLOYED` mark)
## gives back its reserved footprint the same way, from `deploy_cell` (ADR 0063 section 3).
@warning_ignore("integer_division")
static func unblock_dead(world: World) -> void:
	var alive: PackedInt32Array = world.hp
	var types: PackedInt32Array = world.type_index
	var widths: PackedInt32Array = world.type_foot_w
	var heights: PackedInt32Array = world.type_foot_h
	var pos_x: PackedInt32Array = world.pos_x
	var pos_y: PackedInt32Array = world.pos_y
	var died: bool = false
	for row: int in alive.size():
		if alive[row] > 0 or types[row] >= widths.size() or widths[types[row]] <= 0:
			continue
		var width: int = widths[types[row]]
		var height: int = _entry(heights, types[row], 0)
		var origin: Vector2i = _origin(pos_x[row], pos_y[row], width, height)
		_write_cost(world, origin.x, origin.y, width, height, true)
		died = true
	var modes: PackedInt32Array = world.carry_mode
	var due: PackedInt32Array = world.ready_tick
	var marks: PackedInt32Array = world.build_left
	var cells: PackedInt32Array = world.deploy_cell
	var cols: int = world.map_cols
	for row: int in alive.size():
		if (
			alive[row] > 0
			or modes[row] != Deploy.DEPLOYING
			or due[row] <= 0
			or marks[row] == Deploy.DEPLOYED
			or cols <= 0
		):
			continue
		var hq: int = _entry(world.type_deploys_to, types[row], -1)
		var cell: int = cells[row] - 1
		_write_cost(
			world, cell % cols, cell / cols, _entry(widths, hq, 0), _entry(heights, hq, 0), true
		)
		died = true
	if died:
		world.map_version += 1
		world.flow.invalidate(world.map_version)


## The point an ATTACK on building row `target_row` aims `row` at (ADR 0017 section 1): the
## centre of the ring tile (8-adjacent to the footprint, outside it, inside the map) that is
## passable for the row's class and nearest to the row's position by squared distance, then by
## the lower tile index. (-1, -1) when no ring tile is passable. The one-row form of what aim() and
## _repick() do for many rows: they read the World once and call _ring_point per row.
static func approach_point(world: World, row: int, target_row: int) -> Vector2i:
	var target_type: int = world.type_index[target_row]
	var cols: int = world.map_cols
	var lines: int = world.map_rows
	return _ring_point(
		world.move_cost,
		world.type_move_class[world.type_index[row]] * cols * lines,
		cols,
		lines,
		footprint_origin(world, target_row),
		Vector2i(
			_entry(world.type_foot_w, target_type, 0), _entry(world.type_foot_h, target_type, 0)
		),
		world.pos_x[row],
		world.pos_y[row]
	)


## What an ATTACK on `target_row` does to the goals of `rows`, and which of them it keeps. A mobile
## target (speed above 0) leaves them alone: TARGETING writes the goal from its position every tick.
## A target that stands still gets no such write (TARGETING skips it, in both twins), so the command
## writes it once: a building's approach point, a row without one left out; any other speed-0 target
## is aimed at where it stands, as the lock did before buildings. Runs in COMMANDS on the worker, so
## every array is read once before the loops.
static func aim(world: World, rows: PackedInt32Array, target_row: int) -> PackedInt32Array:
	var types: PackedInt32Array = world.type_index
	var target_type: int = types[target_row]
	if world.type_speed[target_type] > 0:
		return rows
	var pos_x: PackedInt32Array = world.pos_x
	var pos_y: PackedInt32Array = world.pos_y
	var goal_x: PackedInt32Array = world.goal_x
	var goal_y: PackedInt32Array = world.goal_y
	var width: int = _entry(world.type_foot_w, target_type, 0)
	var kept: PackedInt32Array = PackedInt32Array()
	if width <= 0:
		var stand_x: int = pos_x[target_row]
		var stand_y: int = pos_y[target_row]
		for row: int in rows:
			goal_x[row] = stand_x
			goal_y[row] = stand_y
			kept.append(row)
		return kept
	var height: int = _entry(world.type_foot_h, target_type, 0)
	var origin: Vector2i = _origin(pos_x[target_row], pos_y[target_row], width, height)
	var size: Vector2i = Vector2i(width, height)
	var classes: PackedInt32Array = world.type_move_class
	var cost: PackedByteArray = world.move_cost
	var cols: int = world.map_cols
	var lines: int = world.map_rows
	for row: int in rows:
		var point: Vector2i = _ring_point(
			cost,
			classes[types[row]] * cols * lines,
			cols,
			lines,
			origin,
			size,
			pos_x[row],
			pos_y[row]
		)
		if point.x < 0:
			continue
		goal_x[row] = point.x
		goal_y[row] = point.y
		kept.append(row)
	return kept


## Rebuilds `building_rows` (rows of a type with a footprint) and `harvester_rows` (mobile rows of
## a type with a cargo capacity, ADR 0018 section 3) and `air_rows` (rows of an AIR-layer type,
## P241) and `repair_rows` (a repair role and no pads, P276), all ascending, with `repair_rank`
## (each repairer's rank among its owner's repairers, row 144), and `field_rows` (the building rows
## with pads, P893f) with their pad points cached in `pad_at`/`pad_xy` (`Air.pad_point`), when
## `rows_version` has moved since the last rebuild, and says whether it did. They are derived (ADR
## 0016): equal to a scan of the rows whenever the version is current, and in no hash section.
## Power.run calls it first in ECONOMY.
static func rebuild_lists(world: World) -> bool:
	if world._lists_version == world.rows_version:
		return false
	world._lists_version = world.rows_version
	var types: PackedInt32Array = world.type_index
	var widths: PackedInt32Array = world.type_foot_w
	var speeds: PackedInt32Array = world.type_speed
	var cargo: PackedInt32Array = world.type_harvest
	var known: int = mini(widths.size(), mini(speeds.size(), cargo.size()))
	var buildings: PackedInt32Array = world.building_rows
	var harvesters: PackedInt32Array = world.harvester_rows
	var air: PackedInt32Array = world.air_rows
	var repairers: PackedInt32Array = world.repair_rows
	var ranks: PackedInt32Array = world.repair_rank
	var owners: PackedInt32Array = world.owner
	var counted: PackedInt32Array = PackedInt32Array()  # Repairers per owner so far.
	var roles: PackedInt32Array = world.type_repair_classes
	var pads: PackedInt32Array = world.type_pads
	var fields: PackedInt32Array = world.field_rows
	var pad_at: PackedInt32Array = world.pad_at
	var pad_xy: PackedInt32Array = world.pad_xy
	buildings.clear()
	fields.clear()
	pad_xy.clear()
	pad_at.resize(types.size())
	pad_at.fill(-1)
	harvesters.clear()
	air.clear()
	repairers.clear()
	ranks.clear()
	for row: int in types.size():
		var type: int = types[row]
		if type >= known:
			continue
		if widths[type] > 0:
			buildings.append(row)
			if type < pads.size() and pads[type] > 0:
				fields.append(row)
				_cache_pads(world, row, pads[type])
		elif speeds[type] > 0 and cargo[type] > 0:
			harvesters.append(row)
		if Air.is_aircraft(world, type):
			air.append(row)
		if type < roles.size() and type < pads.size() and roles[type] != 0 and pads[type] == 0:
			repairers.append(row)
			var player: int = maxi(owners[row], 0) if row < owners.size() else 0
			if player >= counted.size():
				counted.resize(player + 1)
			ranks.append(counted[player])
			counted[player] += 1
	return true


## Appends airfield row `row`'s `count` pad points (`Air.pad_point`) to `pad_xy` and sets its
## `pad_at`, when the type's pad offsets are all there (a hand-built World may lack them: the row
## then keeps -1 and `Air` computes its points).
static func _cache_pads(world: World, row: int, count: int) -> void:
	var type: int = world.type_index[row]
	if (
		type >= world.type_pad_first.size()
		or world.type_pad_first[type] + count > world.pad_offset_x.size()
		or world.type_pad_first[type] + count > world.pad_offset_y.size()
	):
		return
	world.pad_at[row] = world.pad_xy.size()
	for pad: int in count:
		var point: Vector2i = Air.pad_point(world, row, pad)
		world.pad_xy.append(point.x)
		world.pad_xy.append(point.y)


## The top-left tile of a footprint of width x height tiles whose centre is (x, y) milli-tiles.
@warning_ignore("integer_division")
static func _origin(x: int, y: int, width: int, height: int) -> Vector2i:
	return Vector2i(
		(x - width * World.TILE_CENTRE) / World.MILLI_PER_TILE,
		(y - height * World.TILE_CENTRE) / World.MILLI_PER_TILE
	)


## `table[type]`, or `missing` for a type past the table (a hand-built world before prepare()
## pads it): 0 for a size, -1 for a tab.
static func _entry(table: PackedInt32Array, type: int, missing: int) -> int:
	return table[type] if type >= 0 and type < table.size() else missing


## Writes the cost of the width x height tiles from (col, line): 0 for every ground class, or with
## `restore` what `set_terrain` writes for the tile's terrain (none for a terrain with no cost row).
## The AIR plane is left open (ADR 0036 section 4), so an aircraft never slides off a building.
static func _write_cost(
	world: World, col: int, line: int, width: int, height: int, restore: bool
) -> void:
	var classes: int = World.GROUND_CLASSES
	var cols: int = world.map_cols
	var cells: int = cols * world.map_rows
	var kinds: PackedByteArray = world.terrain
	var costs: PackedByteArray = world.terrain_cost
	var cost: PackedByteArray = world.move_cost
	for y: int in range(line, line + height):
		for x: int in range(col, col + width):
			var cell: int = y * cols + x
			var kind: int = kinds[cell]
			if restore and (kind + 1) * classes > costs.size():
				continue
			for move_class: int in classes:
				cost[move_class * cells + cell] = (
					costs[kind * classes + move_class] if restore else 0
				)


## The ring tile of the passable kind nearest to (x, y) around the footprint of `size` tiles whose
## top-left tile is `origin`, as approach_point() defines it, from values alone: `cost` is the
## World's move_cost, `base` the first entry of the mover's class in it, `cols` and `lines` the map.
## No World read, so a caller's loop over rows aliases its arrays once.
@warning_ignore("integer_division")
static func _ring_point(
	cost: PackedByteArray,
	base: int,
	cols: int,
	lines: int,
	origin: Vector2i,
	size: Vector2i,
	x: int,
	y: int
) -> Vector2i:
	var tile: int = World.MILLI_PER_TILE
	var best: int = -1
	var best_d2: int = 0
	for line: int in range(maxi(origin.y - 1, 0), mini(origin.y + size.y, lines - 1) + 1):
		for col: int in range(maxi(origin.x - 1, 0), mini(origin.x + size.x, cols - 1) + 1):
			var inside: bool = (
				col >= origin.x
				and col < origin.x + size.x
				and line >= origin.y
				and line < origin.y + size.y
			)
			var cell: int = line * cols + col
			if inside or cost[base + cell] == 0:
				continue
			var dx: int = col * tile + World.TILE_CENTRE - x
			var dy: int = line * tile + World.TILE_CENTRE - y
			if best < 0 or dx * dx + dy * dy < best_d2:
				best = cell
				best_d2 = dx * dx + dy * dy
	if best < 0:
		return Vector2i(-1, -1)
	return Vector2i(best % cols * tile + World.TILE_CENTRE, best / cols * tile + World.TILE_CENTRE)


## The re-pick of `add()`: every ATTACK row whose goal tile lies in the new footprint and whose
## target is a building takes a new approach point; a row with no passable ring tile keeps its goal.
## A mobile target needs nothing: TARGETING rewrites the goal from its position every tick. Event
## cadence, but on the worker once PLACE calls add_building, so every array is read once before the
## loop and the target row is found with the same bsearch as World.index_of.
@warning_ignore("integer_division")
static func _repick(world: World, col: int, line: int, width: int, height: int) -> void:
	var orders: PackedInt32Array = world.order
	var order_targets: PackedInt32Array = world.order_target
	var ids: PackedInt32Array = world.unit_id
	var types: PackedInt32Array = world.type_index
	var widths: PackedInt32Array = world.type_foot_w
	var heights: PackedInt32Array = world.type_foot_h
	var classes: PackedInt32Array = world.type_move_class
	var pos_x: PackedInt32Array = world.pos_x
	var pos_y: PackedInt32Array = world.pos_y
	var goal_x: PackedInt32Array = world.goal_x
	var goal_y: PackedInt32Array = world.goal_y
	var cost: PackedByteArray = world.move_cost
	var cols: int = world.map_cols
	var lines: int = world.map_rows
	for row: int in orders.size():
		if orders[row] != World.Order.ATTACK:
			continue
		var x: int = clampi(goal_x[row] / World.MILLI_PER_TILE, 0, cols - 1)
		var y: int = clampi(goal_y[row] / World.MILLI_PER_TILE, 0, lines - 1)
		if x < col or x >= col + width or y < line or y >= line + height:
			continue
		var target_id: int = order_targets[row]
		var at: int = ids.bsearch(target_id)
		if at >= ids.size() or ids[at] != target_id:
			continue
		var target_w: int = _entry(widths, types[at], 0)
		if target_w <= 0:
			continue
		var target_h: int = _entry(heights, types[at], 0)
		var point: Vector2i = _ring_point(
			cost,
			classes[types[row]] * cols * lines,
			cols,
			lines,
			_origin(pos_x[at], pos_y[at], target_w, target_h),
			Vector2i(target_w, target_h),
			pos_x[row],
			pos_y[row]
		)
		if point.x >= 0:
			goal_x[row] = point.x
			goal_y[row] = point.y
