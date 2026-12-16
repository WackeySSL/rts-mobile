extends GdUnitTestSuite
## The perf arena puts a timing probe on every `ticked` handler (row 211, report only): the card
## then carries a p95 for each on publish frames; nothing outside the arena has the key, and the
## handlers still run in the order they were connected.

const Rig: GDScript = preload("res://tests/ui/support/arena_rig.gd")

var _calls: Array[String] = []
var _arena: Node2D = null


func after_test() -> void:
	if is_instance_valid(_arena):
		Rig.close(self, _arena)
	CommandQueue.clear()


func test_every_handler_of_ticked_has_a_probe_and_the_card_has_a_line_per_run() -> void:
	_arena = Rig.open(self, _calls)
	var runner: MatchRunner = _arena.runner
	var connected: int = runner.ticked.get_connections().size()
	assert_int(connected).is_greater(5)  # The layers, the sounds and the card.
	for connection: Dictionary in runner.ticked.get_connections():
		var owner: Object = (connection["callable"] as Callable).get_object()
		assert_bool(owner is HandlerProbe).is_true()  # Each goes through its probe.
	var labels: Array[String] = []
	for connection: Dictionary in runner.ticked.get_connections():
		labels.append(((connection["callable"] as Callable).get_object() as HandlerProbe).label)
	assert_bool(labels.has("UnitLayer")).is_true()
	assert_bool(labels.has("FogLayer")).is_true()
	runner.run_ticks(2)  # Both ticks went through every probe.
	var line_has_handlers: bool = false
	for line: String in _arena.hud.card_lines():
		line_has_handlers = line_has_handlers or line.begins_with("handlers p95 ms")
	assert_bool(line_has_handlers).is_true()
	assert_bool(_arena.hud.summary().has("tick_handler_p95_ms")).is_true()


func test_a_handler_connected_later_is_probed_when_the_next_run_begins() -> void:
	_arena = Rig.open(self, _calls)
	var runner: MatchRunner = _arena.runner
	runner.ticked.connect(_late_tick)
	assert_int(HandlerProbe.unprobed(runner.ticked)).is_equal(1)
	_arena.hud.run_again()  # `before_restart` probes what was connected since.
	assert_int(HandlerProbe.unprobed(runner.ticked)).is_equal(0)
	for connection: Dictionary in runner.ticked.get_connections():
		assert_bool((connection["callable"] as Callable).get_object() is HandlerProbe).is_true()


func test_wraps_sees_a_handler_heard_directly_or_through_its_probe_and_no_other() -> void:
	var runner: MatchRunner = auto_free(MatchRunner.new())
	assert_bool(HandlerProbe.wraps(runner.ticked, _late_tick)).is_false()
	runner.ticked.connect(_late_tick)
	assert_bool(HandlerProbe.wraps(runner.ticked, _late_tick)).is_true()  # Directly.
	var probes: Array[HandlerProbe] = HandlerProbe.attach(runner.ticked)
	assert_bool(runner.ticked.is_connected(_late_tick)).is_false()
	assert_bool(HandlerProbe.wraps(runner.ticked, _late_tick)).is_true()  # Through its probe.
	assert_bool(HandlerProbe.wraps(runner.ticked, _other_tick)).is_false()
	assert_int(probes.size()).is_equal(1)


func _late_tick(_tick: int) -> void:
	pass


func _other_tick(_tick: int) -> void:
	pass
