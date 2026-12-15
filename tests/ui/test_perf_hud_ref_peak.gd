extends GdUnitTestSuite
## ADR 0067 (plan row 216a; Michael, 2026-12-15): the main-thread verdicts normalise against the
## lower of the burst's p25 (`ref_peak_us`) and the p5 of the run's own frame samples
## (`ref_peak_run_us`), a 0 ignored. Every old card key keeps its meaning; the card adds
## `ref_peak_run_us`, `ref_peak_used_us`, `ref_peak_from` and `norm_method`. A run whose frames are
## all slower than the burst keeps today's numbers exactly.

const Rig: GDScript = preload("res://tests/ui/support/perf_hud_rig.gd")


func after_test() -> void:
	CommandQueue.clear()


func test_the_run_peak_is_the_p5_of_the_samples_with_no_sample_left_out() -> void:
	var samples: PackedFloat64Array = PackedFloat64Array()
	for i: int in 100:
		samples.append(float(i + 1))  # 1 .. 100 us.
	for _i: int in 50:
		samples.append(0.0)  # Frames without a sample: left out, not counted as fast.
	assert_float(PerfSamples.run_peak(samples)).is_equal(
		PerfStats.percentile(_sorted(samples.slice(0, 100)), PerfHud.RUN_PEAK_PERCENTILE)
	)
	assert_float(PerfSamples.run_peak(PackedFloat64Array([0.0, 0.0]))).is_equal(0.0)
	assert_float(PerfSamples.run_peak(PackedFloat64Array())).is_equal(0.0)
	assert_int(PerfHud.RUN_PEAK_PERCENTILE).is_equal(5)
	assert_str(PerfHud.NORM_METHOD).is_equal("min_burst_run_p5")


func test_the_used_peak_is_the_lower_of_the_two_and_ignores_a_zero() -> void:
	assert_float(PerfSamples.used_peak(26.0, 22.0)).is_equal(22.0)
	assert_float(PerfSamples.used_peak(22.0, 26.0)).is_equal(22.0)
	assert_float(PerfSamples.used_peak(25.0, 0.0)).is_equal(25.0)  # No frame sample: the burst.
	assert_float(PerfSamples.used_peak(0.0, 24.0)).is_equal(24.0)  # A refused preflight: the run.
	assert_float(PerfSamples.used_peak(0.0, 0.0)).is_equal(0.0)  # Neither: raw, as before.


## Every frame is at or slower than the burst (25 us): the run's p5 is not below it, so the burst
## decides and every normalised value is today's exactly: the per-frame formula against 25 us.
func test_a_run_slower_than_its_burst_keeps_todays_numbers_exactly() -> void:
	var hud: PerfHud = auto_free(Rig.hud())
	var at: Dictionary = {}
	for i: int in 250:  # Every 4th frame publishes: 8 ms at half speed.
		at[i * 4] = {"process": 7000, "ref": 50, "fog": 600}
	for k: int in 40:
		at[k * 24 + 1] = {"process": 11000, "ref": 100}
	Rig.pass_frames(hud, {"process": 2000}, at)  # The rest: 3 ms at 25 us.
	Rig.ticks(hud, 900)
	var s: Dictionary = hud.summary()
	assert_float(s["ref_peak_us"]).is_equal(25.0)
	assert_float(s["ref_peak_run_us"]).is_equal(25.0)
	assert_float(s["ref_peak_used_us"]).is_equal(25.0)
	assert_str(s["ref_peak_from"]).is_equal(PerfHud.REF_FROM_BURST)
	assert_str(s["norm_method"]).is_equal(PerfHud.NORM_METHOD)
	# Today's method: RefLoop.normalised_p95 against the burst's p25 alone.
	var heavy: PackedInt32Array = hud._rows(true, -1)
	var publish: PackedInt32Array = hud._rows(true, 1)
	var today: float = RefLoop.normalised_p95(
		hud._take(&"work", heavy), hud._take(&"ref", heavy), 25.0
	)
	var today_tick: float = RefLoop.normalised_p95(
		hud._take(&"work", publish), hud._take(&"ref", publish), 25.0
	)
	var today_fog: float = RefLoop.normalised_p95(hud._col(&"fog"), hud._col(&"fog_ref"), 25.0)
	assert_float(s["work_p95_norm_ms"]).is_equal(today)
	assert_float(s["work_tick_p95_norm_ms"]).is_equal(today_tick)
	assert_float(s["fog_update_p95_norm_ms"]).is_equal(today_fog)
	assert_float(s["work_p95_norm_ms"]).is_equal_approx(4.0, 0.0001)  # 8 ms x 25 / 50.


## The burst landed on a slow state (40 us) but the run's frames ran the loop at 25: the run's p5
## decides, and the card says so. The burst keys keep the burst's values, and the speed keys keep
## it as their reference (above 100 %: the run outran the burst).
func test_a_run_faster_than_its_burst_normalises_against_its_own_peak() -> void:
	var burst: PackedFloat64Array = PackedFloat64Array()
	for _i: int in 20:
		burst.append(40.0)
	var hud: PerfHud = auto_free(Rig.hud(null, burst))
	var at: Dictionary = {}
	for i: int in 250:
		at[i * 4] = {"process": 7000, "ref": 50}
	Rig.pass_frames(hud, {"process": 2000}, at)
	Rig.ticks(hud, 900)
	var s: Dictionary = hud.summary()
	assert_float(s["ref_peak_us"]).is_equal(40.0)
	assert_float(s["ref_peak_p95_us"]).is_equal(40.0)
	assert_float(s["ref_peak_run_us"]).is_equal(25.0)
	assert_float(s["ref_peak_used_us"]).is_equal(25.0)
	assert_str(s["ref_peak_from"]).is_equal(PerfHud.REF_FROM_RUN)
	assert_float(s["work_p95_norm_ms"]).is_equal_approx(4.0, 0.0001)  # 8 ms x 25 / 50, not x 40.
	assert_float(s["speed_main_pct"]).is_equal_approx(160.0, 0.0001)  # 100 x 40 / 25.
	# Normalised never above raw, whichever peak decides.
	assert_float(s["work_p95_norm_ms"]).is_less_equal(s["work_p95_ms"])


## No burst (a refused preflight, or a harness without `burst_step`): the run's own peak decides
## (the min rule ignores a 0) and the card names it. Such a run is INVALID on a real card anyway.
func test_without_a_burst_the_run_peak_decides_and_the_card_says_so() -> void:
	assert_str(PerfSamples.peak_from(0.0, 24.0)).is_equal(PerfHud.REF_FROM_RUN)
	assert_str(PerfSamples.peak_from(26.0, 22.0)).is_equal(PerfHud.REF_FROM_RUN)
	assert_str(PerfSamples.peak_from(22.0, 26.0)).is_equal(PerfHud.REF_FROM_BURST)
	assert_str(PerfSamples.peak_from(25.0, 25.0)).is_equal(PerfHud.REF_FROM_BURST)  # A tie: the burst.
	assert_str(PerfSamples.peak_from(25.0, 0.0)).is_equal(PerfHud.REF_FROM_BURST)
	assert_str(PerfSamples.peak_from(0.0, 0.0)).is_equal(PerfHud.REF_FROM_BURST)  # Raw, as before.
	var hud: PerfHud = auto_free(Rig.hud(null, PackedFloat64Array()))  # A burst with no samples.
	var at: Dictionary = {}
	for i: int in 250:
		at[i * 4] = {"process": 7000, "ref": 50}
	Rig.pass_frames(hud, {"process": 2000}, at)
	Rig.ticks(hud, 900)
	var s: Dictionary = hud.summary()
	assert_float(s["ref_peak_us"]).is_equal(0.0)
	assert_float(s["ref_peak_run_us"]).is_equal(25.0)
	assert_float(s["ref_peak_used_us"]).is_equal(25.0)
	assert_str(s["ref_peak_from"]).is_equal(PerfHud.REF_FROM_RUN)
	assert_float(s["work_p95_norm_ms"]).is_equal_approx(4.0, 0.0001)  # 8 ms x 25 / 50.


## The used peak is worked out on every summary, never kept: a new run's summary reads its own.
func test_each_summary_reads_its_own_runs_peak() -> void:
	var hud: PerfHud = auto_free(Rig.hud())
	Rig.pass_frames(hud, {"process": 2000, "ref": 10}, {})  # A run that ran the loop at 10 us.
	Rig.ticks(hud, 900)
	assert_float(hud.summary()["ref_peak_used_us"]).is_equal(10.0)
	hud.restart()
	Rig.pass_frames(hud, {"process": 2000}, {})  # The next run's frames at the burst's 25 us.
	Rig.ticks(hud, 900)
	assert_float(hud.summary()["ref_peak_used_us"]).is_equal(25.0)


func _sorted(values: PackedFloat64Array) -> PackedFloat64Array:
	var out: PackedFloat64Array = values.duplicate()
	out.sort()
	return out
