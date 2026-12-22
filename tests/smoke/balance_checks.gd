extends RefCounted
## The flags and the gate block of the balance summary (plan row P187, ADR 0031 sections 4 and 6),
## split out of balance_summary.gd at its line cap with no change of behaviour: the summary calls
## `flags` and `gate` with its own `_type_order` of the unit types. Not a test suite.

const Smoke: GDScript = preload("res://tests/smoke/smoke_run.gd")
const Classes: GDScript = preload("res://tests/smoke/timeout_class_summary.gd")

## The skill's and the gate's limits (ADR 0031 sections 4 and 6), per-mille unless named.
const SHARE_MIN: int = 400
const SHARE_MAX: int = 600
const RERUN_MIN: int = 350
const RERUN_MAX: int = 650
const MEDIAN_MIN: int = 7200
const MEDIAN_MAX: int = 9000
const TYPE_MIN: int = 50
const TYPE_MAX: int = 400
const HASH_MIN_PERCENT: int = 95
## The gate set (section 6): 100 matches of seeds 1001-1100 (with the one rerun 200 of 1001-1200),
## Normal against Normal on `cross`, every unit type of both rosters (28 since P266, with aircraft,
## carriers, minelayers, medics, HQ vehicles, transports, drone squads). Rerun band: exactly 100.
const GATE_SEED_FIRST: int = 1001
const GATE_MATCHES: int = 100
const GATE_RERUN_MATCHES: int = 200
const GATE_LEVELS: String = "normal,normal"
const GATE_SCENARIOS: String = "cross"
## A gate match's cap, 20 minutes, and how many of 100 matches may end there undecided (Michael,
## 2026-12-22, row 263). scripts/ci/balance-plan.sh plays the cap.
const GATE_TICKS: int = 18000
const UNDECIDED_MAX_PERCENT: int = 5


## The flags, one text each, in a fixed order: the skill's, then the three of section 4. The type
## shares are compared exactly, not on their rounded values.
static func flags(summary: Dictionary, type_order: Array[String]) -> Array[String]:
	var found: Array[String] = []
	for group: String in ["by_faction", "by_seat", "by_level"]:
		var shares: Dictionary = summary.get(group, {})
		for key: String in _sorted(shares.keys()):
			if shares[key] < SHARE_MIN or shares[key] > SHARE_MAX:
				found.append(
					(
						"%s %s win share %d per-mille is outside %d-%d"
						% [group, key, shares[key], SHARE_MIN, SHARE_MAX]
					)
				)
	var median: int = summary["length_ticks"]["median"]
	if summary["matches"] > 0 and (median < MEDIAN_MIN or median > MEDIAN_MAX):
		found.append("median length %d ticks is outside %d-%d" % [median, MEDIAN_MIN, MEDIAN_MAX])
	var types: Dictionary = summary["types"]
	var totals: Dictionary[String, int] = {}
	for type_id: String in types:
		var faction: String = types[type_id]["faction"]
		totals[faction] = totals.get(faction, 0) + int(types[type_id]["produced"])
	var ungated: Array = summary.get("ungated", [])
	for type_id: String in type_order:
		if type_id in ungated:
			continue  # An `owned_max` or `PLAYER_ONLY` type is reported, not banded (`ungated_of`).
		var made: int = types[type_id]["produced"] * 1000
		var total: int = totals[types[type_id]["faction"]]
		if total == 0 or made < TYPE_MIN * total or made > TYPE_MAX * total:
			found.append(
				(
					"%s (%s) is %d per-mille of its production, outside %d-%d"
					% [
						type_id,
						types[type_id]["faction"],
						types[type_id]["share_permille"],
						TYPE_MIN,
						TYPE_MAX
					]
				)
			)
	if summary["timeouts"] > 0:
		found.append("%d matches timed out" % summary["timeouts"])
	if summary["flow_full_ticks"]["total"] > 0:
		found.append("the flow cache was full in %d ticks" % summary["flow_full_ticks"]["total"])
	if summary["distinct_final_hashes"] * 100 < HASH_MIN_PERCENT * summary["matches"]:
		found.append(
			(
				"%d distinct final hashes in %d matches, under %d percent"
				% [summary["distinct_final_hashes"], summary["matches"], HASH_MIN_PERCENT]
			)
		)
	return found


## The gate block (ADR 0031 section 6): `matches` and `verdict` ("pass", "rerun" or "fail") and the
## `checks`, each with `id`, `name`, `value`, `min`, `max` (the limits, ints), `detail` and its own
## verdict. `set` comes first and fails unless this is a gate set: 100 matches of seeds 1001-1100 or
## 200 of 1001-1200, Normal against Normal on `cross`, at the cap `GATE_TICKS`, every unit type of
## both rosters (16). Checks `3a` and `3b` together are section 6's check 3. A faction or seat share
## of 350-399 or 601-650 asks for the one rerun at exactly 100 matches; the 200 together decide
## against 400-600, and checks 3 to 7 are judged on all of them with the same proportions (5 percent
## undecided, half built, 95 percent distinct). Any failing check makes the verdict `fail`, whatever
## order the checks come in.
static func gate(
	summary: Dictionary,
	report: Dictionary,
	rosters: Dictionary[String, Array],
	type_order: Array[String]
) -> Dictionary:
	var count: int = summary["matches"]
	var top: Dictionary = {"top": summary["by_seat"].get(Smoke.SEATS[0], 0)}
	var checks: Array[Dictionary] = [
		_set_check(summary, report, rosters),
		_share_check("1", "faction win share", summary.get("by_faction", {}), count),
		_share_check("2", "top seat win share", top, count),
		_undecided_check(summary),
		_check("3b", "longest match (ticks)", summary["length_ticks"]["max"], 0, GATE_TICKS, ""),
	]
	var least: int = 0
	var least_type: String = ""
	var ungated: Array = summary.get("ungated", [])
	for type_id: String in type_order:
		if type_id in ungated:
			continue  # An `owned_max` or `PLAYER_ONLY` type is not judged by check 4 (`ungated_of`).
		if least_type.is_empty() or summary["types"][type_id]["matches_built"] < least:
			least = summary["types"][type_id]["matches_built"]
			least_type = type_id
	var half: int = maxi((count + 1) / 2, 1)
	var detail: String = "%s in %d of %d" % [least_type, least, count]
	checks.append(_check("4", "least built unit type (matches)", least, half, count, detail))
	checks.append(
		_check("5", "matches over the stale-drop bound", summary["stale_drop_matches"], 0, 0, "")
	)
	var need: int = (HASH_MIN_PERCENT * count + 99) / 100
	var hashes: int = summary["distinct_final_hashes"]
	checks.append(_check("6", "distinct final hashes", hashes, need, count, ""))
	var native: int = 1 if report["impl"] == Smoke.IMPL_NATIVE else 0
	checks.append(_check("7", "impl is native", native, 1, 1, "impl %s" % report["impl"]))
	var verdict: String = "pass"
	for check: Dictionary in checks:
		if check["verdict"] == "fail":
			verdict = "fail"
			break
		if check["verdict"] == "rerun":
			verdict = "rerun"
	return {"matches": count, "verdict": verdict, "checks": checks}


## The `set` check: value 1 when the matches are a gate set, else 0, the detail naming what is not.
static func _set_check(
	summary: Dictionary, report: Dictionary, rosters: Dictionary[String, Array]
) -> Dictionary:
	var count: int = summary["matches"]
	var problems: Array[String] = []
	var seeds_ok: bool = count == GATE_MATCHES or count == GATE_RERUN_MATCHES
	for index: int in count:
		seeds_ok = seeds_ok and int(report["matches"][index]["seed"]) == GATE_SEED_FIRST + index
	if not seeds_ok:
		(
			problems
			. append(
				(
					"%d matches are not seeds %d-%d or %d-%d"
					% [
						count,
						GATE_SEED_FIRST,
						GATE_SEED_FIRST + GATE_MATCHES - 1,
						GATE_SEED_FIRST,
						GATE_SEED_FIRST + GATE_RERUN_MATCHES - 1,
					]
				)
			)
		)
	if ",".join(_strings(report["levels"])) != GATE_LEVELS:
		problems.append("levels %s, not %s" % [",".join(_strings(report["levels"])), GATE_LEVELS])
	if int(report["ticks_per_match"]) != GATE_TICKS:
		problems.append("a cap of %d ticks, not %d" % [report["ticks_per_match"], GATE_TICKS])
	if report["scenarios"] != GATE_SCENARIOS:
		problems.append("scenarios %s, not %s" % [report["scenarios"], GATE_SCENARIOS])
	# The types of the gate are the rosters' (a roster that grows is judged without a new constant).
	var wanted: int = 0
	for faction: String in rosters:
		wanted += rosters[faction].size()
	if wanted == 0 or summary["types"].size() != wanted:
		problems.append("%d unit types, not %d" % [summary["types"].size(), wanted])
	var detail: String = "; ".join(problems)
	return _check("set", "a gate set", 0 if problems else 1, 1, 1, detail)


## Check 3a: the timeouts that nobody was winning, starved and stalemate, against 5 in 100. The
## unfinished ones, where one side is clearly ahead, stand in the detail and are not judged. A
## timeout with no class (a report without the closeout facts) is judged as undecided.
static func _undecided_check(summary: Dictionary) -> Dictionary:
	var timeouts: int = summary["timeouts"]
	var classes: Dictionary = summary["timeout_classes"].get("classes", {})
	var starved: int = classes.get(Classes.STARVED, 0)
	var unfinished: int = classes.get(Classes.UNFINISHED, 0)
	var stalemate: int = classes.get(Classes.STALEMATE, 0)
	var detail: String = (
		"%d timeouts: %d starved, %d stalemate, %d unfinished (not judged)"
		% [timeouts, starved, stalemate, unfinished]
	)
	var unclassed: int = timeouts - starved - unfinished - stalemate
	if unclassed > 0:
		detail += ", %d without a class (judged)" % unclassed
	var most: int = UNDECIDED_MAX_PERCENT * int(summary["matches"]) / 100
	return _check("3a", "undecided timeouts", timeouts - unfinished, 0, most, detail)


## Check 1 or 2: the share farthest from 500 among `shares`, against 400-600 with the rerun band (at
## exactly 100 matches).
static func _share_check(id: String, name: String, shares: Dictionary, count: int) -> Dictionary:
	var worst: int = 500
	var detail: Array[String] = []
	for key: String in _sorted(shares.keys()):
		detail.append("%s %d" % [key, shares[key]])
		if absi(shares[key] - 500) > absi(worst - 500):
			worst = shares[key]
	var check: Dictionary = _check(id, name, worst, SHARE_MIN, SHARE_MAX, ", ".join(detail))
	var rerun: bool = count == GATE_MATCHES and worst >= RERUN_MIN and worst <= RERUN_MAX
	if check["verdict"] == "fail" and rerun:
		check["verdict"] = "rerun"
	return check


static func _check(
	id: String, name: String, value: int, low: int, high: int, detail: String
) -> Dictionary:
	return {
		"id": id,
		"name": name,
		"value": value,
		"min": low,
		"max": high,
		"detail": detail,
		"verdict": "pass" if value >= low and value <= high else "fail",
	}


static func _strings(values: Array) -> Array[String]:
	var texts: Array[String] = []
	for value: Variant in values:
		texts.append(String(value))
	return texts


static func _sorted(values: Array) -> Array[String]:
	var texts: Array[String] = _strings(values)
	texts.sort()
	return texts
