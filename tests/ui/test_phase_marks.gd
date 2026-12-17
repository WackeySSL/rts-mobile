extends GdUnitTestSuite
## Row 211 PR B: the sub-phase stamps of the unit layer and the health bars (report-only). They
## write nothing while off, write the boundaries in frame order while on, and only the card's frame
## record (after the draw) turns them into the keys.

const CONTROLS: String = "res://data/scenarios/controls_test.tres"

var _runner: MatchRunner
var _units: UnitLayer
var _bars: HealthBarLayer
var _marks: PhaseMarks


func before_test() -> void:
	_runner = auto_free(MatchRunner.new())
	_runner.scenario = load(CONTROLS)
	_runner.start()
	var camera: RtsCamera = auto_free(RtsCamera.new())
	add_child(camera)
	_units = auto_free(UnitLayer.new())
	_units.runner = _runner
	_units.camera = camera
	add_child(_units)
	_units.set_process(false)
	_bars = auto_free(HealthBarLayer.new())
	_bars.runner = _runner
	_bars.unit_layer = _units
	add_child(_bars)
	_bars.set_process(false)
	_marks = PhaseMarks.new()
	_units.sink = _marks
	_bars.sink = _marks
	_runner.run_ticks(2)


func after_test() -> void:
	CommandQueue.clear()


func _frame() -> void:
	_units._process(0.017)
	_bars._process(0.017)
	_bars._draw()


func test_nothing_is_stamped_while_off() -> void:
	_frame()
	for stamp: int in _marks.stamps:
		assert_int(stamp).is_equal(-1)


func test_the_boundaries_come_in_frame_order_while_on() -> void:
	_marks.begin_frame()
	_runner.run_ticks(1)  # A publish: the tick work shows in the first steps.
	_frame()
	var last: int = 0
	for slot: int in PhaseMarks.SLOTS:
		assert_int(_marks.stamps[slot]).override_failure_message("slot %d" % slot).is_greater(-1)
		assert_int(_marks.stamps[slot]).is_greater_equal(last)
		last = _marks.stamps[slot]
	# Nothing is filed by the stamps alone: the card's frame record does it, after the draw.
	assert_int(_marks.tick_ms[0].size() + _marks.other_ms[0].size()).is_equal(0)


func test_collect_files_each_phase_under_the_frames_kind_and_stops_the_stamps() -> void:
	_marks.begin_frame()
	_frame()
	_marks.collect(true)
	assert_bool(_marks.on).is_false()
	_marks.begin_frame()
	_frame()
	_marks.collect(false)
	for phase: int in PhaseMarks.PHASES.size():
		assert_int(_marks.tick_ms[phase].size()).is_equal(1)
		assert_int(_marks.other_ms[phase].size()).is_equal(1)


func test_the_keys_carry_the_phases_only_with_marks() -> void:
	var probe: ProcessProbe = ProcessProbe.new()
	assert_bool(PerfReportKeys.process_nodes(probe).has("tick_phase_p95_ms")).is_false()
	probe.marks = _marks
	probe.begin_frame()
	_frame()
	probe.collect(true)  # The probe forwards the card's frame record.
	var keys: Dictionary = PerfReportKeys.process_nodes(probe)
	assert_array((keys["tick_phase_p95_ms"] as Dictionary).keys()).contains(
		["UnitLayer.update", "HealthBarLayer.plan", "HealthBarLayer.draw"]
	)
	assert_array((keys["other_phase_p95_ms"] as Dictionary).keys()).has_size(10)
