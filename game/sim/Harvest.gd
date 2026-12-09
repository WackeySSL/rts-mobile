class_name Harvest
extends RefCounted
## The harvest loop and the ore (ADR 0017 section 5, ADR 0018 sections 2 and 3). `run` is the
## second half of ECONOMY, after `Power.run` has rebuilt `harvester_rows` and `building_rows`: ore
## regrowth, then the SEEK, MINE, RETURN and UNLOAD of every harvester, ascending by row. IDLE rows
## are the player's: a unit-group order hands them over (`release`), HARVEST sends them back to work
## at a cell of the player's choice (`apply_harvest`) and the auto-resume does it on its own after
## `harvest_resume_ticks` (plan row P75b).
##
## The loop gives orders the way `Sim._apply_point` does after `Formation.assign`: `order` MOVE, the
## goal, `group_cell` -1 and `Movement.reset_nav` with DIRECT. It reads no input and draws no random
## number. A row takes one step per tick and a change of mode counts from the next tick, except the
## three that give an order at once (`_pick`, the end of UNLOAD, SEEK's full load by `_go_home`).
##
## No column says "the order was given", so SEEK reads it off the state: every way into SEEK with an
## ore cell that has ore gives the order in the same step, hence a SEEK harvester that has no order
## and stands farther than `harvest_reach_milli` from its cell is one whose order ended short. It
## takes another cell (ADR 0018 section 3 says "once more", which has no counter to run on; the
## cell it left is skipped, and a lone cell is tried again after the retry wait). HARVEST and the
## auto-resume therefore give their order in the same step that sets `harvest_slot` and SEEK
## (`_take`: `_order` and the cell's centre). A refinery is a building type with a dock other
## than (0, 0), the data's offset for the south side, which the sim turns to the side of the
## footprint that faces the map's centre (`_dock`; `BuildingDef.dock` defaults to (0, 0), meaning
## none, and that is tested on the raw data).

## The divisor of `income_percent`.
const PERCENT: int = WorldLoad.PERCENT

## ECONOMY: the ore grows back, then each harvester steps once. Ore: on a tick with
## `tick % ore_regrow_ticks == 0` every cell below `ore_cell_max` gains 1.
## - SEEK: a full load goes to RETURN with the order to the dock at once (`_go_home`), so a walk to
##   an ore cell does not run its course first. A cell with ore and an ended order: within
##   `harvest_reach_milli` of its centre the harvester turns to MINE, farther it picks another
##   cell. No cell, or one that ran empty: `_pick`. With no cell at all (`harvest_slot` -1) it looks
##   only on ticks with `(tick + stagger) % harvest_retry_ticks == 0` (`stagger`: see below).
## - MINE: on ticks with `(tick + stagger) % harvest_ticks_per_ore == 0` one unit of ore from its
##   cell becomes `credits_per_ore` of cargo; a full load goes to RETURN, an empty cell to SEEK.
## - RETURN: its refinery (`home`, else `_choose`), the order to the dock; an ended order within
##   `dock_reach_milli` of the dock turns to UNLOAD, farther it is given again.
## - UNLOAD: on ticks with `(tick + stagger) % unload_ticks_per_ore == 0` it takes
##   `credits_per_ore` of its cargo: the owner's credits get it times the owner's `income_percent` /
##   100 (integer division, P173: exact when `credits_per_ore` times the percent is a multiple of
##   100, else the cents are dropped at each unload) and `stat_harvested` the cargo taken; empty, it
##   goes back to its cell. It needs no refinery once it has docked: one destroyed meanwhile does
##   not stop the unloading.
## - IDLE: on a tick with `(tick + stagger) % harvest_resume_ticks == 0` a harvester whose order has
##   ended goes back to work (`_resume`); 0 turns that off. A harvester still walking waits.
## `stagger` is the row's ordinal among its owner's spawns, not its id, so the seats of a mirrored
## setup share their turns (row 136, ADR 0008 note 2026-12-09).
## The loop aliases what it reads once; the rest (a scan, an order, a refinery choice) is event
## cadence and reads the World itself.
@warning_ignore("integer_division")
static func run(world: World) -> void:
	_regrow(world)
	var rows: PackedInt32Array = world.harvester_rows
	if rows.is_empty():
		return
	var ids: PackedInt32Array = world.unit_id
	var stagger: PackedInt32Array = world.stagger
	var owners: PackedInt32Array = world.owner
	var types: PackedInt32Array = world.type_index
	var pos_x: PackedInt32Array = world.pos_x
	var pos_y: PackedInt32Array = world.pos_y
	var orders: PackedInt32Array = world.order
	var modes: PackedInt32Array = world.harvest_mode
	var cargos: PackedInt32Array = world.cargo
	var slots: PackedInt32Array = world.harvest_slot
	var homes: PackedInt32Array = world.home
	var capacity: PackedInt32Array = world.type_harvest
	var dock_xs: PackedInt32Array = world.type_dock_x
	var dock_ys: PackedInt32Array = world.type_dock_y
	var ore_cells: PackedInt32Array = world.ore_cell
	var amounts: PackedInt32Array = world.ore_amount
	var credits: PackedInt32Array = world.credits
	var harvested: PackedInt32Array = world.stat_harvested
	var count: int = ids.size()
	var ore_count: int = ore_cells.size()
	var tick: int = world.tick
	var cols: int = world.map_cols
	var value: int = world.credits_per_ore
	var income: PackedInt32Array = world.income_percent
	var per_ore: int = maxi(world.harvest_ticks_per_ore, 1)
	var per_unload: int = maxi(world.unload_ticks_per_ore, 1)
	var retry: int = maxi(world.harvest_retry_ticks, 1)
	var reach: int = world.harvest_reach_milli
	var dock_reach: int = world.dock_reach_milli
	var resume: int = world.harvest_resume_ticks
	for row: int in rows:
		var mode: int = modes[row]
		var type: int = types[row]
		var slot: int = slots[row]
		var has_ore: bool = slot >= 0 and slot < ore_count and amounts[slot] > 0
		if mode == World.HarvestMode.SEEK:
			if cargos[row] >= capacity[type]:
				_go_home(world, row)  # A full load goes home before more ore.
			elif not has_ore:
				# A cell that ran empty (slot kept) is replaced at once; no cell waits for its turn.
				if slot >= 0 or (tick + stagger[row]) % retry == 0:
					_pick(world, row, -1)
			elif orders[row] == World.Order.IDLE:
				var centre: Vector2i = _centre(ore_cells[slot], cols)
				var dx: int = centre.x - pos_x[row]
				var dy: int = centre.y - pos_y[row]
				if dx * dx + dy * dy <= reach * reach:
					modes[row] = World.HarvestMode.MINE
				else:
					_pick(world, row, slot)  # The order ended short of the cell.
		elif mode == World.HarvestMode.MINE:
			if (tick + stagger[row]) % per_ore != 0:
				continue
			if not has_ore:
				modes[row] = World.HarvestMode.SEEK  # The cargo stays; SEEK scans next tick.
				continue
			amounts[slot] -= 1
			cargos[row] += value
			if cargos[row] >= capacity[type]:
				modes[row] = World.HarvestMode.RETURN
		elif mode == World.HarvestMode.RETURN:
			var home_id: int = homes[row]
			var at: int = ids.bsearch(home_id)
			var kept: bool = (
				at < count
				and ids[at] == home_id
				and owners[at] == owners[row]
				and (dock_xs[types[at]] != 0 or dock_ys[types[at]] != 0)
			)
			if not kept:
				# A refinery that is gone is replaced at once; with none at all it waits for its
				# turn.
				if home_id != 0 or (tick + stagger[row]) % retry == 0:
					_choose(world, row)
			elif orders[row] == World.Order.IDLE:
				var dock: Vector2i = _dock(world, at, world.type_move_class[type])
				var dx: int = dock.x - pos_x[row]
				var dy: int = dock.y - pos_y[row]
				if dx * dx + dy * dy <= dock_reach * dock_reach:
					modes[row] = World.HarvestMode.UNLOAD
				else:
					_order(world, row, dock)
		elif mode == World.HarvestMode.UNLOAD:
			if (tick + stagger[row]) % per_unload != 0:
				continue
			var paid: int = mini(value, cargos[row])
			cargos[row] -= paid
			credits[owners[row]] += paid * income[owners[row]] / PERCENT
			harvested[owners[row]] += paid
			if cargos[row] <= 0:
				modes[row] = World.HarvestMode.SEEK
				if has_ore:
					_order(world, row, _centre(ore_cells[slot], cols))  # Back to its last cell.
		elif (
			mode == World.HarvestMode.IDLE
			and resume > 0
			and orders[row] == World.Order.IDLE
			and (tick + stagger[row]) % resume == 0
		):
			_resume(world, row)


## HARVEST: true when at least one harvester among the command's units took an ore cell near the
## point. The cell is the one with ore nearest to the point, within `harvest_pick_milli` of it (the
## smallest squared distance, then the lowest index; the scan counts in `Stat.ORE_SCANNED`), and
## every harvester of the player among `unit_ids` takes it (`_take`), the cargo and `home` as they
## are. In a mixed match (`ore_mixed` 1) each harvester takes the nearest cell of its own
## `harvest_kind`, one scan per kind; a harvester with no such cell stays as it is. No harvester
## among the ids, or no such cell for any: dropped. The ids go through `Sim._own_rows`,
## the helper the unit-group commands share.
static func apply_harvest(world: World, command: Command) -> bool:
	var rows: PackedInt32Array = _harvesters(world, command)
	if rows.is_empty():
		return false
	# One scan per distinct kind among the harvesters, at most two (ADR 0061 section 4); with
	# `ore_mixed` 0 the kinds are ignored and one scan serves every row, as before.
	var mixed: bool = world.ore_mixed != 0
	var found: PackedInt32Array = PackedInt32Array([-2, -2])  # -2: not scanned yet.
	var taken: bool = false
	for row: int in rows:
		var kind: int = world.type_harvest_kind[world.type_index[row]] if mixed else -1
		var at: int = maxi(kind, 0)
		if found[at] == -2:
			found[at] = _scan(
				world, command.target_x, command.target_y, -1, world.harvest_pick_milli, kind
			)
		if found[at] >= 0:
			_take(world, row, found[at])
			taken = true
	return taken


## A unit-group order (MOVE, ATTACK_MOVE, STOP) on `rows` hands those harvesters back to the player
## (harvest mode IDLE; the cargo, the cell and `home` are kept). Sim calls it with the rows it
## accepted, after the order is given.
static func release(world: World, rows: PackedInt32Array) -> void:
	var capacity: PackedInt32Array = world.type_harvest
	var types: PackedInt32Array = world.type_index
	var modes: PackedInt32Array = world.harvest_mode
	for row: int in rows:
		if capacity[types[row]] > 0:
			modes[row] = World.HarvestMode.IDLE


## On a tick with `tick % ore_regrow_ticks == 0` every ore cell below `ore_cell_max` gains
## `ore_regrow_units` (the effective values of WorldLoad.apply_ore_yield), cut at `ore_cell_max`.
static func _regrow(world: World) -> void:
	if world.tick % maxi(world.ore_regrow_ticks, 1) != 0:
		return
	var amounts: PackedInt32Array = world.ore_amount
	var most: int = world.ore_cell_max
	var units: int = world.ore_regrow_units
	for index: int in amounts.size():
		if amounts[index] < most:
			amounts[index] = mini(amounts[index] + units, most)


## SEEK's full load: RETURN and, in the same step, the order to the dock of `home` while that
## refinery still stands, whatever order the row has (RETURN itself gives the order only to a row
## with none, so a MOVE to an ore cell would run its course first). A row with no order within
## `dock_reach_milli` of the dock keeps none and RETURN turns it to UNLOAD next tick. A `home` that
## is gone, is not a refinery of the owner or is 0 goes to `_choose`, as in RETURN.
static func _go_home(world: World, row: int) -> void:
	world.harvest_mode[row] = World.HarvestMode.RETURN
	var at: int = world.index_of(world.home[row])
	if at < 0 or world.owner[at] != world.owner[row]:
		_choose(world, row)
		return
	var type: int = world.type_index[at]
	if world.type_dock_x[type] == 0 and world.type_dock_y[type] == 0:
		_choose(world, row)
		return
	var dock: Vector2i = _dock(world, at, world.type_move_class[world.type_index[row]])
	var dx: int = dock.x - world.pos_x[row]
	var dy: int = dock.y - world.pos_y[row]
	var reach: int = world.dock_reach_milli
	if world.order[row] != World.Order.IDLE or dx * dx + dy * dy > reach * reach:
		_order(world, row, dock)


## SEEK's scan: row `row` takes the ore cell with ore nearest to it (`_scan`, skipping index `skip`;
## -1 skips none), and gets the order to its centre unless it stands within reach of it with no
## order. No cell: `harvest_slot` -1, and the row waits.
static func _pick(world: World, row: int, skip: int) -> void:
	var best: int = _scan(world, world.pos_x[row], world.pos_y[row], skip, -1, _kind_of(world, row))
	world.harvest_slot[row] = best
	if best < 0:
		return
	var centre: Vector2i = _centre(world.ore_cell[best], world.map_cols)
	var dx: int = centre.x - world.pos_x[row]
	var dy: int = centre.y - world.pos_y[row]
	var reach: int = world.harvest_reach_milli
	if world.order[row] != World.Order.IDLE or dx * dx + dy * dy > reach * reach:
		_order(world, row, centre)


## The index of the ore cell with ore nearest to the milli point (x, y): the smallest squared
## distance to the cell's centre; on an equal distance the cell further toward the map centre, then
## the one on the larger cross side (_toward_centre: the same after a half turn of the map, which a
## lowest-index rule is not; on a transpose map a point below the main diagonal takes the smaller
## cross side, since a transpose reverses it: ADR 0055 section 8, T108). `skip` is an index to pass
## over (-1 none) and `reach` the greatest distance that counts (-1: any, for a point on the map).
## -1 when no cell qualifies. `kind` is a `HarvestKind` (-1: any): with `ore_mixed` 1 a cell of
## another kind is passed over, with 0 the kind is ignored and `ore_kind` is not read (ADR 0061
## section 4). Every cell of the list is looked at and counted in `Stat.ORE_SCANNED`. A point far
## off the map is cut by the box test before anything is squared.
static func _scan(world: World, x: int, y: int, skip: int, reach: int, kind: int = -1) -> int:
	var cells: PackedInt32Array = world.ore_cell
	var amounts: PackedInt32Array = world.ore_amount
	var cols: int = world.map_cols
	var best: int = -1
	var best_d2: int = 0
	var way_x: int = world.map_w - 2 * x
	var way_y: int = world.map_h - 2 * y
	# A transpose reverses the sign of a cross product, so on a transpose map a point below the main
	# diagonal reads its cross side in the transposed frame, the mirror image of its partner's.
	var side: int = -1 if world.map_symmetry == MapRelief.SYM_TRANSPOSE and y > x else 1
	var filtered: bool = kind >= 0 and world.ore_mixed != 0
	var kinds: PackedByteArray = world.ore_kind if filtered else PackedByteArray()
	for index: int in cells.size():
		if amounts[index] <= 0 or index == skip or (filtered and kinds[index] != kind):
			continue
		var centre: Vector2i = _centre(cells[index], cols)
		var dx: int = centre.x - x
		var dy: int = centre.y - y
		if reach >= 0 and (absi(dx) > reach or absi(dy) > reach):
			continue
		var d2: int = dx * dx + dy * dy
		if reach >= 0 and d2 > reach * reach:
			continue
		if best < 0 or d2 < best_d2:
			best = index
			best_d2 = d2
		elif (
			d2 == best_d2
			and _toward_centre(x, y, way_x, way_y, side, centre, _centre(cells[best], cols))
		):
			best = index
	world.stats[World.Stat.ORE_SCANNED] += cells.size()
	return best


## Hands harvester `row` the ore cell `slot` (-1: none): SEEK, the cell in `harvest_slot` and, with
## a cell, the order to its centre in the same step, so that SEEK reads the row as under way and
## not as one whose order ended short. The cargo and `home` stay.
static func _take(world: World, row: int, slot: int) -> void:
	world.harvest_mode[row] = World.HarvestMode.SEEK
	world.harvest_slot[row] = slot
	if slot >= 0:
		_order(world, row, _centre(world.ore_cell[slot], world.map_cols))


## The auto-resume of an IDLE harvester whose order has ended: back to SEEK with the cell it had
## while that has ore, else the cell nearest to where it stands (none: it waits, as SEEK does).
static func _resume(world: World, row: int) -> void:
	var slot: int = world.harvest_slot[row]
	if slot < 0 or slot >= world.ore_amount.size() or world.ore_amount[slot] <= 0:
		slot = _scan(world, world.pos_x[row], world.pos_y[row], -1, -1, _kind_of(world, row))
	_take(world, row, slot)


## The `HarvestKind` row `row` takes: its type's `harvest_kind`, or -1 (any) when the match is not
## mixed, so `_scan` never reads `ore_kind` (a hand-built World has none).
static func _kind_of(world: World, row: int) -> int:
	return world.type_harvest_kind[world.type_index[row]] if world.ore_mixed != 0 else -1


## The rows of the command's own harvesters (their type has `type_harvest` above 0), ascending.
static func _harvesters(world: World, command: Command) -> PackedInt32Array:
	var capacity: PackedInt32Array = world.type_harvest
	var types: PackedInt32Array = world.type_index
	var found: PackedInt32Array = PackedInt32Array()
	for row: int in Sim._own_rows(world, command, false):
		if capacity[types[row]] > 0:
			found.append(row)
	return found


## RETURN's refinery choice: the nearest own refinery (squared distance to its centre, then the
## lowest id) becomes `home` and the row gets the order to its dock. None: `home` is 0 and the row
## waits.
static func _choose(world: World, row: int) -> void:
	var owners: PackedInt32Array = world.owner
	var types: PackedInt32Array = world.type_index
	var dock_xs: PackedInt32Array = world.type_dock_x
	var dock_ys: PackedInt32Array = world.type_dock_y
	var pos_x: PackedInt32Array = world.pos_x
	var pos_y: PackedInt32Array = world.pos_y
	var pending: PackedInt32Array = world.build_left
	var best: int = -1
	var best_d2: int = 0
	for at: int in world.building_rows:
		var type: int = types[at]
		# A refinery under construction takes no tanker (ADR 0026 section 4).
		if (
			owners[at] != owners[row]
			or pending[at] != 0
			or (dock_xs[type] == 0 and dock_ys[type] == 0)
		):
			continue
		var dx: int = pos_x[at] - pos_x[row]
		var dy: int = pos_y[at] - pos_y[row]
		if best < 0 or dx * dx + dy * dy < best_d2:
			best = at
			best_d2 = dx * dx + dy * dy
	if best < 0:
		world.home[row] = 0
		return
	world.home[row] = world.unit_id[best]
	_order(world, row, _dock(world, best, world.type_move_class[world.type_index[row]]))


## The point of row `at`'s dock for a harvester of `move_class`: its footprint's origin plus the
## type's dock offset turned to the building's facing (Buildings.facing, the side toward the map's
## centre), a tile centre. A dock tile the class cannot enter (water, scrub for a vehicle, another
## building's footprint) falls back to the first passable tile of the footprint's ring walked from
## the dock, as the free harvester's spawn does (`ProductionSpawn.tile_from`: the same ring order,
## the same transpose rule), so a refinery whose dock faces a corner's water still takes its loads
## (P697e). Both RETURN's order and its `dock_reach_milli` test read this point. With no passable
## ring tile the dock itself is kept. An open dock walks nothing and counts no `EXIT_SCANNED`.
static func _dock(world: World, at: int, move_class: int) -> Vector2i:
	var type: int = world.type_index[at]
	var origin: Vector2i = Buildings.footprint_origin(world, at)
	var walked: Vector3i = dock_point(
		origin,
		Vector2i(world.type_foot_w[type], world.type_foot_h[type]),
		_dock_tile(world, at) - origin,
		Buildings.walks_back(world, at),
		world.move_cost,
		move_class,
		world.map_cols,
		world.map_rows
	)
	world.stats[World.Stat.EXIT_SCANNED] += walked.z
	var tile: Vector2i = Vector2i(walked.x, walked.y)
	return Vector2i(
		tile.x * World.MILLI_PER_TILE + World.TILE_CENTRE,
		tile.y * World.MILLI_PER_TILE + World.TILE_CENTRE
	)


## The pure rule of `_dock` (P697g: the AI ranks a refinery's sites by it, over the costs it
## knows): the dock tile `origin + dock` of a footprint at `origin` of `size` (the dock offset
## already turned to the building's facing), or, when that tile is closed for `move_class` in
## `costs` (`ProductionSpawn.open_at`), the first open tile of the ring walked from it (the walk
## of `ProductionSpawn.ring_walk`, counter-clockwise when `back`), or the dock itself when the
## ring has none. A dock tile off the map is closed, as water is (row 127: its cell index would wrap
## to the next line). An open tile no tanker can step onto (row 133: none of its 4 neighbours
## outside the footprint is open, `dock_enterable`) is a pocket: the walk passes it, the dock tile
## too, and takes the first pocket only when every open ring tile is one. (x, y) is the tile; z the
## ring tiles looked at (0 for an open dock).
static func dock_point(
	origin: Vector2i,
	size: Vector2i,
	dock: Vector2i,
	back: bool,
	costs: PackedByteArray,
	move_class: int,
	cols: int,
	lines: int
) -> Vector3i:
	var tile: Vector2i = origin + dock
	var on_map: bool = tile.x >= 0 and tile.y >= 0 and tile.x < cols and tile.y < lines
	if (
		on_map
		and ProductionSpawn.open_at(costs, move_class, cols, lines, tile.y * cols + tile.x)
		and dock_enterable(tile, origin, size, costs, move_class, cols, lines)
	):
		return Vector3i(tile.x, tile.y, 0)
	var length: int = ProductionSpawn.ring_length(size)
	var first: int = 0
	for at: int in length:
		if ProductionSpawn.ring_tile(origin, size, at) == tile:
			first = at
			break
	var pocket: Vector2i = Vector2i(-1, -1)
	var scanned: int = 0
	for step: int in length:
		var at: int = (first + length - step) % length if back else (first + step) % length
		var ring: Vector2i = ProductionSpawn.ring_tile(origin, size, at)
		if ring.x < 0 or ring.y < 0 or ring.x >= cols or ring.y >= lines:
			continue
		scanned += 1
		if not ProductionSpawn.open_at(costs, move_class, cols, lines, ring.y * cols + ring.x):
			continue
		if dock_enterable(ring, origin, size, costs, move_class, cols, lines):
			return Vector3i(ring.x, ring.y, scanned)
		if pocket.x < 0:
			pocket = ring
	if pocket.x >= 0:
		return Vector3i(pocket.x, pocket.y, scanned)
	return Vector3i(tile.x, tile.y, scanned)


## Whether a tanker of `move_class` can step onto the dock `tile` of a footprint at `origin` of
## `size` (row 133): one of its 4 neighbours outside the footprint is on the map and open in
## `costs` (`ProductionSpawn.open_at`). The footprint's own cells do not count, so the rule reads
## the same over the sim's costs (where they are closed) and the AI's (a site not built yet). A map
## with no columns is open everywhere.
static func dock_enterable(
	tile: Vector2i,
	origin: Vector2i,
	size: Vector2i,
	costs: PackedByteArray,
	move_class: int,
	cols: int,
	lines: int
) -> bool:
	if cols == 0:
		return true
	for side: int in 4:
		var step: int = 1 - 2 * (side & 1)
		var x: int = tile.x + (step if side < 2 else 0)
		var y: int = tile.y + (0 if side < 2 else step)
		if x < 0 or y < 0 or x >= cols or y >= lines:
			continue
		if x >= origin.x and x < origin.x + size.x and y >= origin.y and y < origin.y + size.y:
			continue
		if ProductionSpawn.open_at(costs, move_class, cols, lines, y * cols + x):
			return true
	return false


## The raw dock tile of row `at`: its footprint's origin plus the type's dock offset turned to the
## building's facing, open or not (`_dock` adds the P697e fallback).
static func _dock_tile(world: World, at: int) -> Vector2i:
	var type: int = world.type_index[at]
	var offset: Vector2i = Buildings.turned_at(
		world, at, Vector2i(world.type_dock_x[type], world.type_dock_y[type])
	)
	return Buildings.footprint_origin(world, at) + offset


## The centre of the map cell `cell` (`line * cols + column`) in milli-tiles.
@warning_ignore("integer_division")
static func _centre(cell: int, cols: int) -> Vector2i:
	return Vector2i(
		cell % cols * World.MILLI_PER_TILE + World.TILE_CENTRE,
		cell / cols * World.MILLI_PER_TILE + World.TILE_CENTRE
	)


## Gives `row` a MOVE to `goal` the way Sim._apply_point does: the order, the goal, no group cell (a
## blocked line keys the field on the goal's tile) and a fresh DIRECT navigation state.
static func _order(world: World, row: int, goal: Vector2i) -> void:
	world.order[row] = World.Order.MOVE
	world.goal_x[row] = goal.x
	world.goal_y[row] = goal.y
	world.group_cell[row] = -1
	Movement.reset_nav(world, PackedInt32Array([row]), World.NavMode.DIRECT)  # alloc-ok


## Whether `candidate` beats `held` for a point (x, y) when both are the same distance away: the one
## further along the way (`way_x`, `way_y` = the map size - 2 * the point, worked out once by the
## caller) to the map centre, then the one on the larger cross side. Both tests keep
## their value when the whole map is turned half a turn, which a lowest-index rule does not.
static func _toward_centre(
	x: int, y: int, way_x: int, way_y: int, side: int, candidate: Vector2i, held: Vector2i
) -> bool:
	var along_a: int = (candidate.x - x) * way_x + (candidate.y - y) * way_y
	var along_b: int = (held.x - x) * way_x + (held.y - y) * way_y
	if along_a != along_b:
		return along_a > along_b
	var across_a: int = (candidate.x - x) * way_y - (candidate.y - y) * way_x
	var across_b: int = (held.x - x) * way_y - (held.y - y) * way_x
	return across_a * side > across_b * side
