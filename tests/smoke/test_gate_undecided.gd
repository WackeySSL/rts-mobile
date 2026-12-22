extends GdUnitTestSuite
## Check 3a of the balance gate (`balance_checks.gd`, ADR 0031 section 6, row 263) through the whole
## summary, on hand-written records: no match is played here.

const Summary: GDScript = preload("res://tests/smoke/balance_summary.gd")
const FACTIONS: Array[String] = ["fossil", "renew"]

var _roster: Dictionary[String, Array] = {}


func before() -> void:
	_roster = Summary.rosters_of(FACTIONS)


## Check 3a (Michael, 2026-12-22): at most 5 of 100 matches end at the cap undecided, starved and
## stalemate together, and 10 of the rerun's 200. The unfinished ones are named, not judged. A
## timeout without the closeout facts has no class and is judged.
func test_gate_check_3a_judges_the_undecided_timeouts_and_names_the_unfinished() -> void:
	# Starved, stalemate, unfinished, without a class; the matches; the verdict.
	var cases: Array[Array] = [
		[0, 5, 0, 0, 100, "pass"],
		[0, 6, 0, 0, 100, "fail"],
		[5, 0, 0, 0, 100, "pass"],
		[2, 3, 0, 0, 100, "pass"],
		[3, 3, 0, 0, 100, "fail"],
		[0, 0, 12, 0, 100, "pass"],
		[1, 4, 12, 0, 100, "pass"],
		[0, 0, 0, 5, 100, "pass"],
		[0, 5, 0, 1, 100, "fail"],
		[0, 10, 0, 0, 200, "pass"],
		[0, 11, 0, 0, 200, "fail"],
	]
	for case: Array in cases:
		var matches: Array[Dictionary] = _gate_set(case[4])
		var at: int = 0
		for index: int in 4:
			var kind: String = ["starved", "stalemate", "unfinished", ""][index]
			_time_out(matches, at, at + int(case[index]), kind)
			at += int(case[index])
		var gate: Dictionary = _gate(matches)
		var check: Dictionary = _check_3a(gate)
		assert_str(check["verdict"]).override_failure_message(str(case)).is_equal(case[5])
		assert_str(gate["verdict"]).override_failure_message(str(case)).is_equal(case[5])
		assert_int(check["value"]).is_equal(case[0] + case[1] + case[3])
		assert_int(check["max"]).is_equal(5 * int(case[4]) / 100)
		assert_str(check["detail"]).contains(
			(
				"%d timeouts: %d starved, %d stalemate, %d unfinished (not judged)"
				% [at, case[0], case[1], case[2]]
			)
		)
		assert_bool(String(check["detail"]).contains("without a class")).is_equal(case[3] > 0)


# --- helpers ---------------------------------------------------------------------------------


## `count` decided matches of seeds 1001 on, each faction and each seat winning half, every unit
## type built and every final hash its own: a set the gate passes at 100 and 200.
func _gate_set(count: int) -> Array[Dictionary]:
	var matches: Array[Dictionary] = []
	for index: int in count:
		var factions: Array[String] = FACTIONS.duplicate()
		if index % 2 == 1:
			factions.reverse()
		var players: Array[Dictionary] = []
		for side: int in 2:
			var produced: Dictionary = {}
			for id: String in _roster[factions[side]]:
				produced[id] = 1
			var player: Dictionary = {"player": side + 1, "faction": factions[side]}
			player.merge({"seat": ["top", "bottom"][side], "level": "normal", "commands": 0})
			player.merge({"produced": produced, "free": {}, "lost": {}, "kills": {}})
			player.merge({"spent": {}, "structures": {}, "ai": "opponent_" + factions[side]})
			players.append(player)
		var record: Dictionary = {"seed": 1001 + index, "end": "victory", "players": players}
		record.merge({"scenario": "res://data/scenarios/skirmish_kestrel_flats.tres"})
		record.merge({"winner": 1 + index / 2 % 2, "ticks": 8000, "match_end_tick": 8000})
		record.merge({"state_hash": "%016x" % (index + 1), "dropped_commands": 0})
		record.merge({"spawn_refused": 0, "flow_full_ticks": 0})
		matches.append(record)
	return matches


func _gate(matches: Array[Dictionary]) -> Dictionary:
	var report: Dictionary = {"schema": 2, "status": "ok", "commit": "abc123", "impl": "native"}
	report.merge({"ticks_per_match": 18000, "seed_start": 1001, "scenarios": "cross"})
	report.merge({"matches_requested": matches.size(), "levels": ["normal", "normal"]})
	report["matches"] = matches
	return Summary.summarize(report, _roster, true)["gate"]


func _check_3a(gate: Dictionary) -> Dictionary:
	for check: Dictionary in gate["checks"]:
		if check["id"] == "3a":
			return check
	return {}


## Makes the matches `first` to `last - 1` of `matches` timeouts of class `kind` (see
## timeout_class_summary.gd), or without the closeout facts for "".
func _time_out(matches: Array[Dictionary], first: int, last: int, kind: String) -> void:
	for index: int in range(first, last):
		var record: Dictionary = matches[index]
		record["end"] = "timeout"
		record["winner"] = 0
		record["ticks"] = 18000
		record["match_end_tick"] = 0
		for side: int in 2:
			if kind.is_empty():
				continue
			var army: int = 9000 if kind == "unfinished" and side == 0 else 0
			var second: int = 9000 if kind == "starved" else 4500
			record["players"][side]["end_value"] = {"base": 6000, "army": army}
			record["players"][side]["refinery_ticks"] = {"done": [600, second]}
