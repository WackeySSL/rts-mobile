extends GdUnitTestSuite
## PerfHud (P211), the report-only split of the publish frames: those whose tick moved
## `rows_version` (a merge frame: spawns and deaths) against the plain ones, and the time of the
## `ticked` handlers against the rest of the frame. Nothing here is a verdict.

const Rig: GDScript = preload("res://tests/ui/support/perf_hud_rig.gd")


func after_test() -> void:
	CommandQueue.clear()


func test_merge_frames_and_plain_frames_have_their_own_p95_and_counts() -> void:
	var hud: PerfHud = auto_free(Rig.hud())
	for i: int in 200:  # Every tenth publish frame is a merge frame: 12 ms against 4, 3 against 1.
		var merged: bool = i % 10 == 0
		hud.record_frame(
			16667,
			12000 if merged else 4000,
			0,
			0,
			150,
			true,
			25,
			-1,
			merged,
			Vector2i(3000 if merged else 1000, 500)
		)
	for i: int in 100:  # Frames with no tick are not publish frames.
		hud.record_frame(16667, 2000, 0, 0, 150, false, 25, -1, false)
	var s: Dictionary = hud.summary()
	assert_int(s["work_tick_rows_frames"]).is_equal(20)
	assert_int(s["work_tick_plain_frames"]).is_equal(180)
	assert_float(s["work_tick_rows_p95_ms"]).is_equal_approx(12.0, 0.0001)
	assert_float(s["work_tick_plain_p95_ms"]).is_equal_approx(4.0, 0.0001)
	assert_float(s["work_tick_rows_p95_norm_ms"]).is_equal_approx(12.0, 0.0001)  # Sample = peak.
	assert_float(s["tick_runner_p95_ms"]).is_equal_approx(0.5, 0.0001)
	assert_float(s["tick_handlers_p95_ms"]).is_equal_approx(3.0, 0.0001)
	assert_float(s["tick_rest_p95_ms"]).is_equal_approx(9.0, 0.0001)
	assert_float(s["work_tick_p95_ms"]).is_equal_approx(12.0, 0.0001)  # The old column is as it was.


func test_the_snapshot_that_moves_rows_version_marks_its_frame() -> void:
	var hud: PerfHud = auto_free(Rig.hud())
	var first: MatchSnapshot = MatchSnapshot.new()
	first.rows_version = 4
	hud.record_snapshot(first)
	assert_bool(hud._rows_changed).is_false()  # The run's first tick has nothing to compare with.
	var same: MatchSnapshot = MatchSnapshot.new()
	same.rows_version = 4
	same.tick = 1
	hud.record_snapshot(same)
	assert_bool(hud._rows_changed).is_false()
	var moved: MatchSnapshot = MatchSnapshot.new()
	moved.rows_version = 5
	moved.tick = 2
	hud.record_snapshot(moved)
	assert_bool(hud._rows_changed).is_true()


func test_a_frame_with_two_ticks_counts_as_rows_if_the_first_moved_them() -> void:
	var hud: PerfHud = auto_free(Rig.hud())
	var first: MatchSnapshot = MatchSnapshot.new()
	first.rows_version = 4
	hud.record_snapshot(first)
	hud._rows_changed = false  # The top of the next frame.
	var moved: MatchSnapshot = MatchSnapshot.new()
	moved.rows_version = 5
	moved.tick = 1
	hud.record_snapshot(moved)  # The frame's first tick moves the rows,
	var plain: MatchSnapshot = MatchSnapshot.new()
	plain.rows_version = 5
	plain.tick = 2
	hud.record_snapshot(plain)  # its second does not: the frame is still a merge frame.
	assert_bool(hud._rows_changed).is_true()


func test_publish_frames_split_by_whether_a_fog_update_ran_in_them() -> void:
	var hud: PerfHud = auto_free(Rig.hud())
	for i: int in 200:  # Every fourth publish frame has a fog update (a time, not -1): 9 ms and 5 ms.
		var fog: bool = i % 4 == 0
		hud.record_frame(16667, 9000 if fog else 5000, 0, 0, 150, true, 25, 400 if fog else -1)
	for i: int in 50:  # A frame with a fog update but no tick is not a publish frame.
		hud.record_frame(16667, 20000, 0, 0, 150, false, 25, 400)
	var s: Dictionary = hud.summary()
	assert_int(s["work_tick_fog_frames"]).is_equal(50)
	assert_int(s["work_tick_nofog_frames"]).is_equal(150)
	assert_float(s["work_tick_fog_p95_ms"]).is_equal_approx(9.0, 0.0001)
	assert_float(s["work_tick_nofog_p95_ms"]).is_equal_approx(5.0, 0.0001)
	assert_float(s["work_tick_fog_p95_norm_ms"]).is_equal_approx(9.0, 0.0001)  # Sample = peak.
	assert_float(s["work_tick_p95_ms"]).is_equal_approx(9.0, 0.0001)  # The old column is as it was.
