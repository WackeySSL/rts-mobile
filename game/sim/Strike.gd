class_name Strike
extends RefCounted
## Superweapons (ADR 0023 section 10, plan rows P110 and P111, and P233): the charge of a strike
## building, the SUPERWEAPON command, the Deep Bore's rupture, the Dusk Array's blackout and the
## space centre's map sweep (ADR 0036 section 11).
##
## Ticks. "Stamp" is `world.tick + 1`, the tick the step in progress produces (the stamp
## `defeated_tick` and `match_end_tick` carry). A command is applied in the step of its own `tick`.
##
## The charge. A strike building (`type_strike_kind` above 0) starts charging when it is complete:
## `start_charge`, called by `Buildings.add` for a scenario's building and by
## `Production._build_sites` for a site that reaches 0 (ADR 0026), sets
## its `ready_tick` to stamp + `type_charge_ticks`. It may fire once the stamp reaches `ready_tick`,
## so a SUPERWEAPON of tick `t + type_charge_ticks` is the first one accepted for a building placed
## in tick `t` (and for one fired in tick `t`), and not a tick earlier. Low power does not pause it.
##
## A scenario may start a strike building part-way through its charge
## (`SpawnDef.charge_elapsed_ticks`, P80): `WorldLoad` calls `age_charge` right after
## `Buildings.add`, which takes those ticks off `ready_tick` (not below 0), so the base arena of 900
## ticks can fire its strikes. A PLACE never does.
##
## SUPERWEAPON (`apply_superweapon`, after `Sim._apply`'s playing gate: a defeated player, and every
## command once the match has ended, are dropped before it). Valid when all of these hold, else
## dropped and counted:
## - the payload is empty;
## - `target_id` is a row of the player's own whose type is a strike building (kind RUPTURE,
##   BLACKOUT or REVEAL);
## - for a RUPTURE or a BLACKOUT, the player has no rupture pending (its `strike_tick` is 0): one
##   pending strike per player is all the state there is, so a further SUPERWEAPON of those kinds
##   waits for the landing (lead decision of 2026-10-26, an ADR 0023 section 10 note). A REVEAL
##   building is neither blocked by a pending rupture nor blocks one (ADR 0036 section 11);
## - it has charged (the stamp is `ready_tick` or more) and is not offline (`offline_until` is
##   not above the stamp: a blacked-out building is back at that stamp), and is complete
##   (`build_left` is 0, not above and not -1: a site charges from its completion,
##   `Production._build_sites`).
## A REVEAL building is also dropped while a SATELLITE upgrade lists its type and the player has
## none of them (`Upgrades.locked`; ADR 0062 section 5); a World without such an upgrade is never
## locked.
## A REVEAL building (the space centre, ADR 0036 section 11) is also dropped while the player's
## `reveal_site` is set (one sweep per player; a second space centre is a spare) and while the
## player is on low power (`Power.is_low`, as `Reveal.run` reads it). A valid one sets
## `reveal_site` to the building's id and `reveal` to `Reveal.State.ON`, keeps `ready_tick` (one
## charge, no recharge) and writes `[STRIKE, building id, 0, 0, 3, owner, 0, 0]`: no point, no
## landing. `Reveal.run` stamps it in REMOVE.
##
## A valid RUPTURE or BLACKOUT clamps its point to the map as RALLY clamps its point (so that the
## squared distances stay small and the point fits its int32 column) and sets the building's
## `ready_tick` to stamp + `type_charge_ticks`. A RUPTURE then writes the player's pending strike,
## `strike_tick = stamp + type_strike_delay` (a delay of 0 lands in the same step, right after
## FIRE's shots). A BLACKOUT works at once, in the apply itself: see below.
##
## The STRIKE event (ADR 0027 section 7). A valid command, of any kind, also appends one record
## to `events`, last of its apply: `[STRIKE, the building's id, point x, point y, kind, owner,
## landing tick, 0]`. The point is the clamped one the sim uses, `kind` is `Kind`, the landing tick
## is the rupture's `strike_tick` and 0 for a blackout and a sweep (they keep no landing; a REVEAL
## record has point 0, 0). A dropped command writes none. The record sits in COMMANDS, in command
## order, so before this step's IMPACT, SHOT and DIED records. The view reads it for the launch
## and the fall of the strike; it is not state, so no hash covers it. No kernel writes events in
## COMMANDS.
##
## The blackout (`_black_out`, P111). In the command's apply, so in COMMANDS and at once, one pass
## over the building rows in ascending row order: every building not owned by the firing player
## (neutral ones included, as the rupture hits them) whose position is within `type_strike_radius`
## of the point, by squared distance, gets `offline_until = stamp + type_strike_ticks` (a longer
## blackout it already has is kept). It is offline at the stamps below that value, so for exactly
## `type_strike_ticks` steps from the command's own, and back at the stamp that reaches it. The
## radius and the length are those of the firing building's type (nothing is pending, so nothing
## need be stored). What reads `offline_until`: `Power.run` counts neither the output nor the use of
## an offline building, `Combat.fire` skips an offline defence's shot (it keeps its target) and
## `Production.run` does not advance the queue of an offline producer; units are not affected, and
## a SUPERWEAPON of an offline strike building is dropped (above). The firing player's own
## buildings, and every row outside the radius, are untouched. Low power and a defeated owner do
## not change any of it.
##
## The overload (ADR 0047 section 1). When the firing type holds a strike weapon
## (`type_strike_weapon` 0 or more: the shipped Dusk Array's `renew_overload`, 200 damage against
## BUILDING armour only), the same pass also takes `hit_damage` off the `hp` of each building it
## reaches, right after setting its `offline_until`, in the same ascending row order. A row whose
## `hp` is 0 or less (sold or cancelled earlier in this tick's COMMANDS, or killed by an earlier
## overload) is skipped, so a death is never counted twice. A row whose `hp` falls to 0 or less dies
## at this tick's REMOVE like a sold row (DIED flag 0, so `Outcome.count_losses` counts it in
## `stat_lost_buildings` and `Outcome.run` sees it on the same tick); TARGETING and FIRE may still
## aim at it in its last tick. A SELL applied before the strike (command order) skips the sold row,
## and one applied after it pays on the lower `hp`. Two strikes in one tick stack, each its own
## pass. Units are never in `building_rows`, so none loses `hp`, and mines are not cleared. With no
## weapon (-1, the frozen arena's Dusk Array) the pass writes `offline_until` only, as before P572.
##
## The rupture (`run`, called by `Sim.step` right after `Combat.fire` and before `FogUpdate.begin`
## and `World.remove_dead`, inside the FIRE mark: no new phase, no second `remove_dead`). For every
## player ascending whose pending strike is due (`strike_tick` set and not above the stamp; equal in
## play, the "not above" only keeps a hand-built World from waiting for ever), the strike clears
## (`strike_tick` 0; the point stays, for the view's crater) and every row whose position is within
## the radius of the point, own rows and neutral ones included, by squared distance and in ascending
## row order, loses `hit_damage` (the weapon's damage times its percent against the row's armour,
## like a shot (`Combat.fire`): at least 1, none when the percent is 0); a row on a layer the strike
## weapon cannot hit (`weapon_targets & type_layer_bit`, P238: the shipped rupture is ground only,
## so air and low air rows are skipped) loses nothing; the blackout and the sweep are unchanged.
## The rows only lose `hp` here and die at this tick's REMOVE, exactly as a row killed by a shot:
## `FogUpdate.begin` has run, so the unstamp lands in the owner's dirty list of this tick,
## ECONOMY's `Power.run` sums power without them, PRODUCTION's `Outcome.run` sees a ruptured
## producer gone, so its kills count for defeat on the same tick, and no ruptured row takes part
## in the next tick. A pending rupture is not recalled by the loss of its building, a surrender
## or a defeat of its player.
##
## Which strike: the pending strike stores no type (ADR 0023 section 10's layout), so the landing
## reads the radius and the weapon from `rupture_type`, the first type of kind RUPTURE. The shipped
## rosters have one; a roster with two rupture types with different numbers needs a state column
## (and the re-pin of exception 10) first.
##
## Event cadence. `run` costs the loop over the players on a tick with no strike due, and one pass
## over the rows per landing, over aliased arrays and with no allocation. Integers only, every
## number from the type and weapon tables. No kernel mirrors it (ADR 0023 section 10).

## The strike kinds, as `type_strike_kind` and BuildingDef.strike_kind hold them.
enum Kind { NONE = 0, RUPTURE = 1, BLACKOUT = 2, REVEAL = 3 }


## Starts the charge of the new building row `row`: `ready_tick` is the stamp plus its type's
## `type_charge_ticks`. A row whose type is no strike building keeps 0. `Buildings.add` calls it
## once the row exists.
static func start_charge(world: World, row: int) -> void:
	var type: int = world.type_index[row]
	if type < mini(world.type_strike_kind.size(), world.type_charge_ticks.size()):
		if world.type_strike_kind[type] > Kind.NONE:
			world.ready_tick[row] = world.tick + 1 + world.type_charge_ticks[type]


## Takes `ticks` off the charge of the new building row `row` (a scenario's `charge_elapsed_ticks`):
## its `ready_tick` falls by that many, down to 0, so a SUPERWEAPON of tick `type_charge_ticks -
## ticks` is the first one accepted. A negative `ticks` takes nothing, and a row that is no strike
## building has `ready_tick` 0 and keeps it.
static func age_charge(world: World, row: int, ticks: int) -> void:
	world.ready_tick[row] = maxi(world.ready_tick[row] - maxi(ticks, 0), 0)


## SUPERWEAPON: true when the command fired the player's strike building (see the header for the
## rules, what a rupture writes and what a blackout does at once).
static func apply_superweapon(world: World, command: Command) -> bool:
	var player: int = command.player_id
	var pending: PackedInt32Array = world.strike_tick
	if not command.payload.is_empty() or player >= pending.size():
		return false
	var row: int = world.index_of(command.target_id)
	if row < 0 or world.owner[row] != player:
		return false
	var type: int = world.type_index[row]
	var stamp: int = world.tick + 1
	if type >= world.type_strike_kind.size() or type >= world.type_charge_ticks.size():
		return false
	if stamp < world.ready_tick[row] or world.offline_until[row] > stamp:
		return false
	if world.build_left[row] != 0:
		return false  # Not complete (ADR 0026): a site's ready_tick is 0; a cancelled one has -1.
	var kind: int = world.type_strike_kind[type]
	if kind == Kind.REVEAL:  # Before the pending-rupture test: a sweep is never blocked by one.
		if Upgrades.reveal_locked(world, player, type):
			return false  # Not researched yet (ADR 0062 section 5).
		return _sweep(world, player, row)
	if (kind != Kind.RUPTURE and kind != Kind.BLACKOUT) or pending[player] != 0:
		return false
	var point_x: int = clampi(command.target_x, 0, maxi(world.map_w - 1, 0))
	var point_y: int = clampi(command.target_y, 0, maxi(world.map_h - 1, 0))
	var landing: int = 0  # A blackout has none.
	if kind == Kind.RUPTURE:
		landing = stamp + world.type_strike_delay[type]
		world.strike_x[player] = point_x
		world.strike_y[player] = point_y
		pending[player] = landing
	else:
		_black_out(world, player, type, point_x, point_y)
	world.ready_tick[row] = stamp + world.type_charge_ticks[type]
	_push_event(world, row, point_x, point_y, kind, landing)
	return true


## The sweep of the REVEAL building row `row` (see the header): dropped while a sweep stands or the
## player is on low power, else it records the site and turns the sweep on.
static func _sweep(world: World, player: int, row: int) -> bool:
	if player >= world.reveal_site.size() or player >= world.reveal.size():
		return false
	if world.reveal_site[player] != 0 or Power.is_low(world, player):
		return false
	world.reveal_site[player] = world.unit_id[row]
	world.reveal[player] = Reveal.State.ON
	_push_event(world, row, 0, 0, Kind.REVEAL, 0)
	return true


## Appends the STRIKE record of the accepted command of building row `row` (see the header).
static func _push_event(
	world: World, row: int, point_x: int, point_y: int, kind: int, landing: int
) -> void:
	var events: PackedInt32Array = world.events
	var at: int = events.size()
	events.resize(at + World.EVENT_STRIDE)  # The last int of the record stays 0.
	events[at] = World.Event.STRIKE
	events[at + 1] = world.unit_id[row]
	events[at + 2] = point_x
	events[at + 3] = point_y
	events[at + 4] = kind
	events[at + 5] = world.owner[row]
	events[at + 6] = landing


## The rupture, in FIRE after the shots (see the header): lands the pending strike of every player
## whose turn has come, players ascending.
static func run(world: World) -> void:
	var pending: PackedInt32Array = world.strike_tick
	var stamp: int = world.tick + 1
	for player: int in range(1, pending.size()):
		if pending[player] != 0 and pending[player] <= stamp:
			_land(world, player)


## The type the landing reads its radius and weapon from: the lowest type index of kind RUPTURE,
## -1 when the World has none.
static func rupture_type(world: World) -> int:
	var kinds: PackedInt32Array = world.type_strike_kind
	for type: int in kinds.size():
		if kinds[type] == Kind.RUPTURE:
			return type
	return -1


## One landing: clears the player's pending strike and hits the rows around its point. A World with
## no rupture type, or one whose type has no weapon (-1) or a weapon past the tables, hits nothing.
@warning_ignore("integer_division")
static func _land(world: World, player: int) -> void:
	var point_x: int = world.strike_x[player]
	var point_y: int = world.strike_y[player]
	world.strike_tick[player] = 0
	var type: int = rupture_type(world)
	if type < 0:
		return
	if type < world.type_strike_radius.size():
		Mines.clear_radius(world, point_x, point_y, world.type_strike_radius[type])  # No blast.
	var weapon: int = world.type_strike_weapon[type]
	if weapon < 0 or weapon >= world.weapon_damage.size() or weapon >= world.weapon_targets.size():
		return
	var radius: int = world.type_strike_radius[type]
	var reach: int = radius * radius
	var types: PackedInt32Array = world.type_index
	var pos_x: PackedInt32Array = world.pos_x
	var pos_y: PackedInt32Array = world.pos_y
	var hit_points: PackedInt32Array = world.hp
	var layer_bit: PackedInt32Array = world.type_layer_bit
	var hits: int = world.weapon_targets[weapon]
	for row: int in hit_points.size():
		var dx: int = pos_x[row] - point_x
		var dy: int = pos_y[row] - point_y
		if dx * dx + dy * dy > reach:
			continue
		if (hits & layer_bit[types[row]]) == 0:
			continue  # The strike weapon's layers (ADR 0036 section 5: ground only, so air is skipped).
		hit_points[row] -= hit_damage(world, row, weapon)


## What strike weapon `weapon` takes off row `row`: `damage_to` for the row's owner and type. The
## rupture's landing and the blackout's overload both call it (ADR 0047 section 1). The caller
## checks that `weapon` is inside the weapon tables.
static func hit_damage(world: World, row: int, weapon: int) -> int:
	return damage_to(world, world.owner[row], world.type_index[row], weapon)


## The rule behind `hit_damage`, by owner and type, so that a reader holding a row's owner and type
## from before a REMOVE (the smoke harness: rows move when the dead go) uses the same formula: the
## weapon's damage times its percent against the type's armour and the owner's `Upgrades.taken`,
## like a shot (`Combat.fire`), at least 1 when the percent is above 0 and 0 when it is 0.
static func damage_to(world: World, player: int, type: int, weapon: int) -> int:
	var percent: int = world.weapon_vs_armour[
		weapon * World.Armour.size() + world.type_armour[type]
	]
	if percent <= 0:
		return 0
	var taken: int = Upgrades.taken(world, player, type)
	return Combat.damage(world.weapon_damage[weapon], percent, Combat.PERCENT, taken)


## The blackout of `player`'s strike building of type `type` around (point_x, point_y): every
## building row of another owner within the type's radius goes offline until the stamp plus the
## type's length and, when the type holds a strike weapon, takes its overload hit (see the header).
## The building list is brought up to date first (a no-op when `rows_version` has not moved since a
## QUEUE or ECONOMY did); a type past the length table has no length, so it blacks out nothing.
static func _black_out(world: World, player: int, type: int, point_x: int, point_y: int) -> void:
	if type >= world.type_strike_ticks.size() or type >= world.type_strike_radius.size():
		return
	Buildings.rebuild_lists(world)
	var weapon: int = (
		world.type_strike_weapon[type] if type < world.type_strike_weapon.size() else -1
	)
	if weapon >= world.weapon_damage.size():
		weapon = -1  # A weapon past the tables is no overload.
	var reach: int = world.type_strike_radius[type] * world.type_strike_radius[type]
	var until: int = world.tick + 1 + world.type_strike_ticks[type]
	var owners: PackedInt32Array = world.owner
	var pos_x: PackedInt32Array = world.pos_x
	var pos_y: PackedInt32Array = world.pos_y
	var offline: PackedInt32Array = world.offline_until
	var hit_points: PackedInt32Array = world.hp
	for row: int in world.building_rows:
		var dx: int = pos_x[row] - point_x
		var dy: int = pos_y[row] - point_y
		if owners[row] != player and dx * dx + dy * dy <= reach:
			offline[row] = maxi(offline[row], until)
			if weapon >= 0 and hit_points[row] > 0:
				hit_points[row] -= hit_damage(world, row, weapon)
