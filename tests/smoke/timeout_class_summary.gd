extends RefCounted
## The timeout classes of the balance summary (row 252). The gate's check 3a judges starved and
## stalemate (`balance_checks.gd`, row 263); everywhere else they are report only. Two parts:
## - Ended by 15:00: when a set ran with a cap above `BASE_TICKS` (every suite of the balance run
##   plays 20 minutes since row 263), the matches that ended by tick `BASE_TICKS`, read from
##   `match_end_tick`. The sim never reads the cap, so those are exactly the matches a 15-minute
##   run ends: the figure stays comparable with older runs.
## - The class of each timeout at the cap, from the closeout facts of `smoke_run.gd`, first match
##   wins:
##   - "starved": neither player had its second refinery done by `STARVED_REFINERY_TICK`;
##   - "unfinished": one side is clearly ahead: its armed units are worth at least
##     `UNFINISHED_ARMY_RATIO` times the other's and at least `UNFINISHED_ARMY_FLOOR`, or its base
##     plus army value is at least `UNFINISHED_TOTAL_RATIO` times the other's;
##   - "stalemate": every other timeout.
## The limits are for the report and the gate, not game numbers: nothing in the game reads them.
## A record without `end_value` or `refinery_ticks` (an older report) is not classed.

## run-sim-smoke.sh's default cap: 15 minutes at 15 ticks a second.
const BASE_TICKS: int = 13500
const STARVED_REFINERY_TICK: int = 8000
const UNFINISHED_ARMY_RATIO: int = 3
const UNFINISHED_ARMY_FLOOR: int = 3000
const UNFINISHED_TOTAL_RATIO: int = 3
const STARVED: String = "starved"
const UNFINISHED: String = "unfinished"
const STALEMATE: String = "stalemate"
const CLASSES: Array[String] = [STARVED, UNFINISHED, STALEMATE]
## A second refinery never done.
const NEVER: int = 1 << 30


## The class of `record`: "" for a match that did not time out, or that lacks the facts.
static func class_of(record: Dictionary) -> String:
	if String(record.get("end", "")) != "timeout":
		return ""
	var players: Array = record.get("players", [])
	if players.size() != 2:
		return ""
	var second: Array[int] = []
	var army: Array[int] = []
	var total: Array[int] = []
	for player: Dictionary in players:
		if not player.has("end_value") or not player.has("refinery_ticks"):
			return ""
		var value: Dictionary = player["end_value"]
		army.append(int(value.get("army", 0)))
		total.append(int(value.get("army", 0)) + int(value.get("base", 0)))
		second.append(second_refinery(player["refinery_ticks"]))
	if mini(second[0], second[1]) > STARVED_REFINERY_TICK:
		return STARVED
	if _ahead(army[0], army[1]) or _ahead(army[1], army[0]):
		return UNFINISHED
	var high: int = maxi(total[0], total[1])
	if high > 0 and high >= mini(total[0], total[1]) * UNFINISHED_TOTAL_RATIO:
		return UNFINISHED
	return STALEMATE


## The tick the player's second refinery was done (`refinery_ticks["done"]`, a site is -1), or
## `NEVER`.
static func second_refinery(ticks: Dictionary) -> int:
	var done: Array[int] = []
	for tick: Variant in ticks.get("done", []):
		if int(tick) >= 0:
			done.append(int(tick))
	if done.size() < 2:
		return NEVER
	done.sort()
	return done[1]


## Over `matches` played with the cap `ticks_per_match`: `cap`, `matches`, `ended` (not timed out
## at the cap), `ended_by_base` (ended by `BASE_TICKS`; only when the cap is above it), `judged`
## (timeouts classed) and `classes` (the count per class, every class listed). Empty when there is
## nothing to say: no timeout to class and a cap of at most `BASE_TICKS`.
static func build(matches: Array, ticks_per_match: int) -> Dictionary:
	var counts: Dictionary = {}
	for name: String in CLASSES:
		counts[name] = 0
	var judged: int = 0
	var ended: int = 0
	var ended_by_base: int = 0
	for record: Dictionary in matches:
		if String(record.get("end", "")) != "timeout":
			ended += 1
			var end_tick: int = int(record.get("match_end_tick", 0))
			if end_tick > 0 and end_tick <= BASE_TICKS:
				ended_by_base += 1
		var found: String = class_of(record)
		if not found.is_empty():
			counts[found] = int(counts[found]) + 1
			judged += 1
	var longer: bool = ticks_per_match > BASE_TICKS
	if judged == 0 and not longer:
		return {}
	var out: Dictionary = {
		"cap": ticks_per_match,
		"matches": matches.size(),
		"ended": ended,
		"judged": judged,
		"classes": counts,
	}
	if longer:
		out["ended_by_base"] = ended_by_base
	return out


## The markdown of `classes` (`build`): a heading, the ended-by lines when the cap is longer than
## `BASE_TICKS`, and the classes with their rules. Nothing when empty.
static func append_lines(classes: Dictionary, lines: PackedStringArray) -> void:
	if classes.is_empty():
		return
	var count: int = int(classes["matches"])
	lines.append("")
	lines.append("### Timeouts by class")
	lines.append("")
	if classes.has("ended_by_base"):
		(
			lines
			. append(
				(
					"Ended by 15:00 (tick %d): %d of %d; by the cap (tick %d): %d of %d."
					% [
						BASE_TICKS,
						int(classes["ended_by_base"]),
						count,
						int(classes["cap"]),
						int(classes["ended"]),
						count,
					]
				)
			)
		)
		lines.append("")
	var counts: Dictionary = classes["classes"]
	(
		lines
		. append(
			(
				"%d timeouts at the cap classed: %d starved, %d unfinished, %d stalemate."
				% [
					int(classes["judged"]),
					int(counts[STARVED]),
					int(counts[UNFINISHED]),
					int(counts[STALEMATE]),
				]
			)
		)
	)
	lines.append("")
	(
		lines
		. append(
			(
				(
					"Starved: neither side had a second refinery by tick %d. Unfinished: one side's army"
					+ " is %dx the other's and at least %d, or its base plus army %dx. Stalemate: the rest."
					+ " The gate judges starved and stalemate (check 3a)."
				)
				% [
					STARVED_REFINERY_TICK,
					UNFINISHED_ARMY_RATIO,
					UNFINISHED_ARMY_FLOOR,
					UNFINISHED_TOTAL_RATIO,
				]
			)
		)
	)
	lines.append("")


static func _ahead(army: int, other: int) -> bool:
	return army >= UNFINISHED_ARMY_FLOOR and army >= other * UNFINISHED_ARMY_RATIO
