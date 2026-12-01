class_name MissionCapture
extends RefCounted
## The mission mechanics' part of `MatchSnapshot.capture` (P726, P725; ADR 0056 sections 6 to 8 and
## 14), kept apart so MatchSnapshot stays under gdlint's 1,000 lines. Called from the one
## `capture()` that SYNC and WORKER share; the fields and their fog rules are documented on
## `MatchSnapshot.mission_member_state` and `mission_routes`.


## The mechanics' copies and the locked ids (see `MatchSnapshot.mission_member_state` and
## `mission_routes`): an item the mission's player has not found is masked. Allocates only the
## copies.
static func mechanics(snap: MatchSnapshot, world: World) -> void:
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
		if (
			(
				world.mission_groups[group * stride + MissionLoad.Group.FLAGS]
				& MissionGroupDef.Flag.LOCKED
			)
			== 0
		):
			continue
		var first: int = world.mission_groups[group * stride + MissionLoad.Group.FIRST]
		for slot: int in range(first, first + world.mission_group_size[group]):
			var id: int = world.mission_member_id[slot]
			var row: int = world.index_of(id)
			var live: bool = world.mission_member_state[slot] == MissionGroupDef.MemberState.LIVE
			if live and row >= 0 and world.hp[row] > 0:
				snap.mission_locked_ids.append(id)
	snap.mission_locked_ids.sort()
	var bit: int = 1 << world.mission_player
	for item: int in snap.mission_item_state.size():
		if snap.mission_item_found[item] & bit == 0:
			snap.mission_item_state[item] = -1
			snap.mission_item_x[item] = 0
			snap.mission_item_y[item] = 0
			snap.mission_item_holder[item] = 0


## Each site's holding building id while the mission's player sees a cell of its footprint or keeps
## a last-seen record of it, else 0 (see `MatchSnapshot.mission_site_holding`).
static func holding(snap: MatchSnapshot, world: World) -> void:
	var sites: int = world.mission_site_freed.size()
	snap.mission_site_holding = PackedInt32Array()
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
	for line: int in range(origin.y, origin.y + maxi(world.type_foot_h[type], 1)):
		for col: int in range(origin.x, origin.x + maxi(world.type_foot_w[type], 1)):
			if line < 0 or col < 0 or line >= fog.rows or col >= fog.cols:
				continue
			if fog.visible[base + line * fog.cols + col] > 0:
				return true
	return false


## Whether `player` keeps a last-seen record of building `id` (LastSeen's live entries).
static func _remembered(world: World, player: int, id: int) -> bool:
	if player < 0 or player >= world.ghost_count.size():
		return false
	var first: int = player * world.ghost_cap
	for entry: int in range(first, first + world.ghost_count[player]):
		if world.ghost_id[entry] == id:
			return true
	return false
