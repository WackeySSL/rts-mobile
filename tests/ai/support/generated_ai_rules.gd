extends RefCounted
## The pass rules of the AI on generated maps (plan row P697, ADR 0055 section 15: "30 seeds per
## type, Normal against Normal, 6000 ticks: no stall, both sides expand"), for one match record of
## `tests/ai/run_generated_ai.gd`. Pure and static, so `test_generated_ai_rules.gd` checks them on
## crafted records without playing a match.
## - A refused map (the generator made none) is no AI failure: `problems` returns nothing for it,
##   and the report counts refusals in their own column (the generator's concern, P694/P696).
## - Expand: each player has at least `REFINERIES` complete refineries (a building with a dock) at
##   the end and harvested above 0 (Normal's `refineries_max` is 2).
## - No stall: each player sent at least one wave, and each player killed at least one row of
##   another player, so the waves met instead of freezing at a choke or a ramp.
## - Whether the match ended, and when, is information only (`end`, `match_end_tick`).
## Not a GdUnitTestSuite.

const REFINERIES: int = 2


## One line per broken rule of `record` (empty when it passes or its map was refused).
static func problems(record: Dictionary) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if bool(record.get("refused", false)):
		return out
	for player: Dictionary in record.get("players", []):
		var who: String = "player %d (%s)" % [int(player["player"]), String(player["faction"])]
		if int(player.get("refineries", 0)) < REFINERIES:
			out.append(
				"%s has %d of %d refineries" % [who, int(player.get("refineries", 0)), REFINERIES]
			)
		if int(player.get("harvested", 0)) <= 0:
			out.append(who + " harvested nothing")
		if int(player.get("waves", 0)) < 1:
			out.append(who + " sent no wave")
		if kills_of(player) < 1:
			out.append(who + " killed nothing")
	return out


## The rows `player` (a record's player entry) killed: the sum of its per-type `kills` map.
static func kills_of(player: Dictionary) -> int:
	var total: int = 0
	var kills: Dictionary = player.get("kills", {})
	for type: Variant in kills:
		total += int(kills[type])
	return total


## The complete refineries (a building type with a dock) `player` owns in `world`.
static func refineries(world: World, player: int) -> int:
	var count: int = 0
	for row: int in world.unit_count():
		var type: int = world.type_index[row]
		var docked: bool = world.type_dock_x[type] != 0 or world.type_dock_y[type] != 0
		if world.owner[row] == player and docked and world.build_left[row] == 0:
			count += 1
	return count
