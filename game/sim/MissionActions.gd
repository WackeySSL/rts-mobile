class_name MissionActions
extends RefCounted
## The mission's actions (ADR 0056 sections 5 and 10, plan row P703), run by a firing trigger in
## list order. An action that cannot act (a dead group, a full table, a closed type) does nothing,
## and the trigger still counts as fired. Nothing here reads a Resource, a clock or a random number.
##
## - SPAWN: each block's units appear from the arrival tile as a scenario spawn places them
##   (columns and spacing, no jitter), owned by the group's owner, and join the group's next member
##   slots; a unit with no slot left counts `spawn_refused`, as a full row table does. The new rows
##   get the arrival order (MOVE or ATTACK_MOVE to the target tile), written as a MOVE Command
##   writes it (`point_order`).
## - ORDER: the group's LIVE rows take MOVE, ATTACK_MOVE or STOP (IDLE) to the target tile. A group
##   of the local player is never ordered (MissionRules refuses it; this checks again).
## - REVEAL: the area's cells turn explored for the player, and its fog block is flagged for a full
##   redraw (`dirty_full`, the version), as an overflowing stamp flags it.
## - MESSAGE: the message index joins the ring of `MissionRulesDef.MESSAGE_RING` (id, tick) slots,
##   oldest first: into the first empty slot (id -1), or the oldest leaves and the rest shift.
## - SET_FLAG: the flag takes the value. OBJECTIVE: activate (Mission.activate), complete or fail
##   an objective that is not DONE or FAILED. CREDITS: the player gains the amount (never below 0).
##   ALLOW: the player's type opens (1) or closes (0). END: the mission ends now, won (1) or lost.
## - RELEASE: the site's captives are freed now, whatever its rules say (Mission.free_site, P720).
## - ROUTE: the route starts (again) at its first waypoint (MissionRoutes.start_route, P725).

const ACT: int = MissionLoad.Act.STRIDE
const SPAWN: int = MissionLoad.Spawn.STRIDE


static func run(world: World, action: int) -> void:
	var at: int = action * ACT
	var record: PackedInt32Array = world.mission_actions
	var value: int = record[at + MissionLoad.Act.VALUE]
	var player: int = record[at + MissionLoad.Act.PLAYER]
	match record[at + MissionLoad.Act.KIND]:
		MissionActionDef.Kind.SPAWN:
			_spawn(world, action)
		MissionActionDef.Kind.ORDER:
			_order(world, action)
		MissionActionDef.Kind.REVEAL:
			_reveal(world, player, record[at + MissionLoad.Act.AREA])
		MissionActionDef.Kind.MESSAGE:
			_message(world, record[at + MissionLoad.Act.INDEX])
		MissionActionDef.Kind.SET_FLAG:
			world.mission_flags[record[at + MissionLoad.Act.INDEX]] = value
		MissionActionDef.Kind.OBJECTIVE:
			_objective(
				world,
				record[at + MissionLoad.Act.OBJECTIVE],
				record[at + MissionLoad.Act.OBJECTIVE_OP]
			)
		MissionActionDef.Kind.CREDITS:
			if player >= 0 and player < world.credits.size():
				world.credits[player] = maxi(world.credits[player] + value, 0)
		MissionActionDef.Kind.ALLOW:
			var type: int = record[at + MissionLoad.Act.TYPE]
			var entry: int = player * world.type_ids.size() + type
			if type >= 0 and entry < world.mission_allowed.size():
				world.mission_allowed[entry] = 1 if value != 0 else 0
		MissionActionDef.Kind.END:
			Mission.end_match(world, value != 0)
		MissionActionDef.Kind.RELEASE:
			Mission.free_site(world, record[at + MissionLoad.Act.SITE])
		MissionActionDef.Kind.ROUTE:
			MissionRoutes.start_route(world, record[at + MissionLoad.Act.ROUTE])


## MOVE and ATTACK_MOVE (a formation slot round the point), or IDLE (STOP: stand where they are),
## for `rows`, as Sim's MOVE and STOP Commands write them.
static func point_order(world: World, rows: PackedInt32Array, order: int, x: int, y: int) -> void:
	if rows.is_empty():
		return
	if order == World.Order.IDLE:
		for row: int in rows:
			world.order[row] = World.Order.IDLE
			world.goal_x[row] = world.pos_x[row]
			world.goal_y[row] = world.pos_y[row]
			world.group_cell[row] = -1
			world.order_target[row] = 0
			world.target[row] = 0
		Movement.reset_nav(world, rows, World.NavMode.NONE)
	else:
		Formation.assign(world, rows, x, y)
		for row: int in rows:
			world.order[row] = order
		Movement.reset_nav(world, rows, World.NavMode.DIRECT)
	Harvest.release(world, rows)
	Carry.release(world, rows)


@warning_ignore("integer_division")
static func _spawn(world: World, action: int) -> void:
	var at: int = action * ACT
	var record: PackedInt32Array = world.mission_actions
	var group: int = record[at + MissionLoad.Act.GROUP]
	if group < 0:
		return
	var groups: PackedInt32Array = world.mission_groups
	var owner: int = groups[group * Mission.GROUP + MissionLoad.Group.OWNER]
	var first: int = groups[group * Mission.GROUP + MissionLoad.Group.FIRST]
	var cap: int = groups[group * Mission.GROUP + MissionLoad.Group.CAP]
	var start_x: int = (
		record[at + MissionLoad.Act.TILE_X] * World.MILLI_PER_TILE + World.TILE_CENTRE
	)
	var start_y: int = (
		record[at + MissionLoad.Act.TILE_Y] * World.MILLI_PER_TILE + World.TILE_CENTRE
	)
	var rows: PackedInt32Array = PackedInt32Array()  # Event cadence: one SPAWN action.
	var block_first: int = record[at + MissionLoad.Act.SPAWN_FIRST]
	for block: int in range(block_first, block_first + record[at + MissionLoad.Act.SPAWN_COUNT]):
		var spawns: PackedInt32Array = world.mission_spawns
		var type: int = spawns[block * SPAWN + MissionLoad.Spawn.TYPE]
		var columns: int = maxi(spawns[block * SPAWN + MissionLoad.Spawn.COLUMNS], 1)
		var spacing: int = spawns[block * SPAWN + MissionLoad.Spawn.SPACING]
		for slot: int in spawns[block * SPAWN + MissionLoad.Spawn.COUNT]:
			var size: int = world.mission_group_size[group]
			if size >= cap:
				world.spawn_refused += 1
				continue
			var x: int = start_x + (slot % columns) * spacing
			var y: int = start_y + (slot / columns) * spacing
			var id: int = world.add_unit(owner, type, x, y)
			if id == 0:
				continue
			world.mission_member_id[first + size] = id
			world.mission_group_size[group] = size + 1
			rows.append(world.unit_count() - 1)  # alloc-ok
	var order: int = record[at + MissionLoad.Act.ORDER]
	point_order(world, rows, order, _target_x(record, at), _target_y(record, at))


static func _order(world: World, action: int) -> void:
	var at: int = action * ACT
	var record: PackedInt32Array = world.mission_actions
	var group: int = record[at + MissionLoad.Act.GROUP]
	if group < 0:
		return
	var groups: PackedInt32Array = world.mission_groups
	if groups[group * Mission.GROUP + MissionLoad.Group.OWNER] == world.mission_player:
		return
	var first: int = groups[group * Mission.GROUP + MissionLoad.Group.FIRST]
	var rows: PackedInt32Array = PackedInt32Array()  # Event cadence: one ORDER action.
	for slot: int in range(first, first + world.mission_group_size[group]):
		if world.mission_member_state[slot] != MissionGroupDef.MemberState.LIVE:
			continue
		var row: int = world.index_of(world.mission_member_id[slot])
		# A vehicle in set-up takes no orders (`Deploy.setting_up`, ADR 0063 section 3).
		if row >= 0 and world.hp[row] > 0 and not Deploy.setting_up(world, row):
			rows.append(row)  # alloc-ok
	var order: int = record[at + MissionLoad.Act.ORDER]
	point_order(world, rows, order, _target_x(record, at), _target_y(record, at))


static func _reveal(world: World, player: int, area: int) -> void:
	var fog: FogGrid = world.fog
	if area < 0 or player < 1 or player > fog.player_count:
		return
	var areas: PackedInt32Array = world.mission_areas
	var base: int = area * Mission.AREA
	var block: int = (player - 1) * fog.cells
	for y: int in range(areas[base + MissionLoad.Area.Y0], areas[base + MissionLoad.Area.Y1]):
		for x: int in range(areas[base + MissionLoad.Area.X0], areas[base + MissionLoad.Area.X1]):
			fog.explored[block + y * fog.cols + x] = 1
	fog.dirty_full[player - 1] = 1
	fog.version[player - 1] += 1


static func _message(world: World, index: int) -> void:
	var ids: PackedInt32Array = world.mission_msg_id
	var ticks: PackedInt32Array = world.mission_msg_tick
	var slot: int = ids.find(-1)
	if slot < 0:
		for move: int in range(1, ids.size()):
			ids[move - 1] = ids[move]
			ticks[move - 1] = ticks[move]
		slot = ids.size() - 1
	ids[slot] = index
	ticks[slot] = world.tick


static func _objective(world: World, objective: int, op: int) -> void:
	if objective < 0:
		return
	var state: int = world.mission_obj_state[objective]
	if state == MissionObjectiveDef.State.DONE or state == MissionObjectiveDef.State.FAILED:
		return
	match op:
		MissionActionDef.ObjectiveOp.ACTIVATE:
			Mission.activate(world, objective)
		MissionActionDef.ObjectiveOp.COMPLETE:
			world.mission_obj_state[objective] = MissionObjectiveDef.State.DONE
		MissionActionDef.ObjectiveOp.FAIL:
			world.mission_obj_state[objective] = MissionObjectiveDef.State.FAILED


static func _target_x(record: PackedInt32Array, at: int) -> int:
	return record[at + MissionLoad.Act.TARGET_X] * World.MILLI_PER_TILE + World.TILE_CENTRE


static func _target_y(record: PackedInt32Array, at: int) -> int:
	return record[at + MissionLoad.Act.TARGET_Y] * World.MILLI_PER_TILE + World.TILE_CENTRE


## The win's bonus close (Mission's header, P892): each ACTIVE BONUS of a NOT_PRIMARY kind is
## checked once more, then DONE unless that check failed it. No allocation.
static func close_bonuses(world: World) -> void:
	var states: PackedInt32Array = world.mission_obj_state
	var record: PackedInt32Array = world.mission_objectives
	for objective: int in states.size():
		var at: int = objective * Mission.OBJ
		if (
			states[objective] != MissionObjectiveDef.State.ACTIVE
			or record[at + MissionLoad.Obj.ROLE] != MissionObjectiveDef.Role.BONUS
			or not MissionRules.NOT_PRIMARY_KINDS.has(record[at + MissionLoad.Obj.KIND])
		):
			continue
		Mission.check_objective(world, objective)
		if world.mission_obj_state[objective] == MissionObjectiveDef.State.ACTIVE:
			world.mission_obj_state[objective] = MissionObjectiveDef.State.DONE
