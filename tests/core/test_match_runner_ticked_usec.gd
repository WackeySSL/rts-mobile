extends GdUnitTestSuite
## `MatchRunner.ticked_usec_total` (P211) sums the time of every `ticked.emit`, so a frame that
## publishes several ticks (SYNC catch-up) reads the whole of its handlers' time as a difference.

const SCENARIO: String = "res://data/scenarios/controls_test.tres"
const NAP_USEC: int = 2000
const NAP_BIG_USEC: int = 40000


func test_the_total_adds_up_every_emit_of_a_frame() -> void:
	var runner: MatchRunner = auto_free(MatchRunner.new())
	runner.scenario = load(SCENARIO)
	runner.start()
	runner.ticked.connect(func(_tick: int) -> void: OS.delay_usec(NAP_USEC))
	var before: int = runner.ticked_usec_total
	runner.run_ticks(1)
	var one: int = runner.ticked_usec_total - before
	assert_int(one).is_greater_equal(NAP_USEC)
	runner.run_ticks(2)
	assert_int(runner.ticked_usec_total - before - one).is_greater_equal(2 * NAP_USEC)


func test_the_process_total_leaves_out_the_emits_and_sums_the_ticks_of_a_frame() -> void:
	var runner: MatchRunner = auto_free(MatchRunner.new())
	runner.scenario = load(SCENARIO)
	runner.start()
	runner.max_catch_up_ticks = 3
	runner.ticked.connect(func(_tick: int) -> void: OS.delay_usec(NAP_BIG_USEC))
	var before: int = runner.process_usec_total
	var emitted: int = runner.ticked_usec_total
	runner._process(3.0 / float(Sim.TICK_RATE))  # A frame that plays three ticks, SYNC.
	assert_int(runner.ticked_usec_total - emitted).is_greater_equal(3 * NAP_BIG_USEC)
	var outside: int = runner.process_usec_total - before
	assert_int(outside).is_greater_equal(0)
	assert_int(outside).is_less(NAP_BIG_USEC)  # The three naps are not in it, nor even one.
