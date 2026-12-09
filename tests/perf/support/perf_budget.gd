extends RefCounted
## The CI wall-clock budget (plan P49b, ADR 0012 section 4): reads tests/perf/budget.cfg and judges
## a perf report against it. A regression ratchet at 1.5 x the worst calibrated min-of-3 of the
## native tick; the numbers live only in that file. Pure: no clock and no World, the caller passes
## the report. test_perf_budget.gd pins it on hand-made budgets and reports; two suites apply it to
## the report of their native runs: test_sim_perf.gd (section [sim], the perf arena) and
## test_base_arena_perf.gd (section [bases], the base arena). Not a test suite.

const PATH: String = "res://tests/perf/budget.cfg"
const SECTION: String = "sim"
## The section of the base arena (plan P93b, ADR 0021 section 1): the same four keys, calibrated on
## the base arena's native tick (the `PERF bases impl=native` line), 900 ticks of 178 rows.
const BASES_SECTION: String = "bases"
## The times that the report may not pass (the report's best mean and p95, ms per tick), and the
## workload that they are calibrated on (the report's ticks and units, which must be equal).
const MS_KEYS: Array[String] = ["mean_ms", "p95_ms"]
const COUNT_KEYS: Array[String] = ["ticks", "units"]
## Optional, per time: a section that holds the ratio key judges that time divided by the run's own
## `ref_ms` (the reference loop of the same runner) instead of the ms, so a slow CI runner does not
## read as a regression ([bases] and [sim] since 2026-12-09). The ms value then stays in the file
## for the headroom line, which prints as before.
const RATIO_KEYS: Dictionary[String, String] = {
	"mean_ms": "mean_ref_ratio",
	"p95_ms": "p95_ref_ratio",
}
## What the suite prints in place of the headroom line when the library is not loaded (the web, a
## build without it): the budget is calibrated on the native tick, so the GDScript line is not
## judged. Plain text: it does not start with `PERF ` (P51 copies those lines). `%s` is the arena
## (ARENA_SIM or ARENA_BASES), so the two suites print different lines.
const SKIPPED_FORMAT: String = (
	"perf: no %s budget check, the SimKernels library is not loaded"
	+ " (the budget is calibrated on the native tick)"
)
const ARENA_SIM: String = "sim"
const ARENA_BASES: String = "bases"


## The budget of the file at `path`: mean_ms and p95_ms (floats) and ticks and units (ints); an
## empty dictionary when the file cannot be read or does not hold all four in `section`.
static func read(path: String = PATH, section: String = SECTION) -> Dictionary:
	var config: ConfigFile = ConfigFile.new()
	if config.load(path) != OK:
		return {}
	return from_config(config, section)


## The budget that `config` holds, or an empty dictionary when one of the four is missing, of
## another type (a whole number is taken for a time) or not above 0.
static func from_config(config: ConfigFile, section: String = SECTION) -> Dictionary:
	var budget: Dictionary = {}
	for key: String in MS_KEYS + COUNT_KEYS:
		if not config.has_section_key(section, key):
			return {}
		var value: Variant = config.get_value(section, key)
		var is_count: bool = key in COUNT_KEYS
		if typeof(value) != TYPE_INT and (is_count or typeof(value) != TYPE_FLOAT):
			return {}
		if value <= 0:
			return {}
		budget[key] = value if is_count else float(value)
	for key: String in RATIO_KEYS.values():
		if not config.has_section_key(section, key):
			continue
		var ratio: Variant = config.get_value(section, key)
		if typeof(ratio) not in [TYPE_INT, TYPE_FLOAT] or float(ratio) <= 0.0:
			return {}
		budget[key] = float(ratio)
	return budget


## One line for each way that `report` (a PerfReport dictionary) fails `budget`: a ticks or units
## count that is not the budget's (the numbers are calibrated on that workload), a best mean or p95
## above its limit. An empty budget is refused with one line, so a missing file cannot pass.
static func violations(
	report: Dictionary, budget: Dictionary, section: String = SECTION
) -> Array[String]:
	var found: Array[String] = []
	if budget.is_empty():
		found.append("%s is missing or has no value above 0 for each of [%s]" % [PATH, section])
		return found
	for key: String in COUNT_KEYS:
		if report[key] != budget[key]:
			found.append(
				"the run has %d %s, the budget is for %d" % [report[key], key, budget[key]]
			)
	for key: String in MS_KEYS:
		var ratio_key: String = RATIO_KEYS[key]
		if not budget.has(ratio_key):
			if report[key] > budget[key]:
				found.append("%s %.3f is above the budget %.4f" % [key, report[key], budget[key]])
			continue
		var ref_ms: float = float(report.get("ref_ms", 0.0))
		if ref_ms <= 0.0:
			found.append("%s cannot be judged: the run has no ref_ms" % key)
			continue
		var ratio: float = ref_ratio(report[key], ref_ms)
		if ratio > budget[ratio_key]:
			found.append(
				(
					"%s / ref_ms %.2f is above the budget %.2f (%s %.3f, ref_ms %.3f)"
					% [key, ratio, budget[ratio_key], key, report[key], ref_ms]
				)
			)
	return found


## A time over the run's ref_ms, to the hundredth that the limits and the lines carry (so a ratio
## on its limit passes whatever the float division leaves in the last bit).
static func ref_ratio(time_ms: float, ref_ms: float) -> float:
	return snappedf(time_ms / ref_ms, 0.01)


## The line of the ratios that judge the run (RATIO_KEYS), printed beside `status_line`; empty when
## `budget` holds no ratio or the report is empty or has no ref_ms (`status_line` says why).
static func ratio_line(report: Dictionary, budget: Dictionary, label: String = "native") -> String:
	var ref_ms: float = float(report.get("ref_ms", 0.0))
	if report.is_empty() or ref_ms <= 0.0 or not budget.has(RATIO_KEYS["mean_ms"]):
		return ""
	return (
		"perf: %s mean_ms/ref_ms %.2f of the budget %.2f, p95_ms/ref_ms %.2f of %.2f (ref_ms %.3f)"
		% [
			label,
			ref_ratio(report["mean_ms"], ref_ms),
			budget[RATIO_KEYS["mean_ms"]],
			ref_ratio(report["p95_ms"], ref_ms),
			budget.get(RATIO_KEYS["p95_ms"], 0.0),
			ref_ms,
		]
	)


## The line the suite prints: each time of `report` against its limit, or the skip note
## (SKIPPED_FORMAT for `arena`) for an empty report (no native line). `label` names the tick in
## the line ("native", or "bases native" for the base arena) and `arena` the arena in the note.
## Printed from the one statement that both paths run.
static func status_line(
	report: Dictionary, budget: Dictionary, label: String = "native", arena: String = ARENA_SIM
) -> String:
	if report.is_empty():
		return SKIPPED_FORMAT % arena
	return (
		"perf: %s %s of the budget %s, %s of %s"
		% [
			label,
			"mean_ms %.3f" % report["mean_ms"],
			"%.4f" % budget.get("mean_ms", 0.0),
			"p95_ms %.3f" % report["p95_ms"],
			"%.4f" % budget.get("p95_ms", 0.0),
		]
	)
