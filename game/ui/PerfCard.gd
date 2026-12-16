class_name PerfCard
extends RefCounted
## The text of the perf card (plan P184, split out of PerfHud): the verdict rows and the rows
## without a verdict, their keys, and the lines the card shows over `hud.summary()`. It holds no
## state of its own: it reads the hud's gate, run and preflight state, among them the private
## `_runs`, `_sim_impl` and `_self_check_result` of PerfHud (the way WorldHash reads World's
## `_map_digest`), and `SYNC`, `WORKER` and `SELF_CHECK_*` are PerfHud's constants. The summary
## itself, the samples and the buttons stay in PerfHud. To add a key to the card: its value goes in
## `PerfHud.summary()`, its format in `CARD_ROWS` (or a line in `card_lines()` for one arena, as
## `PerfBases.calls_line`); a verdict is a `ROWS` entry and its PerfGateDef field. The theme's
## `PerfCard` variation styles PerfHud's panel, not this class.

const PASS: String = "PASS"
const FAIL: String = "FAIL"
const MARGINAL: String = "MARGINAL"

## The verdict rows that compare one summary key with one PerfGateDef field: the row's name, the
## key judged, the field, the unit printed, and whether the key must be at least the field (else at
## most).
const ROWS: Array = [
	["heavy_frames_min", "heavy_frames", "heavy_frames_min", "frames", true],
	["dropped_pct_max", "dropped_pct", "dropped_pct_max", "% of frames", false],
	["heavy_dropped_pct", "heavy_dropped_pct", "dropped_pct_max", "% of heavy frames", false],
	["cadence_pct_min", "cadence_pct", "cadence_pct_min", "% cadence", true],
	["heavy_cadence_pct", "heavy_cadence_pct", "cadence_pct_min", "% heavy cadence", true],
	["hitches_max", "heavy_hitches", "hitches_max", "heavy hitches", false],
	["work_p95_ms", "work_p95_norm_ms", "work_p95_ms", "ms normalised", false],
	["work_tick_p95_ms", "work_tick_p95_norm_ms", "work_tick_p95_ms", "ms normalised", false],
	["sim_p95_ms", "job_p95_ms", "sim_p95_ms", "ms raw job p95", false],
	["job_p99_ms", "job_p99_ms", "job_p99_ms", "ms raw job p99", false],
	["draw_calls_max", "draw_calls_p95", "draw_calls_max", "calls p95", false],
]
## The card's rows without a verdict (ADR 0014 section 4's pacing and CPU rows, the job rows and
## ADR 0013 section 15's four keys): a format and the summary keys it prints, in order. Raw and
## normalised values sit side by side.
const CARD_ROWS: Array = [
	[
		"refresh %.2f to %.2f Hz | P %.2f ms | dropped above %.2f ms",
		"refresh_hz_start",
		"refresh_hz_end",
		"period_ms",
		"drop_ms",
	],
	[
		"intervals p50 %.1f p95 %.1f p99 %.1f max %.1f ms | extra slots %s | jitter %.1f %%",
		"frame_p50_ms",
		"frame_p95_ms",
		"frame_p99_ms",
		"frame_max_ms",
		"extra_slots",
		"jitter_pct",
	],
	[
		"dropped %d (heavy %d) | hitches %d (heavy %d)",
		"dropped",
		"heavy_dropped",
		"hitches",
		"heavy_hitches",
	],
	[
		"ref peak %.1f us (p95 %.1f) | speed main %.0f %%, tick %.0f %%, fog %.0f %%",
		"ref_peak_us",
		"ref_peak_p95_us",
		"speed_main_pct",
		"speed_tick_pct",
		"speed_fog_pct",
	],
	[
		"ref peak run p5 %.1f us, used %.1f us (from the %s; %s, ADR 0067)",
		"ref_peak_run_us",
		"ref_peak_used_us",
		"ref_peak_from",
		"norm_method",
	],
	[
		(
			"work p95 raw / normalised ms: heavy %.2f / %.2f, publish %.2f / %.2f, other %.2f / %.2f, "
			+ "fog %.2f / %.2f"
		),
		"work_p95_ms",
		"work_p95_norm_ms",
		"work_tick_p95_ms",
		"work_tick_p95_norm_ms",
		"work_other_p95_ms",
		"work_other_p95_norm_ms",
		"fog_update_p95_ms",
		"fog_update_p95_norm_ms",
	],
	[
		(
			"publish frames p95 raw / normalised ms: row change %.2f / %.2f (%d), plain %.2f / %.2f "
			+ "(%d) | handlers %.2f, rest %.2f"
		),
		"work_tick_rows_p95_ms",
		"work_tick_rows_p95_norm_ms",
		"work_tick_rows_frames",
		"work_tick_plain_p95_ms",
		"work_tick_plain_p95_norm_ms",
		"work_tick_plain_frames",
		"tick_handlers_p95_ms",
		"tick_rest_p95_ms",
	],
	[
		(
			"publish frames by fog update p95 raw / normalised ms: with %.2f / %.2f (%d), "
			+ "without %.2f / %.2f (%d)"
		),
		"work_tick_fog_p95_ms",
		"work_tick_fog_p95_norm_ms",
		"work_tick_fog_frames",
		"work_tick_nofog_p95_ms",
		"work_tick_nofog_p95_norm_ms",
		"work_tick_nofog_frames",
	],
	[
		"runner outside the emit p95 %.2f ms (publish frames)",
		"tick_runner_p95_ms",
	],
	[
		"job ms mean %.2f p50 %.2f p95 %.2f p99 %.2f max %.2f | latency max %d us",
		"job_mean_ms",
		"job_p50_ms",
		"job_p95_ms",
		"job_p99_ms",
		"job_max_ms",
		"latency_usec_max",
	],
	[
		(
			"Sim.step ms p50 %.2f p95 %.2f max %.2f | flow slice p95 %.2f ms | "
			+ "render CPU p95 %.2f ms"
		),
		"tick_p50_ms",
		"tick_p95_ms",
		"tick_max_ms",
		"flow_slice_p95_ms",
		"render_cpu_p95_ms",
	],
	[
		"p95 ms without checkpoint ticks: job %.2f | job minus step: checkpoint %.2f, other %.2f",
		"job_p95_noncp_ms",
		"job_minus_step_p95_cp_ms",
		"job_minus_step_p95_noncp_ms",
	],
	[
		"atlas bake %.1f ms | page %s | page 2 %s (no verdict)",
		"atlas_bake_ms",
		"atlas_page",
		"atlas_page2",
	],
	["%s | %s | %s | screen %s | zoom %.2f", "model", "os", "engine", "screen", "zoom"],
	["last hash %s | units alive %d", "hash_hex", "alive"],
]
## Rows that fail without samples of their own (a missing measurement never passes): the row's name
## and the summary key that counts its samples. The publish frames of the heavy window are a class
## apart, so a run in which no frame published leaves the window full and the class empty. The job
## rows read published ticks: frames alone leave them empty.
const NEEDS: Dictionary = {
	"work_tick_p95_ms": "heavy_publish_frames", "sim_p95_ms": "job_ticks", "job_p99_ms": "job_ticks"
}
## ADR 0067's reading rule (d) (Michael, 2026-12-16, row 216): the main-thread verdicts it reads,
## each with its normalised summary key and the key that counts its samples (none: no run value).
const MARGINAL_ROWS: Array = [
	["work_p95_ms", "work_p95_norm_ms", "heavy_frames"],
	["work_tick_p95_ms", "work_tick_p95_norm_ms", "heavy_publish_frames"],
	["fog_update_p95_ms", "fog_update_p95_norm_ms", "fog_updates"],
]

var hud: PerfHud


func _init(of: PerfHud) -> void:
	hud = of


## The card's lines: the run, the build and mode; the verdict lines; the rows without a verdict
## (CARD_ROWS, the implementation and the four keys of ADR 0013 section 15, `held_ticks`); GATE
## last.
func card_lines() -> PackedStringArray:
	var s: Dictionary = hud.summary()
	var lines: PackedStringArray = PackedStringArray()
	lines.append(
		"PERF run %d | %s | %s build | %s" % [hud._runs, s["tick_mode"], _build(), hud.layer_mode]
	)
	if hud.mapgen_ms > 0.0 or hud.relief_sprites > 0:
		lines.append(PerfRelief.line(s))  # P692: the relief arenas' numbers on top, for the phone.
	lines.append_array(PackedStringArray(s["verdicts"]))
	lines.append("held_ticks %d (no verdict)" % hud.held_ticks)
	var lockstep: String = "not run"
	if s["self_check"] != PerfHud.SELF_CHECK_NOT_RUN:
		lockstep = (
			"%s (%d ticks)"
			% [
				"yes" if s["self_check"] == PerfHud.SELF_CHECK_MATCH else "NO",
				PerfHud.SELF_CHECK_TICKS
			]
		)
	lines.append(_impl_line(s, lockstep))
	for row: Array in CARD_ROWS:
		lines.append(row[0] % row.slice(1).map(func(key: String) -> Variant: return s[key]))
	if hud.arena_kind == PerfBases.ARENA_BASES:
		lines.append(PerfBases.calls_line(s["draw_calls_p95"]))
	if PerfBases.is_ai(hud.arena_kind):
		lines.append(
			PerfBases.ai_line(
				hud.arena_kind,
				s["ai_think_p95_ms"],
				s["ai_think_max_ms"],
				s["ai_thinks"],
				s["ai_wait_p95_ms"],
				s["ai_wait_max_ms"],
				s["ai_waits"]
			)
		)
	lines.append(_phase_line("phase means per tick", s["phases_ms"]))
	lines.append(_phase_line("p95 per phase without checkpoint ticks", s["phases_p95_noncp_ms"]))
	lines.append(_part_line("ECONOMY parts and INTENTS lines, mean", s["parts_noncp_ms"]))
	lines.append(_part_line("ECONOMY parts and INTENTS lines, p95", s["parts_p95_noncp_ms"]))
	lines.append(
		(
			"longest frame %.1f ms at tick %d | match build %.1f ms (%d start frames left out)"
			% [
				s["frame_max_ms"],
				s["frame_max_tick"],
				s["match_build_ms"],
				s["skipped_start_frames"]
			]
		)
	)
	lines.append(_frame_max_line(s))
	if s.has("tick_handler_p95_ms"):
		lines.append(_handlers_line(s["tick_handler_p95_ms"], s["tick_handlers_unprobed"]))
	lines.append("GATE: %s" % _gate_word(s))
	return lines


## PASS; MARGINAL when the run is over and valid and its only blockers are MARGINAL verdicts that
## still wait for their median ("run again"); otherwise FAIL.
func _gate_word(s: Dictionary) -> String:
	if s["gate_pass"]:
		return PASS
	var lines: Array = s["verdicts"]
	var other: bool = lines.any(func(line: String) -> bool: return blocks(line) and not waits(line))
	if s["finished"] and not s["invalid"] and lines.any(waits) and not other:
		return MARGINAL
	return FAIL


## Where the longest frame's time went (row 211, report only): the work window's process and render
## parts, the `ticked` handlers inside it, what lies outside it, the think of the last tick, and the
## tick of the longest AI think.
func _frame_max_line(s: Dictionary) -> String:
	return (
		(
			"longest frame parts ms: process %.1f (handlers %.1f), render %.1f, outside %.1f | "
			+ "think of that tick %.1f (-1: no tick in it) | longest think at tick %d"
		)
		% [
			s["frame_max_process_ms"],
			s["frame_max_handlers_ms"],
			s["frame_max_render_ms"],
			s["frame_max_outside_ms"],
			s["frame_max_think_ms"],
			s["ai_think_max_tick"],
		]
	)


## The perf arena's p95 of each `ticked` handler over the publish frames, ms.
func _handlers_line(by_name: Dictionary, unprobed: int) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for label: String in by_name:
		parts.append("%s %.2f" % [label, by_name[label]])
	return "handlers p95 ms (heavy publish frames): %s | unprobed %d" % [", ".join(parts), unprobed]


## ADR 0013 section 3's line: the implementation that runs, for the library its build and phases,
## and the self-check text.
func _impl_line(s: Dictionary, lockstep: String) -> String:
	var impl: String = "gdscript"
	if hud._sim_impl == MatchRunner.SimImpl.NATIVE:
		var phases: String = ", ".join(PackedStringArray(s["native_phases"]))
		impl = "native (%s, phases %s)" % [s["native_build"], phases if phases != "" else "none"]
	return "sim impl: %s | C++ matches GDScript: %s" % [impl, lockstep]


## One phase value per phase, in id order: `title` and `values` (ms).
func _phase_line(title: String, values: Array) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for phase: int in SimProbe.Phase.COUNT:
		parts.append("%s %.2f" % [SimProbe.PHASE_NAMES[phase], values[phase]])
	return "%s (ms): %s" % [title, ", ".join(parts)]


## P893d's line: the parts inside ECONOMY and INTENTS (report-only), in id order.
func _part_line(title: String, values: Array) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for part: int in mini(values.size(), SimProbe.Part.COUNT):
		parts.append("%s %.3f" % [SimProbe.PART_NAMES[part], values[part]])
	return "%s (ms, no checkpoint ticks): %s" % [title, ", ".join(parts)]


## The verdict lines (ADR 0012 section 4, ADR 0014 sections 1 and 3) over a summary: INVALID first,
## the table's rows (pacing on the raw intervals, the main-thread CPU limits on the normalised
## values, the worker limits on the raw job times), late ticks for a worker run only, the fog
## update (none sampled fails: the measurement is missing), the build, the implementation and the
## golden hashes.
func verdicts(s: Dictionary) -> Array[String]:
	var rows: Array[String] = []
	for reason: String in s["invalid_reasons"]:
		rows.append("INVALID: %s" % reason)
	for row: Array in ROWS:
		var needs: String = NEEDS.get(row[0], "")
		if needs != "" and s[needs] == 0:
			rows.append(_check(row[0], false, "no %s" % needs))
		elif s.get(row[0] + "_marginal", false):
			var detail: String = "%.2f %s, limit %.2f" % [s[row[1]], row[3], hud.gate.get(row[2])]
			rows.append(_marginal(row[0], hud.gate.get(row[2]), detail, s))
		else:
			rows.append(_judge(row[0], s[row[1]], hud.gate.get(row[2]), row[3], row[4]))
	if s["tick_mode"] == PerfHud.WORKER:
		rows.append(_judge("late_ticks_max", hud.late_ticks, hud.gate.late_ticks_max, "late ticks"))
	else:
		rows.append("late_ticks_max: n/a (SYNC: late_ticks counts inline ticks)")
	var fog: float = s["fog_update_p95_norm_ms"]
	var fog_ok: bool = s["fog_updates"] > 0 and fog <= hud.gate.fog_update_p95_ms
	var fog_text: String = "%.2f ms normalised, %d updates, limit %.2f"
	fog_text = fog_text % [fog, s["fog_updates"], hud.gate.fog_update_p95_ms]
	if s.get("fog_update_p95_ms_marginal", false):
		rows.append(_marginal("fog_update_p95_ms", hud.gate.fog_update_p95_ms, fog_text, s))
	else:
		rows.append(_check("fog_update_p95_ms", fog_ok, fog_text))
	rows.append(
		_check("build", not (hud.gate.release_only and hud.debug_build), "%s template" % _build())
	)
	rows.append(_impl_row())
	rows.append(_golden_row())
	return rows


## `impl` (ADR 0013 section 3), like `build` a verdict that fails the gate alone. Android needs the
## library: the implementation that runs must be NATIVE and its self-check a match. Elsewhere the
## twins are allowed (the web runs them), so the line is n/a.
func _impl_row() -> String:
	if hud.os_name != MatchRunner.OS_ANDROID:
		return "impl: n/a (only Android requires the library)"
	if hud._sim_impl != MatchRunner.SimImpl.NATIVE:
		return _check("impl", false, "gdscript")
	var matched: bool = hud._self_check_result == PerfHud.SELF_CHECK_MATCH
	return _check("impl", matched, "self-check %s" % hud._self_check_result)


## `golden_hashes`: MATCH, or MISMATCH with the first differing tick; no golden checkpoint to
## compare never passes.
func _golden_row() -> String:
	if not PerfBases.has_golden(hud.arena_kind):
		return "golden_hashes: n/a (this arena has no golden pair)"
	var golden: Dictionary = hud.golden_result()
	var detail: String = "no golden checkpoint up to tick %d" % hud.run_ticks
	if golden["tick"] >= 0:
		detail = (
			"MISMATCH at tick %d, got %s, golden %s"
			% [golden["tick"], golden["got"], golden["want"]]
		)
	elif golden["checked"] > 0:
		detail = "MATCH, %d checkpoints" % golden["checked"]
	if not golden["match"]:
		detail += PerfBases.fields(hud.arena_kind)
	return _check("golden_hashes", golden["match"], detail)


## The keys of rule (d) over a summary `s` and `runs` (each MARGINAL_ROWS verdict's values of the
## app start's valid finished runs, oldest first): `marginal_pct`; per verdict `<name>_marginal`,
## whether `s`'s value lies within `marginal_pct` percent of the limit (both edges included; no
## samples, or a pct of 0, never); `<name>_runs`, the runs kept; `<name>_median_ms`, the median of
## the last `marginal_runs` of them (nearest rank: the lower middle of an even count), -1 while
## fewer are kept.
func marginal_keys(s: Dictionary, runs: Dictionary) -> Dictionary:
	var gate: PerfGateDef = hud.gate
	var out: Dictionary = {"marginal_pct": gate.marginal_pct}
	for row: Array in MARGINAL_ROWS:
		var limit: float = gate.get(row[0])
		var band: float = limit * gate.marginal_pct / 100.0
		var near: bool = band > 0.0 and absf(float(s[row[1]]) - limit) <= band
		out[row[0] + "_marginal"] = near and s[row[2]] > 0
		var kept: PackedFloat64Array = runs.get(row[0], PackedFloat64Array())
		var last: PackedFloat64Array = kept.slice(kept.size() - gate.marginal_runs)
		last.sort()
		var enough: bool = gate.marginal_runs > 0 and kept.size() >= gate.marginal_runs
		out[row[0] + "_runs"] = kept.size()
		out[row[0] + "_median_ms"] = PerfStats.percentile(last, 50) if enough else -1.0
	return out


## A MARGINAL verdict line: the run's value (`detail`), the band, and the median of the last runs
## against `limit` (`: PASS)` or `: FAIL)`), or how many runs it still waits for (`... runs)`).
func _marginal(name: String, limit: float, detail: String, s: Dictionary) -> String:
	var median: float = s[name + "_median_ms"]
	var tail: String = "run again: %d of %d runs" % [s[name + "_runs"], hud.gate.marginal_runs]
	if median >= 0.0:
		tail = (
			"median of the last %d runs %.2f: %s"
			% [hud.gate.marginal_runs, median, PASS if median <= limit else FAIL]
		)
	return "%s: %s (%s, within %.1f %%; %s)" % [name, MARGINAL, detail, hud.gate.marginal_pct, tail]


func _check(name: String, ok: bool, detail: String) -> String:
	return "%s: %s (%s)" % [name, PASS if ok else FAIL, detail]


func _judge(name: String, value: float, limit: float, unit: String, lower: bool = false) -> String:
	var ok: bool = value >= limit if lower else value <= limit
	return _check(name, ok, "%.2f %s, limit %.2f" % [value, unit, limit])


## Whether `line` is a verdict line that failed (`<name>: FAIL (...)`).
static func failed(line: String) -> bool:
	return line.contains(": %s (" % FAIL)


## Whether `line` is a MARGINAL verdict line that still waits for its median (`... runs)`).
static func waits(line: String) -> bool:
	return line.contains(": %s (" % MARGINAL) and line.ends_with(" runs)")


## Whether `line` keeps the gate shut: a FAIL, or a MARGINAL line whose median does not pass (or
## does not exist yet).
static func blocks(line: String) -> bool:
	return failed(line) or (line.contains(": %s (" % MARGINAL) and not line.ends_with(": PASS)"))


func _build() -> String:
	return "debug" if hud.debug_build else "release"
