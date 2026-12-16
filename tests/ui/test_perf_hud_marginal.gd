extends GdUnitTestSuite
## ADR 0067's reading rule (d) (Michael, 2026-12-16, row 216): a main-thread verdict within the
## gate's `marginal_pct` of its limit reads MARGINAL, both edges included, and the median of the app
## start's last `marginal_runs` valid runs judges it; until then the GATE reads MARGINAL and does
## not pass. The band and the run count come from PerfGateDef (rule 5).

const Rig: GDScript = preload("res://tests/ui/support/perf_hud_rig.gd")
const MAIN: Array[String] = ["work_p95_ms", "work_tick_p95_ms", "fog_update_p95_ms"]


func after_test() -> void:
	CommandQueue.clear()


## A summary in which each main-thread verdict reads `value` with `samples` samples.
func _summary(value: float, samples: int = 10) -> Dictionary:
	return {
		"work_p95_norm_ms": value,
		"work_tick_p95_norm_ms": value,
		"fog_update_p95_norm_ms": value,
		"heavy_frames": samples,
		"heavy_publish_frames": samples,
		"fog_updates": samples,
	}


## Limit 4.0 and a band of 25 %: MARGINAL from 3.0 to 5.0, both edges included (exact in binary).
func _gate(pct: float = 25.0) -> PerfGateDef:
	var gate: PerfGateDef = PerfGateDef.new()
	gate.work_p95_ms = 4.0
	gate.work_tick_p95_ms = 4.0
	gate.fog_update_p95_ms = 4.0
	gate.marginal_pct = pct
	return gate


func test_the_band_includes_both_edges_and_nothing_past_them() -> void:
	var hud: PerfHud = auto_free(Rig.hud(_gate()))
	var cases: Dictionary = {
		2.999: false, 3.0: true, 3.5: true, 4.0: true, 4.5: true, 5.0: true, 5.001: false
	}
	for value: float in cases:
		var keys: Dictionary = hud._card.marginal_keys(_summary(value), {})
		assert_float(keys["marginal_pct"]).is_equal(25.0)
		for name: String in MAIN:
			(
				assert_bool(keys[name + "_marginal"])
				. override_failure_message("%s at %.3f" % [name, value])
				. is_equal(cases[value])
			)


func test_no_samples_or_a_zero_band_is_never_marginal() -> void:
	var hud: PerfHud = auto_free(Rig.hud(_gate()))
	var keys: Dictionary = hud._card.marginal_keys(_summary(4.0, 0), {})
	for name: String in MAIN:
		assert_bool(keys[name + "_marginal"]).is_false()
	hud.gate = _gate(0.0)
	keys = hud._card.marginal_keys(_summary(4.0), {})
	for name: String in MAIN:
		assert_bool(keys[name + "_marginal"]).is_false()


func test_the_median_is_of_the_last_runs_the_gate_names() -> void:
	var hud: PerfHud = auto_free(Rig.hud(_gate()))
	var runs: Dictionary = {"work_p95_ms": PackedFloat64Array([1.0, 9.0, 5.0, 7.0])}
	var keys: Dictionary = hud._card.marginal_keys(_summary(4.0), runs)
	assert_int(keys["work_p95_ms_runs"]).is_equal(4)
	assert_float(keys["work_p95_ms_median_ms"]).is_equal(7.0)  # Of 9, 5 and 7; the 1 is too old.
	assert_float(keys["work_tick_p95_ms_median_ms"]).is_equal(-1.0)  # None kept.
	runs["work_p95_ms"] = PackedFloat64Array([1.0, 9.0])
	keys = hud._card.marginal_keys(_summary(4.0), runs)
	assert_float(keys["work_p95_ms_median_ms"]).is_equal(-1.0)  # Two of three.
	hud.gate.marginal_runs = 2
	keys = hud._card.marginal_keys(_summary(4.0), runs)
	assert_float(keys["work_p95_ms_median_ms"]).is_equal(1.0)  # Nearest rank: the lower of two.


## Runs whose work p95 lies `over_pct` percent past (or, negative, below) the work_p95_ms limit,
## inside the 5 % band: the first two wait, the third is judged by the median.
func _three_runs(over_pct: float) -> Array[Dictionary]:
	var hud: PerfHud = auto_free(Rig.hud())
	Rig.run(hud)
	var value: float = hud.summary()["work_p95_norm_ms"]
	hud.gate.work_p95_ms = value / (1.0 + over_pct / 100.0)
	var out: Array[Dictionary] = [hud.summary()]
	for _run: int in 2:
		hud.restart()
		hud.worker_mode = true
		Rig.run(hud)
		out.append(hud.summary())
	out.append({"card": hud.card_lines()})
	return out


func test_a_marginal_run_waits_for_the_median_and_then_passes_below_the_limit() -> void:
	var runs: Array[Dictionary] = _three_runs(-2.0)  # 2 % under the limit: a PASS without (d).
	for i: int in 2:
		var s: Dictionary = runs[i]
		assert_bool(s["work_p95_ms_marginal"]).is_true()
		assert_int(s["work_p95_ms_runs"]).is_equal(i + 1)
		assert_array(s["verdicts"].filter(PerfCard.waits)).has_size(1)
		assert_str(s["verdicts"].filter(PerfCard.waits)[0]).ends_with(
			"run again: %d of 3 runs)" % (i + 1)
		)
		assert_array(Rig.failed(s)).is_empty()  # Not a FAIL ...
		assert_bool(s["gate_pass"]).is_false()  # ... and not a pass either.
	var third: Dictionary = runs[2]
	var line: String = _line(third, "work_p95_ms:")
	assert_str(line).starts_with("work_p95_ms: MARGINAL (").ends_with(": PASS)")
	assert_bool(third["gate_pass"]).is_true()
	assert_str(runs[3]["card"][-1]).is_equal("GATE: PASS")


func test_a_marginal_run_past_the_limit_fails_on_its_median() -> void:
	var runs: Array[Dictionary] = _three_runs(2.0)  # 2 % past the limit: a FAIL without (d).
	assert_array(Rig.failed(runs[0])).is_empty()
	assert_bool(runs[0]["gate_pass"]).is_false()
	var third: Dictionary = runs[2]
	assert_str(_line(third, "work_p95_ms:")).starts_with("work_p95_ms: MARGINAL (").ends_with(
		": FAIL)"
	)
	assert_bool(third["gate_pass"]).is_false()
	assert_str(runs[3]["card"][-1]).is_equal("GATE: FAIL")


func test_the_fog_line_reads_marginal_with_its_updates() -> void:
	var hud: PerfHud = auto_free(Rig.hud())
	Rig.run(hud)
	hud.gate.fog_update_p95_ms = hud.summary()["fog_update_p95_norm_ms"]
	var s: Dictionary = hud.summary()
	assert_bool(s["fog_update_p95_ms_marginal"]).is_true()
	(
		assert_str(_line(s, "fog_update_p95_ms:"))
		. starts_with("fog_update_p95_ms: MARGINAL (0.20 ms normalised, 84 updates, limit 0.20, ")
		. ends_with("within 5.0 %; run again: 1 of 3 runs)")
	)


func test_the_gate_reads_marginal_while_only_a_median_is_missing() -> void:
	var hud: PerfHud = auto_free(Rig.hud())
	Rig.run(hud)
	hud.gate.work_p95_ms = hud.summary()["work_p95_norm_ms"]
	assert_str(hud.card_lines()[-1]).is_equal("GATE: MARGINAL")
	hud.late_ticks = hud.gate.late_ticks_max + 1  # Another verdict fails: FAIL wins.
	assert_str(hud.card_lines()[-1]).is_equal("GATE: FAIL")


func test_an_invalid_run_keeps_no_value_and_a_run_keeps_one_however_often_it_is_read() -> void:
	var hud: PerfHud = auto_free(Rig.hud())
	Rig.run(hud)
	for _read: int in 3:
		assert_int(hud.summary()["work_p95_ms_runs"]).is_equal(1)
	hud.restart()
	hud.worker_mode = true
	hud.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	Rig.run(hud)
	var s: Dictionary = hud.summary()
	assert_bool(s["invalid"]).is_true()
	assert_int(s["work_p95_ms_runs"]).is_equal(1)


func _line(s: Dictionary, prefix: String) -> String:
	for line: String in s["verdicts"]:
		if line.begins_with(prefix):
			return line
	return ""


func test_another_layer_mode_starts_the_kept_runs_afresh() -> void:
	var hud: PerfHud = auto_free(Rig.hud())
	Rig.run(hud)
	assert_int(hud.summary()["work_p95_ms_runs"]).is_equal(1)
	hud.layer_mode = "units"  # The arena's Layers button: a new run in another mode.
	hud.restart()
	hud.worker_mode = true
	assert_int(hud.summary()["work_p95_ms_runs"]).is_equal(0)  # Not the "all" run.
	Rig.run(hud)
	assert_int(hud.summary()["work_p95_ms_runs"]).is_equal(1)
