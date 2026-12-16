extends GdUnitTestSuite
## ADR 0068 (row 216d, report-only; Michael, 2026-12-16): each recorded frame also takes a reference
## sample after the draw. The card adds `ref_peak_run_end_us`, the four `*_norm_end_ms` keys and
## `speed_*_end_pct`; every other key keeps its value for the same frames, and no verdict reads the
## new keys yet. The live order of the end pair is pinned in test_perf_hud_live.gd.

const Rig: GDScript = preload("res://tests/ui/support/perf_hud_rig.gd")
## The keys this row adds; every other summary key must not see the end samples.
const END_KEYS: Array[String] = [
	"ref_peak_run_end_us",
	"work_p95_norm_end_ms",
	"work_tick_p95_norm_end_ms",
	"work_other_p95_norm_end_ms",
	"fog_update_p95_norm_end_ms",
	"speed_main_end_pct",
	"speed_tick_end_pct",
	"speed_fog_end_pct",
]


func after_test() -> void:
	CommandQueue.clear()


## The same frames, once without and once with end samples that differ from the top samples: every
## key but the new ones is equal, `*_norm_ms` and `norm_method` included.
func test_the_end_samples_change_no_existing_key() -> void:
	var plain: PerfHud = auto_free(Rig.hud())
	var with_end: PerfHud = auto_free(Rig.hud())
	_feed(plain, false)
	_feed(with_end, true)
	var a: Dictionary = plain.summary()
	var b: Dictionary = with_end.summary()
	for key: String in END_KEYS:
		assert_bool(b.has(key)).override_failure_message(key).is_true()
	assert_float(b["work_tick_p95_norm_end_ms"]).is_not_equal(a["work_tick_p95_norm_end_ms"])
	for key: String in a.keys():
		if key in END_KEYS:
			continue
		assert_str(var_to_str(b[key])).override_failure_message(key).is_equal(var_to_str(a[key]))
	assert_str(b["norm_method"]).is_equal(PerfHud.NORM_METHOD)


## The end keys follow the end column with ADR 0014 section 3's formula, against the lower of the
## burst and the end samples' p5: never above raw, and a frame without an end sample stays raw.
func test_the_end_keys_normalise_each_frame_by_its_own_end_sample() -> void:
	var hud: PerfHud = auto_free(Rig.hud())  # Burst 25 us.
	var at: Dictionary = {}
	for i: int in 250:  # Every 4th frame publishes: 8 ms, its end sample at half speed.
		at[i * 4] = {"process": 7000, "ref_end": 50, "fog": 600}
	Rig.pass_frames(hud, {"process": 2000, "ref_end": 25}, at)
	Rig.ticks(hud, 900)
	var s: Dictionary = hud.summary()
	assert_float(s["ref_peak_run_end_us"]).is_equal(25.0)
	assert_float(s["work_tick_p95_norm_end_ms"]).is_equal_approx(4.0, 0.0001)  # 8 ms x 25 / 50.
	assert_float(s["work_tick_p95_norm_ms"]).is_equal_approx(8.0, 0.0001)  # The top: all at 25.
	assert_float(s["work_other_p95_norm_end_ms"]).is_equal_approx(3.0, 0.0001)
	assert_float(s["fog_update_p95_norm_end_ms"]).is_equal_approx(0.3, 0.0001)
	assert_float(s["speed_tick_end_pct"]).is_equal_approx(50.0, 0.0001)
	assert_float(s["speed_tick_pct"]).is_equal_approx(100.0, 0.0001)
	assert_float(s["work_p95_norm_end_ms"]).is_less_equal(s["work_p95_ms"])
	# No end sample at all (0 everywhere): raw values and no end peak, as RefLoop does for a 0.
	var none: PerfHud = auto_free(Rig.hud())
	var bare: Dictionary = {}
	for i: int in 250:
		bare[i * 4] = {"process": 7000, "fog": 600}
	Rig.pass_frames(none, {"process": 2000}, bare)
	Rig.ticks(none, 900)
	var n: Dictionary = none.summary()
	assert_float(n["ref_peak_run_end_us"]).is_equal(0.0)
	assert_float(n["speed_main_end_pct"]).is_equal(0.0)
	assert_float(n["work_p95_norm_end_ms"]).is_equal(n["work_p95_ms"])


## The end samples' p5 lowers the end keys' peak only when it is below the burst, and never touches
## the top keys' `ref_peak_run_us` or `ref_peak_used_us`.
func test_the_end_peak_lowers_only_the_end_keys_and_only_below_the_burst() -> void:
	var burst: PackedFloat64Array = PackedFloat64Array([40.0, 40.0, 40.0, 40.0])
	var hud: PerfHud = auto_free(Rig.hud(null, burst))
	var at: Dictionary = {}
	for i: int in 250:
		at[i * 4] = {"process": 7000, "ref": 50, "ref_end": 50}
	Rig.pass_frames(hud, {"process": 2000, "ref": 50, "ref_end": 20}, at)
	Rig.ticks(hud, 900)
	var s: Dictionary = hud.summary()
	assert_float(s["ref_peak_run_end_us"]).is_equal(20.0)
	assert_float(s["ref_peak_used_us"]).is_equal(40.0)  # The top keys: burst 40, run p5 50.
	assert_float(s["work_tick_p95_norm_ms"]).is_equal_approx(6.4, 0.0001)  # 8 x 40 / 50.
	assert_float(s["work_tick_p95_norm_end_ms"]).is_equal_approx(3.2, 0.0001)  # 8 x 20 / 50.


## P893e: a frame left out at the start takes no end pair, and no end sample reaches the next one.
func test_a_skipped_start_frame_takes_no_end_sample() -> void:
	var runner: MatchRunner = auto_free(MatchRunner.new())
	runner.scenario = load(Rig.ARENA)
	runner.match_seed = 42
	runner.start()
	var hud: PerfHud = auto_free(Rig.hud())
	var refs: Array[int] = [0]
	var now: Array[int] = [1_000_000]
	hud.runner = runner
	hud.clock = func() -> int: return now[0]
	hud.ref_step = func(_iterations: int) -> void: refs[0] += 1
	hud.start_skip_frames = PerfHud.START_SKIP_FRAMES
	add_child(hud)
	hud.restart()
	for top: int in [1_000_000, 1_016_667, 1_033_334]:  # Before the first tick: all left out.
		now[0] = top
		hud._process(0.0)
		hud._on_pre_draw()
		hud._on_post_draw()
	assert_int(refs[0]).is_equal(4)  # The top pair of frames 2 and 3 only.
	assert_int(hud.ref_end_usec).is_equal(0)
	assert_int(hud.summary()["frames"]).is_equal(0)
	assert_float(hud.summary()["ref_peak_run_end_us"]).is_equal(0.0)


## 1000 frames, every 4th publishing 8 ms; with `end`, end samples that differ from the top ones.
func _feed(hud: PerfHud, end: bool) -> void:
	var at: Dictionary = {}
	for i: int in 250:
		at[i * 4] = {"process": 7000, "ref": 30, "fog": 400, "ref_end": 60 if end else 0}
	Rig.pass_frames(hud, {"process": 2000, "ref_end": 45 if end else 0}, at)
	Rig.ticks(hud, 900)
