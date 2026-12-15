extends GdUnitTestSuite
## PerfExtras and HandlerProbe (row 211), the report-only columns: the longest frame split into its
## parts, the tick of the longest AI think, and a time for each `ticked` handler on publish frames.
## Nothing here is a verdict: a last case shows the summary's old keys and verdicts do not move.

const Rig: GDScript = preload("res://tests/ui/support/perf_hud_rig.gd")

var received: Array[int] = []


func after_test() -> void:
	CommandQueue.clear()


func _listen(tick: int) -> void:
	received.append(tick)


func test_the_longest_frame_is_split_into_its_parts_and_what_lies_outside_the_window() -> void:
	var x: PerfExtras = PerfExtras.new()
	x.note_think(7, 2.0)
	x.note_frame(16667, 9000, 2000, 1000, true)
	x.note_think(8, 0.0)
	x.note_frame(54000, 12000, 3000, 2500, true)  # The longest: 39 ms outside the work window.
	x.note_frame(20000, 15000, 3000, 0, true)
	var s: Dictionary = x.summary()
	assert_float(s["frame_max_process_ms"]).is_equal_approx(12.0, 0.0001)
	assert_float(s["frame_max_render_ms"]).is_equal_approx(3.0, 0.0001)
	assert_float(s["frame_max_outside_ms"]).is_equal_approx(39.0, 0.0001)
	assert_float(s["frame_max_handlers_ms"]).is_equal_approx(2.5, 0.0001)
	assert_float(s["frame_max_think_ms"]).is_equal_approx(0.0, 0.0001)  # That frame's tick had none.
	assert_bool(s.has("tick_handler_p95_ms")).is_false()  # No probes, no key.


func test_the_longest_frame_without_a_tick_reports_no_think_not_an_old_one() -> void:
	var x: PerfExtras = PerfExtras.new()
	x.note_think(7, 53.0)  # An earlier tick's think.
	x.note_frame(54000, 12000, 3000, 0, false)  # The longest frame published nothing.
	assert_float(x.summary()["frame_max_think_ms"]).is_equal(-1.0)
	x.note_frame(60000, 12000, 3000, 900, true)  # A longer one with a tick: its tick's think.
	assert_float(x.summary()["frame_max_think_ms"]).is_equal_approx(53.0, 0.0001)


func test_the_tick_of_the_longest_think_is_kept_and_a_reset_clears_it() -> void:
	var x: PerfExtras = PerfExtras.new()
	assert_int(x.summary()["ai_think_max_tick"]).is_equal(-1)
	assert_float(x.summary()["frame_max_think_ms"]).is_equal(-1.0)  # No frame yet.
	x.note_think(3, 4.0)
	x.note_think(9, 53.5)
	x.note_think(10, 6.0)
	assert_int(x.summary()["ai_think_max_tick"]).is_equal(9)
	x.note_wait(4, 2.0)
	x.note_wait(12, 8.7)
	x.note_wait(13, 0.0)
	assert_int(x.summary()["ai_wait_max_tick"]).is_equal(12)
	x.reset()
	assert_int(x.summary()["ai_think_max_tick"]).is_equal(-1)
	assert_int(x.summary()["ai_wait_max_tick"]).is_equal(-1)


func test_each_probe_has_its_p95_over_the_heavy_publish_frames_only() -> void:
	var x: PerfExtras = PerfExtras.new()
	var a: HandlerProbe = HandlerProbe.new(_listen, "A")
	var b: HandlerProbe = HandlerProbe.new(_listen, "B")
	x.probes = [a, b]
	for frame: int in 40:
		x.begin_frame()
		a.usec += 1000  # A: 1 ms in every frame, publish or not.
		b.usec += 4000 if frame % 4 == 0 else 0  # B works on the publish frames (every fourth).
		x.end_frame(frame % 4 == 0)
	x.begin_frame()  # A light publish frame (too few rigs): a slow handler there is left out.
	b.usec += 90000
	x.end_frame(false)
	var by_name: Dictionary = x.summary()["tick_handler_p95_ms"]
	assert_float(by_name["A"]).is_equal_approx(1.0, 0.0001)
	assert_float(by_name["B"]).is_equal_approx(4.0, 0.0001)


class Listener:
	extends Node
	var trail: Array[String]

	func _on_ticked(tick: int) -> void:
		trail.append("%s%d" % [name, tick])

	func other(tick: int) -> void:
		trail.append("%s.other%d" % [name, tick])


func test_attach_keeps_the_order_and_the_flags_and_calls_through() -> void:
	var emitter: Node = auto_free(Node.new())
	emitter.add_user_signal("ticked", [{"name": "tick", "type": TYPE_INT}])
	var trail: Array[String] = []
	var hud: Listener = auto_free(Listener.new())
	hud.name = "Hud"
	hud.trail = trail
	var layer: Listener = auto_free(Listener.new())
	layer.name = "Layer"
	layer.trail = trail
	emitter.connect("ticked", layer._on_ticked)
	emitter.connect("ticked", hud._on_ticked)
	emitter.connect("ticked", layer.other)
	emitter.connect("ticked", func(t: int) -> void: trail.append("once%d" % t), CONNECT_ONE_SHOT)
	var probes: Array[HandlerProbe] = HandlerProbe.attach(Signal(emitter, "ticked"))
	assert_int(probes.size()).is_equal(4)
	assert_str(probes[0].label).is_equal("Layer")  # `_on_ticked` is not named.
	assert_str(probes[1].label).is_equal("Hud")
	assert_str(probes[2].label).is_equal("Layer.other")
	emitter.emit_signal("ticked", 5)
	assert_array(trail).is_equal(["Layer5", "Hud5", "Layer.other5", "once5"])  # The same order.
	trail.clear()
	emitter.emit_signal("ticked", 6)
	assert_array(trail).is_equal(["Layer6", "Hud6", "Layer.other6"])  # The one-shot fired once.
	assert_int(probes[0].usec).is_greater_equal(0)


func test_probes_add_keys_and_move_no_old_key_and_no_verdict() -> void:
	var plain: PerfHud = auto_free(Rig.hud())
	var probed: PerfHud = auto_free(Rig.hud())
	probed.add_probes([HandlerProbe.new(_listen, "Layer")] as Array[HandlerProbe])
	for hud: PerfHud in [plain, probed]:
		for i: int in 120:
			hud.record_frame(16667, 4000, 1000, 10, 150, i % 4 == 0, 25, -1)
	var a: Dictionary = plain.summary()
	var b: Dictionary = probed.summary()
	for key: String in a:
		assert_that(b[key]).override_failure_message(key).is_equal(a[key])
	for key: String in b:
		if not a.has(key):
			assert_bool(key.begins_with("tick_handler")).is_true()
	assert_array(b["verdicts"]).is_equal(a["verdicts"])
	assert_bool(b["gate_pass"]).is_equal(a["gate_pass"])


class Doomed:
	extends Node

	func on_tick(_tick: int) -> void:
		pass


func test_a_freed_handler_leaves_the_signal_and_a_second_attach_wraps_only_new_ones() -> void:
	var emitter: Node = auto_free(Node.new())
	emitter.add_user_signal("ticked", [{"name": "tick", "type": TYPE_INT}])
	var doomed: Doomed = Doomed.new()
	var steady: Doomed = auto_free(Doomed.new())
	emitter.connect("ticked", doomed.on_tick)
	emitter.connect("ticked", steady.on_tick)
	var ticked: Signal = Signal(emitter, "ticked")
	var kept: Array[HandlerProbe] = HandlerProbe.attach(ticked)  # The owner keeps them alive.
	assert_int(kept.size()).is_equal(2)
	assert_int(HandlerProbe.attach(ticked).size()).is_equal(0)  # Nothing new, nothing wrapped.
	assert_int(HandlerProbe.unprobed(ticked)).is_equal(0)
	var late: Doomed = auto_free(Doomed.new())  # Connected after: it runs unprobed, and is counted.
	emitter.connect("ticked", late.on_tick)
	assert_int(HandlerProbe.unprobed(ticked)).is_equal(1)
	var more: Array[HandlerProbe] = HandlerProbe.attach(ticked)
	assert_int(more.size()).is_equal(1)  # Only the late one.
	kept.append_array(more)
	assert_int(HandlerProbe.unprobed(ticked)).is_equal(0)
	doomed.free()  # Its node goes: the probe must not call it, and leaves the signal.
	emitter.emit_signal("ticked", 1)
	assert_int(emitter.get_signal_connection_list("ticked").size()).is_equal(2)
	assert_int(kept.size()).is_equal(3)
