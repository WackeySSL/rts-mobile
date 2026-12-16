class_name Production
extends RefCounted
## The PRODUCTION phase and its Commands (ADR 0017 section 5, ADR 0018 section 5): the queues
## advance, finished units spawn at their exit and leave for the rally point, finished structures
## turn ready, and a structure placed first rises on the map. QUEUE pays and joins the queue of the
## item's tab, CANCEL refunds, `run` advances each queue's head and ProductionSpawn puts a finished
## unit on the map. A finished research item (the RESEARCH tab, ADR 0036 section 10) spawns nothing:
## `Upgrades.finish` sets its upgrade's bit. A finished structure (the
## STRUCTURES tab, plan row P73b) is not spawned: its head stops at 100 % and waits, with no state
## of its own ("ready" is progress at the goal), until PLACE puts it on the map or CANCEL takes it
## out; PLACE builds it complete through `World.add_building` and ProductionSpawn gives a refinery
## its free harvester.
##
## Place first (ADR 0026, plan row P128, beside the queue path until P131): `PLACE [type]` takes the
## whole price at once and puts the building on the map as a site (`build_left` above 0, its tiles
## blocked, hit points at `construct_start_hp_percent`); `run` first advances every site by
## `PROGRESS_PER_TICK` (`Power.scaled`: less on low power) while its owner is not defeated and it is
## not blacked out, its hit points rising with the work (`_site_hp`), and at 0 it is complete: its
## strike charge starts, a refinery's free harvester comes and `stat_built` counts it. A site makes
## and uses no power, produces nothing, meets no requirement and keeps nobody alive (the skips are
## in `producer_row`, `_owns`, `Power`, `Combat`, `Strike`, `Harvest` and `Outcome`; each tests
## `build_left` against 0, so a cancelled row, -1, is no more complete than a site). The walk comes
## first, so a barracks that completes in a step serves its queue in the same step; the queues
## still use the power totals of ECONOMY, and a step that completed a site ends with `Power.run`
## again, so that the totals equal a rebuild from the rows at the checkpoint. `CANCEL_BUILD`
## (`apply_cancel_build`) gives back `construct_refund_percent` of the price in COMMANDS and marks
## the site `CANCELLED` with 0 hit points; REMOVE takes the row out, counting no loss (ADR 0026
## section 6).
##
## A queue is identified by `queue = player * TABS + tab`. Its items are the `queue_count[queue]`
## type indexes in `queue_type` from `queue * queue_slots` on, the head first; a slot past the count
## holds -1. `queue_progress[queue]` is the head's progress in hundredths of a tick: the head is
## done at `type_build_ticks * PROGRESS_PER_TICK`. The queues of a defeated player (`defeated_tick`
## above 0, plan row P76) stop where they are: no progress and no spawn, whatever producers the
## player still owns (a surrender leaves them), and nothing is refunded.

## Hundredths of a tick: the resolution of `queue_progress` (a structural unit, like a tile's
## 1,000 milli). A head gains this much per tick (ADR 0018 section 5), or `low_power_percent` of it
## while its player is on low power (`Power.scaled`, ADR 0018 section 4).
const PROGRESS_PER_TICK: int = 100

## The `build_left` of a site that CANCEL_BUILD cancelled: it has 0 hit points and leaves in the
## REMOVE of the same tick, so it is gone for every phase after REMOVE (FLOW to FIRE still see it in
## that tick). Not complete (0), not a site under way (above 0), but it still holds the site slot,
## its tiles and its reach until REMOVE (`_sites_of`).
const CANCELLED: int = -1

## The `build_left` of a building that SELL sold (ADR 0037 section 3): hit points 0, gone in the
## REMOVE of the same tick with DIED flag 3 (`Removal.died_flag`), no loss counted. -2 is
## `Carry.BOARDED`.
const SOLD: int = -3

## Where in a DIED record (`World.remove_dead`) the flag is: 1 for a row whose `build_left` was
## `CANCELLED`, 2 for `Carry.BOARDED`, 3 for `SOLD`, 0 for every other death
## (`Removal.died_flag`). The view reads it to draw no wreck or crater.
const DIED_CANCEL_FLAG_AT: int = 6

## One PRODUCTION step: the head of every queue that has a producer gains PROGRESS_PER_TICK, or
## `low_power_percent` of it on low power (every tab, STRUCTURES included), never past its goal. A
## done unit spawns (ProductionSpawn.spawn) and leaves the queue; a done research item
## (`Upgrades.finish`, ADR 0036 section 10) sets its upgrade's bit and spawns nothing;
## one that cannot spawn yet waits at 100 %, and so does a done structure, until PLACE or CANCEL.
## Players ascending, then tabs. A queue without a producer waits, and so does every queue of a
## defeated player, and every queue whose producer is blacked out
## (P111, ADR 0023 section 10: its `offline_until` is above the stamp, `world.tick + 1`): the head
## keeps its progress, nothing spawns, and it goes on from there at the stamp that reaches
## `offline_until`. The loop runs over the arrays as sized, so a hand-built World
## whose player_count was raised after prepare() has no queue for the late players. The
## construction walk (`_build_sites`) runs before the queues; a step that completed a site sums the
## power totals again after them.
@warning_ignore("integer_division")
static func run(world: World) -> void:
	var built: bool = _build_sites(world)
	var defeated: PackedInt32Array = world.defeated_tick
	var counts: PackedInt32Array = world.queue_count
	var progress: PackedInt32Array = world.queue_progress
	var items: PackedInt32Array = world.queue_type
	var build_ticks: PackedInt32Array = world.type_build_ticks
	var offline: PackedInt32Array = world.offline_until
	var slots: int = world.queue_slots
	var stamp: int = world.tick + 1
	for queue: int in range(World.TABS, counts.size()):
		var tab: int = queue % World.TABS
		if counts[queue] == 0:
			continue
		var player: int = queue / World.TABS
		if defeated[player] != 0:
			continue
		var producer: int = producer_row(world, player, tab)
		if producer < 0 or offline[producer] > stamp:
			continue
		var head: int = items[queue * slots]
		var done: int = build_ticks[head] * PROGRESS_PER_TICK
		var step: int = Power.scaled(world, player, PROGRESS_PER_TICK)  # Less on low power.
		progress[queue] = mini(progress[queue] + step, done)
		if tab == World.Tab.RESEARCH and progress[queue] >= done:
			Upgrades.finish(world, player, head)  # Spawns nothing (ADR 0036 section 10).
			remove_item(world, queue, 0)
		elif (
			tab != World.Tab.STRUCTURES
			and progress[queue] >= done
			and ProductionSpawn.spawn(world, player, head, producer)
		):
			remove_item(world, queue, 0)
			world.stat_built[player] += 1
	if built:
		Power.run(world)  # A site that is complete now makes or uses power (see _build_sites).


## QUEUE `[type_index]`: true when the item joined the player's queue and its cost was paid. The
## type needs a tab (a structure's too), the player a producer of that tab (producer_row) whose
## faction may queue it (`_faction_allows`) and a row of the type's requirement (if it has one), the
## queue room and at least the type's cost in credits; a FLIGHT item also needs room under the
## pad cap (`Air.cap_room`, ADR 0036 section 6), and a research item needs its upgrade unresearched
## and not queued (`Upgrades.queue_refused`, section 10). A type the mission forbids the player
## (`allowed`, ADR 0056 section 10) is refused.
static func apply_queue(world: World, command: Command) -> bool:
	if command.payload.size() != 1:
		return false
	var type: int = command.payload[0]
	if type < 0 or type >= world.type_tab.size():
		return false
	var tab: int = world.type_tab[type]
	var player: int = command.player_id
	if not allowed(world, player, type):
		return false
	if tab < 0 or tab >= World.TABS:
		return false
	var producer: int = producer_row(world, player, tab)
	if producer < 0 or not _faction_allows(world, type, producer):
		return false
	var queue: int = player * World.TABS + tab
	var count: int = world.queue_count[queue]
	var cost: int = Rescue.price(world, player, type)
	if (
		count >= world.queue_slots
		or world.credits[player] < cost
		or not _owns(world, player, world.type_requires[type])
		or (tab == World.Tab.FLIGHT and not Air.cap_room(world, player))
		or Upgrades.queue_refused(world, player, type)
		or Deploy.queue_refused(world, player, type)
	):
		return false
	world.credits[player] -= cost
	if cost < world.type_cost[type]:
		Rescue.record(world, cost, 0)  # The rescue price (plan row 238); the item waits.
	world.queue_type[queue * world.queue_slots + count] = type
	world.queue_count[queue] = count + 1
	return true


## Whether the mission lets `player` build type `type` (ADR 0056 section 10): its byte in
## `mission_allowed` (`player * types + type`), all 1 without a mission and changed by `ALLOW`. An
## entry past the array (a hand-built World before `size_match_state`) is allowed.
static func allowed(world: World, player: int, type: int) -> bool:
	var at: int = player * world.type_ids.size() + type
	if player < 0 or type < 0 or at >= world.mission_allowed.size():
		return true
	return world.mission_allowed[at] == 1


## CANCEL `[tab, slot]`: true when the item in that slot of the player's queue left it and its
## whole cost came back. The later items move up; cancelling the head starts the next one at 0.
static func apply_cancel(world: World, command: Command) -> bool:
	if command.payload.size() != 2:
		return false
	var tab: int = command.payload[0]
	var slot: int = command.payload[1]
	if tab < 0 or tab >= World.TABS:
		return false
	var player: int = command.player_id
	var queue: int = player * World.TABS + tab
	if slot < 0 or slot >= world.queue_count[queue]:
		return false
	var type: int = world.queue_type[queue * world.queue_slots + slot]
	world.credits[player] += Rescue.queue_refund(world, player, tab, slot, type)
	remove_item(world, queue, slot)
	if slot == 0:
		var producer: int = producer_row(world, player, tab)
		if producer >= 0:
			world.exit_left[producer] = 0  # The gate of a cancelled head closes (ADR 0060).
	return true


## PLACE: true when the player's ready STRUCTURES head was built at the point (ADR 0018 section 5),
## or, with the payload `[type_index]`, a site of that type was started there (`_place_site`).
## The payload is empty and the head is ready (its progress at the goal; a producer is not asked
## for, so a structure finished before its Headquarters died can still be placed). The footprint's
## origin is the tile that holds the point, and `Placement.reason` must say OK: a failing reason
## drops the command and leaves the head ready. Then the building comes complete
## (`World.add_building`, which a full row table refuses), the head leaves the queue, `stat_built`
## counts it and a refinery gets its free harvester (ProductionSpawn.spawn_free). The cost was paid
## when the item was queued, so the credits do not move. A head the mission forbids now (an `ALLOW`
## closed it after it was queued) is not placed and stays ready. Event cadence: one
## `PlacementInput` per call.
@warning_ignore("integer_division")
static func apply_place(world: World, command: Command) -> bool:
	if command.payload.size() == 1:
		return _place_site(world, command)
	if not command.payload.is_empty():
		return false
	var player: int = command.player_id
	var queue: int = player * World.TABS + World.Tab.STRUCTURES
	if world.queue_count[queue] == 0:
		return false
	var head: int = world.queue_type[queue * world.queue_slots]
	if world.queue_progress[queue] < world.type_build_ticks[head] * PROGRESS_PER_TICK:
		return false
	if not allowed(world, player, head):
		return false
	# A negative point is outside the map; `/` would truncate it to tile 0.
	var col: int = command.target_x / World.MILLI_PER_TILE if command.target_x >= 0 else -1
	var line: int = command.target_y / World.MILLI_PER_TILE if command.target_y >= 0 else -1
	var input: PlacementInput = PlacementInput.of_world(world)
	if Placement.reason(input, player, head, col, line) != Placement.Reason.OK:
		return false
	var id: int = world.add_building(player, head, col, line)
	if id == 0:
		return false
	remove_item(world, queue, 0)
	Rescue.placed(world, player, head, id)
	world.stat_built[player] += 1
	ProductionSpawn.spawn_free(world, world.index_of(id))
	return true


## PLACE `[type_index]` (ADR 0026 section 2): true when a site of the type was started at the point.
## Valid when the type is a STRUCTURES type with a build time of at least 1; the player owns a
## complete STRUCTURES producer that is not blacked out and whose faction allows the type; the
## type's requirement is owned complete; the credits cover the price; the player has fewer than
## `construction_sites_max` sites; the mission allows the type (`allowed`); and `Placement.reason`
## says OK for the tile that holds the point and `Buildings.add` accepts the row. Then the whole
## price is paid, `build_left` is the type's build time in hundredths of a tick and the hit points
## are the starting share. Event cadence.
@warning_ignore("integer_division")
static func _place_site(world: World, command: Command) -> bool:
	var type: int = command.payload[0]
	var player: int = command.player_id
	if type < 0 or type >= world.type_tab.size() or world.type_build_ticks[type] < 1:
		return false
	if world.type_tab[type] != World.Tab.STRUCTURES or not allowed(world, player, type):
		return false
	var producer: int = producer_row(world, player, World.Tab.STRUCTURES)
	if producer < 0 or world.offline_until[producer] > world.tick + 1:
		return false
	var cost: int = Rescue.price(world, player, type)
	if (
		not _faction_allows(world, type, producer)
		or not _owns(world, player, world.type_requires[type])
		or world.credits[player] < cost
		or _sites_of(world, player) >= world.construction_sites_max
	):
		return false
	# A negative point is outside the map; `/` would truncate it to tile 0.
	var col: int = command.target_x / World.MILLI_PER_TILE if command.target_x >= 0 else -1
	var line: int = command.target_y / World.MILLI_PER_TILE if command.target_y >= 0 else -1
	var input: PlacementInput = PlacementInput.of_world(world)
	if Placement.reason(input, player, type, col, line) != Placement.Reason.OK:
		return false
	if Buildings.add(world, player, type, col, line, false) == 0:
		return false
	var row: int = world.unit_id.size() - 1
	var done: int = world.type_build_ticks[type] * PROGRESS_PER_TICK
	world.credits[player] -= cost
	if cost < world.type_cost[type]:
		Rescue.record(world, cost, world.unit_id[row])  # The rescue price (plan row 238).
	world.build_left[row] = done
	var top: int = world.type_max_hp[type]
	world.hp[row] = _site_hp(top, world.construct_start_hp_percent, done, 0)
	return true


## CANCEL_BUILD (ADR 0026 section 6): true when the site `target_id` was cancelled. Valid when the
## payload is empty and the id names a row of the command's player with work left (`build_left`
## above 0): an enemy's row, a neutral or complete building, a unit, a row already cancelled this
## tick and an unknown id are dropped. Then `construct_refund_percent` of the type's price goes back
## to the player (`refund`, whatever the work done or the damage taken), the hit points fall to 0
## and `build_left` becomes `CANCELLED`. The row stays until REMOVE, later in the same tick: its
## tiles block, it still gives reach and holds the site slot until then (so a PLACE of the same tick
## starts nothing), and TARGETING and FIRE may still pick it, as for any row. Event cadence.
static func apply_cancel_build(world: World, command: Command) -> bool:
	if not command.payload.is_empty():
		return false
	var row: int = world.index_of(command.target_id)
	var player: int = command.player_id
	if row < 0 or world.owner[row] != player or world.build_left[row] <= 0:
		return false
	var price: int = Rescue.row_price(world, row)  # The type's cost, or what a rescue paid.
	world.credits[player] += refund(price, world.construct_refund_percent)
	world.hp[row] = 0
	world.build_left[row] = CANCELLED
	return true


## SELL (ADR 0037 section 3): `target_id` is an own complete building with a price (the
## Headquarters, price 0, a site and a unit are refused), and the payload is empty. The owner gets
## `sale_refund` at once, the row's hit points fall to 0 and `build_left` becomes `SOLD`; REMOVE
## takes the row out in the same tick. Queues and rally points are per player and tab and stay.
@warning_ignore("integer_division")
static func apply_sell(world: World, command: Command) -> bool:
	var row: int = world.index_of(command.target_id)
	var player: int = command.player_id
	if not command.payload.is_empty() or row < 0 or world.owner[row] != player:
		return false
	var type: int = world.type_index[row]
	if type >= world.type_foot_w.size() or world.type_foot_w[type] <= 0:
		return false
	if world.build_left[row] != 0 or world.hp[row] <= 0 or world.type_cost[type] <= 0:
		return false
	var price: int = Rescue.row_price(world, row)  # The type's cost, or what a rescue paid.
	world.credits[player] += sale_refund(
		price, world.sell_refund_percent, world.hp[row], world.type_max_hp[type]
	)
	world.hp[row] = 0
	world.build_left[row] = SOLD
	return true


## What a sale pays (ADR 0037 section 3): `floor(price * percent * hp / (100 * max_hp))`, with `hp`
## held to `max_hp` and `max_hp` to at least 1. The sim's math, which the Sell button's "+N" label
## shares (`sell_refund_percent` of the snapshot).
@warning_ignore("integer_division")
static func sale_refund(price: int, percent: int, hp: int, max_hp: int) -> int:
	var top: int = maxi(max_hp, 1)
	return price * percent * clampi(hp, 0, top) / (100 * top)


## What a cancel gives back: `percent` of `cost`, in integers (truncated). The sim's math, which the
## Cancel button's label shares (`construct_refund_percent` of the snapshot).
@warning_ignore("integer_division")
static func refund(cost: int, percent: int) -> int:
	return cost * percent / 100


## How many sites `player` has: building rows with `build_left` above 0, the sites under way, and
## the cancelled rows that REMOVE has not taken out yet (-1). A cancelled row keeps its slot until
## it leaves, as it keeps its tiles, its building-cap place and its reach (`Placement`), so a
## CANCEL_BUILD and a PLACE of one tick cannot move a site across the map. A sold row (`SOLD`) never
## held a slot, so a SELL and a PLACE of one tick both work. The derived building list is brought up
## to date first. Event cadence.
static func _sites_of(world: World, player: int) -> int:
	Buildings.rebuild_lists(world)
	var owners: PackedInt32Array = world.owner
	var pending: PackedInt32Array = world.build_left
	var count: int = 0
	for row: int in world.building_rows:
		var site: bool = pending[row] > 0 or pending[row] == CANCELLED
		if owners[row] == player and site:
			count += 1
	return count


## The hit points of a site after `work` hundredths of a tick of the `done` its type takes: the
## starting share of `top` (the type's max hp; `percent` is `construct_start_hp_percent`, at least
## 1 hit point) plus the rest in proportion to the work done, `top` at `done`. Integers, from values
## alone, so a loop over the sites aliases the tables once; `_build_sites` adds the difference of
## two of these per step, so damage a site has taken stays taken (ADR 0026 section 3).
@warning_ignore("integer_division")
static func _site_hp(top: int, percent: int, done: int, work: int) -> int:
	var start: int = mini(maxi(1, top * percent / 100), top)
	return start + (top - start) * work / done


## The construction walk of `run` (ADR 0026 section 3): the building rows ascending, each with
## `build_left` above 0 whose owner is not defeated and which is not blacked out (its
## `offline_until` is not above the stamp `world.tick + 1`) gains `Power.scaled(PROGRESS_PER_TICK)`
## of work, never past its goal, and its hit points rise by the step of `_site_hp`. A site that
## reaches 0 is complete in the same step: `Strike.start_charge`, the free unit of a refinery
## (`ProductionSpawn.spawn_free`) and `stat_built`. The site goes on when its owner's Headquarters
## is gone. The list is rebuilt first (a no-op when `rows_version` has not moved since ECONOMY);
## a free unit only appends a row, so the list the walk reads stays valid. No allocation. Returns
## whether a site was completed: it makes or uses power from now on, but ECONOMY summed the totals
## before this walk, so `run` sums them again at its end (`Power.run` writes the totals from the
## rows alone and uses the stamp of the step, so a second call in one step equals a rebuild; ADR
## 0016, the rebuild test at every checkpoint).
static func _build_sites(world: World) -> bool:
	Buildings.rebuild_lists(world)
	var owners: PackedInt32Array = world.owner
	var types: PackedInt32Array = world.type_index
	var pending: PackedInt32Array = world.build_left
	var hit_points: PackedInt32Array = world.hp
	var offline: PackedInt32Array = world.offline_until
	var defeated: PackedInt32Array = world.defeated_tick
	var build_ticks: PackedInt32Array = world.type_build_ticks
	var max_hp: PackedInt32Array = world.type_max_hp
	var percent: int = world.construct_start_hp_percent
	var stamp: int = world.tick + 1
	var finished: bool = false
	for row: int in world.building_rows:
		var left: int = pending[row]
		var player: int = owners[row]
		if left <= 0 or player < 1 or player >= defeated.size() or defeated[player] != 0:
			continue
		if offline[row] > stamp:
			continue
		var type: int = types[row]
		var done: int = build_ticks[type] * PROGRESS_PER_TICK
		if done < 1:
			continue  # A hand-built site of a type with no build time; PLACE drops such a type.
		var step: int = mini(Power.scaled(world, player, PROGRESS_PER_TICK), left)
		var work: int = done - left
		var top: int = max_hp[type]
		pending[row] = left - step
		hit_points[row] += (
			_site_hp(top, percent, done, work + step) - _site_hp(top, percent, done, work)
		)
		if left == step:
			finished = true
			Strike.start_charge(world, row)
			world.stat_built[player] += 1
			ProductionSpawn.spawn_free(world, row)
	return finished


## Takes the item in `slot` out of `queue` and moves the later ones up, leaving -1 in the freed last
## slot. Removing the head (slot 0) resets the progress, so the next item starts at 0. The credits
## and the stats are the caller's.
static func remove_item(world: World, queue: int, slot: int) -> void:
	var items: PackedInt32Array = world.queue_type
	var base: int = queue * world.queue_slots
	var last: int = world.queue_count[queue] - 1
	for at: int in range(base + slot, base + last):
		items[at] = items[at + 1]
	items[base + last] = -1
	world.queue_count[queue] = last
	if slot == 0:
		world.queue_progress[queue] = 0


## The row of the player's primary producer of `tab` (ADR 0018 section 5): the lowest-id building
## of that player whose type produces the tab and which is complete (a site is no producer, ADR 0026
## section 4); -1 when there is none. The derived building list is brought up to date first (a
## no-op when `rows_version` has not moved since ECONOMY rebuilt it).
static func producer_row(world: World, player: int, tab: int) -> int:
	Buildings.rebuild_lists(world)
	var owners: PackedInt32Array = world.owner
	var types: PackedInt32Array = world.type_index
	var produces: PackedInt32Array = world.type_produces
	var buildings: PackedInt32Array = world.building_rows
	var pending: PackedInt32Array = world.build_left
	for row: int in buildings:
		if owners[row] == player and produces[types[row]] == tab and pending[row] == 0:
			return row
	return -1


## The producer-faction rule (ADR 0023 section 6): a type with no faction (-1) is queued at any
## producer; one with a faction only at a producer of that faction, so a producer with no faction
## queues only the types with none. A player's faction is the faction of what it owns: no state.
static func _faction_allows(world: World, type: int, producer: int) -> bool:
	var faction: int = world.type_faction[type]
	return faction < 0 or faction == world.type_faction[world.type_index[producer]]


## Whether the player owns a complete row of `type` (-1 = no requirement); a site meets none.
static func _owns(world: World, player: int, type: int) -> bool:
	if type < 0:
		return true
	var owners: PackedInt32Array = world.owner
	var types: PackedInt32Array = world.type_index
	var pending: PackedInt32Array = world.build_left
	for row: int in owners.size():
		if owners[row] == player and types[row] == type and pending[row] == 0:
			return true
	return false
