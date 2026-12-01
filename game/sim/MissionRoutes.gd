class_name MissionRoutes
extends RefCounted
## The mission's convoys (ADR 0056 section 8, plan row P725): the ROUTE action's start, the routes'
## steps on a check (`Mission.check` calls `run` after the triggers) and the LOCKED members that
## `Sim._apply` leaves out of a Command. Pure static functions over the World's mission tables.
##
## `mission_route_index` per route: -1 before its ROUTE action, else the waypoint it drives to (the
## count when done), plus ROUTE_HALTED while halted. A started
## route's lead is its group's lowest-id living LIVE member, so a lead that dies hands over at the
## same index. On a check, with `halt_reach` above 0, an enemy row (a living row of a player other
## than the group's owner) within that reach of the lead halts it: its living rows STOP once; when
## none is, they get one MOVE to the current waypoint and drive on. Else, when the lead stands
## within `waypoint_reach` of its waypoint's centre, the index steps on and the living rows get one
## MOVE to the next waypoint. Orders go out only on those transitions; with no living member a route
## stays where it is.

const ROUTE: int = MissionLoad.Route.STRIDE
## The bit of `mission_route_index` that marks a halted route; the waypoint is below it.
const ROUTE_HALTED: int = 256


## Starts route `route` at its first waypoint (a ROUTE action): one MOVE for its group's rows.
static func start_route(world: World, route: int) -> void:
	if route < 0 or route >= world.mission_route_index.size():
		return
	world.mission_route_index[route] = 0
	_drive(world, route, 0)


## The started routes' steps (see the header); returns the rows compared.
static func run(world: World) -> int:
	var cost: int = 0
	var record: PackedInt32Array = world.mission_routes
	for route: int in world.mission_route_index.size():
		var state: int = world.mission_route_index[route]
		var at: int = route * ROUTE
		var waypoint: int = state & (ROUTE_HALTED - 1)
		if state < 0 or waypoint >= record[at + MissionLoad.Route.COUNT]:
			continue
		var lead: int = _lead(world, record[at + MissionLoad.Route.GROUP])
		if lead < 0:
			continue
		var halt: int = record[at + MissionLoad.Route.HALT]
		if halt > 0:
			cost += world.hp.size()
			var near: bool = _enemy_near(world, lead, halt)
			if near and state & ROUTE_HALTED == 0:
				world.mission_route_index[route] = state | ROUTE_HALTED
				_drive(world, route, -1)
				continue
			if near:
				continue
			if state & ROUTE_HALTED != 0:
				world.mission_route_index[route] = waypoint
				_drive(world, route, waypoint)
				continue
		var tile: int = (record[at + MissionLoad.Route.FIRST] + waypoint) * 2
		var dx: int = world.pos_x[lead] - _centre(world.mission_route_tiles[tile])
		var dy: int = world.pos_y[lead] - _centre(world.mission_route_tiles[tile + 1])
		var reach: int = record[at + MissionLoad.Route.WAYPOINT]
		if dx * dx + dy * dy <= reach * reach:
			world.mission_route_index[route] = waypoint + 1
			if waypoint + 1 < record[at + MissionLoad.Route.COUNT]:
				_drive(world, route, waypoint + 1)
	return cost


static func _centre(tile: int) -> int:
	return tile * World.MILLI_PER_TILE + World.TILE_CENTRE


## The row of `group`'s lowest-id living LIVE member (its stretch is ascending), or -1.
static func _lead(world: World, group: int) -> int:
	var first: int = world.mission_groups[group * Mission.GROUP + MissionLoad.Group.FIRST]
	for slot: int in range(first, first + world.mission_group_size[group]):
		if world.mission_member_state[slot] != MissionGroupDef.MemberState.LIVE:
			continue
		var row: int = world.index_of(world.mission_member_id[slot])
		if row >= 0 and world.hp[row] > 0:
			return row
	return -1


## Whether a living row of a player other than `lead`'s owner stands within `reach` of it.
static func _enemy_near(world: World, lead: int, reach: int) -> bool:
	var own: int = world.owner[lead]
	var alive: PackedInt32Array = world.hp
	var owners: PackedInt32Array = world.owner
	var xs: PackedInt32Array = world.pos_x
	var ys: PackedInt32Array = world.pos_y
	var x: int = xs[lead]
	var y: int = ys[lead]
	var limit: int = reach * reach
	for other: int in alive.size():
		if alive[other] <= 0 or owners[other] == 0 or owners[other] == own:
			continue
		var dx: int = xs[other] - x
		var dy: int = ys[other] - y
		if dx * dx + dy * dy <= limit:
			return true
	return false


## One order for route `route`'s living rows: a MOVE to `waypoint`, or a STOP for -1. Allocates the
## row list at event cadence (a transition).
static func _drive(world: World, route: int, waypoint: int) -> void:
	var at: int = route * ROUTE
	var record: PackedInt32Array = world.mission_routes
	var group: int = record[at + MissionLoad.Route.GROUP]
	var first: int = world.mission_groups[group * Mission.GROUP + MissionLoad.Group.FIRST]
	var rows: PackedInt32Array = PackedInt32Array()
	for slot: int in range(first, first + world.mission_group_size[group]):
		if world.mission_member_state[slot] != MissionGroupDef.MemberState.LIVE:
			continue
		var row: int = world.index_of(world.mission_member_id[slot])
		if row >= 0 and world.hp[row] > 0 and not Deploy.setting_up(world, row):
			rows.append(row)  # alloc-ok: a transition.
	if waypoint < 0:
		MissionActions.point_order(world, rows, World.Order.IDLE, 0, 0)
		return
	var tile: int = (record[at + MissionLoad.Route.FIRST] + waypoint) * 2
	var x: int = _centre(world.mission_route_tiles[tile])
	var y: int = _centre(world.mission_route_tiles[tile + 1])
	MissionActions.point_order(world, rows, World.Order.MOVE, x, y)


## Whether `id` is a LIVE member of a LOCKED group (a convoy the player cannot command, P725): a
## binary search per locked group's ascending stretch.
@warning_ignore("integer_division")
static func locked(world: World, id: int) -> bool:
	var groups: PackedInt32Array = world.mission_groups
	for group: int in groups.size() / Mission.GROUP:
		if (
			groups[group * Mission.GROUP + MissionLoad.Group.FLAGS] & MissionGroupDef.Flag.LOCKED
			== 0
		):
			continue
		if Mission.member_slot(world, group, id) >= 0:
			return true
	return false


## `command` without the ids of LOCKED rows (see `locked`): the same Command when it names none of
## them (no allocation), a copy with the others when it names some, null when it names only them.
static func unlocked(world: World, command: Command) -> Command:
	if command == null or command.unit_ids.is_empty() or world.mission_groups.is_empty():
		return command
	var hit: bool = false
	for id: int in command.unit_ids:
		hit = hit or locked(world, id)
	if not hit:
		return command
	var kept: PackedInt32Array = PackedInt32Array()  # Event cadence: a Command naming a convoy.
	for id: int in command.unit_ids:
		if not locked(world, id):
			kept.append(id)  # alloc-ok
	if kept.is_empty():
		return null
	var copy: Command = Command.new()
	copy.tick = command.tick
	copy.player_id = command.player_id
	copy.sequence = command.sequence
	copy.type = command.type
	copy.unit_ids = kept
	copy.target_x = command.target_x
	copy.target_y = command.target_y
	copy.target_id = command.target_id
	copy.payload = command.payload.duplicate()
	return copy
