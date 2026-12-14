class_name Mission
extends RefCounted
## The mission's rules in the sim (ADR 0056 sections 2 and 4, plan row P702): the objectives and
## the end. `Sim.step` calls `run` inside PRODUCTION, after `Production.run` and before
## `Outcome.run`. Pure static functions over the World's mission tables (MissionLoad's records);
## GDScript only, no kernel. Triggers and actions are in MissionTriggers and MissionActions
## (P703), the convoys' routes in MissionRoutes (P725); the captive sites are freed here (P720)
## and the items move here (P722); an objective of a kind this file does not know stays as it is.
##
## Cadence. Without a mission (`mission_period` 0) and after the end, `run` is one comparison. With
## one, a check runs on every tick that is a multiple of `mission_period`, tick 0 included, so a
## timer fires on the first check at or after its tick.
##
## A check, in this order (ADR 0056 section 2): the carried items (see Items); the one pass over the
## rows, when an active objective, a trigger that can still fire, a LYING item or a held site with
## the GUARDS rule needs it (`mission_area_count`, the units of each player in each area; the rows
## the counting kinds count, written straight into their progress; the items' finds and pick-ups);
## then the captive sites in site order (see Captives); then the triggers (MissionTriggers, P703),
## which stop the check when one ends the match; then the objectives in index order; then the end
## test, a loss first, then the win.
##
## Captives (ADR 0056 section 6, P720). A site's captives are passenger records of the local player
## in its holding building (MissionLoad). A held site (`mission_site_freed` -1) is freed, its tick
## stamped, when one of its release bits holds: GUARDS, no guard alive and a unit of the local
## player in the yard; BREACH, the building's hp at most `breach_percent` of its type's. A RELEASE
## action frees it whatever the bits say (`free_site`). A freed site unloads its records on every
## check (Carry.unload_from at full hp; one with no free cell stays for the next) and gives the new
## rows one MOVE to the muster tile. A building that dies first ejects them (Carry.perish).
##
## Extraction (P721, `remove_step`, in REMOVE before `World.remove_dead`, on a check tick only): a
## LIVE member of a site's captive group is EXTRACTED when its living row stands in the site's
## extraction area (the row is marked EXTRACTED and leaves in the same REMOVE), or when its record
## rides a living carrier of the local player that stands there (the record is dropped). Its member
## state becomes EXTRACTED, which counts as alive; RESCUE counts only those.
##
## Charges (P723, `charge_step`, in REMOVE after `Carry.board` and before `Carry.perish`, on a check
## tick only). Target k of an ACTIVE PLANT is its group's k-th member slot
## (at most PLANT_TARGETS); its count in `mission_plant_progress` adds `mission_period` per check
## while a living, complete row of the local player of the planter type stands within `reach` of the
## target's footprint rectangle, and goes back to 0 when none does. At `ticks` the target loses
## `amount` hp once, so a charge that destroys it is an ordinary death in the same tick, and a
## carrier it destroys ejects its passengers as a kill by fire does.
## Seen (`seen`, UNSEEN and GROUP_SEEN) is the watcher's fog `visible` count at the member's cell
## above 0, so it lags the fog by up to `fog_period_ticks`. A member aboard a carrier is no row and
## is never seen (the carrier is).
##
## Claims (P724, in `remove_step` after the extractions; `claim_insert` after `World.remove_dead`).
## Target k of an ACTIVE CLAIM is its neutral group's k-th member slot (at most CLAIM_TARGETS), a
## LIVE neutral row; its count in `mission_claim_progress` adds `mission_period` per check while a
## living ground unit of the mission's player (`mission_player`) stands within `reach` of it and
## none of another player does; one of another player in reach sets it back to 0 (contested);
## nobody in reach pauses it. Buildings and aircraft neither claim nor contest. At `ticks` the row
## is marked CLAIMED (hp 0, DIED flag 5, no loss) and its member state becomes CLAIMED;
## `claim_insert` brings it back with its id for the mission's player.
##
## The kinds of revision 1 and their progress (the HUD reads it, P705):
## - DESTROY_ALL: the owner's rows with hp above 0 that are left (buildings only, in the area when
##   it has one); DONE at 0.
## - DESTROY_GROUP: the group's members alive; DONE at 0.
## - SURVIVE: the ticks since the start; DONE when the tick reaches start + ticks.
## - HOLD_AREA: the ticks held, `mission_period` per check where the local player has a unit in the
##   area and no enemy has one; DONE at `ticks`. CONSECUTIVE: a contested check (both have units)
##   pauses, any other check (an enemy's alone, or nobody's) sets it back to 0.
## - REACH_AREA: the group's living rows in the area, or the local player's rows of the type when
##   the objective names no group; DONE at `count`.
## - COLLECT: the local player's `stat_harvested` since the start; `mission_obj_start` holds the
##   total at the start (not a tick) for this kind. DONE at `amount`.
## - BUILD: the local player's complete rows of the type (`build_left` 0); DONE at `count`.
## - KEEP_GROUP: the group's members alive; FAILED below `count`; an ACTIVE BONUS is DONE at a win.
## - TIME_LIMIT: the ticks since the start; FAILED when the tick passes start + ticks.
## - AREA_LOST: the ticks an enemy has held the area in a row (an enemy's unit and none of the local
##   player's; contested pauses, anything else sets it back to 0); FAILED at `ticks`.
## - RESCUE: the site's captives that are EXTRACTED; DONE at `count`.
## - DELIVER: the listed items that are DELIVERED; DONE at `count`.
## - VISIT (P723): a bit mask, bit k for the k-th listed area, set in the row pass when a qualifying
##   living row of the local player stands in it (a LIVE member of the group, else a row of the
##   type, else any unit) and never cleared; DONE at all bits.
## - PLANT (P723): the targets whose charge has gone off (see Charges); DONE at `count`.
## - CLAIM (P724): the group's members that are CLAIMED (see Claims); DONE at `count`.
## - UNSEEN (P723): 1 when the watcher sees a living LIVE or CLAIMED member (`seen`), FAILED then;
##   an ACTIVE BONUS is DONE at a win.
## A unit is a row whose type has no footprint; an enemy is any player but the local one and
## neutral 0. A member is alive when it is EXTRACTED, CLAIMED with its re-inserted row's hp above 0
## (P724b: a claimed vehicle that dies is lost; ids are never reused, so a removed row's id maps to
## no row), or LIVE with a row whose hp is above 0 or a passenger record (held, or aboard a
## carrier; the area count takes rows only). DONE and FAILED are final, and a HIDDEN objective is
## not checked until `activate`.
##
## Items (ADR 0056 section 7, P722). A CARRIED item copies its holder's position each check; it is
## DELIVERED (holder 0) when the holder stands in its delivery area, and LYING again at its last
## copied position when the holder is no longer a row (killed, or boarded a carrier). In the row
## pass, a living row within `find_reach` of a LYING item sets its owner's found bit (squared
## distances, integers), and the item's pick-up candidate is the lowest id (not row index) among
## the living, complete, mobile rows of a taker whose move class is in `carrier_classes`, that
## hold no item and stand within `pick_reach`; it is kept as a negative id in `mission_item_holder`
## until the pass ends, so nothing is allocated. Then the candidate picks the item up if a taker
## has found it by now and it did not pick another item up on this check. Each change writes an
## ITEM event.
##
## The end. A loss when an objective of role PRIMARY or FAIL is FAILED, else a win when there is a
## PRIMARY and every PRIMARY is DONE (a hidden one is not). BONUS never ends the match. A win makes
## the local player the winner and every other player still playing defeated; a loss makes the
## enemy the winner (player 2, or 1 when the local player is 2) and the local player defeated. Both
## write `match_end_tick` = tick + 1, as `Outcome.run` does, which then returns at once.
## At a win (here, or `Outcome.run`'s for the local player) `MissionActions.close_bonuses` checks
## each ACTIVE BONUS of a kind that only fails (KEEP_GROUP, UNSEEN) once more and makes it DONE if
## it holds (P892), so the snapshot, `bonus_done` and the result card agree. A loss does not.

const OBJ: int = MissionLoad.Obj.STRIDE
const AREA: int = MissionLoad.Area.STRIDE
const GROUP: int = MissionLoad.Group.STRIDE
const SITE: int = MissionLoad.Site.STRIDE
## The `build_left` mark of a captive row lifted out at its extraction area (P721): hp 0 as well,
## so REMOVE takes it in the same tick with DIED flag `Removal.FLAG_EXTRACTED`, and
## `Outcome.count_losses` counts no loss.
const EXTRACTED: int = -4
## The `build_left` mark of a neutral row a CLAIM takes (P724): hp 0 as well, so REMOVE takes it
## with DIED flag `Removal.FLAG_CLAIMED` and no loss; `claim_insert` brings it back with the same id
## as a row of the mission's player right after `World.remove_dead`.
const CLAIMED: int = -5
const ITEM: int = MissionLoad.Item.STRIDE
const LYING: int = MissionItemDef.State.LYING
const CARRIED: int = MissionItemDef.State.CARRIED
const PLANT_TARGETS: int = MissionRulesDef.PLANT_TARGETS_MAX
const CLAIM_TARGETS: int = MissionRulesDef.CLAIM_TARGETS_MAX
const CLAIM_SCRATCH: Array[StringName] = [
	&"mission_claim_id",
	&"mission_claim_type",
	&"mission_claim_hp",
	&"mission_claim_x",
	&"mission_claim_y",
]


static func run(world: World) -> void:
	if world.mission_period == 0 or world.match_end_tick > 0:
		return
	if world.tick % world.mission_period == 0:
		check(world)


## One check (see the header). Returns the comparisons it made over rows and members: the row pass
## (per row, one per area and one per counting objective) plus the member lookups, the seam the
## bound test reads (ADR 0056 section 10). No allocation.
static func check(world: World) -> int:
	var cost: int = _carry_items(world)
	if _needs_pass(world) or MissionTriggers.need_areas(world):
		cost += _row_pass(world)
	cost += _sites(world)
	cost += MissionTriggers.run(world)
	if world.match_end_tick > 0:
		return cost  # An END action.
	cost += MissionRoutes.run(world)
	var states: PackedInt32Array = world.mission_obj_state
	for objective: int in states.size():
		if states[objective] == MissionObjectiveDef.State.ACTIVE:
			cost += check_objective(world, objective)
	_end_test(world)
	return cost


## Makes a HIDDEN objective ACTIVE from this tick (a trigger's OBJECTIVE action, P703): its start
## is the tick, or the local player's harvested total for COLLECT, and its progress 0.
static func activate(world: World, objective: int) -> void:
	if world.mission_obj_state[objective] != MissionObjectiveDef.State.HIDDEN:
		return
	world.mission_obj_state[objective] = MissionObjectiveDef.State.ACTIVE
	world.mission_obj_progress[objective] = 0
	var kind: int = world.mission_objectives[objective * OBJ + MissionLoad.Obj.KIND]
	if kind == MissionObjectiveDef.Kind.COLLECT:
		world.mission_obj_start[objective] = _harvested(world)
	else:
		world.mission_obj_start[objective] = world.tick


## Whether an active objective reads the row pass: the area kinds and the counting kinds.
static func _needs_pass(world: World) -> bool:
	var states: PackedInt32Array = world.mission_obj_state
	for objective: int in states.size():
		if states[objective] == MissionObjectiveDef.State.ACTIVE and _counts_rows(world, objective):
			return true
		if states[objective] == MissionObjectiveDef.State.ACTIVE and _reads_areas(world, objective):
			return true
		if states[objective] == MissionObjectiveDef.State.ACTIVE and _visits(world, objective):
			return true
	for site: int in world.mission_site_freed.size():
		var bits: int = world.mission_sites[site * SITE + MissionLoad.Site.RELEASE]
		if world.mission_site_freed[site] < 0 and bits & MissionCaptiveDef.Release.GUARDS != 0:
			return true
	return world.mission_item_state.has(LYING)


## The captive sites in order (see Captives); returns the passenger records looked at.
static func _sites(world: World) -> int:
	var cost: int = 0
	for site: int in world.mission_site_freed.size():
		if world.mission_site_freed[site] < 0 and not _released(world, site):
			continue
		cost += mini(world.pass_count, world.pass_id.size())
		free_site(world, site)
	return cost


## Frees `site` (see Captives): stamps its tick the first time, unloads what is still aboard and
## sends the new rows to the muster tile. Allocates at event cadence (the rows of one unload).
static func free_site(world: World, site: int) -> void:
	if site < 0:
		return
	if world.mission_site_freed[site] < 0:
		world.mission_site_freed[site] = world.tick
	var carrier: int = holding_id(world, site)
	if world.index_of(carrier) < 0 or Carry.aboard(world, carrier) == 0:
		return
	var events: PackedInt32Array = world.events
	var from: int = events.size()
	Carry.unload_from(world, carrier, Carry.PERCENT)
	events = world.events
	var ids: PackedInt32Array = PackedInt32Array()  # Event cadence: one unload.
	for at: int in range(from, events.size(), World.EVENT_STRIDE):
		if events[at] == World.Event.UNLOADED:
			ids.append(events[at + 1])  # alloc-ok
	var rows: PackedInt32Array = PackedInt32Array()
	for id: int in ids:
		rows.append(world.index_of(id))  # alloc-ok
	var at: int = site * SITE
	var record: PackedInt32Array = world.mission_sites
	var x: int = record[at + MissionLoad.Site.MUSTER_X] * World.MILLI_PER_TILE + World.TILE_CENTRE
	var y: int = record[at + MissionLoad.Site.MUSTER_Y] * World.MILLI_PER_TILE + World.TILE_CENTRE
	MissionActions.point_order(world, rows, World.Order.MOVE, x, y)


## REMOVE's charges (see Charges), on a check tick of a world with a PLANT: after `Carry.board` and
## before `Carry.perish`, so a carrier a charge destroys ejects its passengers as a kill by fire
## does. No allocation: the rows against each PLANT target.
static func charge_step(world: World) -> void:
	if world.mission_plant_progress.is_empty() or world.match_end_tick > 0:
		return
	if world.tick % world.mission_period != 0:
		return
	_plant(world)


## REMOVE's step, on a check tick, after `Carry.perish`: the captives (see Extraction), then the
## claim marks (see Claims). No allocation but a completed claim's scratch row: the member slots of
## each captive group, the passenger table for a missing row, the rows against each CLAIM target.
static func remove_step(world: World) -> void:
	if world.mission_period == 0 or world.match_end_tick > 0:
		return
	if world.tick % world.mission_period != 0:
		return
	_extract(world)
	if not world.mission_claim_progress.is_empty():
		_claim(world)


## Right after `World.remove_dead`: the rows `_claim` marked this tick come back with their ids as
## rows of the mission's player (`World.insert_row`, idle; its fog starts at that player's next
## update, the derived lists rebuild on `rows_version`), each with a CLAIMED event (P724c, not a
## SPAWNED: no unit-ready cue, no exit puff). The scratch `mission_claim_*` arrays are empty again
## afterwards. Allocates at event cadence only.
static func claim_insert(world: World) -> void:
	var ids: PackedInt32Array = world.mission_claim_id
	if ids.is_empty():
		return
	for at: int in ids.size():
		var row: int = world.insert_row(
			ids[at],
			world.mission_player,
			world.mission_claim_type[at],
			world.mission_claim_hp[at],
			world.mission_claim_x[at],
			world.mission_claim_y[at]
		)
		if row >= 0:
			WorldRows.push_unit_event(world, World.Event.CLAIMED, row)
	world.mission_claim_id.clear()
	world.mission_claim_type.clear()
	world.mission_claim_hp.clear()
	world.mission_claim_x.clear()
	world.mission_claim_y.clear()


## The captive members at their extraction areas (see Extraction).
static func _extract(world: World) -> void:
	var freed: PackedInt32Array = world.mission_site_freed
	var areas: PackedInt32Array = world.mission_areas
	for site: int in freed.size():
		var area: int = world.mission_sites[site * SITE + MissionLoad.Site.EXTRACTION]
		var group: int = world.mission_sites[site * SITE + MissionLoad.Site.GROUP]
		var first: int = world.mission_groups[group * GROUP + MissionLoad.Group.FIRST]
		for slot: int in range(first, first + world.mission_group_size[group]):
			if area < 0 or world.mission_member_state[slot] != MissionGroupDef.MemberState.LIVE:
				continue
			var id: int = world.mission_member_id[slot]
			var row: int = world.index_of(id)
			if row >= 0:
				if (
					world.hp[row] > 0
					and world.build_left[row] == 0
					and in_area(areas, area, world.pos_x[row], world.pos_y[row])
				):
					world.hp[row] = 0
					world.build_left[row] = EXTRACTED
					world.mission_member_state[slot] = MissionGroupDef.MemberState.EXTRACTED
				continue
			var at: int = _record_of(world, id)
			var carrier: int = world.index_of(world.pass_carrier[at]) if at >= 0 else -1
			if (
				carrier >= 0
				and world.hp[carrier] > 0
				and world.owner[carrier] == world.mission_player
				and in_area(areas, area, world.pos_x[carrier], world.pos_y[carrier])
			):
				Carry.drop_extracted(world, at)
				world.mission_member_state[slot] = MissionGroupDef.MemberState.EXTRACTED


## The passenger record of `id`, or -1.
static func _record_of(world: World, id: int) -> int:
	for at: int in mini(world.pass_count, world.pass_id.size()):
		if world.pass_id[at] == id:
			return at
	return -1


## The members of `group` that are EXTRACTED.
static func _extracted(world: World, group: int) -> int:
	var first: int = world.mission_groups[group * GROUP + MissionLoad.Group.FIRST]
	var found: int = 0
	for slot: int in range(first, first + world.mission_group_size[group]):
		found += int(world.mission_member_state[slot] == MissionGroupDef.MemberState.EXTRACTED)
	return found


## The id of `site`'s holding building: the first member of its holding group.
static func holding_id(world: World, site: int) -> int:
	var holding: int = world.mission_sites[site * SITE + MissionLoad.Site.HOLDING]
	return world.mission_member_id[world.mission_groups[holding * GROUP + MissionLoad.Group.FIRST]]


## Whether a held site's release bits hold (see Captives).
@warning_ignore("integer_division")
static func _released(world: World, site: int) -> bool:
	var at: int = site * SITE
	var record: PackedInt32Array = world.mission_sites
	var bits: int = record[at + MissionLoad.Site.RELEASE]
	if bits & MissionCaptiveDef.Release.GUARDS != 0:
		var players: int = world.player_count + 1
		var yard: int = record[at + MissionLoad.Site.YARD]
		var guards: int = alive_members(world, record[at + MissionLoad.Site.GUARDS], -1)
		if guards == 0 and world.mission_area_count[yard * players + world.mission_player] > 0:
			return true
	var row: int = world.index_of(holding_id(world, site))
	if bits & MissionCaptiveDef.Release.BREACH != 0 and row >= 0:
		var full: int = world.type_max_hp[world.type_index[row]]
		return world.hp[row] <= full * record[at + MissionLoad.Site.BREACH] / 100
	return false


## The one pass over the rows: `mission_area_count` from zero, and the progress of every active
## counting objective (DESTROY_ALL, BUILD, REACH_AREA by type) from zero.
@warning_ignore("integer_division")
static func _row_pass(world: World) -> int:
	var counts: PackedInt32Array = world.mission_area_count
	counts.fill(0)
	var states: PackedInt32Array = world.mission_obj_state
	var progress: PackedInt32Array = world.mission_obj_progress
	for objective: int in states.size():
		if states[objective] == MissionObjectiveDef.State.ACTIVE and _counts_rows(world, objective):
			progress[objective] = 0
	var areas: PackedInt32Array = world.mission_areas
	var area_count: int = areas.size() / AREA
	var players: int = world.player_count + 1
	var xs: PackedInt32Array = world.pos_x
	var ys: PackedInt32Array = world.pos_y
	var alive: PackedInt32Array = world.hp
	var owners: PackedInt32Array = world.owner
	var types: PackedInt32Array = world.type_index
	var widths: PackedInt32Array = world.type_foot_w
	var cost: int = 0
	for row: int in alive.size():
		if alive[row] <= 0:
			continue
		var owner: int = owners[row]
		var unit: bool = widths[types[row]] == 0
		var inside: int = 0  # One bit per area.
		for area: int in area_count:
			cost += 1
			if in_area(areas, area, xs[row], ys[row]):
				inside |= 1 << area
				if unit and owner < players:
					counts[area * players + owner] += 1
		for objective: int in states.size():
			if (
				states[objective] == MissionObjectiveDef.State.ACTIVE
				and _counts_rows(world, objective)
			):
				cost += 1
				if _row_counts(world, objective, row, inside):
					progress[objective] += 1
			elif (
				states[objective] == MissionObjectiveDef.State.ACTIVE and _visits(world, objective)
			):
				cost += 1
				if owner == world.mission_player:
					_visit_row(world, objective, row, inside, types[row], unit)
		cost += _item_row(world, row)
	_pick_items(world)
	return cost


## One active objective's step (see the header); returns its member lookups.
static func check_objective(world: World, objective: int) -> int:
	var at: int = objective * OBJ
	var record: PackedInt32Array = world.mission_objectives
	var kind: int = record[at + MissionLoad.Obj.KIND]
	var progress: PackedInt32Array = world.mission_obj_progress
	var start: int = world.mission_obj_start[objective]
	var ticks: int = record[at + MissionLoad.Obj.TICKS]
	var count: int = record[at + MissionLoad.Obj.COUNT]
	var group: int = record[at + MissionLoad.Obj.GROUP]
	var done: bool = false
	var failed: bool = false
	var cost: int = 0
	match kind:
		MissionObjectiveDef.Kind.DESTROY_ALL:
			done = progress[objective] == 0
		MissionObjectiveDef.Kind.DESTROY_GROUP:
			cost = _group_size(world, group)
			progress[objective] = alive_members(world, group, -1)
			done = progress[objective] == 0
		MissionObjectiveDef.Kind.SURVIVE:
			progress[objective] = mini(world.tick - start, ticks)
			done = world.tick >= start + ticks
		MissionObjectiveDef.Kind.HOLD_AREA:
			_hold(world, objective, record[at + MissionLoad.Obj.AREA], false)
			done = progress[objective] >= ticks
		MissionObjectiveDef.Kind.REACH_AREA:
			if group >= 0:
				cost = _group_size(world, group)
				var area: int = record[at + MissionLoad.Obj.AREA]
				progress[objective] = alive_members(world, group, area)
			done = progress[objective] >= count
		MissionObjectiveDef.Kind.COLLECT:
			progress[objective] = _harvested(world) - start
			done = progress[objective] >= record[at + MissionLoad.Obj.AMOUNT]
		MissionObjectiveDef.Kind.BUILD:
			done = progress[objective] >= count
		MissionObjectiveDef.Kind.KEEP_GROUP:
			cost = _group_size(world, group)
			progress[objective] = alive_members(world, group, -1)
			failed = progress[objective] < count
		MissionObjectiveDef.Kind.TIME_LIMIT:
			progress[objective] = mini(world.tick - start, ticks)
			failed = world.tick > start + ticks
		MissionObjectiveDef.Kind.AREA_LOST:
			_hold(world, objective, record[at + MissionLoad.Obj.AREA], true)
			failed = progress[objective] >= ticks
		MissionObjectiveDef.Kind.RESCUE:
			var site_group: int = world.mission_sites[
				record[at + MissionLoad.Obj.SITE] * SITE + MissionLoad.Site.GROUP
			]
			cost = _group_size(world, site_group)
			progress[objective] = _extracted(world, site_group)
			done = progress[objective] >= count
		MissionObjectiveDef.Kind.DELIVER:
			progress[objective] = 0
			var first: int = record[at + MissionLoad.Obj.LIST_FIRST]
			for entry: int in range(first, first + record[at + MissionLoad.Obj.LIST_COUNT]):
				var item: int = world.mission_obj_list[entry]
				progress[objective] += int(
					world.mission_item_state[item] == MissionItemDef.State.DELIVERED
				)
			done = progress[objective] >= count
		MissionObjectiveDef.Kind.VISIT:
			var listed: int = record[at + MissionLoad.Obj.LIST_COUNT]
			done = progress[objective] == (1 << listed) - 1
		MissionObjectiveDef.Kind.PLANT:
			cost = _group_size(world, group)
			progress[objective] = _charges(world, objective)
			done = progress[objective] >= count
		MissionObjectiveDef.Kind.CLAIM:
			cost = _group_size(world, group)
			progress[objective] = _claimed(world, group)
			done = progress[objective] >= count
		MissionObjectiveDef.Kind.UNSEEN:
			cost = _group_size(world, group)
			progress[objective] = int(seen(world, group, record[at + MissionLoad.Obj.WATCHER]))
			failed = progress[objective] > 0
	if failed:
		world.mission_obj_state[objective] = MissionObjectiveDef.State.FAILED
	elif done:
		world.mission_obj_state[objective] = MissionObjectiveDef.State.DONE
	return cost


## HOLD_AREA (`enemy` false) and AREA_LOST (true) from `mission_area_count`: the holder's check adds
## `mission_period`; a contested one pauses; any other check sets the progress back to 0, unless
## HOLD_AREA is not CONSECUTIVE (then it only pauses).
static func _hold(world: World, objective: int, area: int, enemy: bool) -> void:
	var players: int = world.player_count + 1
	var local: int = world.mission_player
	var own: int = world.mission_area_count[area * players + local]
	var others: int = 0
	for player: int in range(1, players):
		if player != local:
			others += world.mission_area_count[area * players + player]
	var flags: int = world.mission_objectives[objective * OBJ + MissionLoad.Obj.FLAGS]
	var in_a_row: bool = enemy or flags & MissionLoad.ObjFlag.CONSECUTIVE != 0
	var held: bool = others > 0 and own == 0 if enemy else own > 0 and others == 0
	if held:
		world.mission_obj_progress[objective] += world.mission_period
	elif in_a_row and not (own > 0 and others > 0):
		world.mission_obj_progress[objective] = 0


## A loss first, then the win (see the header).
static func _end_test(world: World) -> void:
	var states: PackedInt32Array = world.mission_obj_state
	var record: PackedInt32Array = world.mission_objectives
	var primaries: int = 0
	var primaries_done: int = 0
	var lost: bool = false
	for objective: int in states.size():
		var role: int = record[objective * OBJ + MissionLoad.Obj.ROLE]
		if role == MissionObjectiveDef.Role.BONUS:
			continue
		if states[objective] == MissionObjectiveDef.State.FAILED:
			lost = true
		if role == MissionObjectiveDef.Role.PRIMARY:
			primaries += 1
			if states[objective] == MissionObjectiveDef.State.DONE:
				primaries_done += 1
	if lost:
		end_match(world, false)
	elif primaries > 0 and primaries_done == primaries:
		end_match(world, true)


static func end_match(world: World, won: bool) -> void:
	var stamp: int = world.tick + 1
	var local: int = world.mission_player
	var defeated: PackedInt32Array = world.defeated_tick
	if won:
		MissionActions.close_bonuses(world)
		world.winner = local
		for player: int in range(1, defeated.size()):
			if player != local and defeated[player] == 0:
				defeated[player] = stamp
	else:
		world.winner = 1 if local == 2 else 2
		if local < defeated.size() and defeated[local] == 0:
			defeated[local] = stamp
	world.match_end_tick = stamp


## The members of `group` that are alive (see the header); with `area` at 0 or above, only the LIVE
## members whose row stands in it.
static func alive_members(world: World, group: int, area: int) -> int:
	if group < 0:
		return 0
	var first: int = world.mission_groups[group * GROUP + MissionLoad.Group.FIRST]
	var ids: PackedInt32Array = world.mission_member_id
	var member_states: PackedInt32Array = world.mission_member_state
	var alive: int = 0
	for slot: int in range(first, first + world.mission_group_size[group]):
		var state: int = member_states[slot]
		if state == MissionGroupDef.MemberState.EXTRACTED:
			alive += int(area < 0)
			continue
		var row: int = world.index_of(ids[slot])
		if row < 0:
			# A claimed vehicle never boards, so a record is a LIVE member's.
			alive += int(area < 0 and _aboard(world, ids[slot]))
			continue
		if world.hp[row] <= 0:
			continue
		if area < 0 or in_area(world.mission_areas, area, world.pos_x[row], world.pos_y[row]):
			alive += 1
	return alive


## Whether `id` is a passenger record (a pass over the live records, no allocation).
static func _aboard(world: World, id: int) -> bool:
	return _record_of(world, id) >= 0


static func _group_size(world: World, group: int) -> int:
	return world.mission_group_size[group] if group >= 0 else 0


## Whether the point (x, y) in milli-tiles lies in `area` (its end tiles are exclusive).
static func in_area(areas: PackedInt32Array, area: int, x: int, y: int) -> bool:
	var at: int = area * AREA
	var milli: int = World.MILLI_PER_TILE
	return (
		x >= areas[at + MissionLoad.Area.X0] * milli
		and x < areas[at + MissionLoad.Area.X1] * milli
		and y >= areas[at + MissionLoad.Area.Y0] * milli
		and y < areas[at + MissionLoad.Area.Y1] * milli
	)


## The kinds whose progress the row pass counts: DESTROY_ALL, BUILD, and REACH_AREA with no group.
static func _counts_rows(world: World, objective: int) -> bool:
	var at: int = objective * OBJ
	var kind: int = world.mission_objectives[at + MissionLoad.Obj.KIND]
	if kind == MissionObjectiveDef.Kind.REACH_AREA:
		return world.mission_objectives[at + MissionLoad.Obj.GROUP] < 0
	return kind == MissionObjectiveDef.Kind.DESTROY_ALL or kind == MissionObjectiveDef.Kind.BUILD


## The kinds that read `mission_area_count`: HOLD_AREA and AREA_LOST.
static func _reads_areas(world: World, objective: int) -> bool:
	var kind: int = world.mission_objectives[objective * OBJ + MissionLoad.Obj.KIND]
	return kind == MissionObjectiveDef.Kind.HOLD_AREA or kind == MissionObjectiveDef.Kind.AREA_LOST


## VISIT reads the row pass, but its progress (a bit mask) is never set back to 0.
static func _visits(world: World, objective: int) -> bool:
	var kind: int = world.mission_objectives[objective * OBJ + MissionLoad.Obj.KIND]
	return kind == MissionObjectiveDef.Kind.VISIT


## VISIT's step for a living row (see the header): bit k of the progress when the row qualifies and
## stands in the objective's k-th listed area; `inside` holds one bit per area.
static func _visit_row(
	world: World, objective: int, row: int, inside: int, type_of: int, unit: bool
) -> void:
	if inside == 0:
		return
	var at: int = objective * OBJ
	var record: PackedInt32Array = world.mission_objectives
	var group: int = record[at + MissionLoad.Obj.GROUP]
	var type: int = record[at + MissionLoad.Obj.TYPE]
	if group >= 0:
		if member_slot(world, group, world.unit_id[row]) < 0:
			return
	elif type >= 0:
		if type_of != type:
			return
	elif not unit:
		return
	var first: int = record[at + MissionLoad.Obj.LIST_FIRST]
	var listed: PackedInt32Array = world.mission_obj_list
	var bits: int = world.mission_obj_progress[objective]
	for entry: int in record[at + MissionLoad.Obj.LIST_COUNT]:
		if inside & (1 << listed[first + entry]) != 0:
			bits |= 1 << entry
	world.mission_obj_progress[objective] = bits


## The slot of the LIVE member `id` of `group`, or -1: a binary search over the group's stretch,
## which is ascending (the table as a whole is not).
@warning_ignore("integer_division")
static func member_slot(world: World, group: int, id: int) -> int:
	var ids: PackedInt32Array = world.mission_member_id
	var low: int = world.mission_groups[group * GROUP + MissionLoad.Group.FIRST]
	var end: int = low + world.mission_group_size[group]
	var high: int = end
	while low < high:
		var middle: int = (low + high) / 2
		if ids[middle] < id:
			low = middle + 1
		else:
			high = middle
	if low >= end or ids[low] != id:
		return -1
	return low if world.mission_member_state[low] == MissionGroupDef.MemberState.LIVE else -1


## Whether `watcher` sees a living LIVE or CLAIMED member of `group` (see the header): its fog
## `visible` count at the member's cell is above 0, the `Targeting.sees` rule.
static func seen(world: World, group: int, watcher: int) -> bool:
	if group < 0:
		return false
	var first: int = world.mission_groups[group * GROUP + MissionLoad.Group.FIRST]
	for slot: int in range(first, first + world.mission_group_size[group]):
		if world.mission_member_state[slot] == MissionGroupDef.MemberState.EXTRACTED:
			continue  # A CLAIMED member is seen by its row, as a LIVE one is (P724b).
		var row: int = world.index_of(world.mission_member_id[slot])
		if row >= 0 and world.hp[row] > 0:
			if Targeting.sees(world, watcher, world.pos_x[row], world.pos_y[row]):
				return true
	return false


## The members of `group` that are CLAIMED.
static func _claimed(world: World, group: int) -> int:
	var first: int = world.mission_groups[group * GROUP + MissionLoad.Group.FIRST]
	var found: int = 0
	for slot: int in range(first, first + world.mission_group_size[group]):
		found += int(world.mission_member_state[slot] == MissionGroupDef.MemberState.CLAIMED)
	return found


## REMOVE's claim marks for every ACTIVE CLAIM (see Claims). No allocation but the scratch rows of a
## claim that completes.
static func _claim(world: World) -> void:
	var states: PackedInt32Array = world.mission_obj_state
	var record: PackedInt32Array = world.mission_objectives
	var claim: PackedInt32Array = world.mission_claim_progress
	for objective: int in states.size():
		var at: int = objective * OBJ
		if (
			states[objective] != MissionObjectiveDef.State.ACTIVE
			or record[at + MissionLoad.Obj.KIND] != MissionObjectiveDef.Kind.CLAIM
		):
			continue
		var group: int = record[at + MissionLoad.Obj.GROUP]
		var ticks: int = record[at + MissionLoad.Obj.TICKS]
		var reach: int = record[at + MissionLoad.Obj.REACH]
		var first: int = world.mission_groups[group * GROUP + MissionLoad.Group.FIRST]
		for target: int in mini(world.mission_group_size[group], CLAIM_TARGETS):
			var slot: int = first + target
			var row: int = world.index_of(world.mission_member_id[slot])
			if (
				world.mission_member_state[slot] != MissionGroupDef.MemberState.LIVE
				or row < 0
				or world.hp[row] <= 0
				or world.owner[row] != 0
			):
				continue
			var entry: int = objective * CLAIM_TARGETS + target
			var near: int = _claimers(world, row, reach)
			if near == 2:
				claim[entry] = 0  # Another player's row is in reach: contested.
				continue
			if near == 0:
				continue
			claim[entry] = mini(claim[entry] + world.mission_period, ticks)
			if claim[entry] >= ticks:
				_take(world, row, slot)


## Who stands within `reach` of neutral row `row`: 2 when a living ground unit of a player other
## than the mission's does, else 1 when one of the mission's player does, else 0. Buildings and
## aircraft neither claim nor contest.
static func _claimers(world: World, row: int, reach: int) -> int:
	var local: int = world.mission_player
	var alive: PackedInt32Array = world.hp
	var owners: PackedInt32Array = world.owner
	var types: PackedInt32Array = world.type_index
	var widths: PackedInt32Array = world.type_foot_w
	var classes: PackedInt32Array = world.type_move_class
	var xs: PackedInt32Array = world.pos_x
	var ys: PackedInt32Array = world.pos_y
	var x: int = xs[row]
	var y: int = ys[row]
	var limit: int = reach * reach
	var found: int = 0
	for other: int in alive.size():
		if alive[other] <= 0 or owners[other] == 0:
			continue
		if widths[types[other]] > 0 or classes[types[other]] == World.MoveClass.AIR:
			continue
		var dx: int = xs[other] - x
		var dy: int = ys[other] - y
		if dx * dx + dy * dy > limit:
			continue
		if owners[other] != local:
			return 2
		found = 1
	return found


## Marks neutral row `row` CLAIMED (hp 0, `build_left` CLAIMED) and keeps what `claim_insert` needs.
static func _take(world: World, row: int, slot: int) -> void:
	world.mission_claim_id.append(world.unit_id[row])  # alloc-ok: one claim, event cadence.
	world.mission_claim_type.append(world.type_index[row])  # alloc-ok
	world.mission_claim_hp.append(world.hp[row])  # alloc-ok
	world.mission_claim_x.append(world.pos_x[row])  # alloc-ok
	world.mission_claim_y.append(world.pos_y[row])  # alloc-ok
	world.hp[row] = 0
	world.build_left[row] = CLAIMED
	world.mission_member_state[slot] = MissionGroupDef.MemberState.CLAIMED


## PLANT's charges gone off: the target slots whose count reached the plant ticks.
static func _charges(world: World, objective: int) -> int:
	var ticks: int = world.mission_objectives[objective * OBJ + MissionLoad.Obj.TICKS]
	var gone: int = 0
	for target: int in PLANT_TARGETS:
		gone += int(world.mission_plant_progress[objective * PLANT_TARGETS + target] >= ticks)
	return gone


## REMOVE's step for every ACTIVE PLANT objective (see Charges). No allocation.
static func _plant(world: World) -> void:
	var states: PackedInt32Array = world.mission_obj_state
	var record: PackedInt32Array = world.mission_objectives
	var plant: PackedInt32Array = world.mission_plant_progress
	for objective: int in states.size():
		var at: int = objective * OBJ
		if (
			states[objective] != MissionObjectiveDef.State.ACTIVE
			or record[at + MissionLoad.Obj.KIND] != MissionObjectiveDef.Kind.PLANT
		):
			continue
		var group: int = record[at + MissionLoad.Obj.GROUP]
		var ticks: int = record[at + MissionLoad.Obj.TICKS]
		var first: int = world.mission_groups[group * GROUP + MissionLoad.Group.FIRST]
		for target: int in mini(world.mission_group_size[group], PLANT_TARGETS):
			var entry: int = objective * PLANT_TARGETS + target
			var row: int = world.index_of(world.mission_member_id[first + target])
			if plant[entry] >= ticks or row < 0 or world.hp[row] <= 0:
				continue
			if not _planter_near(
				world, row, record[at + MissionLoad.Obj.TYPE], record[at + MissionLoad.Obj.REACH]
			):
				plant[entry] = 0
				continue
			plant[entry] = mini(plant[entry] + world.mission_period, ticks)
			if plant[entry] >= ticks:
				world.hp[row] -= record[at + MissionLoad.Obj.AMOUNT]


## Whether a living, complete row of the local player of `type` stands within `reach` of `row`'s
## footprint rectangle (squared distances, integers; a row with no footprint is a point).
static func _planter_near(world: World, row: int, type: int, reach: int) -> bool:
	var milli: int = World.MILLI_PER_TILE
	var kind: int = world.type_index[row]
	var x0: int = world.pos_x[row]
	var y0: int = world.pos_y[row]
	var x1: int = x0
	var y1: int = y0
	if world.type_foot_w[kind] > 0:
		var origin: Vector2i = Buildings.footprint_origin(world, row)
		x0 = origin.x * milli
		y0 = origin.y * milli
		x1 = x0 + world.type_foot_w[kind] * milli
		y1 = y0 + world.type_foot_h[kind] * milli
	var local: int = world.mission_player
	var alive: PackedInt32Array = world.hp
	var owners: PackedInt32Array = world.owner
	var types: PackedInt32Array = world.type_index
	var building: PackedInt32Array = world.build_left
	var xs: PackedInt32Array = world.pos_x
	var ys: PackedInt32Array = world.pos_y
	var limit: int = reach * reach
	for other: int in alive.size():
		if (
			alive[other] <= 0
			or owners[other] != local
			or types[other] != type
			or building[other] != 0
		):
			continue
		var dx: int = maxi(maxi(x0 - xs[other], xs[other] - x1), 0)
		var dy: int = maxi(maxi(y0 - ys[other], ys[other] - y1), 0)
		if dx * dx + dy * dy <= limit:
			return true
	return false


## Whether a living row counts for a counting objective; `inside` holds one bit per area.
static func _row_counts(world: World, objective: int, row: int, inside: int) -> bool:
	var at: int = objective * OBJ
	var record: PackedInt32Array = world.mission_objectives
	var area: int = record[at + MissionLoad.Obj.AREA]
	if area >= 0 and inside & (1 << area) == 0:
		return false
	var owner: int = world.owner[row]
	var type: int = world.type_index[row]
	match record[at + MissionLoad.Obj.KIND]:
		MissionObjectiveDef.Kind.DESTROY_ALL:
			var flags: int = record[at + MissionLoad.Obj.FLAGS]
			var buildings: bool = flags & MissionLoad.ObjFlag.BUILDINGS_ONLY != 0
			return (
				owner == record[at + MissionLoad.Obj.OWNER]
				and (not buildings or world.type_foot_w[type] > 0)
			)
		MissionObjectiveDef.Kind.BUILD:
			return (
				owner == world.mission_player
				and type == record[at + MissionLoad.Obj.TYPE]
				and world.build_left[row] == 0
			)
	return owner == world.mission_player and type == record[at + MissionLoad.Obj.TYPE]


## The CARRIED items (see Items); returns the items looked at.
static func _carry_items(world: World) -> int:
	var states: PackedInt32Array = world.mission_item_state
	var holders: PackedInt32Array = world.mission_item_holder
	for item: int in states.size():
		if states[item] != CARRIED:
			continue
		var row: int = world.index_of(holders[item])
		if row < 0:
			states[item] = LYING
			holders[item] = 0
			_item_event(world, item)
			continue
		world.mission_item_x[item] = world.pos_x[row]
		world.mission_item_y[item] = world.pos_y[row]
		var area: int = world.mission_items[item * ITEM + MissionLoad.Item.AREA]
		if area >= 0 and in_area(world.mission_areas, area, world.pos_x[row], world.pos_y[row]):
			states[item] = MissionItemDef.State.DELIVERED
			holders[item] = 0
			_item_event(world, item)
	return states.size()


## The row pass's step for the LYING items (see Items); returns the items looked at.
static func _item_row(world: World, row: int) -> int:
	var states: PackedInt32Array = world.mission_item_state
	var record: PackedInt32Array = world.mission_items
	var found: PackedInt32Array = world.mission_item_found
	var holders: PackedInt32Array = world.mission_item_holder
	var bit: int = 1 << world.owner[row]
	var cost: int = 0
	for item: int in states.size():
		if states[item] != LYING:
			continue
		cost += 1
		var at: int = item * ITEM
		var dx: int = world.pos_x[row] - world.mission_item_x[item]
		var dy: int = world.pos_y[row] - world.mission_item_y[item]
		var distance: int = dx * dx + dy * dy
		var find: int = record[at + MissionLoad.Item.FIND]
		if distance <= find * find and found[item] & bit == 0:
			found[item] |= bit
			_item_event(world, item)
		var pick: int = record[at + MissionLoad.Item.PICK]
		if (
			record[at + MissionLoad.Item.TAKERS] & bit == 0
			or distance > pick * pick
			or not _may_carry(world, row, record[at + MissionLoad.Item.CLASSES])
		):
			continue
		var id: int = world.unit_id[row]
		if holders[item] == 0 or id < -holders[item]:
			holders[item] = -id
	return cost


## After the row pass: each LYING item's candidate picks it up (see Items).
static func _pick_items(world: World) -> void:
	var states: PackedInt32Array = world.mission_item_state
	var holders: PackedInt32Array = world.mission_item_holder
	for item: int in states.size():
		if states[item] != LYING or holders[item] >= 0:
			continue
		var id: int = -holders[item]
		holders[item] = 0
		var takers: int = world.mission_items[item * ITEM + MissionLoad.Item.TAKERS]
		if world.mission_item_found[item] & takers == 0 or _holds(world, id):
			continue
		var row: int = world.index_of(id)
		states[item] = CARRIED
		holders[item] = id
		world.mission_item_x[item] = world.pos_x[row]
		world.mission_item_y[item] = world.pos_y[row]
		_item_event(world, item)


## Whether `row` may carry an item of `classes`: complete, mobile, of a class in the bits, and
## holding no item.
static func _may_carry(world: World, row: int, classes: int) -> bool:
	var type: int = world.type_index[row]
	return (
		world.build_left[row] == 0
		and world.type_speed[type] > 0
		and (classes >> world.type_move_class[type]) & 1 == 1
		and not _holds(world, world.unit_id[row])
	)


## Whether the row id `id` holds a CARRIED item (at most ITEMS_MAX comparisons).
static func _holds(world: World, id: int) -> bool:
	for item: int in world.mission_item_state.size():
		if world.mission_item_state[item] == CARRIED and world.mission_item_holder[item] == id:
			return true
	return false


## An ITEM event for `item` as it stands (World.Event).
static func _item_event(world: World, item: int) -> void:
	var events: PackedInt32Array = world.events
	var at: int = events.size()
	events.resize(at + World.EVENT_STRIDE)  # Event cadence: one change of one item.
	events[at] = World.Event.ITEM
	events[at + 1] = item
	events[at + 2] = world.mission_item_x[item]
	events[at + 3] = world.mission_item_y[item]
	events[at + 4] = world.mission_item_state[item]
	events[at + 5] = maxi(world.mission_item_holder[item], 0)  # A candidate is no holder yet.
	events[at + 6] = world.mission_item_found[item]
	events[at + 7] = 0


static func _harvested(world: World) -> int:
	var local: int = world.mission_player
	return world.stat_harvested[local] if local < world.stat_harvested.size() else 0
