class_name MissionRules
extends RefCounted
## The data rules of a mission (ADR 0056 sections 3 to 5, 10 and 12, P701b): pure checks of a
## scenario's MissionRulesDef, no World. WorldLoad loads a mission only when `problems` is empty
## (P701c), so MissionLoad's copy may trust every index. The rules that need a path search (an
## area a ground unit can reach) or the text table are the mission data test's (P713).

## The objective kinds that name a group, and those that name an area.
const GROUP_KINDS: Array[int] = [
	MissionObjectiveDef.Kind.DESTROY_GROUP,
	MissionObjectiveDef.Kind.KEEP_GROUP,
	MissionObjectiveDef.Kind.PLANT,
	MissionObjectiveDef.Kind.UNSEEN,
	MissionObjectiveDef.Kind.CLAIM
]
const AREA_KINDS: Array[int] = [
	MissionObjectiveDef.Kind.HOLD_AREA,
	MissionObjectiveDef.Kind.REACH_AREA,
	MissionObjectiveDef.Kind.AREA_LOST
]
## Kinds that can only fail or be a bonus, and the two that only fail (ADR 0056 section 4).
const NOT_PRIMARY_KINDS: Array[int] = [
	MissionObjectiveDef.Kind.KEEP_GROUP, MissionObjectiveDef.Kind.UNSEEN
]
const FAIL_KINDS: Array[int] = [
	MissionObjectiveDef.Kind.TIME_LIMIT, MissionObjectiveDef.Kind.AREA_LOST
]
const FLAG_BITS: int = MissionGroupDef.Flag.AI_KEEP | MissionGroupDef.Flag.LOCKED


## One line per broken rule, empty when the mission (or a scenario with none) is fine.
static func problems(scenario: ScenarioDef) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if scenario == null or scenario.mission == null:
		return out
	var mission: MissionRulesDef = scenario.mission
	var players: int = maxi(scenario.player_count, 0)
	for spawn: SpawnDef in scenario.spawns:
		if spawn != null:
			players = maxi(players, spawn.owner)
	if scenario.local_player < 1 or scenario.local_player > players:
		out.append("local_player %d is not a player" % scenario.local_player)
	if mission.check_period_ticks < 1 or mission.check_period_ticks > mission.CHECK_PERIOD_MAX:
		out.append("check_period_ticks %d is outside 1..15" % mission.check_period_ticks)
	var areas: Array[StringName] = _ids(mission.areas, mission.AREAS_MAX, "area", out)
	var groups: Array[StringName] = _ids(mission.groups, mission.GROUPS_MAX, "group", out)
	var objectives: Array[StringName] = _ids(mission.objectives, 0, "objective", out)
	var triggers: Array[StringName] = _ids(mission.triggers, 0, "trigger", out)
	var sites: Array[StringName] = _ids(mission.captives, mission.SITES_MAX, "site", out)
	var items: Array[StringName] = _ids(mission.items, mission.ITEMS_MAX, "item", out)
	var routes: Array[StringName] = _ids(mission.routes, mission.ROUTES_MAX, "route", out)
	var types: Array[StringName] = _types(scenario)
	var size: Vector2i = (
		scenario.map.size_tiles() if scenario.map != null else scenario.map_size_tiles
	)
	for area: MissionAreaDef in mission.areas:
		var end: Vector2i = area.origin_tile + area.size_tiles
		var inside: bool = area.origin_tile.x >= 0 and area.origin_tile.y >= 0
		if not inside or end.x > size.x or end.y > size.y:
			out.append("area %s is not inside the map" % area.id)
		elif area.size_tiles.x < 1 or area.size_tiles.y < 1:
			out.append("area %s is empty" % area.id)
	for group: MissionGroupDef in mission.groups:
		if group.owner < 0 or group.owner > players or (group.flags & ~FLAG_BITS) != 0:
			out.append("group %s has a bad owner or flags" % group.id)
	var members: int = 0
	for spawn: SpawnDef in scenario.spawns:
		if spawn != null and spawn.group != &"":
			members += spawn.count
			var at: int = groups.find(spawn.group)
			if at < 0 or mission.groups[at].owner != spawn.owner:
				out.append("a spawn names group %s of another owner or none" % spawn.group)
	var held: int = 0
	for site: MissionCaptiveDef in mission.captives:
		_check_site(scenario, site, [areas, groups, types], out)  # alloc-ok
		members += site.count if site != null else 0
		held += site.count if site != null else 0
	var cap: int = scenario.rules.passenger_cap if scenario.rules != null else 0
	if held > cap:
		out.append("%d captives, more than passenger_cap %d" % [held, cap])
	for route: MissionRouteDef in mission.routes:
		_check_route(scenario, route, groups, out)
	for group: MissionGroupDef in mission.groups:
		var locked: bool = group != null and group.flags & MissionGroupDef.Flag.LOCKED != 0
		if locked and group.owner != scenario.local_player:
			out.append("group %s is LOCKED but not the local player's" % group.id)
	for item: MissionItemDef in mission.items:
		_check_item(scenario, item, areas, out)
	for trigger: MissionTriggerDef in mission.triggers:
		var trigger_ids: Array = [areas, groups, objectives, triggers, types, sites, items]  # alloc-ok
		_check_trigger(trigger, trigger_ids, out)
		var group_seen: bool = trigger.condition == MissionTriggerDef.Condition.GROUP_SEEN
		if (
			group_seen
			and (not groups.has(trigger.group) or trigger.player < 1 or trigger.player > players)
		):
			out.append("trigger %s watches no group or from no player" % trigger.id)
		for action: MissionActionDef in trigger.actions:
			var ids: Array = [areas, groups, objectives, types, sites]  # alloc-ok
			_check_action(scenario, players, action, ids, out)
			if action != null and action.kind == MissionActionDef.Kind.ROUTE:
				if not routes.has(action.route):
					out.append("a ROUTE action names no route or an unknown one")
			if action != null and action.kind == MissionActionDef.Kind.SPAWN:
				for block: SpawnDef in action.spawns:
					members += block.count if block != null else 0
	if members > mission.MEMBERS_MAX:
		out.append("%d group members, more than 64" % members)
	for objective: MissionObjectiveDef in mission.objectives:
		_check_objective(objective, [areas, groups, types], out)  # alloc-ok
		if objective != null and not _known(sites, objective.site):
			out.append("objective %s names an unknown site" % objective.id)
		elif objective != null and objective.kind == MissionObjectiveDef.Kind.RESCUE:
			var at: int = sites.find(objective.site)
			if at < 0 or objective.count < 1 or objective.count > mission.captives[at].count:
				out.append("objective %s rescues no site, or more than it holds" % objective.id)
		if objective != null:
			_check_watch_and_plant(scenario, players, objective, out)
		if objective != null and objective.kind == MissionObjectiveDef.Kind.DELIVER:
			var listed: int = objective.items.size()
			if objective.count < 1 or objective.count > listed:
				out.append("objective %s delivers fewer items than it counts" % objective.id)
			for item: StringName in objective.items:
				if not items.has(item):
					out.append("objective %s delivers an unknown item" % objective.id)
	if mission.forbidden_players.size() != mission.forbidden_types.size():
		out.append("forbidden_players and forbidden_types differ in size")
	else:
		for entry: int in mission.forbidden_players.size():
			var player: int = mission.forbidden_players[entry]
			if player < 1 or player > players or not types.has(mission.forbidden_types[entry]):
				out.append("forbidden entry %d names no player or type" % entry)
	if not _has_base(scenario) and not _keeps_force(scenario, groups):
		out.append("a mission with no base needs a KEEP_GROUP FAIL on the local player's group")
	return out


## UNSEEN's watcher is a player; PLANT names its planter type, plant ticks and damage above 0, and a
## count of 1 up to its group's members, at most PLANT_TARGETS_MAX (P723).
static func _check_watch_and_plant(
	scenario: ScenarioDef, players: int, objective: MissionObjectiveDef, out: PackedStringArray
) -> void:
	var label: String = "objective %s" % objective.id
	var kind: int = objective.kind
	if (
		kind == MissionObjectiveDef.Kind.UNSEEN
		and (objective.watcher < 1 or objective.watcher > players)
	):
		out.append(label + " is watched by no player")
	var own: bool = (
		kind == MissionObjectiveDef.Kind.UNSEEN or kind == MissionObjectiveDef.Kind.VISIT
	)
	if (
		own
		and objective.group != &""
		and _owner(scenario, objective.group) != scenario.local_player
	):
		out.append(label + " names a group that is not the local player's")
	if (
		kind == MissionObjectiveDef.Kind.VISIT
		and objective.group != &""
		and objective.unit_type != &""
	):
		out.append(label + " names both a group and a type")
	if kind == MissionObjectiveDef.Kind.CLAIM:
		_check_claim(scenario, objective, label, out)
	if kind != MissionObjectiveDef.Kind.PLANT:
		return
	var targets: int = _members(scenario, objective.group)
	if targets > MissionRulesDef.PLANT_TARGETS_MAX:
		out.append(label + " plants on more than 4 targets")
	if objective.count < 1 or objective.count > targets:
		out.append(label + " counts no charge, or more than its targets")
	var missing: bool = objective.unit_type == &"" or objective.ticks < 1
	if missing or objective.amount < 1 or objective.reach < 1:
		out.append(label + " has no planter type, plant ticks, charge damage or reach")


## CLAIM (P724): a neutral group (owner 0) of 1 to CLAIM_TARGETS_MAX members, every one an unarmed
## mobile ground unit (no building, no aircraft, no weapon: a neutral row sees the whole map and
## fires at players, who cannot attack it); a count of 1 up to them; a reach and claim ticks above
## 0.
static func _check_claim(
	scenario: ScenarioDef, objective: MissionObjectiveDef, label: String, out: PackedStringArray
) -> void:
	var targets: int = _members(scenario, objective.group)
	if _owner(scenario, objective.group) != 0:
		out.append(label + " claims a group that is not neutral")
	if targets > MissionRulesDef.CLAIM_TARGETS_MAX:
		out.append(label + " claims more than 8 targets")
	if objective.count < 1 or objective.count > targets:
		out.append(label + " counts no claim, or more than its targets")
	if objective.ticks < 1 or objective.reach < 1:
		out.append(label + " has no claim ticks or reach")
	var blocks: Array[SpawnDef] = []
	for spawn: SpawnDef in scenario.spawns:
		if spawn != null and spawn.group == objective.group:
			blocks.append(spawn)  # alloc-ok: a load-time check.
	for trigger: MissionTriggerDef in scenario.mission.triggers:
		if trigger == null:
			continue
		for action: MissionActionDef in trigger.actions:
			if action != null and action.group == objective.group:
				for block: SpawnDef in action.spawns:
					blocks.append(block)  # alloc-ok
	for block: SpawnDef in blocks:
		var unit: UnitDef = block.unit if block != null else null
		if (
			unit == null
			or unit is BuildingDef
			or unit.speed <= 0
			or unit.move_class == World.MoveClass.AIR
			or unit.weapon != null
		):
			out.append(
				label + " claims a building, an aircraft, an armed unit or one that cannot move"
			)
			return


## A route (P725): a known group, which is LOCKED when it is the local player's; 1 to 8 waypoint
## tiles on the map; a waypoint reach above 0 and a halt reach of 0 or more.
static func _check_route(
	scenario: ScenarioDef, route: MissionRouteDef, groups: Array[StringName], out: PackedStringArray
) -> void:
	if route == null:
		return
	var label: String = "route %s" % route.id
	var at: int = groups.find(route.group)
	if at < 0:
		out.append(label + " names no group")
	else:
		var group: MissionGroupDef = scenario.mission.groups[at]
		var free: bool = group.flags & MissionGroupDef.Flag.LOCKED == 0
		if group.owner == scenario.local_player and free:
			out.append(label + " drives a group of the local player that is not LOCKED")
	var size: Vector2i = (
		scenario.map.size_tiles() if scenario.map != null else scenario.map_size_tiles
	)
	var count: int = route.tiles.size()
	if count < 1 or count > MissionRulesDef.ROUTE_TILES_MAX:
		out.append(label + " has no waypoint or more than 8")
	for tile: Vector2i in route.tiles:
		if tile.x < 0 or tile.y < 0 or tile.x >= size.x or tile.y >= size.y:
			out.append(label + " has a waypoint off the map")
			break
	if route.waypoint_reach < 1 or route.halt_reach < 0:
		out.append(label + " has no waypoint reach or a negative halt reach")


## The owner of the group `id`, or -1.
static func _owner(scenario: ScenarioDef, id: StringName) -> int:
	for group: MissionGroupDef in scenario.mission.groups:
		if group != null and group.id == id:
			return group.owner
	return -1


## The members `group` can have: its spawns, its captive sites and its SPAWN actions' units.
static func _members(scenario: ScenarioDef, group: StringName) -> int:
	var members: int = 0
	for spawn: SpawnDef in scenario.spawns:
		members += spawn.count if spawn != null and spawn.group == group else 0
	for site: MissionCaptiveDef in scenario.mission.captives:
		members += site.count if site != null and site.group == group else 0
	for trigger: MissionTriggerDef in scenario.mission.triggers:
		if trigger == null:
			continue
		for action: MissionActionDef in trigger.actions:
			if (
				action == null
				or action.kind != MissionActionDef.Kind.SPAWN
				or action.group != group
			):
				continue
			for block: SpawnDef in action.spawns:
				members += block.count if block != null else 0
	return members


## The ids of `defs` (null entries reported), each set and unique; at most `cap` when above 0.
static func _ids(defs: Array, cap: int, label: String, out: PackedStringArray) -> Array[StringName]:
	var ids: Array[StringName] = []
	if cap > 0 and defs.size() > cap:
		out.append("%d %ss, more than %d" % [defs.size(), label, cap])
	for def: Resource in defs:
		var id: StringName = def.get(&"id") if def != null else &""
		if id == &"" or ids.has(id):
			out.append("%s %d has no id or a repeated one" % [label, ids.size()])  # alloc-ok
		ids.append(id)
	return ids


## `ids`: areas, groups and types.
static func _check_objective(
	objective: MissionObjectiveDef, ids: Array, out: PackedStringArray
) -> void:
	if objective == null:
		return
	var label: String = "objective %s" % objective.id
	var kind: int = objective.kind
	if GROUP_KINDS.has(kind) and not ids[1].has(objective.group):
		out.append(label + " names no group")
	if AREA_KINDS.has(kind) and not ids[0].has(objective.area):
		out.append(label + " names no area")
	if not _known(ids[0], objective.area) or not _known(ids[1], objective.group):
		out.append(label + " names an unknown area or group")
	if not _known(ids[2], objective.unit_type):
		out.append(label + " names an unknown type")
	if kind == MissionObjectiveDef.Kind.VISIT:
		var count: int = objective.areas.size()
		if count < 1 or count > MissionRulesDef.VISIT_AREAS_MAX:
			out.append(label + " visits no area or more than 8")
		for area: StringName in objective.areas:
			if not ids[0].has(area):
				out.append(label + " visits an unknown area")
	if NOT_PRIMARY_KINDS.has(kind) and objective.role == MissionObjectiveDef.Role.PRIMARY:
		out.append(label + " is a FAIL or BONUS kind")
	if FAIL_KINDS.has(kind) and objective.role != MissionObjectiveDef.Role.FAIL:
		out.append(label + " is a FAIL kind")
	if objective.count < 0 or objective.ticks < 0 or objective.amount < 0 or objective.reach < 0:
		out.append(label + " has a negative number")


## `ids`: areas, groups, objectives, triggers, types, sites and items.
static func _check_trigger(trigger: MissionTriggerDef, ids: Array, out: PackedStringArray) -> void:
	if trigger == null:
		return
	var label: String = "trigger %s" % trigger.id
	var known: bool = _known(ids[0], trigger.area) and _known(ids[1], trigger.group)
	known = known and _known(ids[2], trigger.objective) and _known(ids[4], trigger.unit_type)
	if not known or not _known(ids[3], trigger.after) or trigger.after == trigger.id:
		out.append(label + " names an unknown area, group, objective, type or trigger")
	if trigger.flag < 0 or trigger.flag >= MissionRulesDef.FLAGS_MAX:
		out.append(label + " names a flag outside 0..15")
	var freed: bool = trigger.condition == MissionTriggerDef.Condition.CAPTIVES_FREED
	if not _known(ids[5], trigger.site) or (freed and not ids[5].has(trigger.site)):
		out.append(label + " names no site or an unknown one")
	if trigger.condition == MissionTriggerDef.Condition.ITEM:
		var state: int = trigger.item_state
		if not ids[6].has(trigger.item) or state < MissionItemDef.State.CARRIED or state > 3:
			out.append(label + " watches no item, or no state of CARRIED, DELIVERED or FOUND")
	if trigger.delay_ticks < 0 or trigger.repeat < 0 or trigger.max_fires < 1:
		out.append(label + " has a negative delay or repeat, or no fire")


## `ids`: areas, groups, objectives, types and sites.
static func _check_action(
	scenario: ScenarioDef,
	players: int,
	action: MissionActionDef,
	ids: Array,
	out: PackedStringArray
) -> void:
	if action == null:
		out.append("an action is null")
		return
	var label: String = "action %d" % action.kind
	var mission: MissionRulesDef = scenario.mission
	var group: int = ids[1].find(action.group)
	if not _known(ids[0], action.area) or not _known(ids[1], action.group):
		out.append(label + " names an unknown area or group")
	if not _known(ids[2], action.objective) or not _known(ids[3], action.unit_type):
		out.append(label + " names an unknown objective or type")
	match action.kind:
		MissionActionDef.Kind.SPAWN:
			var moves: bool = action.order == World.Order.MOVE
			if (
				group < 0
				or action.spawns.is_empty()
				or not (moves or action.order == World.Order.ATTACK_MOVE)
			):
				out.append(label + " spawns no block, into no group or with no arrival order")
			for block: SpawnDef in action.spawns:
				if block == null or block.unit == null or block.unit is BuildingDef:
					out.append(label + " spawns no unit or a building")
				elif block.jitter != 0 or block.count < 1:
					out.append(label + " spawns with a jitter or no unit")
		MissionActionDef.Kind.ORDER:
			if group < 0 or mission.groups[group].owner == scenario.local_player:
				out.append(label + " orders no group or the local player's")
			elif action.order < World.Order.IDLE or action.order > World.Order.MOVE:
				out.append(label + " gives an order other than STOP, MOVE or ATTACK_MOVE")
		MissionActionDef.Kind.MESSAGE:
			if action.index < 0 or action.index >= mission.messages.size():
				out.append(label + " names no message")
		MissionActionDef.Kind.RELEASE:
			if not ids[4].has(action.site):
				out.append(label + " releases no site")
		MissionActionDef.Kind.SET_FLAG:
			if action.index < 0 or action.index >= MissionRulesDef.FLAGS_MAX:
				out.append(label + " names a flag outside 0..15")
		MissionActionDef.Kind.OBJECTIVE:
			if not ids[2].has(action.objective):
				out.append(label + " names no objective")
		MissionActionDef.Kind.REVEAL, MissionActionDef.Kind.CREDITS, MissionActionDef.Kind.ALLOW:
			var bad_area: bool = (
				action.kind == MissionActionDef.Kind.REVEAL and not ids[0].has(action.area)
			)
			var bad_type: bool = (
				action.kind == MissionActionDef.Kind.ALLOW and not ids[3].has(action.unit_type)
			)
			if action.player < 1 or action.player > players or bad_area or bad_type:
				out.append(label + " names no player, area or type")


## A captive site (ADR 0056 section 6); `ids`: areas, groups and types. The holding group is one
## enemy building spawn, in no build tab, with slots for the captives and an unload reach that
## clears its footprint; the captive group is the local player's; it names an extraction area. The
## unit budget with the captives is the mission data test's (P713).
static func _check_site(
	scenario: ScenarioDef, site: MissionCaptiveDef, ids: Array, out: PackedStringArray
) -> void:
	if site == null:
		return
	var label: String = "site %s" % site.id
	var groups: Array[StringName] = ids[1]
	var captive: int = groups.find(site.group)
	var holding: int = groups.find(site.holding_group)
	var local: int = scenario.local_player
	var mission: MissionRulesDef = scenario.mission
	if not ids[2].has(site.unit_type) or site.count < 1:
		out.append(label + " holds no rows or an unknown type")
	if captive < 0 or mission.groups[captive].owner != local:
		out.append(label + " frees into no group of the local player")
	if not _known(groups, site.guard_group) or not ids[0].has(site.extraction):
		out.append(label + " names an unknown guard group or no extraction area")
	var guards: bool = site.release & MissionCaptiveDef.Release.GUARDS != 0
	if (site.release & ~3) != 0 or (guards and not ids[0].has(site.yard)):
		out.append(label + " has bad release bits or no yard")
	var breach: bool = site.release & MissionCaptiveDef.Release.BREACH != 0
	if breach and (site.breach_percent < 10 or site.breach_percent > 90):
		out.append(label + " breaches outside 10..90 percent")
	var size: Vector2i = (
		scenario.map.size_tiles() if scenario.map != null else scenario.map_size_tiles
	)
	var muster: Vector2i = site.muster_tile
	if muster.x < 0 or muster.y < 0 or muster.x >= size.x or muster.y >= size.y:
		out.append(label + " musters outside the map")
	var building: BuildingDef = _holding(scenario, site.holding_group)
	var reach: int = scenario.rules.unload_reach_tiles if scenario.rules != null else 0
	if (
		holding < 0
		or mission.groups[holding].owner == local
		or building == null
		or building.produces >= 0
		or building.carry_slots < site.count
		or 2 * reach < maxi(building.footprint.x, building.footprint.y)
	):
		out.append(label + " is held by no enemy building with slots, no tab and a reach")


## The building of the one spawn of count 1 that fills group `id`, or null.
static func _holding(scenario: ScenarioDef, id: StringName) -> BuildingDef:
	var found: BuildingDef = null
	var spawns: int = 0
	for spawn: SpawnDef in scenario.spawns:
		if spawn != null and spawn.group == id and id != &"":
			spawns += 1
			found = spawn.unit as BuildingDef if spawn.count == 1 else null
	return found if spawns == 1 else null


## An item (ADR 0056 section 7): on the map, reaches of 0 or more, ground carriers only, taken by
## the local player only (version 1), delivered in a known area. A house cell's `pick_reach` of
## at least 1,500 needs the terrain, so the mission data test checks it (P713).
static func _check_item(
	scenario: ScenarioDef, item: MissionItemDef, areas: Array[StringName], out: PackedStringArray
) -> void:
	if item == null:
		return
	var label: String = "item %s" % item.id
	var size: Vector2i = (
		scenario.map.size_tiles() if scenario.map != null else scenario.map_size_tiles
	)
	var cell: Vector2i = item.cell
	if cell.x < 0 or cell.y < 0 or cell.x >= size.x or cell.y >= size.y:
		out.append(label + " lies outside the map")
	if item.find_reach < 0 or item.pick_reach < 0:
		out.append(label + " has a negative reach")
	var classes: int = item.carrier_classes
	if classes == 0 or classes & ~MissionItemDef.GROUND_CLASSES != 0:
		out.append(label + " is carried by no ground class or by air")
	if item.takers != 1 << scenario.local_player:
		out.append(label + " is taken by another player than the local one")
	if not areas.has(item.delivery):
		out.append(label + " is delivered in no area")


## The type ids a World of the scenario registers: its spawns, roster, factions' rosters and the
## mission's SPAWN blocks.
static func _types(scenario: ScenarioDef) -> Array[StringName]:
	var units: Array[UnitDef] = []
	for spawn: SpawnDef in scenario.spawns:
		if spawn != null:
			units.append(spawn.unit)
	units.append_array(scenario.roster)
	for faction: FactionDef in scenario.factions:
		if faction != null:
			units.append_array(faction.roster)
	for trigger: MissionTriggerDef in scenario.mission.triggers:
		if trigger != null:
			for action: MissionActionDef in trigger.actions:
				if action != null:
					for block: SpawnDef in action.spawns:
						units.append(block.unit if block != null else null)
	var ids: Array[StringName] = []
	for unit: UnitDef in units:
		if unit != null and not ids.has(unit.type_id):
			ids.append(unit.type_id)
	return ids


## True when the local player starts with a building that produces a tab (ADR 0056 section 4).
static func _has_base(scenario: ScenarioDef) -> bool:
	for spawn: SpawnDef in scenario.spawns:
		var building: BuildingDef = spawn.unit as BuildingDef if spawn != null else null
		var own: bool = building != null and spawn.owner == scenario.local_player
		if own and building.produces >= 0 and spawn.count > 0:
			return true
	return false


## True when a KEEP_GROUP FAIL objective watches a group of the local player.
static func _keeps_force(scenario: ScenarioDef, groups: Array[StringName]) -> bool:
	for objective: MissionObjectiveDef in scenario.mission.objectives:
		if (
			objective == null
			or objective.kind != MissionObjectiveDef.Kind.KEEP_GROUP
			or objective.role != MissionObjectiveDef.Role.FAIL
		):
			continue
		var at: int = groups.find(objective.group)
		if at >= 0 and scenario.mission.groups[at].owner == scenario.local_player:
			return true
	return false


## An empty reference names nothing and is fine; any other must be in `ids`.
static func _known(ids: Array[StringName], id: StringName) -> bool:
	return id == &"" or ids.has(id)
