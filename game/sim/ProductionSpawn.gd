class_name ProductionSpawn
extends RefCounted
## A finished unit joins the map (ADR 0018 section 5), split out of Production.gd: the holds, the
## exit walk, the new row and its first order, and the free unit of a placed refinery (ADR 0018
## section 3). Static helpers over the World passed in, at event cadence (one call per finished
## unit, and per tick while a finished unit waits).

## What `_gate` answers: the unit waits, is born in the doorway now, or the exit tile is closed and
## the ring walk of today places it.
const GATE_WAIT: int = 0
const GATE_BIRTH: int = 1
const GATE_CLOSED: int = 2


## Spawns one finished unit of `type` for `player` at the exit of `producer` (a building row) and
## returns true, or returns false and changes nothing but `stats` when it has to wait: `max_rows`
## rows exist, the player has `unit_cap` mobile rows (type speed above 0, harvesters among them, and
## its squads aboard carriers) or no exit tile is free. The holds are tested before the walk, so a
## held unit counts no `EXIT_SCANNED`, and before `add_unit`, so a wait is not a `spawn_refused`.
## The new row gets its
## first order (`_start`).
static func spawn(world: World, player: int, type: int, producer: int) -> bool:
	if Air.is_aircraft(world, type):
		return _spawn_over_pad(world, player, type, producer)
	var kind: int = world.type_index[producer]
	var exit: Vector2i = Vector2i(world.type_exit_x[kind], world.type_exit_y[kind])
	var turned: Vector2i = Buildings.exit_at(world, producer, exit)
	if door_depth(world, producer) > 0 and world.type_speed[type] > 0:
		var step: int = _gate(world, player, type, producer, turned)
		if step == GATE_WAIT:
			return false
		if step == GATE_BIRTH:
			return _birth(world, player, type, producer, turned)
	return _spawn_from(world, player, type, producer, turned)


## The door depth of building row `producer` for its exit's side (ADR 0060 section 2,
## `Buildings.exit_side`, row 240): EAST and WEST use
## `type_door_depth_e` when it is above 0, else `type_door_depth`; NORTH and SOUTH use
## `type_door_depth`.
static func door_depth(world: World, producer: int) -> int:
	var kind: int = world.type_index[producer]
	var side: int = Buildings.exit_side(world, producer)
	if (
		(side == Buildings.Facing.EAST or side == Buildings.Facing.WEST)
		and world.type_door_depth_e[kind] > 0
	):
		return world.type_door_depth_e[kind]
	return world.type_door_depth[kind]


## The gate of a producer with a door (ADR 0060 section 3), one call per PRODUCTION step while a
## done head waits. A closed exit tile (off the map or no cost for the unit's class: a footprint
## over it) has no gate: the producer's timer is cleared and the ring walk takes over. A timer above
## 0 counts down and the unit is born when it reaches 0. At 0 the gate opens, when the holds pass:
## `max_rows` and `unit_cap` as `_spawn_from` has them, and no row driving out stands in the
## producer's footprint (the row scan runs only here, while a head waits). The timer is the hold of
## a following head too: it is above 0 for a whole cycle.
static func _gate(world: World, player: int, type: int, producer: int, turned: Vector2i) -> int:
	var tile: Vector2i = world.footprint_origin(producer) + turned
	if (
		tile.x < 0
		or tile.y < 0
		or tile.x >= world.map_cols
		or tile.y >= world.map_rows
		or not world.is_passable(tile.y * world.map_cols + tile.x, world.type_move_class[type])
	):
		world.exit_left[producer] = 0
		return GATE_CLOSED
	var left: int = world.exit_left[producer]
	if left > 0:
		left -= 1
		world.exit_left[producer] = left
		return GATE_BIRTH if left == 0 else GATE_WAIT
	if (
		world.unit_id.size() >= world.max_rows
		or mobile_rows(world, player) >= world.unit_cap
		or _leaving_inside(world, producer)
	):
		return GATE_WAIT
	world.exit_left[producer] = world.exit_wait_ticks
	return GATE_BIRTH if world.exit_wait_ticks <= 0 else GATE_WAIT


## Whether a row with `exit_left` above 0 stands inside building row `producer`'s footprint.
static func _leaving_inside(world: World, producer: int) -> bool:
	var kind: int = world.type_index[producer]
	var origin: Vector2i = world.footprint_origin(producer)
	var low_x: int = origin.x * World.MILLI_PER_TILE
	var low_y: int = origin.y * World.MILLI_PER_TILE
	var high_x: int = low_x + world.type_foot_w[kind] * World.MILLI_PER_TILE
	var high_y: int = low_y + world.type_foot_h[kind] * World.MILLI_PER_TILE
	var leaving: PackedInt32Array = world.exit_left
	var xs: PackedInt32Array = world.pos_x
	var ys: PackedInt32Array = world.pos_y
	for row: int in leaving.size():
		if leaving[row] > 0 and row != producer:
			if xs[row] >= low_x and xs[row] < high_x and ys[row] >= low_y and ys[row] < high_y:
				return true
	return false


## The birth at the end of the gate (ADR 0060 section 3): the unit appears `n` steps behind the
## exit tile's centre along the facing, `n = ceil(door_depth_milli / speed)`, with `exit_left` `n`
## and `exit_dir` the facing, and its first order as `_start` gives it. A refusal (the row or unit
## cap) leaves the timer at 1: the birth is tried again next tick.
@warning_ignore("integer_division")
static func _birth(world: World, player: int, type: int, producer: int, turned: Vector2i) -> bool:
	var tile: Vector2i = world.footprint_origin(producer) + turned
	var speed: int = world.type_speed[type]
	var steps: int = (door_depth(world, producer) + speed - 1) / speed
	var side: int = Buildings.exit_side(world, producer)
	var back_x: int = 0
	var back_y: int = 0
	if side == Buildings.Facing.SOUTH:
		back_y = -steps * speed
	elif side == Buildings.Facing.NORTH:
		back_y = steps * speed
	elif side == Buildings.Facing.EAST:
		back_x = -steps * speed
	else:
		back_x = steps * speed
	var id: int = 0
	if world.unit_id.size() < world.max_rows and mobile_rows(world, player) < world.unit_cap:
		id = world.add_unit(
			player,
			type,
			tile.x * World.MILLI_PER_TILE + World.TILE_CENTRE + back_x,
			tile.y * World.MILLI_PER_TILE + World.TILE_CENTRE + back_y
		)
	if id == 0:
		world.exit_left[producer] = 1
		return false
	var row: int = world.unit_id.size() - 1
	world.exit_left[row] = steps
	world.exit_dir[row] = side
	_start(world, player, type, row)
	return true


## Spawns the free unit of the placed building `building` (a row), the harvester of a refinery
## (ADR 0018 section 3), and returns true; false when the building's type gives none (no
## `type_free_unit`, or a dock of (0, 0), the tile that means "none") or the unit has to be left out
## by the holds of `spawn`: nothing is held or owed, so no later tick makes up for it. The unit
## appears at the dock point its tankers unload at (`Harvest._dock`, P697j): the dock turned to the
## building's facing, or, when that tile is closed or a pocket no tanker can leave (row 133), the
## first enterable tile of the ring; with no open ring tile there is no unit, as before. A
## harvester gets `home` set to the building's id, which SEEK and RETURN read (Harvest).
static func spawn_free(world: World, building: int) -> bool:
	var kind: int = world.type_index[building]
	var free: int = world.type_free_unit[kind]
	var dock: Vector2i = Vector2i(world.type_dock_x[kind], world.type_dock_y[kind])
	if free < 0 or dock == Vector2i.ZERO or _held(world, world.owner[building]):
		return false
	var move_class: int = world.type_move_class[free]
	var origin: Vector2i = Buildings.footprint_origin(world, building)
	var cols: int = world.map_cols
	var lines: int = world.map_rows
	var point: Vector3i = Harvest.dock_point(
		origin,
		Vector2i(world.type_foot_w[kind], world.type_foot_h[kind]),
		Buildings.turned_at(world, building, dock),
		Buildings.walks_back(world, building),
		world.move_cost,
		move_class,
		cols,
		lines
	)
	# An open dock is one tile looked at, as the exit walk counts it.
	world.stats[World.Stat.EXIT_SCANNED] += maxi(point.z, 1)
	var tile: Vector2i = Vector2i(point.x, point.y)
	if not open_at(world.move_cost, move_class, cols, lines, tile.y * cols + tile.x):
		return false  # No open ring tile: `dock_point` kept the closed dock.
	if not _place_new(world, world.owner[building], free, tile):
		return false
	if world.type_harvest[free] > 0:
		world.home[world.unit_id.size() - 1] = world.unit_id[building]
	return true


## The holds, the walk from the offset `start` of `producer`'s footprint, `add_unit` and the first
## order (`spawn`).
static func _spawn_from(
	world: World, player: int, type: int, producer: int, start: Vector2i
) -> bool:
	if _held(world, player):
		return false
	return _place_new(
		world, player, type, tile_from(world, producer, world.type_move_class[type], start)
	)


## The holds of `spawn` and `spawn_free`: `max_rows` rows, or `unit_cap` mobile rows of `player`.
static func _held(world: World, player: int) -> bool:
	return world.unit_id.size() >= world.max_rows or mobile_rows(world, player) >= world.unit_cap


## `add_unit` on `tile` and the first order; false for a tile x below 0 or a refused row.
static func _place_new(world: World, player: int, type: int, tile: Vector2i) -> bool:
	if tile.x < 0:
		return false
	var id: int = world.add_unit(
		player,
		type,
		tile.x * World.MILLI_PER_TILE + World.TILE_CENTRE,
		tile.y * World.MILLI_PER_TILE + World.TILE_CENTRE
	)
	if id == 0:
		return false
	_start(world, player, type, world.unit_id.size() - 1)
	return true


## An aircraft (ADR 0036 section 6, `Air.free_pad`) appears over the first free pad of the
## producer, else of another complete own airfield, with that airfield as its `home` and no order
## (it hovers; a FLIGHT item takes no rally point). It waits, like a unit with no free exit, when
## `max_rows` rows exist, the player has `unit_cap` mobile rows or no pad is free.
static func _spawn_over_pad(world: World, player: int, type: int, producer: int) -> bool:
	if world.unit_id.size() >= world.max_rows or mobile_rows(world, player) >= world.unit_cap:
		return false
	var pad: Vector3i = Air.free_pad(world, player, producer)
	if pad.x < 0 or world.add_unit(player, type, pad.y, pad.z) == 0:
		return false
	world.home[world.unit_id.size() - 1] = world.unit_id[pad.x]
	return true


## How many rows of `player` can move (their type's speed is above 0) and how many of its squads
## are aboard a carrier: what `unit_cap` counts.
static func mobile_rows(world: World, player: int) -> int:
	var owners: PackedInt32Array = world.owner
	var types: PackedInt32Array = world.type_index
	var speeds: PackedInt32Array = world.type_speed
	var count: int = 0
	for row: int in owners.size():
		if owners[row] == player and speeds[types[row]] > 0:
			count += 1
	return count + Carry.passengers_of(world, player)  # The squads aboard count too (ADR 0036 s. 8).


## The tile where a unit of `move_class` appears at building row `producer`: the exit tile (the
## footprint's origin plus the type's `type_exit_x`, `type_exit_y` turned to the building's facing,
## Buildings.facing) when its cost for the class is
## above 0, else the first such tile of the ring around the footprint, walked clockwise from the
## exit (ring_tile). Every ring tile on the map that it looks at counts one `Stat.EXIT_SCANNED`;
## a ring tile outside the map is skipped without a count. (-1, -1) when none is open. An exit that
## is not on the ring (data keeps it so) starts the walk at ring tile 0.
static func exit_tile(world: World, producer: int, move_class: int) -> Vector2i:
	var type: int = world.type_index[producer]
	var exit: Vector2i = Vector2i(world.type_exit_x[type], world.type_exit_y[type])
	return tile_from(world, producer, move_class, Buildings.exit_at(world, producer, exit))


## The walk of `exit_tile` from any tile offset `start` of building row `building`'s footprint (the
## exit, or a refinery's dock, already turned to the building's facing): the same ring, the same
## order, the same `EXIT_SCANNED` counts. A building that `Buildings.walks_back` walks the ring
## counter-clockwise from `start`.
static func tile_from(world: World, building: int, move_class: int, start: Vector2i) -> Vector2i:
	var type: int = world.type_index[building]
	var size: Vector2i = Vector2i(world.type_foot_w[type], world.type_foot_h[type])
	var walked: Vector3i = ring_walk(
		world.footprint_origin(building),
		size,
		start,
		Buildings.walks_back(world, building),
		world.move_cost,
		move_class,
		world.map_cols,
		world.map_rows
	)
	world.stats[World.Stat.EXIT_SCANNED] += walked.z
	return Vector2i(walked.x, walked.y)


## The pure walk of `tile_from` (P697g: the AI ranks a refinery's sites by the same rule): the ring
## of a footprint at `origin` of `size`, from the ring tile `origin + start`, clockwise or (`back`)
## counter-clockwise, to the first tile on the map whose cost for `move_class` in `costs` (class
## planes of `cols * lines` cells, as `World.move_cost`) is above 0. (x, y) is that tile, (-1, -1)
## when none is; z is how many tiles on the map the walk looked at (`EXIT_SCANNED`).
static func ring_walk(
	origin: Vector2i,
	size: Vector2i,
	start: Vector2i,
	back: bool,
	costs: PackedByteArray,
	move_class: int,
	cols: int,
	lines: int
) -> Vector3i:
	var from: Vector2i = origin + start
	var length: int = ring_length(size)
	var first: int = 0
	for at: int in length:
		if ring_tile(origin, size, at) == from:
			first = at
			break
	var scanned: int = 0
	for step: int in length:
		var at: int = (first + length - step) % length if back else (first + step) % length
		var tile: Vector2i = ring_tile(origin, size, at)
		if tile.x < 0 or tile.y < 0 or tile.x >= cols or tile.y >= lines:
			continue
		scanned += 1
		if open_at(costs, move_class, cols, lines, tile.y * cols + tile.x):
			return Vector3i(tile.x, tile.y, scanned)
	return Vector3i(-1, -1, scanned)


## `World.is_passable` over a cost array (`costs` as `World.move_cost`) and a map of `cols` x
## `lines`: every cell of a map with no columns, else a cell on the map whose cost for `move_class`
## is above 0 (a class outside the planes, or a cell outside the map, is not).
static func open_at(
	costs: PackedByteArray, move_class: int, cols: int, lines: int, cell: int
) -> bool:
	if cols == 0:
		return true
	var cells: int = cols * lines
	if cell < 0 or cell >= cells or move_class < 0 or move_class >= World.MoveClass.size():
		return false
	var at: int = move_class * cells + cell
	return at < costs.size() and costs[at] > 0


## The number of tiles in the ring around a footprint of `size` tiles: the 8-neighbours of the
## rectangle that lie outside it, 2 * (width + height) + 4.
static func ring_length(size: Vector2i) -> int:
	return 2 * (size.x + size.y) + 4


## Ring tile `at` (0 up to ring_length - 1) of the footprint whose top-left tile is `origin`,
## clockwise on the screen (y grows downwards): along the top row from the top-left corner tile,
## down the right column from the top-right corner, back along the bottom row from the bottom-right
## corner and up the left column from the bottom-left corner. Each side holds its starting corner
## and not the next one, so no tile repeats. Tiles off the map are included.
static func ring_tile(origin: Vector2i, size: Vector2i, at: int) -> Vector2i:
	var across: int = size.x + 1
	var down: int = size.y + 1
	var left: int = origin.x - 1
	var top: int = origin.y - 1
	var right: int = origin.x + size.x
	var bottom: int = origin.y + size.y
	if at < across:
		return Vector2i(left + at, top)
	at -= across
	if at < down:
		return Vector2i(right, top + at)
	at -= down
	if at < across:
		return Vector2i(right - at, bottom)
	at -= across
	return Vector2i(left, bottom - at)


## The first order of the new row `row` of `player`'s `type`: a harvester starts in SEEK with no
## home (ADR 0018 section 3) and ignores the rally point; any other unit gets a MOVE to its tab's
## rally point, when one is set, through the rule of a one-unit MOVE (Formation.assign takes the
## nearest open tile, then the order and a fresh DIRECT navigation as Sim._apply_point gives them).
static func _start(world: World, player: int, type: int, row: int) -> void:
	if world.type_harvest[type] > 0:
		world.harvest_mode[row] = World.HarvestMode.SEEK
		return
	var queue: int = player * World.TABS + world.type_tab[type]
	var point_x: int = world.rally_x[queue]
	var point_y: int = world.rally_y[queue]
	if point_x < 0 or point_y < 0:
		return
	var rows: PackedInt32Array = PackedInt32Array([row])
	Formation.assign(world, rows, point_x, point_y)
	world.order[row] = World.Order.MOVE
	Movement.reset_nav(world, rows, World.NavMode.DIRECT)
