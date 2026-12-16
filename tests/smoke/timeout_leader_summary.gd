extends RefCounted
## The timeout tiebreak of the balance summary (row 206, Michael 2026-12-16; report only): a
## timed-out match gets a leader from each player's `end_value` (its buildings' and armed units'
## value at the cap, `smoke_run.gd`) and the weights and even margin of
## res://data/dev/timeout_leader.tres (`TimeoutLeaderDef`). Win shares, timeouts and every other
## column keep their meaning; this only adds the "Timeouts by leader" block.

const DEF_PATH: String = "res://data/dev/timeout_leader.tres"
const EVEN: String = "even"


## The leader of `record` under `def`: "" for a match that did not time out or has no `end_value`
## (an older report), EVEN when the lower score is within `even_percent` of the higher (or both
## are 0), else the index of the leading player in `record["players"]` as a String.
static func leader(record: Dictionary, def: TimeoutLeaderDef) -> String:
	if String(record.get("end", "")) != "timeout":
		return ""
	var players: Array = record.get("players", [])
	if players.size() != 2:
		return ""
	var scores: Array[int] = []
	for player: Dictionary in players:
		if not player.has("end_value"):
			return ""
		var value: Dictionary = player["end_value"]
		scores.append(
			(
				int(value.get("base", 0)) * def.base_weight
				+ int(value.get("army", 0)) * def.army_weight
			)
		)
	var high: int = maxi(scores[0], scores[1])
	var low: int = mini(scores[0], scores[1])
	if high == 0 or (high - low) * 100 <= high * def.even_percent:
		return EVEN
	return "0" if scores[0] > scores[1] else "1"


## Over `matches`: the timeouts with a leader (`judged`), the even ones, and the leads per faction
## and per seat (and per level when `levels_differ`). Empty when no match timed out with an
## `end_value`.
static func build(matches: Array, levels_differ: bool = false) -> Dictionary:
	var def: TimeoutLeaderDef = load(DEF_PATH) as TimeoutLeaderDef
	var judged: int = 0
	var even: int = 0
	var groups: Dictionary = {"faction": {}, "seat": {}}
	if levels_differ:
		groups["level"] = {}
	for record: Dictionary in matches:
		var found: String = leader(record, def)
		if found.is_empty():
			continue
		judged += 1
		if found == EVEN:
			even += 1
			continue
		var player: Dictionary = record["players"][int(found)]
		for field: String in groups:
			var value: String = String(player.get(field, ""))
			groups[field][value] = int(groups[field].get(value, 0)) + 1
	if judged == 0:
		return {}
	return {"judged": judged, "even": even, "leads": groups}


## The markdown of `leaders` (`build`): a heading, a line with the even count and margin, and one
## row per group value. Nothing when empty.
static func append_lines(leaders: Dictionary, lines: PackedStringArray) -> void:
	if leaders.is_empty():
		return
	var def: TimeoutLeaderDef = load(DEF_PATH) as TimeoutLeaderDef
	lines.append("")
	lines.append("### Timeouts by leader (report only: base plus army value at the cap)")
	lines.append("")
	lines.append(
		(
			"%d timeouts judged, %d even (within %d %%)."
			% [int(leaders["judged"]), int(leaders["even"]), def.even_percent]
		)
	)
	lines.append("")
	lines.append("| Group | Value | Leads |")
	lines.append("| --- | --- | --- |")
	var leads: Dictionary = leaders["leads"]
	for field: String in leads:
		var counts: Dictionary = leads[field]
		var keys: Array = counts.keys()
		keys.sort()
		for key: Variant in keys:
			lines.append("| %s | %s | %d |" % [field, String(key), int(counts[key])])
