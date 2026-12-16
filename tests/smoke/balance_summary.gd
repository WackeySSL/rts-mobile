extends SceneTree
## The merge, the summary, the gate block and the markdown behind scripts/balance-summary.sh (plan
## row P187, ADR 0031 sections 4 to 6). Not a test suite; the entry point is `_initialize` (Godot
## runs this script headless) and the suites call the same static functions.
##
## Run: godot --headless --path . -s res://tests/smoke/balance_summary.gd -- --out PATH [--gate]
##      REPORT...   (PATH and the reports are absolute file paths; the shell script resolves them)
## Output: lines that start with "balance-summary: ", then "OK, ..." and exit code 0, or "FAILED,
## <what>" and exit code 1 (a refusal names the field). Exit code 2: a bad argument. The markdown
## goes to markdown_path(PATH).
##
## Every number is an int (shares in per-mille, ratios as `_x100`), so equal inputs give the same
## bytes. JSON hands numbers back as floats; load_report() turns them into ints again. Per type maps
## of a report hold only the types that occurred (absent = 0), so the unit rows read the faction
## rosters from data/factions/*.tres, units being the roster's types with an Infantry, Vehicles or
## Flight tab. A type with `owned_max` (the HQ vehicles) is reported but not gated: the per-type
## share band and check 4 skip it (`ungated_of`; ADR 0031, note of 2026-12-01).

const TABLE_HEAD: String = (
	"| Matches | Victories | Draws | Timeouts | Dropped | Expired | Stale "
	+ "| Flow full (total, most) |"
)
const Smoke: GDScript = preload("res://tests/smoke/smoke_run.gd")
const StrikeSummary: GDScript = preload("res://tests/smoke/strike_summary.gd")
const FlowKeysSummary: GDScript = preload("res://tests/smoke/flow_keys_summary.gd")
const RefinerySummary: GDScript = preload("res://tests/smoke/refinery_summary.gd")
const LeaderSummary: GDScript = preload("res://tests/smoke/timeout_leader_summary.gd")

const PREFIX: String = "balance-summary: "
const FACTION_PATH: String = "res://data/factions/%s.tres"
## The keys every report must hold (ADR 0031 section 3).
const KEYS: Array[String] = [
	"schema",
	"status",
	"commit",
	"impl",
	"ticks_per_match",
	"seed_start",
	"matches_requested",
	"levels",
	"scenarios",
	"matches",
]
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
## No AI builds these (P266); the drones left in row 218 PR 1, named by the AI (0 until 218a).
const PLAYER_ONLY: Array[String] = ["fossil_transport", "renew_transport"]
## The gate set (section 6): 100 matches of seeds 1001-1100 (with the one rerun 200 of 1001-1200),
## Normal against Normal on `cross`, every unit type of both rosters (28 since P266, with aircraft,
## carriers, minelayers, medics, HQ vehicles, transports, drone squads). Rerun band: exactly 100.
const GATE_SEED_FIRST: int = 1001
const GATE_MATCHES: int = 100
const GATE_RERUN_MATCHES: int = 200
const GATE_LEVELS: String = "normal,normal"
const GATE_SCENARIOS: String = "cross"
## Ticks per minute (15 Hz).
const TICKS_PER_MINUTE: int = 900
## The fields every shard of one set must share (`levels` as an unordered pair); `map` (P554; an
## older report has none, merging with its like), `landscape` and `size` (P696, generated maps).
const MERGE_FIELDS: Array[String] = [
	"commit", "impl", "ticks_per_match", "scenarios", "levels", "map", "landscape", "size"
]


func _initialize() -> void:
	quit(run(OS.get_cmdline_user_args()))


## Merges the reports named in `args`, writes the JSON and the markdown, returns the exit code.
static func run(args: PackedStringArray) -> int:
	var out: String = ""
	var gate: bool = false
	var paths: Array[String] = []
	var index: int = 0
	while index < args.size():
		var value: String = args[index + 1] if index + 1 < args.size() else ""
		if args[index] == "--out" and not value.is_empty() and not value.begins_with("-"):
			out = value
			index += 1
		elif args[index] == "--gate":
			gate = true
		elif not args[index].begins_with("-") and not args[index].is_empty():
			paths.append(args[index])
		else:
			printerr("%sbad argument '%s'" % [PREFIX, args[index]])
			return 2
		index += 1
	if out.is_empty() or paths.is_empty() or DirAccess.dir_exists_absolute(out):
		printerr("%s--out FILE and at least one REPORT are required" % PREFIX)
		return 2
	var reports: Array[Dictionary] = []
	for path: String in paths:
		var loaded: Dictionary = load_report(path)
		if loaded.has("error"):
			print("%sFAILED, %s" % [PREFIX, loaded["error"]])
			return 1
		reports.append(loaded)
	var result: Dictionary = build(reports, paths, gate)
	if result.has("error"):
		print("%sFAILED, %s" % [PREFIX, result["error"]])
		return 1
	var merged: Dictionary = result["report"]
	var markdown_file: String = markdown_path(out)
	if not _write(out, Smoke.report_text(merged)) or not _write(markdown_file, markdown(merged)):
		print("%sFAILED, cannot write %s or %s" % [PREFIX, out, markdown_file])
		return 1
	var summary: Dictionary = merged["summary"]
	var verdict: String = ", gate %s" % summary["gate"]["verdict"] if gate else ""
	print(
		(
			"%sOK, %d matches from %d reports, %d flags%s"
			% [PREFIX, summary["matches"], reports.size(), summary["flags"].size(), verdict]
		)
	)
	return 0


## Where the markdown of the JSON file `out` goes: `.json` becomes `.md`, else `.md` is added.
static func markdown_path(out: String) -> String:
	return out.trim_suffix(".json") + ".md" if out.ends_with(".json") else out + ".md"


## The report in the file `path` with every number an int; `{"error": text}` when it cannot be read.
static func load_report(path: String) -> Dictionary:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"error": "%s: cannot be read" % path}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not parsed is Dictionary:
		return {"error": "%s: not a JSON object" % path}
	if _has_fraction(parsed):
		return {"error": "%s: holds a number that is not a whole number" % path}
	var data: Dictionary = _ints(parsed)
	if data.get("schema", 0) != Smoke.SCHEMA:
		return {"error": "%s: field 'schema' is not %d" % [path, Smoke.SCHEMA]}
	for key: String in KEYS:
		if not data.has(key):
			return {"error": "%s: field '%s' is missing" % [path, key]}
	if not data["matches"] is Array:
		return {"error": "%s: field 'matches' is not an array" % path}
	if not data["levels"] is Array or data["levels"].size() != 2:
		return {"error": "%s: field 'levels' is not a pair" % path}
	return data


## Merges the `reports` of one set (read from the files `names`) and adds the summary. The result
## is `{"report": merged}` or `{"error": text}`; a refusal names the field that differs. `gate`
## adds the gate block. The order of `reports` does not change the result.
static func build(reports: Array[Dictionary], names: Array[String], gate: bool) -> Dictionary:
	var refused: String = _refusal(reports, names)
	if not refused.is_empty():
		return {"error": refused}
	var matches: Array[Dictionary] = []
	var seen: Dictionary[String, bool] = {}
	var pairs: Dictionary[String, bool] = {}
	var requested: int = 0
	var seed_start: int = int(reports[0]["seed_start"])
	var failed: bool = false
	for report: Dictionary in reports:
		requested += int(report["matches_requested"])
		seed_start = mini(seed_start, int(report["seed_start"]))
		failed = failed or report["status"] != "ok"
		pairs[",".join(_strings(report["levels"]))] = true
		for record: Dictionary in report["matches"]:
			var key: String = "seed %d (levels %s)" % [record["seed"], _order_of(record)]
			if seen.has(key):
				return {"error": "field 'matches' holds %s twice" % key}
			seen[key] = true
			matches.append(record)
	matches.sort_custom(
		func(a: Dictionary, b: Dictionary) -> bool:
			if a["seed"] != b["seed"]:
				return a["seed"] < b["seed"]
			return _order_of(a) < _order_of(b)
	)
	var levels: Array[String] = _strings(reports[0]["levels"])
	if pairs.size() > 1:
		levels.sort()
	var merged: Dictionary = {
		"schema": Smoke.SCHEMA,
		"status": "failed" if failed else "ok",
		"commit": reports[0]["commit"],
		"impl": reports[0]["impl"],
		"ticks_per_match": reports[0]["ticks_per_match"],
		"seed_start": seed_start,
		"matches_requested": requested,
		"levels": levels,
		"scenarios": reports[0]["scenarios"],
		"matches": matches,
	}
	for field: String in ["map", "landscape", "size"]:
		if reports[0].has(field):
			merged[field] = reports[0][field]
	var rosters: Dictionary[String, Array] = rosters_of(_factions_of(matches))
	var problem: String = _roster_problem(rosters)
	if not problem.is_empty():
		return {"error": problem}
	merged["summary"] = summarize(merged, rosters, gate)
	return {"report": merged}


## The unit types of the rosters of `factions` that a player may own only `owned_max` of (the HQ
## vehicles, ADR 0063 section 1), sorted. They are reported like every type but not gated: no volume
## unit, so the per-type share band of the flags and check 4 (least built type) skip them (ADR 0031,
## note of 2026-12-01, P859), nor the `PLAYER_ONLY` types the AI never builds (note of 12-15, P266).
static func ungated_of(factions: Array) -> Array[String]:
	var found: Array[String] = []
	for faction: String in factions:
		if not ResourceLoader.exists(FACTION_PATH % faction):
			continue
		var def: FactionDef = load(FACTION_PATH % faction) as FactionDef
		for unit: UnitDef in def.roster:
			var unbanded: bool = unit.owned_max > 0 or String(unit.type_id) in PLAYER_ONLY
			if unit.tab >= World.Tab.INFANTRY and unbanded:
				found.append(String(unit.type_id))
	found.sort()
	return found


## The roster of each faction in `factions`: its unit types (the roster entries with an Infantry,
## Vehicles or Flight tab), `{faction id: Array[String]}`. A faction with no readable file has an
## empty one.
static func rosters_of(factions: Array[String]) -> Dictionary[String, Array]:
	var rosters: Dictionary[String, Array] = {}
	for faction: String in factions:
		var def: FactionDef = null
		if ResourceLoader.exists(FACTION_PATH % faction):
			def = load(FACTION_PATH % faction) as FactionDef
		var types: Array[String] = []
		if def != null:
			for unit: UnitDef in def.roster:
				if unit.tab >= World.Tab.INFANTRY:
					types.append(String(unit.type_id))
		rosters[faction] = types
	return rosters


## What is wrong with `rosters` (an empty roster, or a type id listed for two factions, which would
## share one row), empty when they are fine.
static func _roster_problem(rosters: Dictionary[String, Array]) -> String:
	var owner_of: Dictionary[String, String] = {}
	for faction: String in rosters:
		if rosters[faction].is_empty():
			return (
				"faction '%s' has no roster (%s is missing or does not load)"
				% [faction, FACTION_PATH % faction]
			)
		for type_id: String in rosters[faction]:
			if owner_of.has(type_id):
				return (
					"type '%s' is in the rosters of '%s' and '%s'"
					% [type_id, owner_of[type_id], faction]
				)
			owner_of[type_id] = faction
	return ""


## The summary of the merged `report` (ADR 0031 section 4). `rosters` is rosters_of() of its
## factions. With `gate` the summary also has the gate block (section 6). `by_faction` is left out
## when every match is between players of one faction (a mirror), where it would read 500.
static func summarize(
	report: Dictionary, rosters: Dictionary[String, Array], gate: bool
) -> Dictionary:
	var matches: Array = report["matches"]
	var ends: Dictionary[String, int] = {}
	var dropped: int = 0
	var over_bound: int = 0
	var expired: int = 0
	var flow_total: int = 0
	var flow_most: int = 0
	var lengths: Array[int] = []
	var map_lengths: Dictionary[String, Array] = {}
	var hashes: Dictionary[String, bool] = {}
	for record: Dictionary in matches:
		ends[record["end"]] = ends.get(record["end"], 0) + 1
		dropped += int(record["dropped_commands"])
		expired += int(record.get("expired_commands", 0))
		if Smoke.stale_drops(record) > Smoke.drop_limit(record):
			over_bound += 1
		flow_total += int(record["flow_full_ticks"])
		flow_most = maxi(flow_most, int(record["flow_full_ticks"]))
		lengths.append(int(record["ticks"]))
		var map_id: String = Smoke.map_of_path(String(record.get("scenario", "")))
		var spec: Dictionary = record.get("map_spec", {})
		if not spec.is_empty():
			map_id = "%s-%d" % [spec["type"], int(spec["size"])]  # P696: a generated map.
		if map_id.is_empty():
			map_id = "other"
		if not map_lengths.has(map_id):
			map_lengths[map_id] = []
		map_lengths[map_id].append(int(record["ticks"]))
		hashes[String(record["state_hash"])] = true
	lengths.sort()
	var summary: Dictionary = {
		"matches": matches.size(),
		"victories": ends.get(Smoke.END_VICTORY, 0),
		"draws": ends.get(Smoke.END_DRAW, 0),
		"timeouts": ends.get(Smoke.END_TIMEOUT, 0),
		"dropped_commands": dropped,
		"expired_commands": expired,
		"stale_commands": dropped - expired,
		"stale_drop_matches": over_bound,
		"flow_full_ticks": {"total": flow_total, "most_in_one": flow_most},
		"by_seat": _shares(matches, "seat"),
		"length_ticks":
		{
			"median": _median(lengths),
			"p90": _percentile(lengths, 90),
			"max": 0 if lengths.is_empty() else lengths[-1],
		},
		"length_by_map": _length_by_map(map_lengths),
		"types": _types(matches, rosters),
		"air_tech": _air_tech(matches),
		"distinct_final_hashes": hashes.size(),
	}
	if _factions_of(matches).size() > 1:
		summary["by_faction"] = _shares(matches, "faction")
	var levels: Array[String] = _strings(report["levels"])
	if levels[0] != levels[1]:
		summary["by_level"] = _shares(matches, "level")
	summary["strikes"] = StrikeSummary.build(matches, levels[0] != levels[1])
	var flow_keys: Dictionary = FlowKeysSummary.build(matches)
	if not flow_keys.is_empty():
		summary["flow_keys"] = flow_keys
	summary["refineries"] = RefinerySummary.build(matches)
	summary["timeout_leaders"] = LeaderSummary.build(matches, levels[0] != levels[1])  # Row 206.
	summary["ungated"] = ungated_of(rosters.keys())
	summary["flags"] = _flags(summary)
	if gate:
		summary["gate"] = _gate(summary, report, rosters)
	return summary


## The match length per map (P554): `{map id: {matches, median, p90}}` from the tick counts of
## each map's matches (`map_lengths`). The overall median is `length_ticks`.
static func _length_by_map(map_lengths: Dictionary[String, Array]) -> Dictionary:
	var by_map: Dictionary = {}
	for map_id: String in map_lengths:
		var lengths: Array[int] = []
		lengths.assign(map_lengths[map_id])
		lengths.sort()
		by_map[map_id] = {
			"matches": lengths.size(),
			"median": _median(lengths),
			"p90": _percentile(lengths, 90),
		}
	return by_map


## Win shares in per-mille per value of the player field `field`, a draw or timeout counting half
## to each side: the halves a value scored over twice its appearances.
static func _shares(matches: Array, field: String) -> Dictionary:
	var halves: Dictionary[String, int] = {}
	var seats: Dictionary[String, int] = {}
	for record: Dictionary in matches:
		var decided: bool = record["end"] == Smoke.END_VICTORY and int(record["winner"]) != 0
		for player: Dictionary in record["players"]:
			var key: String = String(player[field])
			var score: int = 1
			if decided:
				score = 2 if int(player["player"]) == int(record["winner"]) else 0
			halves[key] = halves.get(key, 0) + score
			seats[key] = seats.get(key, 0) + 1
	var shares: Dictionary = {}
	for key: String in halves:
		shares[key] = _permille(halves[key], 2 * seats[key])
	return shares


## The per type rows, `{type id: {...}}`, for the units of each faction's roster.
static func _types(matches: Array, rosters: Dictionary[String, Array]) -> Dictionary:
	var rows: Dictionary = {}
	for faction: String in rosters:
		var sums: Dictionary[String, int] = {}
		var total: int = 0
		for record: Dictionary in matches:
			var in_match: Dictionary[String, bool] = {}
			for player: Dictionary in record["players"]:
				if player["faction"] != faction:
					continue
				for type_id: String in rosters[faction]:
					var made: int = int(player["produced"].get(type_id, 0))
					total += made
					in_match[type_id] = in_match.get(type_id, false) or made > 0
					for map: String in ["produced", "kills", "spent", "lost", "free"]:
						var at: String = "%s %s" % [map, type_id]
						sums[at] = sums.get(at, 0) + int(player[map].get(type_id, 0))
					# ECO1a: a report from before these maps counts 0.
					for map: String in ["healed", "mine_kills"]:
						var at: String = "%s %s" % [map, type_id]
						sums[at] = sums.get(at, 0) + int(player.get(map, {}).get(type_id, 0))
			for type_id: String in in_match:
				var at: String = "built %s" % type_id
				sums[at] = sums.get(at, 0) + (1 if in_match[type_id] else 0)
		for type_id: String in rosters[faction]:
			var made: int = sums.get("produced " + type_id, 0)
			var existed: int = made + sums.get("free " + type_id, 0)
			rows[type_id] = {
				"faction": faction,
				"produced": made,
				"share_permille": _permille(made, total),
				"kills_per_1000_credits_x100":
				_ratio(sums.get("kills " + type_id, 0), 100000, sums.get("spent " + type_id, 0)),
				"survival_permille":
				_permille(maxi(existed - sums.get("lost " + type_id, 0), 0), existed),
				"matches_built": sums.get("built " + type_id, 0),
				"healed_per_1000_credits_x100":
				_ratio(sums.get("healed " + type_id, 0), 100000, sums.get("spent " + type_id, 0)),
				"mine_kills": sums.get("mine_kills " + type_id, 0),
			}
	return rows


## The air and tech block (P254): `reveals` (sweeps started, all players), `reveal_players` (the
## player-matches that started one), `research` (`{upgrade id: player-matches that owned it at the
## end}`) and `kills_by_layer` (`ground`, `air`, `low_air`: credited kills by the dead row's layer).
## A report from before these fields counts 0.
static func _air_tech(matches: Array) -> Dictionary:
	var research: Dictionary[String, int] = {}
	var layers: Dictionary[String, int] = {"ground": 0, "air": 0, "low_air": 0}
	var reveals: int = 0
	var revealers: int = 0
	for record: Dictionary in matches:
		for player: Dictionary in record["players"]:
			var swept: int = int(player.get("reveals", 0))
			reveals += swept
			revealers += 1 if swept > 0 else 0
			for upgrade: String in player.get("research", {}):
				research[upgrade] = research.get(upgrade, 0) + 1
			var by_layer: Dictionary = player.get("kills_by_layer", {})
			for layer: String in by_layer:
				layers[layer] = layers.get(layer, 0) + int(by_layer[layer])
	return {
		"reveals": reveals,
		"reveal_players": revealers,
		"research": research,
		"kills_by_layer": layers,
	}


## The type ids of `types` in the order of the tables and flags: by faction, then id.
static func _type_order(types: Dictionary) -> Array[String]:
	var order: Array[String] = _strings(types.keys())
	order.sort_custom(
		func(a: String, b: String) -> bool:
			if types[a]["faction"] != types[b]["faction"]:
				return types[a]["faction"] < types[b]["faction"]
			return a < b
	)
	return order


## The flags, one text each, in a fixed order: the skill's, then the three of section 4. The type
## shares are compared exactly, not on their rounded values.
static func _flags(summary: Dictionary) -> Array[String]:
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
	for type_id: String in _type_order(types):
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
## 200 of 1001-1200, Normal against Normal on `cross`, every unit type of both rosters (16). Checks
## `3a` and `3b` together are section 6's check 3. A faction or seat share of 350-399 or 601-650
## asks for the one rerun at exactly 100 matches; the 200 together decide against 400-600, and
## checks 3 to 7 are judged on all of them with the same proportions (half built, 95 percent
## distinct). Any failing check makes the verdict `fail`, whatever order the checks come in.
static func _gate(
	summary: Dictionary, report: Dictionary, rosters: Dictionary[String, Array]
) -> Dictionary:
	var count: int = summary["matches"]
	var top: Dictionary = {"top": summary["by_seat"].get(Smoke.SEATS[0], 0)}
	var checks: Array[Dictionary] = [
		_set_check(summary, report, rosters),
		_share_check("1", "faction win share", summary.get("by_faction", {}), count),
		_share_check("2", "top seat win share", top, count),
		_check("3a", "timeouts", summary["timeouts"], 0, 0, ""),
		_check("3b", "longest match (ticks)", summary["length_ticks"]["max"], 0, Smoke.TICKS, ""),
	]
	var least: int = 0
	var least_type: String = ""
	var ungated: Array = summary.get("ungated", [])
	for type_id: String in _type_order(summary["types"]):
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


## One table row of `cells`.
static func _row(cells: Array) -> String:
	var texts: Array[String] = []
	for cell: Variant in cells:
		texts.append(str(cell))
	return "| %s |" % " | ".join(texts)


## The markdown of the merged `report`: a fixed template of tables, then the flags, then the gate.
static func markdown(report: Dictionary) -> String:
	var summary: Dictionary = report["summary"]
	var flow: Dictionary = summary["flow_full_ticks"]
	var length: Dictionary = summary["length_ticks"]
	var matches: Array = report["matches"]
	var seeds: String = ""
	if not matches.is_empty():
		seeds = ", seeds %d-%d" % [matches[0]["seed"], matches[-1]["seed"]]
	var lines: PackedStringArray = PackedStringArray()
	lines.append("## Balance summary")
	lines.append("")
	(
		lines
		. append(
			(
				"Commit `%s`, impl `%s`, levels `%s`, scenarios `%s`, at most %d ticks a match%s."
				% [
					report["commit"],
					report["impl"],
					",".join(_strings(report["levels"])),
					report["scenarios"],
					report["ticks_per_match"],
					seeds,
				]
			)
		)
	)
	lines.append("")
	lines.append(TABLE_HEAD)
	lines.append("| --- | --- | --- | --- | --- | --- | --- | --- |")
	(
		lines
		. append(
			_row(
				[
					summary["matches"],
					summary["victories"],
					summary["draws"],
					summary["timeouts"],
					summary["dropped_commands"],
					summary["expired_commands"],
					summary["stale_commands"],
					"%d, %d" % [flow["total"], flow["most_in_one"]],
				]
			)
		)
	)
	lines.append("")
	lines.append("### Win shares (per-mille; a draw or a timeout counts half to each side)")
	lines.append("")
	lines.append("| Group | Value | Share |")
	lines.append("| --- | --- | --- |")
	for group: String in ["by_faction", "by_seat", "by_level"]:
		var shares: Dictionary = summary.get(group, {})
		for key: String in _sorted(shares.keys()):
			lines.append(_row([group.trim_prefix("by_"), key, shares[key]]))
	lines.append("")
	lines.append("### Match length")
	lines.append("")
	(
		lines
		. append(
			(
				"Median %s, 90th percentile %s, longest %s (%d, %d and %d ticks)."
				% [
					_minutes(length["median"]),
					_minutes(length["p90"]),
					_minutes(length["max"]),
					length["median"],
					length["p90"],
					length["max"],
				]
			)
		)
	)
	lines.append("")
	lines.append("| Map | Matches | Median | 90th percentile |")
	lines.append("| --- | --- | --- | --- |")
	var by_map: Dictionary = summary["length_by_map"]
	for map_id: String in _sorted(by_map.keys()):
		var map_length: Dictionary = by_map[map_id]
		(
			lines
			. append(
				_row(
					[
						map_id,
						map_length["matches"],
						_minutes(map_length["median"]),
						_minutes(map_length["p90"]),
					]
				)
			)
		)
	lines.append(
		_row(["all maps", summary["matches"], _minutes(length["median"]), _minutes(length["p90"])])
	)
	lines.append("")
	lines.append("### Unit types")
	lines.append("")
	lines.append(
		(
			"| Faction | Type | Produced | Share | Kills per 1 000 credits | Survival | Built in "
			+ "| Healed per 1 000 credits | Mine kills |"
		)
	)
	lines.append("| --- | --- | --- | --- | --- | --- | --- | --- | --- |")
	var types: Dictionary = summary["types"]
	for type_id: String in _type_order(types):
		var row: Dictionary = types[type_id]
		var kills: int = row["kills_per_1000_credits_x100"]
		var healed: int = row["healed_per_1000_credits_x100"]
		(
			lines
			. append(
				_row(
					[
						row["faction"],
						type_id,
						row["produced"],
						row["share_permille"],
						"%d.%02d" % [kills / 100, kills % 100],
						row["survival_permille"],
						row["matches_built"],
						"%d.%02d" % [healed / 100, healed % 100],
						row["mine_kills"],
					]
				)
			)
		)
	lines.append("")
	lines.append(
		"Share and survival are per-mille, rounded half up; a type that never occurred shows 0."
	)
	(
		lines
		. append(
			(
				"Kills are an estimate, credited in this order: a shot at the row in the tick it died; "
				+ "else an enemy rupture landing in that tick within its radius (to the strike "
				+ "building's type); else a mine blast of that tick within its radius (to the mine "
				+ "layer's type, also counted as Mine kills); else the row's last shooter; else nobody. "
				+ "Healed is the hp that the type's repairs gave, per 1 000 credits spent on it. "
				+ "Kills by structures "
				+ "(turrets, strike buildings) are not in the unit rows; a cancelled site is neither a "
				+ "loss nor a kill. Kills by free rows (the scenario's units, a refinery's tanker) "
				+ "count, while the credits spent count produced rows only."
			)
		)
	)
	lines.append("")
	var tech: Dictionary = summary["air_tech"]
	var layers: Dictionary = tech["kills_by_layer"]
	lines.append("### Air and tech")
	lines.append("")
	lines.append("| Reveals | Player-matches that revealed | Kills: ground | air | low air |")
	lines.append("| --- | --- | --- | --- | --- |")
	(
		lines
		. append(
			_row(
				[
					tech["reveals"],
					tech["reveal_players"],
					layers["ground"],
					layers["air"],
					layers["low_air"],
				]
			)
		)
	)
	lines.append("")
	var owned: PackedStringArray = PackedStringArray()
	for upgrade: String in _sorted(tech["research"].keys()):
		owned.append("%s %d" % [upgrade, tech["research"][upgrade]])
	lines.append(
		(
			"Upgrades owned at the end (player-matches): %s." % "none"
			if owned.is_empty()
			else ", ".join(owned)
		)
	)
	lines.append(
		"Kills by layer are all credited kills, structures included, by the dead row's layer."
	)
	lines.append("")
	StrikeSummary.append_lines(summary["strikes"], lines)
	if summary.has("flow_keys"):
		FlowKeysSummary.append_lines(summary["flow_keys"], lines)
	RefinerySummary.append_lines(summary.get("refineries", {}), lines)
	LeaderSummary.append_lines(summary.get("timeout_leaders", {}), lines)
	lines.append("### Flags")
	lines.append("")
	if summary["flags"].is_empty():
		lines.append("None.")
	for flag: String in summary["flags"]:
		lines.append("- %s" % flag)
	lines.append("")
	lines.append("Distinct final hashes: %d." % summary["distinct_final_hashes"])
	if summary.has("gate"):
		var gate: Dictionary = summary["gate"]
		lines.append("")
		lines.append("### Gate: %s" % String(gate["verdict"]).to_upper())
		lines.append("")
		lines.append("| Check | What | Value | Limit | Verdict | Detail |")
		lines.append("| --- | --- | --- | --- | --- | --- |")
		for check: Dictionary in gate["checks"]:
			var limit: String = "%d-%d" % [check["min"], check["max"]]
			(
				lines
				. append(
					_row(
						[
							check["id"],
							check["name"],
							check["value"],
							limit,
							check["verdict"],
							check["detail"],
						]
					)
				)
			)
	return "\n".join(lines) + "\n"


## "N.N min" for a number of ticks, rounded to a tenth with ints only.
static func _minutes(ticks: int) -> String:
	var tenths: int = (ticks * 10 + TICKS_PER_MINUTE / 2) / TICKS_PER_MINUTE
	return "%d.%d min" % [tenths / 10, tenths % 10]


## The text of a refusal naming the field two shards differ in, empty when they merge.
static func _refusal(reports: Array[Dictionary], names: Array[String]) -> String:
	for index: int in range(1, reports.size()):
		for field: String in MERGE_FIELDS:
			if _field_key(reports[index], field) != _field_key(reports[0], field):
				return (
					"field '%s' differs: %s has %s, %s has %s"
					% [
						field,
						names[0],
						str(reports[0].get(field)),
						names[index],
						str(reports[index].get(field)),
					]
				)
	return ""


## A shard's field as the merge compares it: `levels` as a sorted pair.
static func _field_key(report: Dictionary, field: String) -> String:
	if field != "levels":
		return str(report.get(field))
	var levels: Array[String] = _strings(report.get(field, []))
	levels.sort()
	return ",".join(levels)


## The players' levels in seat order, the second key of the sort.
static func _order_of(record: Dictionary) -> String:
	var levels: Array[String] = []
	for player: Dictionary in record["players"]:
		levels.append(String(player["level"]))
	return ",".join(levels)


static func _factions_of(matches: Array) -> Array[String]:
	var found: Array[String] = []
	for record: Dictionary in matches:
		for player: Dictionary in record["players"]:
			if not found.has(String(player["faction"])):
				found.append(String(player["faction"]))
	found.sort()
	return found


static func _strings(values: Array) -> Array[String]:
	var texts: Array[String] = []
	for value: Variant in values:
		texts.append(String(value))
	return texts


static func _sorted(values: Array) -> Array[String]:
	var texts: Array[String] = _strings(values)
	texts.sort()
	return texts


## `part / whole` in per-mille, rounded half up; 0 when `whole` is 0.
static func _permille(part: int, whole: int) -> int:
	return _ratio(part, 1000, whole)


## `part * scale / whole` rounded half up; 0 when `whole` is 0.
static func _ratio(part: int, scale: int, whole: int) -> int:
	if whole <= 0:
		return 0
	return (part * scale * 2 + whole) / (2 * whole)


## The middle value of the sorted `values` (the mean of the two middle ones, rounded down).
static func _median(values: Array[int]) -> int:
	if values.is_empty():
		return 0
	var size: int = values.size()
	return values[size / 2] if size % 2 == 1 else (values[size / 2 - 1] + values[size / 2]) / 2


## The nearest-rank `percent`th percentile of the sorted `values`.
static func _percentile(values: Array[int], percent: int) -> int:
	if values.is_empty():
		return 0
	return values[(percent * values.size() + 99) / 100 - 1]


## `value` with every float that holds a whole number turned into an int, deep.
static func _ints(value: Variant) -> Variant:
	if value is float and value == floorf(value):
		return int(value)
	if value is Array:
		var items: Array = []
		for item: Variant in value:
			items.append(_ints(item))
		return items
	if value is Dictionary:
		var map: Dictionary = {}
		for key: Variant in value:
			map[key] = _ints(value[key])
		return map
	return value


## Whether `value` holds, anywhere inside, a float that is not a whole number.
static func _has_fraction(value: Variant) -> bool:
	if value is float:
		return value != floorf(value)
	if value is Array:
		for item: Variant in value:
			if _has_fraction(item):
				return true
	if value is Dictionary:
		for key: Variant in value:
			if _has_fraction(value[key]):
				return true
	return false


static func _write(path: String, text: String) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(text)
	file.close()
	return true
