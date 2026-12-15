extends GdUnitTestSuite
## `MatchRunner.ticked_usec_total` (P211) sums the time of every `ticked.emit`, so a frame that
## publishes several ticks (SYNC catch-up) reads the whole of its handlers' time as a difference.

const SCENARIO: String = "res://data/scenarios/controls_test.tres"
const NAP_USEC: int = 2000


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
