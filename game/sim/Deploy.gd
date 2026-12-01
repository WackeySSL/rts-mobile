class_name Deploy
extends RefCounted
## The HQ vehicle's deploy (ADR 0063 sections 2, 3 and 5): the DEPLOY command (`apply_deploy`, in
## COMMANDS), the arrival and set-up (`run`, ECONOMY after `Mines.lay`), the swap into the
## Headquarters at `ready_tick` (`finish`, REMOVE right before `remove_dead`) and the one-at-a-time
## limit of a QUEUE (`queue_refused`, `type_owned_max`). Integers only; `run` and `finish` allocate
## only on an arrival or a swap.

## `carry_mode` of a vehicle that drives to its spot and sets up there (after `Carry` 1 UNLOAD and
## `Mines` 2 LAYING and 3 SWEEPING).
const DEPLOYING: int = 4
## The `build_left` mark of a vehicle that deployed this tick: hit points 0, REMOVE takes it out
## with DIED flag `Removal.FLAG_DEPLOYED` and `Outcome.count_losses` counts no loss. -4 and -5 are
## ADR 0056's EXTRACTED and CLAIMED.
const DEPLOYED: int = -6
## The refusal reason of a vehicle that stopped outside its footprint (it was blocked on the way;
## ADR 0063 section 3). The other reasons are `Placement.Reason`'s; 7 is the next free value.
const NOT_THERE: int = 7

## DEPLOY (ADR 0063 section 2): exactly one id, an own living complete mobile row whose type deploys
## (`type_deploys_to` >= 0), not setting up and not leaving its factory's door (`exit_left` 0), an
## empty payload, and the target type's footprint, its top-left tile the tile of the target point,
## wholly on the map. Occupancy and ground wait for the arrival, so a dropped DEPLOY never tells of
## a unit or building under the fog. The row drives to the footprint's centre (a MOVE, one formation
## slot), in mode `DEPLOYING` with `deploy_cell` = origin cell + 1 and `ready_tick` 0. A second
## DEPLOY before the set-up retargets it. Anything else: false, dropped and counted.
@warning_ignore("integer_division")
static func apply_deploy(world: World, command: Command) -> bool:
	if command.unit_ids.size() != 1 or not command.payload.is_empty():
		return false
	var row: int = world.index_of(command.unit_ids[0])
	if row < 0 or not _can_deploy(world, row, command.player_id):
		return false
	var hq: int = world.type_deploys_to[world.type_index[row]]
	var width: int = _entry(world.type_foot_w, hq)
	var height: int = _entry(world.type_foot_h, hq)
	if command.target_x < 0 or command.target_y < 0 or width <= 0 or height <= 0:
		return false
	var col: int = command.target_x / World.MILLI_PER_TILE
	var line: int = command.target_y / World.MILLI_PER_TILE
	if col + width > world.map_cols or line + height > world.map_rows:
		return false
	var rows: PackedInt32Array = PackedInt32Array([row])
	Formation.assign(
		world,
		rows,
		col * World.MILLI_PER_TILE + width * World.TILE_CENTRE,
		line * World.MILLI_PER_TILE + height * World.TILE_CENTRE
	)
	world.order[row] = World.Order.MOVE
	Movement.reset_nav(world, rows, World.NavMode.DIRECT)
	Harvest.release(world, rows)
	Carry.release(world, rows)  # Zeroes `carry_mode` and `deploy_cell`, then the mode is set.
	world.carry_mode[row] = DEPLOYING
	world.deploy_cell[row] = line * world.map_cols + col + 1
	world.ready_tick[row] = 0
	return true


## Whether row `row` sets up and takes no orders: in `DEPLOYING` with its `ready_tick` set.
static func setting_up(world: World, row: int) -> bool:
	return world.carry_mode[row] == DEPLOYING and world.ready_tick[row] > 0


## ECONOMY, after `Mines.lay` (ADR 0063 section 3): rows ascending, every row in `DEPLOYING`
## that has stopped (order IDLE) and not started its set-up is judged where it stands. Its centre
## must lie in the footprint (else NOT_THERE), and `Placement.reason` with the row as the deployer
## must be OK (no reach, its own disc ignored; GROUND, OCCUPIED, the exit tiles and CAP as for a
## PLACE). OK: the set-up ends at stamp + `type_deploy_ticks` and the footprint is reserved
## (`Buildings.block`), so a lower row that reserved the same spot this tick refuses a higher one by
## GROUND. Refused: the mode, the cell and `ready_tick` go back to 0, the row stays where it
## stopped, and event `[DEPLOY_REFUSED, id, reason, col, line, owner, 0, 0]`. A tick without an
## arrival costs one compare per row and allocates nothing.
@warning_ignore("integer_division")
static func run(world: World) -> void:
	var modes: PackedInt32Array = world.carry_mode
	var due: PackedInt32Array = world.ready_tick
	var orders: PackedInt32Array = world.order
	var leaving: PackedInt32Array = world.exit_left
	var count: int = mini(modes.size(), world.unit_id.size())
	var cols: int = world.map_cols
	var stamp: int = world.tick + 1
	for row: int in count:
		if modes[row] != DEPLOYING:
			continue
		if due[row] > 0 or orders[row] != World.Order.IDLE or leaving[row] > 0 or cols <= 0:
			continue
		var type: int = world.type_index[row]
		var hq: int = world.type_deploys_to[type]
		var width: int = _entry(world.type_foot_w, hq)
		var height: int = _entry(world.type_foot_h, hq)
		var cell: int = world.deploy_cell[row] - 1
		var col: int = cell % cols
		var line: int = cell / cols
		var reason: int = _reason(world, row, hq, col, line, width, height)
		if reason == Placement.Reason.OK:
			due[row] = stamp + world.type_deploy_ticks[type]
			Buildings.block(world, col, line, width, height)
		else:
			_refuse(world, row, reason, col, line)


## The arrival's reason for row `row` and target type `hq` at (col, line): NOT_THERE when its centre
## is outside the width x height footprint, else `Placement.reason` with the row as the deployer.
static func _reason(
	world: World, row: int, hq: int, col: int, line: int, width: int, height: int
) -> int:
	var tile: int = World.MILLI_PER_TILE
	var x: int = world.pos_x[row]
	var y: int = world.pos_y[row]
	if (
		_outside(x, col * tile, (col + width) * tile)
		or _outside(y, line * tile, (line + height) * tile)
	):
		return NOT_THERE
	return Placement.reason(PlacementInput.of_world(world), world.owner[row], hq, col, line, 0, row)


## Whether `value` lies outside [low, high).
static func _outside(value: int, low: int, high: int) -> bool:
	return value < low or value >= high


## Ends row `row`'s deploy and appends `[DEPLOY_REFUSED, id, reason, col, line, owner, 0, 0]`.
static func _refuse(world: World, row: int, reason: int, col: int, line: int) -> void:
	world.carry_mode[row] = 0
	world.deploy_cell[row] = 0
	world.ready_tick[row] = 0
	var events: PackedInt32Array = world.events
	var at: int = events.size()
	events.resize(at + World.EVENT_STRIDE)  # The last two ints of the record stay 0.
	events[at] = World.Event.DEPLOY_REFUSED
	events[at + 1] = world.unit_id[row]
	events[at + 2] = reason
	events[at + 3] = col
	events[at + 4] = line
	events[at + 5] = world.owner[row]


## Whether row `row` may be sent to deploy for `player` (the command's row checks).
static func _can_deploy(world: World, row: int, player: int) -> bool:
	var type: int = world.type_index[row]
	return (
		world.owner[row] == player
		and world.hp[row] > 0
		and world.build_left[row] == 0
		and type < world.type_speed.size()
		and world.type_speed[type] > 0
		and type < world.type_deploys_to.size()
		and world.type_deploys_to[type] >= 0
		and not setting_up(world, row)
		and world.exit_left[row] == 0
	)


## `table[type]`, or 0 for a type past the table.
static func _entry(table: PackedInt32Array, type: int) -> int:
	return table[type] if type >= 0 and type < table.size() else 0


## REMOVE, right before `World.remove_dead` (ADR 0063 section 5): every row in set-up whose
## `ready_tick` has come (<= stamp) and whose hp is above 0 (one killed in this tick's FIRE does not
## deploy) becomes its Headquarters. The HQ is appended complete at the footprint through
## `Buildings.add` (SPAWNED, `had_producer`, the tiles stay blocked), with the vehicle's share of
## hit points, `ceil(hq_max_hp * hp / vehicle_max_hp)`, at least 1; then the vehicle gets hp 0 and
## the mark `DEPLOYED`, so `remove_dead` takes it out with DIED flag 6 and no loss, and event
## `[DEPLOYED, vehicle id, HQ id, x, y, owner, 0, 0]` (the HQ's centre). `stat_built` does not count
## it again. A full row table refuses the HQ: the vehicle then waits and tries again next tick. Rows
## appended here are past `count` and not visited.
static func finish(world: World) -> void:
	var modes: PackedInt32Array = world.carry_mode
	var due: PackedInt32Array = world.ready_tick
	var alive: PackedInt32Array = world.hp
	var count: int = mini(modes.size(), world.unit_id.size())
	var stamp: int = world.tick + 1
	for row: int in count:
		if modes[row] != DEPLOYING:
			continue
		if due[row] <= 0 or due[row] > stamp or alive[row] <= 0:
			continue
		_swap(world, row)


## Whether `player` may not queue one more of `type` (ADR 0063 section 1): its `type_owned_max` is
## above 0 and the player already owns that many, living rows and queued entries (every tab)
## counted together.
static func queue_refused(world: World, player: int, type: int) -> bool:
	return at_owned_max(
		world.type_owned_max,
		world.owner,
		world.type_index,
		world.hp,
		world.queue_type,
		world.queue_count,
		world.queue_slots,
		player,
		type
	)


## The one rule of `owned_max` over plain arrays, so the sim (`queue_refused`, on the World) and the
## build drawer (`BuildSidebar`, on the snapshot) judge alike: whether `player` owns
## `owned_max[type]` (above 0) of `type` or more, living rows and queued entries of every tab
## counted. False for a type with no limit. Pure: reads its arguments only.
static func at_owned_max(
	owned_max: PackedInt32Array,
	owners: PackedInt32Array,
	types: PackedInt32Array,
	alive: PackedInt32Array,
	queue_type: PackedInt32Array,
	queue_count: PackedInt32Array,
	slots: int,
	player: int,
	type: int
) -> bool:
	if type < 0 or type >= owned_max.size() or owned_max[type] <= 0:
		return false
	var owned: int = 0
	for row: int in mini(owners.size(), mini(types.size(), alive.size())):
		owned += int(owners[row] == player and types[row] == type and alive[row] > 0)
	for tab: int in World.TABS:
		var queue: int = player * World.TABS + tab
		if queue >= queue_count.size():
			break
		for slot: int in queue_count[queue]:
			owned += int(queue_type[queue * slots + slot] == type)
	return owned >= owned_max[type]


## The swap of row `row` (see `finish`). Reads the World afresh: `Buildings.add` appends a row.
@warning_ignore("integer_division")
static func _swap(world: World, row: int) -> void:
	var owner: int = world.owner[row]
	var type: int = world.type_index[row]
	var hq: int = world.type_deploys_to[type]
	var cell: int = world.deploy_cell[row] - 1
	var cols: int = world.map_cols
	if hq < 0 or cols <= 0 or cell < 0:
		return
	# `add` blocks the footprint again: its tiles are 0 since the set-up, so only `map_version` moves.
	var hq_id: int = Buildings.add(world, owner, hq, cell % cols, cell / cols, true)
	if hq_id == 0:
		# The row table is full: the vehicle waits for room. A factory's waiting spawn may take a freed
		# row first; unreachable with 2 players today (at most 230 of 256 rows, review of #924).
		return
	var hq_row: int = world.unit_id.size() - 1
	var hq_max: int = maxi(_entry(world.type_max_hp, hq), 1)
	var vehicle_max: int = maxi(_entry(world.type_max_hp, type), 1)
	world.hp[hq_row] = maxi((hq_max * world.hp[row] + vehicle_max - 1) / vehicle_max, 1)
	world.hp[row] = 0
	world.build_left[row] = DEPLOYED
	var events: PackedInt32Array = world.events
	var at: int = events.size()
	events.resize(at + World.EVENT_STRIDE)  # The last two ints of the record stay 0.
	events[at] = World.Event.DEPLOYED
	events[at + 1] = world.unit_id[row]
	events[at + 2] = hq_id
	events[at + 3] = world.pos_x[hq_row]
	events[at + 4] = world.pos_y[hq_row]
	events[at + 5] = owner
