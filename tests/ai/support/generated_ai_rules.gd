extends RefCounted
## The pass rules of the AI on generated maps (plan row P697, ADR 0055 section 15: "30 seeds per
## type, Normal against Normal, 6000 ticks: no stall, both sides expand"; the bar is now 7500,
## see BAR_TICK), for one match record of
## `tests/ai/run_generated_ai.gd`. Pure and static, so `test_generated_ai_rules.gd` checks them on
## crafted records without playing a match. Each rule is read from the first tick it held (the
## runner's watch), against the bar `BAR_TICK`, so a longer match (the authored control) is judged
## at the same tick and still says when it would have passed.
## - A refused map (the generator made none) is no AI failure: `problems` returns nothing for it,
##   and the report counts refusals in their own column (the generator's concern, P694/P696).
## - Expand: each player had `REFINERIES` complete refineries (a building with a dock) by the bar
##   (Normal's `refineries_max` is 2), and harvested above 0.
## - No stall: each player sent a wave by the bar, and killed a row of another player by the bar, so
##   the waves met instead of freezing at a choke or a ramp.
## - Whether the match ended, and when, is information only (`end`, `match_end_tick`).
## Not a GdUnitTestSuite.

const REFINERIES: int = 2
## The bar (lead, 2026-12-03): 6000 in the highland plan, but the authored control (ai-maps run
## 47206361945) met every rule at a median of 6180-6390 and at the latest 6375-6585, so 6000 failed
## the maps the AI is tuned on. 7500 is the authored latest plus a margin.
const BAR_TICK: int = 7500
## The first-tick keys of a player and the words of their problem.
const FIRSTS: Dictionary = {
	"first_refineries_tick": "had fewer than 2 refineries",
	"first_wave_tick": "sent no wave",
	"first_kill_tick": "killed nothing",
}


## One line per broken rule of `record` (empty when it passes or its map was refused).
static func problems(record: Dictionary) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if bool(record.get("refused", false)):
		return out
	for player: Dictionary in record.get("players", []):
		var who: String = "player %d (%s)" % [int(player["player"]), String(player["faction"])]
		for key: String in FIRSTS:
			var at: int = int(player.get(key, -1))
			if at < 0 or at > BAR_TICK:
				out.append("%s %s by tick %d" % [who, FIRSTS[key], BAR_TICK])
		if int(player.get("harvested", 0)) <= 0:
			out.append(who + " harvested nothing")
	return out


## The tick the whole match met every first-tick rule (the latest of the players' firsts), or -1
## when one never did. Information for the report: when the bar would have been met.
static func pass_tick(record: Dictionary) -> int:
	var latest: int = 0
	for player: Dictionary in record.get("players", []):
		for key: String in FIRSTS:
			var at: int = int(player.get(key, -1))
			if at < 0:
				return -1
			latest = maxi(latest, at)
	return latest


## The rows `player` (a record's player entry) killed: the sum of its per-type `kills` map.
static func kills_of(kills: Dictionary) -> int:
	var total: int = 0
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
