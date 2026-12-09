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
##   the waves met instead of freezing at a choke or a ramp. On a generated map the wave is judged
##   at `WAVE_BAR_GENERATED` instead (row 93): the all-in; and its first kill by the match end (the
##   record's `ticks`), since a wave sent at the all-in kills nothing before 7500.
## - Whether the match ended, and when, is information only (`end`, `match_end_tick`).
## Not a GdUnitTestSuite.

const REFINERIES: int = 2
## The bar (lead, 2026-12-03): 6000 in the highland plan, but the authored control (ai-maps run
## 47206361945) met every rule at a median of 6180-6390 and at the latest 6375-6585, so 6000 failed
## the maps the AI is tuned on. 7500 is the authored latest plus a margin.
const BAR_TICK: int = 7500
## The first wave's bar on a generated map (row 93, Michael 2026-12-09, option 1): the AI is kept as
## it is and its first wave is judged at the all-in, Normal's `all_in_tick` 8100 as the runner's
## watch (one check a second, 15 ticks) records it. The authored control keeps `BAR_TICK`. Evidence:
## docs/proof/row93-first-wave-evidence.md on claude/row93-wave-evidence.
const WAVE_BAR_GENERATED: int = 8115
## The record type of the authored control (`run_generated_ai.gd`'s CONTROL).
const CONTROL: String = "authored"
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
			var bar: int = bar_of(record, key)
			if at < 0 or at > bar:
				out.append("%s %s by tick %d" % [who, FIRSTS[key], bar])
		if int(player.get("harvested", 0)) <= 0:
			out.append(who + " harvested nothing")
	return out


## The bar of first-tick rule `key` in `record`. On a generated map: `WAVE_BAR_GENERATED` for the
## first wave, and the match end (the record's `ticks`, the run's length on a timeout; lead
## 2026-12-09, following Michael's row 93 answer) for the first kill. `BAR_TICK` otherwise, and on
## the authored control always.
static func bar_of(record: Dictionary, key: String) -> int:
	if String(record.get("type", CONTROL)) == CONTROL:
		return BAR_TICK
	if key == "first_wave_tick":
		return WAVE_BAR_GENERATED
	if key == "first_kill_tick":
		return maxi(BAR_TICK, int(record.get("ticks", BAR_TICK)))
	return BAR_TICK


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
