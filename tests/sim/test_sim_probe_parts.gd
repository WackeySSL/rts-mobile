extends GdUnitTestSuite
## P893d, report-only: Sim.step marks each ECONOMY sub-step once per tick, in order, between the
## FOG and ECONOMY marks, and wraps every line check of INTENTS in one LINES span, between the
## TARGETING and INTENTS marks. The probe never changes a tick: the hash is the same with it.

const ARENA_PATH: String = "res://data/scenarios/perf_arena.tres"
const TICKS: int = 40


## Logs every call: phases as "m<id>", parts as "p<id>", spans as "s" and "e<id>". It reads the
## world's line-check count at the TARGETING and INTENTS marks (a test may; the real probes never
## see the World), so the checks Movement made are told from Targeting's.
class PartLog:
	extends SimProbe
	var calls: Array[String] = []
	var world: World
	var movement_checks: int = 0
	var _at_targeting: int = 0

	func mark(phase: int) -> void:
		calls.append("m%d" % phase)
		if phase == SimProbe.Phase.TARGETING:
			_at_targeting = world.stats[World.Stat.LINE_CHECKS]
		elif phase == SimProbe.Phase.INTENTS:
			movement_checks = world.stats[World.Stat.LINE_CHECKS] - _at_targeting

	func part(id: int) -> void:
		calls.append("p%d" % id)

	func span_begin() -> void:
		calls.append("s")

	func span_end(id: int) -> void:
		calls.append("e%d" % id)


func _world() -> World:
	var scenario: ScenarioDef = load(ARENA_PATH) as ScenarioDef
	return World.from_scenario(scenario, DetRandom.create(7, DetRandom.STREAM_SIM))


## The arena's match loop: its scenario orders (an attack-move each side) go in at tick 0.
func _loop(world: World) -> MatchLoop:
	return MatchLoop.create(load(ARENA_PATH) as ScenarioDef, ARENA_PATH, 7, world)


func test_the_parts_come_in_order_once_a_tick_and_each_line_check_is_one_span() -> void:
	var world: World = _world()
	var loop: MatchLoop = _loop(world)
	var none: Array[Command] = []
	var log: PartLog = PartLog.new()
	log.world = world
	var spans: int = 0
	for _tick: int in TICKS:
		log.calls.clear()
		loop.step(world, none, log)
		var calls: Array[String] = log.calls
		var fog: int = calls.find("m%d" % SimProbe.Phase.FOG)
		var economy: int = calls.find("m%d" % SimProbe.Phase.ECONOMY)
		var parts: Array[String] = []
		for at: int in range(fog + 1, economy):
			parts.append(calls[at])
		var want: Array[String] = []
		for id: int in SimProbe.Part.LINES:  # Every ECONOMY sub-step, in id order.
			want.append("p%d" % id)
		assert_array(parts).is_equal(want)
		var targeting: int = calls.find("m%d" % SimProbe.Phase.TARGETING)
		var intents: int = calls.find("m%d" % SimProbe.Phase.INTENTS)
		var inside: Array[String] = calls.slice(targeting + 1, intents)
		var checks: int = log.movement_checks
		assert_int(inside.count("s")).is_equal(checks)
		assert_int(inside.count("e%d" % SimProbe.Part.LINES)).is_equal(checks)
		assert_int(calls.count("s")).is_equal(checks)  # No span outside INTENTS.
		spans += checks
	assert_int(spans).is_greater(0)  # The arena's units did check lines.


func test_the_probe_with_parts_leaves_the_hash_as_it_was() -> void:
	var bare: World = _world()
	var probed: World = _world()
	var bare_loop: MatchLoop = _loop(bare)
	var probed_loop: MatchLoop = _loop(probed)
	var none: Array[Command] = []
	var timing: TimingProbe = TimingProbe.new()
	for _tick: int in TICKS:
		bare_loop.step(bare, none)
		probed_loop.step(probed, none, timing)
	assert_int(probed.state_hash()).is_equal(bare.state_hash())
	assert_int(timing.part_usec.size()).is_equal(SimProbe.Part.COUNT)
