class_name MissionCapture
extends RefCounted
## The mission mechanics' part of `MatchSnapshot.capture` (P726, P725; ADR 0056 sections 6 to 8
## and 14), kept apart so MatchSnapshot stays under gdlint's 1,000 lines. Called from the one
## `capture()` that SYNC and WORKER share; the fields and their fog rules are documented on
## `MatchSnapshot.mission_member_state` and `mission_routes`.

## The copied mechanics' fields, emptied without a mission.
const MECHANICS: Array[StringName] = [
	&"mission_member_state",
	&"mission_sites",
	&"mission_site_freed",
	&"mission_items",
	&"mission_item_state",
	&"mission_item_x",
	&"mission_item_y",
	&"mission_item_holder",
	&"mission_item_found",
	&"mission_plant_progress",
	&"mission_claim_progress",
	&"mission_routes",
	&"mission_route_tiles",
	&"mission_route_index",
	&"mission_locked_ids",
	&"mission_site_left",
]


## The mechanics' copies and the locked ids (see `mission_member_state` and `mission_routes`): an
## item the mission's player has not found is masked. Allocates only the copies.
static func mechanics(snap: MatchSnapshot, world: World) -> void:
	if world.mission_period == 0:
		for name: StringName in MECHANICS:
			snap.set(name, PackedInt32Array())
		return
	snap.mission_member_state = world.mission_member_state.duplicate()
	snap.mission_sites = world.mission_sites.duplicate()
	snap.mission_site_freed = world.mission_site_freed.duplicate()
	snap.mission_items = world.mission_items.duplicate()
	snap.mission_item_state = world.mission_item_state.duplicate()
	snap.mission_item_x = world.mission_item_x.duplicate()
	snap.mission_item_y = world.mission_item_y.duplicate()
	snap.mission_item_holder = world.mission_item_holder.duplicate()
	snap.mission_item_found = world.mission_item_found.duplicate()
	snap.mission_plant_progress = world.mission_plant_progress.duplicate()
	snap.mission_claim_progress = world.mission_claim_progress.duplicate()
	snap.mission_routes = world.mission_routes.duplicate()
	snap.mission_route_tiles = world.mission_route_tiles.duplicate()
	snap.mission_route_index = world.mission_route_index.duplicate()
	snap.mission_locked_ids = PackedInt32Array()
	var stride: int = MissionLoad.Group.STRIDE
	for group: int in world.mission_group_size.size():
		var flags: int = world.mission_groups[group * stride + MissionLoad.Group.FLAGS]
		if flags & MissionGroupDef.Flag.LOCKED == 0:
			continue
		var first: int = world.mission_groups[group * stride + MissionLoad.Group.FIRST]
		for slot: int in range(first, first + world.mission_group_size[group]):
			var id: int = world.mission_member_id[slot]
			var row: int = world.index_of(id)
			var live: bool = world.mission_member_state[slot] == MissionGroupDef.MemberState.LIVE
			if live and row >= 0 and world.hp[row] > 0:
				snap.mission_locked_ids.append(id)
	snap.mission_locked_ids.sort()
	_count_left(snap, world)
	var bit: int = 1 << world.mission_player
	for item: int in snap.mission_item_state.size():
		snap.mission_item_found[item] &= bit  # Another player's find is not the player's to know.
		if snap.mission_item_found[item] == 0:
			snap.mission_item_state[item] = -1
			snap.mission_item_x[item] = 0
			snap.mission_item_y[item] = 0
			snap.mission_item_holder[item] = 0
			snap.mission_items[item * MissionLoad.Item.STRIDE + MissionLoad.Item.CELL_X] = 0
			snap.mission_items[item * MissionLoad.Item.STRIDE + MissionLoad.Item.CELL_Y] = 0


## Per site, its captives still to bring out: the living ones (`Mission.alive_members`, which counts
## the EXTRACTED too) less the EXTRACTED.
static func _count_left(snap: MatchSnapshot, world: World) -> void:
	var sites: int = world.mission_site_freed.size()
	snap.mission_site_left.resize(sites)
	for site: int in sites:
		var group: int = world.mission_sites[
			site * MissionLoad.Site.STRIDE + MissionLoad.Site.GROUP
		]
		var left: int = Mission.alive_members(world, group, -1)
		var first: int = world.mission_groups[
			group * MissionLoad.Group.STRIDE + MissionLoad.Group.FIRST
		]
		for slot: int in range(first, first + world.mission_group_size[group]):
			left -= int(world.mission_member_state[slot] == MissionGroupDef.MemberState.EXTRACTED)
		snap.mission_site_left[site] = left


## The ITEM events (World.Event.ITEM) under the same fog: the found bits only the mission's
## player's, and an item that player has not found with no state (-1), place or holder.
static func item_events(snap: MatchSnapshot, world: World) -> void:
	if world.mission_period == 0:
		return
	var bit: int = 1 << world.mission_player
	for at: int in range(0, snap.events.size(), World.EVENT_STRIDE):
		if snap.events[at] != World.Event.ITEM:
			continue
		snap.events[at + 6] &= bit
		if snap.events[at + 6] == 0:
			snap.events[at + 2] = 0
			snap.events[at + 3] = 0
			snap.events[at + 4] = -1
			snap.events[at + 5] = 0


## Each site's holding building id while the mission's player sees a cell of its footprint or keeps
## a last-seen record of it, else 0 (see `mission_site_holding`).
static func holding(snap: MatchSnapshot, world: World) -> void:
	var sites: int = world.mission_site_freed.size()
	snap.mission_site_holding = PackedInt32Array()
	if world.mission_period == 0:
		return
	snap.mission_site_holding.resize(sites)
	var player: int = world.mission_player
	for site: int in sites:
		var id: int = Mission.holding_id(world, site)
		var row: int = world.index_of(id)
		if (row >= 0 and _building_seen(world, player, row)) or _remembered(world, player, id):
			snap.mission_site_holding[site] = id


## Whether `player`'s fog shows a cell of row `row`'s footprint (true when the fog does not cover
## the player, as `BuildingLayer.footprint_seen`).
static func _building_seen(world: World, player: int, row: int) -> bool:
	var fog: FogGrid = world.fog
	if player < 1 or player > fog.player_count or fog.cols < 1:
		return true
	var origin: Vector2i = world.footprint_origin(row)
	var type: int = world.type_index[row]
	var base: int = (player - 1) * fog.cells
	var visible: PackedInt32Array = fog.visible
	var cols: int = fog.cols
	var lines: int = fog.rows
	for line: int in range(origin.y, origin.y + maxi(world.type_foot_h[type], 1)):
		for col: int in range(origin.x, origin.x + maxi(world.type_foot_w[type], 1)):
			if line < 0 or col < 0 or line >= lines or col >= cols:
				continue
			if visible[base + line * cols + col] > 0:
				return true
	return false


## Whether `player` keeps a last-seen record of building `id` (LastSeen's live entries).
static func _remembered(world: World, player: int, id: int) -> bool:
	if player < 0 or player >= world.ghost_count.size():
		return false
	var first: int = player * world.ghost_cap
	var ids: PackedInt32Array = world.ghost_id
	for entry: int in range(first, first + world.ghost_count[player]):
		if ids[entry] == id:
			return true
	return false
