class_name MissionLoad
extends RefCounted
## The mission loader (ADR 0056 sections 1, 3 and 9, P701): copies a MissionRulesDef that
## MissionRules.problems accepted into the World's mission tables, once, on the main thread, and
## writes the ids of the scenario spawns that name a group into the member table. Pure static
## helpers that keep nothing. Each def record is one stretch of a flat int table: the enums below
## name its fields, and their last entry, STRIDE, is the record size. A reference that names no
## def is -1.

## An area: its tiles x0..x1 - 1 and y0..y1 - 1.
enum Area { X0, Y0, X1, Y1, STRIDE }
## A group: its owner, MissionGroupDef.Flag bits, and its stretch of the member table.
enum Group { OWNER, FLAGS, FIRST, CAP, STRIDE }
## An objective. LIST_FIRST and LIST_COUNT name entries of `mission_obj_list` (VISIT's areas,
## DELIVER's items). FLAGS: ObjFlag bits.
enum Obj {
	ROLE,
	KIND,
	HIDDEN,
	OWNER,
	FLAGS,
	AREA,
	GROUP,
	TYPE,
	COUNT,
	TICKS,
	AMOUNT,
	REACH,
	WATCHER,
	SITE,
	LIST_FIRST,
	LIST_COUNT,
	STRIDE,
}
enum ObjFlag { BUILDINGS_ONLY = 1, CONSECUTIVE = 2 }
## A trigger; its actions are `mission_actions` records ACTION_FIRST.. + ACTION_COUNT - 1.
enum Trig {
	CONDITION,
	TICK,
	PLAYER,
	TYPE,
	COUNT,
	AREA,
	GROUP,
	OBJECTIVE,
	STATE,
	FLAG,
	SITE,
	ITEM,
	ITEM_STATE,
	AFTER,
	DELAY,
	REPEAT,
	MAX_FIRES,
	ACTION_FIRST,
	ACTION_COUNT,
	STRIDE,
}
## An action; a SPAWN's blocks are `mission_spawns` records SPAWN_FIRST.. + SPAWN_COUNT - 1.
enum Act {
	KIND,
	GROUP,
	TILE_X,
	TILE_Y,
	TARGET_X,
	TARGET_Y,
	ORDER,
	PLAYER,
	AREA,
	INDEX,
	VALUE,
	OBJECTIVE,
	OBJECTIVE_OP,
	TYPE,
	SITE,
	ROUTE,
	SPAWN_FIRST,
	SPAWN_COUNT,
	STRIDE,
}
## A route (P725): its group, its first waypoint entry in `mission_route_tiles` (x, y pairs), the
## waypoint count, the waypoint reach and the halt reach (milli-tiles).
enum Route { GROUP, FIRST, COUNT, WAYPOINT, HALT, STRIDE }
## A SPAWN action's block: the type index, the units, the columns and the spacing (milli-tiles).
enum Spawn { TYPE, COUNT, COLUMNS, SPACING, STRIDE }
## A captive site (P720): the captive type, the rows held, the holding, guard and captive groups,
## the yard and extraction areas, the muster tile, the MissionCaptiveDef.Release bits and percent.
enum Site {
	TYPE,
	COUNT,
	HOLDING,
	GUARDS,
	YARD,
	MUSTER_X,
	MUSTER_Y,
	RELEASE,
	BREACH,
	EXTRACTION,
	GROUP,
	STRIDE,
}
## An item (P722): its cell, the find and pick reaches (milli-tiles), the carrier class bits, the
## taker player bits and the delivery area.
enum Item { CELL_X, CELL_Y, FIND, PICK, CLASSES, TAKERS, AREA, STRIDE }

## Fills the mission tables of a prepared `world` from `scenario.mission`, which
## MissionRules.problems accepted. `spawn_ids` holds, per entry of `scenario.spawns`, the first id
## it took and the id after its last (two ints per spawn). Group stretches follow the group order;
## each is sized for its spawns' rows and every SPAWN action that names it, and filled with the
## spawns' ids now.
@warning_ignore("integer_division")
static func copy(world: World, scenario: ScenarioDef, spawn_ids: PackedInt32Array) -> void:
	var mission: MissionRulesDef = scenario.mission
	world.mission_period = mission.check_period_ticks
	world.mission_player = scenario.local_player
	var area_ids: Array[StringName] = []
	for area: MissionAreaDef in mission.areas:
		area_ids.append(area.id)
		var start: Vector2i = area.origin_tile
		var end: Vector2i = start + area.size_tiles
		world.mission_areas.append_array([start.x, start.y, end.x, end.y])  # alloc-ok
	var group_ids: Array[StringName] = []
	for group: MissionGroupDef in mission.groups:
		group_ids.append(group.id)
	var objective_ids: Array[StringName] = []
	for objective: MissionObjectiveDef in mission.objectives:
		objective_ids.append(objective.id)
	var site_ids: Array[StringName] = []
	for site: MissionCaptiveDef in mission.captives:
		site_ids.append(site.id)
	var item_ids: Array[StringName] = []
	for item: MissionItemDef in mission.items:
		item_ids.append(item.id)
		_copy_item(world, item, area_ids)
	_copy_groups(world, scenario, spawn_ids, group_ids)
	var route_ids: Array[StringName] = []
	for route: MissionRouteDef in mission.routes:
		route_ids.append(route.id)
		var first: int = world.mission_route_tiles.size() / 2
		for tile: Vector2i in route.tiles:
			world.mission_route_tiles.append_array([tile.x, tile.y])  # alloc-ok
		var record: Array = [  # alloc-ok
			group_ids.find(route.group),
			first,
			route.tiles.size(),
			route.waypoint_reach,
			route.halt_reach,
		]
		world.mission_routes.append_array(record)
	for site: MissionCaptiveDef in mission.captives:
		_copy_site(world, site, area_ids, group_ids)
	for objective: MissionObjectiveDef in mission.objectives:
		_copy_objective(world, objective, [area_ids, group_ids, site_ids, item_ids])  # alloc-ok
	var trigger_ids: Array[StringName] = []
	for trigger: MissionTriggerDef in mission.triggers:
		trigger_ids.append(trigger.id)
	for trigger: MissionTriggerDef in mission.triggers:
		var ids: Array = [
			area_ids, group_ids, objective_ids, trigger_ids, site_ids, item_ids, route_ids  # alloc-ok
		]
		_copy_trigger(world, trigger, ids)
	var players: int = world.player_count + 1
	for entry: int in mission.forbidden_players.size():
		var type: int = world.type_ids.find(mission.forbidden_types[entry])
		var player: int = mission.forbidden_players[entry]
		world.mission_forbidden.append_array([player, type])  # alloc-ok
		world.mission_allowed[player * world.type_ids.size() + type] = 0
	_size_state(world, mission, players)


## The group records and the member table: the spawns' ids in scenario order, the slots of the
## SPAWN actions and the captive sites after them (id 0, filled by P703 and `_copy_site`), every
## member LIVE.
static func _copy_groups(
	world: World, scenario: ScenarioDef, spawn_ids: PackedInt32Array, group_ids: Array[StringName]
) -> void:
	var first: int = 0
	for group: int in group_ids.size():
		var members: PackedInt32Array = PackedInt32Array()  # alloc-ok
		for spawn: int in scenario.spawns.size():
			if scenario.spawns[spawn] != null and scenario.spawns[spawn].group == group_ids[group]:
				for id: int in range(spawn_ids[spawn * 2], spawn_ids[spawn * 2 + 1]):
					members.append(id)
		var cap: int = members.size()
		for trigger: MissionTriggerDef in scenario.mission.triggers:
			for action: MissionActionDef in trigger.actions:
				if action.kind == MissionActionDef.Kind.SPAWN and action.group == group_ids[group]:
					for block: SpawnDef in action.spawns:
						cap += block.count
		for site: MissionCaptiveDef in scenario.mission.captives:
			cap += site.count if site.group == group_ids[group] else 0
		var def: MissionGroupDef = scenario.mission.groups[group]
		world.mission_groups.append_array([def.owner, def.flags, first, cap])  # alloc-ok
		world.mission_group_size.append(members.size())
		world.mission_member_id.append_array(members)
		world.mission_member_id.resize(first + cap)  # The SPAWN slots: id 0 until filled.
		first += cap
	world.mission_member_state.resize(first)  # All MemberState.LIVE (0).


## `ids` holds the area, group, site and item ids, in that order.
static func _copy_objective(world: World, objective: MissionObjectiveDef, ids: Array) -> void:
	var area_ids: Array[StringName] = ids[0]
	var flags: int = int(objective.buildings_only) * ObjFlag.BUILDINGS_ONLY
	flags += int(objective.consecutive) * ObjFlag.CONSECUTIVE
	var list_first: int = world.mission_obj_list.size()
	if objective.kind == MissionObjectiveDef.Kind.VISIT:
		for area: StringName in objective.areas:
			world.mission_obj_list.append(area_ids.find(area))
	elif objective.kind == MissionObjectiveDef.Kind.DELIVER:
		for item: StringName in objective.items:
			world.mission_obj_list.append(ids[3].find(item))
	(
		world
		. mission_objectives
		. append_array(
			[
				objective.role,
				objective.kind,
				int(objective.starts_hidden),
				objective.owner,
				flags,
				area_ids.find(objective.area),
				ids[1].find(objective.group),
				world.type_ids.find(objective.unit_type),
				objective.count,
				objective.ticks,
				objective.amount,
				objective.reach,
				objective.watcher,
				ids[2].find(objective.site),
				list_first,
				world.mission_obj_list.size() - list_first,
			]
		)
	)
	var hidden: bool = objective.starts_hidden
	world.mission_obj_state.append(
		MissionObjectiveDef.State.HIDDEN if hidden else MissionObjectiveDef.State.ACTIVE
	)


## `ids` holds the area, group, objective, trigger, site and item ids, in that order.
@warning_ignore("integer_division")
static func _copy_trigger(world: World, trigger: MissionTriggerDef, ids: Array) -> void:
	(
		world
		. mission_triggers
		. append_array(
			[
				trigger.condition,
				trigger.tick,
				trigger.player,
				world.type_ids.find(trigger.unit_type),
				trigger.count,
				ids[0].find(trigger.area),
				ids[1].find(trigger.group),
				ids[2].find(trigger.objective),
				trigger.objective_state,
				trigger.flag,
				ids[4].find(trigger.site),
				ids[5].find(trigger.item),
				trigger.item_state,
				ids[3].find(trigger.after),
				trigger.delay_ticks,
				trigger.repeat,
				trigger.max_fires,
				world.mission_actions.size() / Act.STRIDE,
				trigger.actions.size(),
			]
		)
	)
	for action: MissionActionDef in trigger.actions:
		(
			world
			. mission_actions
			. append_array(
				[  # alloc-ok
					action.kind,
					ids[1].find(action.group),
					action.tile.x,
					action.tile.y,
					action.target_tile.x,
					action.target_tile.y,
					action.order,
					action.player,
					ids[0].find(action.area),
					action.index,
					action.value,
					ids[2].find(action.objective),
					action.objective_op,
					world.type_ids.find(action.unit_type),
					ids[4].find(action.site),
					ids[6].find(action.route),
					world.mission_spawns.size() / Spawn.STRIDE,
					action.spawns.size(),
				]
			)
		)
		for block: SpawnDef in action.spawns:
			world.mission_spawns.append_array(
				[world.type_ids.find(block.unit.type_id), block.count, block.columns, block.spacing]  # alloc-ok
			)


## A site's record, and one passenger record per captive in the holding building (the first member
## of its group), owned by the local player, at the type's full hp, with a fresh id that joins the
## captive group (ADR 0056 section 6). MissionRules keeps the table's room and the slots enough.
static func _copy_site(
	world: World, site: MissionCaptiveDef, area_ids: Array[StringName], groups: Array[StringName]
) -> void:
	var type: int = world.type_ids.find(site.unit_type)
	var holding: int = groups.find(site.holding_group)
	var group: int = groups.find(site.group)
	(
		world
		. mission_sites
		. append_array(
			[  # alloc-ok
				type,
				site.count,
				holding,
				groups.find(site.guard_group),
				area_ids.find(site.yard),
				site.muster_tile.x,
				site.muster_tile.y,
				site.release,
				site.breach_percent,
				area_ids.find(site.extraction),
				group,
			]
		)
	)
	var carrier: int = world.mission_member_id[world.mission_groups[
		holding * Group.STRIDE + Group.FIRST
	]]
	var first: int = world.mission_groups[group * Group.STRIDE + Group.FIRST]
	for _captive: int in site.count:
		var at: int = world.pass_count
		world.pass_carrier[at] = carrier
		world.pass_id[at] = world.next_id
		world.pass_type[at] = type
		world.pass_hp[at] = world.type_max_hp[type]
		world.pass_owner[at] = world.mission_player
		world.pass_count += 1
		world.mission_member_id[first + world.mission_group_size[group]] = world.next_id
		world.mission_group_size[group] += 1
		world.next_id += 1


## An item's record and its state: LYING at its cell's centre, no holder, found by its takers
## when it `starts_found`.
static func _copy_item(world: World, item: MissionItemDef, area_ids: Array[StringName]) -> void:
	(
		world
		. mission_items
		. append_array(
			[  # alloc-ok
				item.cell.x,
				item.cell.y,
				item.find_reach,
				item.pick_reach,
				item.carrier_classes,
				item.takers,
				area_ids.find(item.delivery),
			]
		)
	)
	world.mission_item_state.append(MissionItemDef.State.LYING)
	world.mission_item_x.append(item.cell.x * World.MILLI_PER_TILE + World.TILE_CENTRE)
	world.mission_item_y.append(item.cell.y * World.MILLI_PER_TILE + World.TILE_CENTRE)
	world.mission_item_holder.append(0)
	world.mission_item_found.append(item.takers if item.starts_found else 0)


## The state that is not a def's copy: per objective its progress and start tick, per trigger its
## fires and last tick, the flags, the message ring (id -1: empty), per site its freed tick (-1:
## held) and the derived area counts.
static func _size_state(world: World, mission: MissionRulesDef, players: int) -> void:
	world.mission_obj_progress.resize(mission.objectives.size())
	world.mission_obj_start.resize(mission.objectives.size())
	world.mission_trig_fires.resize(mission.triggers.size())
	world.mission_trig_last.resize(mission.triggers.size())
	world.mission_flags.resize(MissionRulesDef.FLAGS_MAX)
	world.mission_msg_id.resize(MissionRulesDef.MESSAGE_RING)
	world.mission_msg_id.fill(-1)
	world.mission_msg_tick.resize(MissionRulesDef.MESSAGE_RING)
	world.mission_area_count.resize(mission.areas.size() * players)
	world.mission_site_freed.resize(mission.captives.size())
	world.mission_site_freed.fill(-1)
	world.mission_route_index.resize(mission.routes.size())
	world.mission_route_index.fill(-1)  # Not started (P725).
	for objective: MissionObjectiveDef in mission.objectives:
		if objective.kind == MissionObjectiveDef.Kind.PLANT:  # Size 0 without a PLANT (P723).
			var targets: int = mission.objectives.size() * MissionRulesDef.PLANT_TARGETS_MAX
			world.mission_plant_progress.resize(targets)
			break
	for objective: MissionObjectiveDef in mission.objectives:
		if objective.kind == MissionObjectiveDef.Kind.CLAIM:  # Size 0 without a CLAIM (P724).
			var claims: int = mission.objectives.size() * MissionRulesDef.CLAIM_TARGETS_MAX
			world.mission_claim_progress.resize(claims)
			break
