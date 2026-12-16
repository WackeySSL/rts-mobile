class_name Rescue
extends RefCounted
## The refinery rescue price (plan row 238, Michael 2026-12-16): a Skirmish starts with 2000
## credits and a refinery costs 1400, so a player who spends below that before building one, and has
## no harvester, can never earn again. On Easy only, the human seat (`World.rescue_seat`, set at
## load from the level's `AiDifficultyDef.refinery_rescue` through MatchSetup and MatchRunner) may
## then buy its next refinery for the credits it has, 0 included: `price` is min(cost, credits)
## while `open` holds. The price is paid when the item is queued (QUEUE) or the site started (PLACE
## with a type); the record (`rescue_paid`, `rescue_id`) keeps what was paid, so a cancel (CANCEL,
## CANCEL_BUILD) gives back exactly that, and a sale works out its share from it. A computer seat,
## a mission, a lesson, Normal and Hard have seat 0: every price is the type's cost. Pure integer
## math over the World; the build panel reads the same rule from the snapshot (`open` at capture).

## `rescue_paid` without a record.
const NONE: int = -1


## Sets the rescue seat at load (setup, never mid-match: a world past tick 0 is left as it is). 0
## turns it off; a player outside 1..player_count of a prepared world is refused.
static func set_seat(world: World, player: int) -> void:
	if world.tick != 0 or player < 0 or (world.prepared and player > world.player_count):
		return
	world.rescue_seat = player


## Whether `player` may buy a refinery at the rescue price now: it is the rescue seat, owns no
## refinery (complete, a site, or a row REMOVE has not taken yet) and no harvester, and holds no
## money it could get back: no item in any of its queues (a queued harvester or refinery included)
## and no site of any type. Else a player could queue something dear, buy the refinery cheap and
## cancel the item for its whole cost. The credits are not asked here (`price` takes the lower).
static func open(world: World, player: int) -> bool:
	if player == 0 or player != world.rescue_seat:
		return false
	var types: PackedInt32Array = world.type_index
	var owners: PackedInt32Array = world.owner
	for row: int in owners.size():
		if owners[row] != player:
			continue
		if _refinery(world, types[row]) or _harvester(world, types[row]):
			return false
		if world.build_left[row] > 0:
			return false
	for tab: int in World.TABS:
		var queue: int = player * World.TABS + tab
		if queue < world.queue_count.size() and world.queue_count[queue] > 0:
			return false
	return true


## What `player` pays for `type` now: the type's cost, or the player's credits when they are fewer
## and the type is a refinery while the rescue is `open`.
static func price(world: World, player: int, type: int) -> int:
	var cost: int = world.type_cost[type]
	if world.rescue_seat == 0 or not _refinery(world, type) or world.credits[player] >= cost:
		return cost
	return maxi(world.credits[player], 0) if open(world, player) else cost


## Records a rescued purchase of `paid` (below the type's cost): `id` 0 while the item waits in the
## queue, else the site's building id.
static func record(world: World, paid: int, id: int) -> void:
	world.rescue_paid = paid
	world.rescue_id = id


## The queued rescue item became the building `id` (PLACE of the head): the record follows it.
static func placed(world: World, player: int, type: int, id: int) -> void:
	if player == world.rescue_seat and world.rescue_paid != NONE and world.rescue_id == 0:
		if _refinery(world, type):
			world.rescue_id = id


## What a CANCEL of `slot` of `player`'s queue `tab` gives back for `type`: what was paid for the
## rescued item (the first refinery in the STRUCTURES queue while the record waits there), whose
## record ends; the type's cost for any other item.
static func queue_refund(world: World, player: int, tab: int, slot: int, type: int) -> int:
	if (
		player != world.rescue_seat
		or world.rescue_paid == NONE
		or world.rescue_id != 0
		or tab != World.Tab.STRUCTURES
		or slot != _first_queued(world, player)
	):
		return world.type_cost[type]
	var paid: int = world.rescue_paid
	record(world, NONE, 0)
	return paid


## The price a cancel or sale of building `row` works from: what was paid for the rescued row, whose
## record ends (the row leaves), or the type's cost.
static func row_price(world: World, row: int) -> int:
	if world.rescue_paid == NONE or world.rescue_id == 0 or world.unit_id[row] != world.rescue_id:
		return world.type_cost[world.type_index[row]]
	var paid: int = world.rescue_paid
	record(world, NONE, 0)
	return paid


## The slot of the first refinery in `player`'s STRUCTURES queue, or -1.
static func _first_queued(world: World, player: int) -> int:
	var queue: int = player * World.TABS + World.Tab.STRUCTURES
	if queue >= world.queue_count.size():
		return -1
	for slot: int in world.queue_count[queue]:
		if _refinery(world, world.queue_type[queue * world.queue_slots + slot]):
			return slot
	return -1


## A refinery type has a dock (Harvest's rule; `BuildingDef.dock` defaults to (0, 0)).
static func _refinery(world: World, type: int) -> bool:
	return world.type_dock_x[type] != 0 or world.type_dock_y[type] != 0


## A harvester type carries ore.
static func _harvester(world: World, type: int) -> bool:
	return world.type_harvest[type] > 0
