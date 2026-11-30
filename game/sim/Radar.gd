class_name Radar
extends RefCounted
## The radar rule, derived from the rows and never stored or hashed (ADR 0062 section 1, P841):
## `state` says whether a player's radar works at a stamp and, if not, why. It needs a complete
## radar building (`type_radar` 1, `build_left` 0), at least one of them online (`offline_until` at
## or below the stamp) and no low power (`Power.is_low`, the totals the last step left); else the
## reason is, in this order, NONE, LOW_POWER, BLACKOUT. A World whose types hold no radar type
## (`required` false: the frozen arenas, `controls_test`, hand-built worlds) keeps the radar ON.
## `MatchSnapshot` captures it as `radar_state`, which the scope and the attack cue read (P842).
##
## The older dark rule (ADR 0047 section 3), whose `dark_until` the scope's ring still drains to:
## player p's radar is dark at a stamp when p owns a complete radar building with `offline_until`
## above the stamp and no complete radar building with `offline_until` at or below it. No radar
## building means never dark, low power and a site change nothing, and a radar that is sold or lost
## leaves the rule. Each static is one pass over `building_rows` and allocates nothing. The stamp is
## the snapshot's tick, which is the one `BuildingLayer`'s offline glyph uses.

## Why `player`'s radar is off at `stamp`, or ON (ADR 0062 section 1).
enum State { ON = 0, NONE = 1, LOW_POWER = 2, BLACKOUT = 3 }


## The State of `player`'s radar at `stamp`: one pass over `building_rows`, no allocation.
static func state(world: World, player: int, stamp: int) -> int:
	if not required(world):
		return State.ON
	Buildings.rebuild_lists(world)
	var owned: bool = false
	var online: bool = false
	var types: PackedInt32Array = world.type_index
	var flags: PackedInt32Array = world.type_radar
	for row: int in world.building_rows:
		if world.owner[row] != player or world.build_left[row] != 0:
			continue
		var type: int = types[row]
		if type >= flags.size() or flags[type] != 1:
			continue
		owned = true
		if world.offline_until[row] <= stamp:
			online = true
			break
	if not owned:
		return State.NONE
	if Power.is_low(world, player):
		return State.LOW_POWER
	return State.ON if online else State.BLACKOUT


## Whether the World's type tables hold a radar type at all (the data gate of ADR 0062 section 1).
static func required(world: World) -> bool:
	for flag: int in world.type_radar:
		if flag == 1:
			return true
	return false


## True when `player`'s radar scope is dark at `stamp`.
static func dark(world: World, player: int, stamp: int) -> bool:
	return dark_until(world, player, stamp) > stamp


## The lowest `offline_until` among the player's complete radar buildings, or 0 when the scope is
## not dark at `stamp` (no complete radar, one of them online, or none offline).
static func dark_until(world: World, player: int, stamp: int) -> int:
	Buildings.rebuild_lists(world)
	var lowest: int = 0
	var types: PackedInt32Array = world.type_index
	var flags: PackedInt32Array = world.type_radar
	for row: int in world.building_rows:
		if world.owner[row] != player or world.build_left[row] != 0:
			continue
		var type: int = types[row]
		if type >= flags.size() or flags[type] != 1:
			continue
		var until: int = world.offline_until[row]
		if until <= stamp:
			return 0
		if lowest == 0 or until < lowest:
			lowest = until
	return lowest
