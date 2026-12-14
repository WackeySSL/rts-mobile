class_name Outcome
extends RefCounted
## Rally points, surrender and the end of a match (ADR 0017 sections 4 and 5, ADR 0018 sections 6
## and 7). `run` is the defeat and victory check, the last step of PRODUCTION; RALLY and SURRENDER
## are Commands that `Sim._apply` hands here after its `_playing` gate (the rule "a defeated player
## sends none" is the gate's, so the two `apply_*` functions do not ask for it).
##
## Defeat. A player is defeated when `defeated_tick` is set, to the tick the defeating step
## produces, `world.tick + 1` (0 keeps meaning "playing", so a defeat on the first step reads 1).
## SURRENDER sets it in COMMANDS. `run` sets it for a player still playing whose `had_producer` is 1
## and who owns no complete building that produces a tab and no living HQ vehicle (ADR 0063
## section 7, P856: a row whose type can deploy, `type_deploys_to` >= 0, with hp above 0 and no
## removal mark, so driving, setting up or still in its factory's door). A ready structure in a
## queue does not save the player, nor does a site under construction (ADR 0026 section 4) or a
## vehicle still in a queue, and a side that never owned a producer (the perf arena, the controls
## scenario, a hand-built World with units only) is never defeated by this rule. The vehicles are
## scanned only for a player with no producer left (the last stand), so a usual tick pays nothing
## new.
##
## The end. Once somebody has been defeated and at most one player is still playing, the match ends:
## `match_end_tick` is `world.tick + 1` and `winner` is the player left, or 0 when the last players
## fell on the same tick (a draw). Nobody having been defeated, a World with one player is no match
## that has ended, so a lone side keeps playing. In a mission won by its local player, the open
## KEEP_GROUP and UNSEEN bonuses are closed first (`MissionActions.close_bonuses`, P892). After the
## end `run` changes nothing, so the values the runner published stay as they were; `Sim._apply`
## drops every Command from then on.
##
## What a defeat does not do (plan row P76's decisions): the rows of a defeated player stay on the
## map, only its queues stop (`Production.run` skips them).
##
## The losses. `count_losses`, called by `World.remove_dead` before its compaction, adds each dying
## row to its owner's `stat_lost_buildings` (a type with a footprint, `type_foot_w` above 0) or
## `stat_lost_units` (any other row), once per death, for an owner whose `had_producer` is 1 (lead
## decision of 2026-10-26: every real match sets it at load through its scenario buildings, while
## the perf arena and a World of units only never do, so their `players` section and golden hashes
## stay as they were). Neutral rows (owner 0) count for nobody. A site that CANCEL_BUILD cancelled
## (`build_left` -1, hit points 0 until REMOVE) and a building that SELL sold (`build_left` -3) are
## no loss: the owner chose it and got its refund.


## The defeat and victory check, after the queues. No end yet, one pass over the players ascending
## (the players past the arrays of a hand-built World are not playing, as in `Sim._playing`). The
## cost on a tick where nobody is a candidate (every player defeated or without a producer) is the
## loop over the players, nothing else.
static func run(world: World) -> void:
	if world.match_end_tick > 0:
		return
	var defeated: PackedInt32Array = world.defeated_tick
	var had: PackedInt32Array = world.had_producer
	var stamp: int = world.tick + 1
	var playing: int = 0
	var left: int = 0
	var fallen: bool = false
	for player: int in range(1, mini(defeated.size(), had.size())):
		if (
			defeated[player] == 0
			and had[player] == 1
			and not _owns_producer(world, player)
			and not _owns_deployer(world, player)
		):
			defeated[player] = stamp
		if defeated[player] == 0:
			playing += 1
			left = player
		else:
			fallen = true
	if fallen and playing <= 1:
		if world.mission_period > 0 and playing == 1 and left == world.mission_player:
			MissionActions.close_bonuses(world)  # A mission won by the standard rule (P892).
		world.match_end_tick = stamp
		world.winner = left if playing == 1 else 0


## RALLY: true when the point became the rally point of the tab that the building produces. The
## command names (`target_id`) a building of the player's own whose type produces INFANTRY or
## VEHICLES (ADR 0018 section 6; the Headquarters produces STRUCTURES, whose items are placed and
## never leave for a point, so it is refused), and carries no payload. The point is clamped to the
## map, 0 up to the last milli-tile of each axis, because a stored value below 0 means "no rally
## point" to ProductionSpawn. Anything else is dropped and counted by the caller. FLIGHT and
## RESEARCH (TABS 5, P232) are refused too: a research item leaves for no point, and an aircraft
## spawns over a pad (ADR 0036 section 6); P241 may widen the bound to FLIGHT if that section wants
## a rally.
static func apply_rally(world: World, command: Command) -> bool:
	if not command.payload.is_empty():
		return false
	var row: int = world.index_of(command.target_id)
	if row < 0 or world.owner[row] != command.player_id:
		return false
	var type: int = world.type_index[row]
	var produces: PackedInt32Array = world.type_produces
	if type >= produces.size():
		return false
	var tab: int = produces[type]
	var queue: int = command.player_id * World.TABS + tab
	if tab < World.Tab.INFANTRY or tab > World.Tab.VEHICLES or queue >= world.rally_x.size():
		return false
	world.rally_x[queue] = clampi(command.target_x, 0, maxi(world.map_w - 1, 0))
	world.rally_y[queue] = clampi(command.target_y, 0, maxi(world.map_h - 1, 0))
	return true


## SURRENDER: true when the player was defeated at once, which is `world.tick + 1`, the stamp `run`
## gives a defeat of the same step. The match ends in the same step's `run` when no other player
## is left but one. The payload is empty.
static func apply_surrender(world: World, command: Command) -> bool:
	var player: int = command.player_id
	if not command.payload.is_empty() or player < 1 or player >= world.defeated_tick.size():
		return false
	world.defeated_tick[player] = world.tick + 1
	return true


## Adds every row with hp of 0 or less to its owner's loss count (see the header). It reads the rows
## as they stand, so `World.remove_dead` calls it before the compaction, once per tick that has a
## death; a row is gone after that and cannot count twice. One pass over the rows ascending, over
## aliased arrays, no allocation. An owner past the per-player arrays of a hand-built World, or a
## type past the footprint table, is a unit (or nobody) rather than an error. A cancelled site
## (`Production.CANCELLED`), a sold building (`Production.SOLD`) and a squad that boarded
## (`Carry.BOARDED`) count for nobody, nor does a captive lifted out (`Mission.EXTRACTED`, P721)
## or a claimed vehicle (`Mission.CLAIMED`, P724), and neither does a vehicle that deployed
## (`Deploy.DEPLOYED`, ADR 0063 section 5).
static func count_losses(world: World) -> void:
	var alive: PackedInt32Array = world.hp
	var pending: PackedInt32Array = world.build_left
	var owners: PackedInt32Array = world.owner
	var types: PackedInt32Array = world.type_index
	var widths: PackedInt32Array = world.type_foot_w
	var had: PackedInt32Array = world.had_producer
	var lost_units: PackedInt32Array = world.stat_lost_units
	var lost_buildings: PackedInt32Array = world.stat_lost_buildings
	var players: int = mini(had.size(), mini(lost_units.size(), lost_buildings.size()))
	for row: int in alive.size():
		var player: int = owners[row]
		if alive[row] > 0 or player < 1 or player >= players or had[player] != 1:
			continue
		if (
			pending[row] == Production.CANCELLED
			or pending[row] == Production.SOLD
			or pending[row] == Carry.BOARDED
			or pending[row] == Deploy.DEPLOYED
			or pending[row] == Mission.EXTRACTED
			or pending[row] == Mission.CLAIMED
		):
			continue
		if types[row] < widths.size() and widths[types[row]] > 0:
			lost_buildings[player] += 1
		else:
			lost_units[player] += 1


## Whether `player` owns a living HQ vehicle (see the header): a row of a type that deploys
## (`type_deploys_to` >= 0) with hp above 0 and no removal mark (`build_left` below 0: cancelled,
## sold, boarded, extracted, claimed or `Deploy.DEPLOYED`). One pass over the rows, the first found
## ends it; run only in a last stand.
static func _owns_deployer(world: World, player: int) -> bool:
	var owners: PackedInt32Array = world.owner
	var types: PackedInt32Array = world.type_index
	var deploys: PackedInt32Array = world.type_deploys_to
	var alive: PackedInt32Array = world.hp
	var marks: PackedInt32Array = world.build_left
	for row: int in alive.size():
		var type: int = types[row]
		if (
			owners[row] == player
			and type < deploys.size()
			and deploys[type] >= 0
			and alive[row] > 0
			and marks[row] >= 0
		):
			return true
	return false


## Whether `player` owns a complete building whose type produces a tab (a Headquarters, a barracks
## or a vehicle factory; a site keeps nobody alive, ADR 0026 section 4). The first one found ends
## the scan; the derived building list is brought up to date first (a no-op when `rows_version`
## has not moved since ECONOMY rebuilt it).
static func _owns_producer(world: World, player: int) -> bool:
	Buildings.rebuild_lists(world)
	var owners: PackedInt32Array = world.owner
	var types: PackedInt32Array = world.type_index
	var produces: PackedInt32Array = world.type_produces
	var pending: PackedInt32Array = world.build_left
	for row: int in world.building_rows:
		if owners[row] == player and produces[types[row]] >= 0 and pending[row] == 0:
			return true
	return false
