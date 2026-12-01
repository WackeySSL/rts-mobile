class_name MissionTriggers
extends RefCounted
## The mission's triggers (ADR 0056 section 5, plan row P703): which can fire, their conditions and
## the firing. `Mission.check` calls `run` after the row pass and before the objectives; the
## actions are MissionActions'. Pure static functions over the World's mission tables.
##
## A trigger may fire at a check when it has fired fewer than `max_fires` times (once when `repeat`
## is 0), at least `repeat` ticks have passed since it last fired, its `after` trigger (if any) has
## fired, the tick is at least that trigger's last fire + `delay` (with no `after`, at least
## `delay`), and its condition holds. Firing counts it in `mission_trig_fires`, stamps
## `mission_trig_last` and runs its actions in order. Triggers go in index order, so one that fires
## can let a later one fire on the same check; an END stops the rest.
##
## Conditions (the six of revision 1, CAPTIVES_FREED (P720), ITEM (P722) and GROUP_SEEN (P723)):
## - TICK: the tick is at least `tick`.
## - AREA_ENTERED: at least `count` units of `player` stand in the area (of the type, when the
##   trigger names one). Without a type it reads `mission_area_count`; with one it counts the rows.
## - GROUP_LOST: at most `count` members of the group are alive (Mission.alive_members).
## - OBJECTIVE: the objective's state is `objective_state`.
## - FLAG: the flag is not 0.
## - OWN_COUNT: `player` owns at least `count` complete rows (`build_left` 0) of the type.
## - CAPTIVES_FREED: no captive of the site is left inside its holding building (freed, ejected or
##   dead with it).
## - ITEM: the item is CARRIED or DELIVERED (`item_state`), or with MissionItemDef.FOUND the local
##   player has found it.
## - GROUP_SEEN: `player` sees a living member of the group (Mission.seen, the fog's `visible`
##   count at its cell). Fog updates one player per tick, so it lags up to `fog_period_ticks`.

const TRIG: int = MissionLoad.Trig.STRIDE


## The triggers of one check; returns the comparisons over rows and members (Mission.check's seam).
static func run(world: World) -> int:
	var cost: int = 0
	for trigger: int in world.mission_trig_fires.size():
		if world.match_end_tick > 0:
			break
		if not _may_fire(world, trigger):
			continue
		var holds: Vector2i = _condition(world, trigger)
		cost += holds.y
		if holds.x == 1:
			_fire(world, trigger)
	return cost


## Whether a trigger that may still fire reads `mission_area_count` (AREA_ENTERED with no type).
static func need_areas(world: World) -> bool:
	var record: PackedInt32Array = world.mission_triggers
	for trigger: int in world.mission_trig_fires.size():
		var at: int = trigger * TRIG
		if (
			record[at + MissionLoad.Trig.CONDITION] == MissionTriggerDef.Condition.AREA_ENTERED
			and record[at + MissionLoad.Trig.TYPE] < 0
			and _may_fire(world, trigger)
		):
			return true
	return false


## Everything but the condition (see the header).
static func _may_fire(world: World, trigger: int) -> bool:
	var at: int = trigger * TRIG
	var record: PackedInt32Array = world.mission_triggers
	var fires: int = world.mission_trig_fires[trigger]
	var repeat: int = record[at + MissionLoad.Trig.REPEAT]
	if fires >= record[at + MissionLoad.Trig.MAX_FIRES] or (repeat == 0 and fires > 0):
		return false
	if fires > 0 and world.tick < world.mission_trig_last[trigger] + repeat:
		return false
	var after: int = record[at + MissionLoad.Trig.AFTER]
	var since: int = 0
	if after >= 0:
		if world.mission_trig_fires[after] == 0:
			return false
		since = world.mission_trig_last[after]
	return world.tick >= since + record[at + MissionLoad.Trig.DELAY]


## Whether the condition holds (x 1) and the comparisons it made over rows and members (y).
static func _condition(world: World, trigger: int) -> Vector2i:
	var at: int = trigger * TRIG
	var record: PackedInt32Array = world.mission_triggers
	var count: int = record[at + MissionLoad.Trig.COUNT]
	var player: int = record[at + MissionLoad.Trig.PLAYER]
	var type: int = record[at + MissionLoad.Trig.TYPE]
	var area: int = record[at + MissionLoad.Trig.AREA]
	var group: int = record[at + MissionLoad.Trig.GROUP]
	match record[at + MissionLoad.Trig.CONDITION]:
		MissionTriggerDef.Condition.TICK:
			return Vector2i(int(world.tick >= record[at + MissionLoad.Trig.TICK]), 0)
		MissionTriggerDef.Condition.AREA_ENTERED:
			if type < 0:
				var players: int = world.player_count + 1
				var units: int = world.mission_area_count[area * players + player]
				return Vector2i(int(units >= count), 0)
			return Vector2i(int(_rows_of(world, player, type, area) >= count), world.unit_count())
		MissionTriggerDef.Condition.GROUP_LOST:
			var alive: int = Mission.alive_members(world, group, -1)
			return Vector2i(int(alive <= count), world.mission_group_size[group])
		MissionTriggerDef.Condition.OBJECTIVE:
			var objective: int = record[at + MissionLoad.Trig.OBJECTIVE]
			var state: int = record[at + MissionLoad.Trig.STATE]
			return Vector2i(int(world.mission_obj_state[objective] == state), 0)
		MissionTriggerDef.Condition.FLAG:
			var flag: int = record[at + MissionLoad.Trig.FLAG]
			return Vector2i(int(world.mission_flags[flag] != 0), 0)
		MissionTriggerDef.Condition.OWN_COUNT:
			return Vector2i(int(_rows_of(world, player, type, -1) >= count), world.unit_count())
		MissionTriggerDef.Condition.CAPTIVES_FREED:
			var held: int = Carry.aboard(
				world, Mission.holding_id(world, record[at + MissionLoad.Trig.SITE])
			)
			return Vector2i(int(held == 0), world.pass_count)
		MissionTriggerDef.Condition.ITEM:
			var item: int = record[at + MissionLoad.Trig.ITEM]
			var want: int = record[at + MissionLoad.Trig.ITEM_STATE]
			if want == MissionItemDef.FOUND:
				var bit: int = 1 << world.mission_player
				return Vector2i(int(world.mission_item_found[item] & bit != 0), 0)
			return Vector2i(int(world.mission_item_state[item] == want), 0)
		MissionTriggerDef.Condition.GROUP_SEEN:
			var spotted: bool = Mission.seen(world, group, player)
			return Vector2i(int(spotted), world.mission_group_size[group])
	return Vector2i.ZERO


## The living rows of `player` and `type`: the units in `area`, or with `area` -1 the complete
## rows anywhere (OWN_COUNT).
static func _rows_of(world: World, player: int, type: int, area: int) -> int:
	var alive: PackedInt32Array = world.hp
	var owners: PackedInt32Array = world.owner
	var types: PackedInt32Array = world.type_index
	var found: int = 0
	for row: int in alive.size():
		if alive[row] <= 0 or owners[row] != player or types[row] != type:
			continue
		if area < 0:
			found += int(world.build_left[row] == 0)
		elif world.type_foot_w[type] == 0:
			found += int(
				Mission.in_area(world.mission_areas, area, world.pos_x[row], world.pos_y[row])
			)
	return found


static func _fire(world: World, trigger: int) -> void:
	world.mission_trig_fires[trigger] += 1
	world.mission_trig_last[trigger] = world.tick
	var at: int = trigger * TRIG
	var first: int = world.mission_triggers[at + MissionLoad.Trig.ACTION_FIRST]
	for action: int in range(
		first, first + world.mission_triggers[at + MissionLoad.Trig.ACTION_COUNT]
	):
		if world.match_end_tick > 0:
			return
		MissionActions.run(world, action)
