extends GdUnitTestSuite
## Row 211 PR 4 (ADR 0014 section 3 note): the card's own per-tick recording runs after the draw,
## outside the work window, because a release build never pays it. The ticks still reach the card
## with the same data; only the position in the frame moved. Headless Godot emits no draw signals,
## so the cases call `_process`, `_on_pre_draw` and `_on_post_draw` in the order of a real frame.

const Rig: GDScript = preload("res://tests/ui/support/perf_hud_rig.gd")


func after_test() -> void:
	CommandQueue.clear()


func _runner() -> MatchRunner:
	var runner: MatchRunner = auto_free(MatchRunner.new())
	runner.scenario = load(Rig.ARENA)
	runner.match_seed = 42
	runner.start()
	return runner


func _hud(runner: MatchRunner) -> PerfHud:
	var hud: PerfHud = auto_free(Rig.hud())
	hud.runner = runner
	hud.ref_step = func(_iterations: int) -> void: pass
	hud.start_skip_frames = 0
	add_child(hud)
	hud.restart()
	return hud


func test_nothing_is_recorded_inside_the_work_window() -> void:
	var runner: MatchRunner = _runner()
	var hud: PerfHud = _hud(runner)
	hud._process(0.0)  # The top of the frame: the work window opens.
	runner.run_ticks(3)  # `ticked` fires inside the window.
	hud._on_pre_draw()  # The window closes.
	var inside: Dictionary = hud.summary()
	assert_int(inside["job_ticks"]).is_equal(0)  # No tick recorded yet ...
	assert_int(inside["alive"]).is_equal(0)
	assert_bool(hud._pending.size() == 3).is_true()  # ... only kept for after the draw.
	hud._on_post_draw()
	var after: Dictionary = hud.summary()
	assert_int(after["job_ticks"]).is_equal(3)
	assert_int(after["alive"]).is_equal(runner.snapshot.unit_count())
	assert_bool(hud._pending.is_empty()).is_true()


func test_the_publish_is_still_known_inside_the_window() -> void:
	# The frame's own record needs it, and the runner's counts are those of the publish.
	var runner: MatchRunner = _runner()
	var hud: PerfHud = _hud(runner)
	runner.late_ticks = 2
	hud._process(0.0)
	assert_bool(hud._published).is_false()
	runner.run_ticks(1)
	assert_bool(hud._published).is_true()
	assert_int(hud.late_ticks).is_equal(runner.late_ticks)


func test_the_recorded_data_is_the_same_as_recording_in_the_tick() -> void:
	var runner: MatchRunner = _runner()
	var late: PerfHud = _hud(runner)  # Records after the draw.
	var direct: PerfHud = auto_free(Rig.hud())  # No runner: fed the snapshots as before the move.
	add_child(direct)
	direct.restart()
	for _i: int in 20:
		late._process(0.0)
		runner.run_ticks(1)
		late._on_pre_draw()
		late._on_post_draw()
		direct.record_snapshot(runner.snapshot)
	var a: Dictionary = late.summary()
	var b: Dictionary = direct.summary()
	for key: String in [
		"job_ticks",
		"job_p95_ms",
		"job_max_ms",
		"tick_p95_ms",
		"tick_max_ms",
		"flow_slice_p95_ms",
		"phases_ms",
		"phases_p95_noncp_ms",
		"parts_noncp_ms",
		"job_p95_noncp_ms",
		"job_minus_step_p95_cp_ms",
		"job_minus_step_p95_noncp_ms",
		"ai_thinks",
		"ai_waits",
		"alive",
		"hash_hex",
		"checkpoints",
	]:
		assert_that(a[key]).is_equal(b[key])
	assert_int(a["job_ticks"]).is_equal(20)


func test_ticks_after_the_last_one_of_the_run_are_not_recorded() -> void:
	var runner: MatchRunner = _runner()
	var hud: PerfHud = _hud(runner)
	hud.run_ticks = 3
	hud._process(0.0)
	runner.run_ticks(5)  # Ticks 4 and 5 come in the same frame as the end.
	hud._on_pre_draw()
	hud._on_post_draw()
	assert_bool(hud.visible).is_true()
	assert_int(hud.summary()["job_ticks"]).is_equal(3)
	assert_bool(hud._pending.is_empty()).is_true()


func test_the_report_says_the_window_excludes_the_card() -> void:
	var hud: PerfHud = _hud(_runner())
	assert_bool(hud.summary()["work_excludes_card"]).is_true()


func test_the_discard_free_is_a_report_only_column_of_the_ticks_that_freed_one() -> void:
	var hud: PerfHud = auto_free(Rig.hud())
	add_child(hud)
	hud.restart()
	var none: MatchSnapshot = Rig.snapshot(1)  # discard_usec -1: a tick that freed none.
	hud.record_snapshot(none)
	assert_int(hud.summary()["job_discards"]).is_equal(0)
	assert_float(hud.summary()["job_discard_p95_ms"]).is_equal(0.0)
	for tick: int in range(2, 12):
		var snap: MatchSnapshot = Rig.snapshot(tick)
		snap.discard_usec = 1000 * (tick - 1)  # 1 ms to 10 ms.
		hud.record_snapshot(snap)
	var s: Dictionary = hud.summary()
	assert_int(s["job_discards"]).is_equal(10)
	assert_float(s["job_discard_max_ms"]).is_equal(10.0)
	assert_float(s["job_discard_p95_ms"]).is_greater(9.0)
	assert_float(s["job_p95_ms"]).is_equal(10.0)  # The job's own columns do not include it.


func test_a_catch_up_frame_stops_at_the_last_tick_before_any_post_draw() -> void:
	var runner: MatchRunner = _runner()
	var hud: PerfHud = _hud(runner)
	hud.run_ticks = 3
	hud._process(0.0)
	runner._process(5.0 * MatchRunner.TICK_USEC / 1_000_000.0)  # A frame that owes five ticks.
	assert_int(runner.snapshot.tick).is_equal(3)  # The HUD paused the runner on the last one.
	assert_bool(runner.paused).is_true()
	assert_bool(hud.visible).is_false()  # The card waits for the record.


func test_ticks_of_a_frame_that_never_drew_are_recorded_by_the_next_process() -> void:
	var runner: MatchRunner = _runner()
	var hud: PerfHud = _hud(runner)
	hud._process(0.0)
	runner.run_ticks(4)  # No post-draw follows.
	assert_int(hud._pending.size()).is_equal(4)
	hud._process(0.0)
	assert_bool(hud._pending.is_empty()).is_true()
	assert_int(hud.summary()["job_ticks"]).is_equal(4)
	hud._on_post_draw()  # No second record of the same ticks.
	assert_int(hud.summary()["job_ticks"]).is_equal(4)


func test_a_run_with_no_draw_at_all_still_finishes() -> void:
	var runner: MatchRunner = _runner()
	var hud: PerfHud = _hud(runner)
	hud.run_ticks = 3
	hud._process(0.0)
	runner.run_ticks(3)
	hud._process(0.0)
	assert_bool(hud.visible).is_true()
	assert_int(hud.summary()["job_ticks"]).is_equal(3)
	assert_bool(hud.summary()["finished"]).is_true()


func test_an_app_pause_after_the_last_tick_and_before_its_record_does_not_spoil_the_run() -> void:
	var runner: MatchRunner = _runner()
	var hud: PerfHud = _hud(runner)
	hud.run_ticks = 3
	hud._process(0.0)
	runner.run_ticks(3)  # The last tick is published; its record waits for a draw.
	hud.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	hud._process(0.0)  # The drain finishes the run.
	var s: Dictionary = hud.summary()
	assert_bool(s["finished"]).is_true()
	assert_bool(s["invalid"]).is_false()
	assert_bool(hud.visible).is_true()
