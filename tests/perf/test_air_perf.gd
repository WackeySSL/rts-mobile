extends GdUnitTestSuite
## The air arena's perf line and counted bounds (plan row P253, ADR 0013 section 1). The seed-42 run
## of `data/scenarios/perf_air.tres` (the perf arena's 150 mobile units, 16 of them aircraft, a
## Flight Yard, a Power Plant and a Burst Stack for each side, on frozen defs) is played for 900
## ticks through
## TickJob.run() in SYNC, the way test_base_arena_perf.gd plays the base arena: three runs with the
## GDScript phases and three with the C++ kernels attached, in the order G N G N G N, with the
## reference loop timed before and after. The suite prints `PERF air units=...` and `PERF air
## impl=native units=...`, the keys of the two `PERF sim` lines under their own head (report only:
## no budget judges them, and `ci.yml` selects them once the release engineer adds `^PERF air`). The
## aircraft rules (`Air.gd`) are GDScript in both.
##
## What is judged is deterministic and read from the World, never from the clock: the six runs end
## on the same state hash at every 15 ticks and drop no Command; the cost counters stay inside this
## arena's own bounds (`PerfBounds.air_cost_bounds`, measured on it); the rows that SEPARATION's
## walk passes for being on another layer (ADR 0036 section 4) stay inside their bound, measured by
## the tally probe on a seventh, GDScript run that ends on the same hash as the others; and the run
## is what the row asks for: 150 units, 16 aircraft that never rise in number, bombs dropped,
## aircraft shots, shots from the ground at aircraft, and the Burst Stacks firing at them. The
## golden hashes are test_golden_hashes.gd's (`air_golden_*` of the gate file).

const PerfReport: GDScript = preload("res://tests/perf/support/perf_report.gd")
const PerfBounds: GDScript = preload("res://tests/perf/support/perf_bounds.gd")
const Run: GDScript = preload("res://tests/perf/support/perf_run.gd")
const TallyProbe: GDScript = preload("res://tests/sim/support/separation_tally_probe.gd")
const ARENA_PATH: String = "res://data/scenarios/perf_air.tres"
const GATE_PATH: String = "res://data/dev/perf_gate.tres"
const TICKS: int = 900
const SEED: int = 42
const RUNS: int = 3
const MATCH_SERIAL: int = 1
const REF_SAMPLES: int = 20
## The buildings that stand beside the 150 mobile rows: two Flight Yards, a Power Plant and a Burst
## Stack each (one Flight Yard each until row 141).
const BUILDINGS: int = 8
## The run's pins, measured on the seed-42 run: the units alive after the last tick and the most
## projectiles in flight. `PerfBounds.load_violations` allows P49a's margin either side. 26 and 25
## until row 131; since row 131 (premise: the Burst Stacks moved to (28, 33) and (35, 33)) the run
## ends on 25 alive and peaks at 25 projectiles; the pins are the measured values (the old 26 had
## drifted from the run: 30 alive already at row 125).
## Row 132 (retarget phase: the scan turn is `(tick + stagger) % period`, not the id) moved the run
## again: 24 alive and a peak of 24 projectiles; the pins are the measured values.
## Row 141 (structural premise: a second Flight Yard and a late Torchjet for each side) moved it
## again: 26 alive and a peak of 23 projectiles; the pins are the measured values.
const ALIVE_END_PIN: int = 26
const PROJ_PEAK_PIN: int = 23
## The aircraft the arena starts with (8 for each side) and what the run left of them (6 until row
## 99; FlowCache's even service changes when the ground anti-air reaches its firing positions; 7
## until row 125; 8 from row 125 to row 131, when the line checks moved to the stagger; 7 since row
## 131: the Torchjets of both sides and one bomber are shot down; 6 since row 132; 8 since row 141:
## each side's late Torchjet is alive at the end, the rest as before). The count never rises above
## 16: a side's queue is valid only while its aircraft and queued items are below its pads (8, two
## Flight Yards of 4), and each side starts with 8, so the late Torchjet is built into a pad that a
## shot-down aircraft left free.
const AIRCRAFT: int = 16
const AIR_END_PIN: int = 8
## The air activity of the seed-42 run until row 125, from the run itself (24 bombs, 255 shots of
## the aircraft gun, 39 of the Burst Stacks, 22 of the rocket squads at aircraft): the lower bounds
## of the shots counted are the measured count less P49a's margin, and the last bomb (tick 776)
## and the last shot of the aircraft gun (tick 900) stand between the bounds below. Re-measured for
## row 99 (FlowCache serves every working field an equal share, so the ground anti-air reaches its
## firing positions at other ticks): before it the run had 21 bombs, 197, 36 and 21 shots, the
## last bomb at tick 482 and the last aircraft-gun shot at 548, and the air fight ended about tick
## 550; now seven aircraft live and the fight lasts to the run's end.
## `AA_SHOTS_MIN` is the Burst Stacks' own.
## Re-measured for row 125 (the line checks of every unit moved to `(tick + stagger) % period`, so
## the run moved): 29 bombs, 169 shots of the aircraft gun, 32 of the Burst Stacks, 18 of the rocket
## squads at aircraft, eight aircraft left, the last bomb at tick 818 and the last aircraft-gun
## shot at 476 (before: 24, 255, 39 and 22, seven left, tick 776 and 900); the lower bounds are the
## measured counts less P49a's margin (`PerfBounds.margin`, 25 %, rounded up) and the two ticks
## stand between bounds of about the same width as before. The air fight no longer lasted to the
## run's end: the Burst Stacks stood by the middle and, with the ground fire, shot down every
## Torchjet by about tick 500 (last Torchjet shot 476, last Burst Stack shot 514, last ground shot
## at an aircraft 497; the last kill of the run was at 872 and the last shot at 889, but those were
## ground units). Re-premised for row 131 (scenario data only): the two Burst Stacks moved from
## (28, 30) and (35, 30) to (28, 33) and (35, 33), three tiles south (a first try at (22, 33)
## and (41, 33) put them inside a rifle squad's spawn grid, which test_defs_data refuses), so the
## fight is back at the run's end: 25 bombs, 283 shots of the aircraft gun, 12 of the Burst
## Stacks, 21 from the ground at aircraft, seven aircraft left,
## the last bomb at tick 780, the last aircraft-gun shot at 892, the last Burst Stack shot at 819
## and the last ground shot at an aircraft at 867. The lower bounds are those counts less the margin
## again (25 - 7, 283 - 71, 12 - 3, 21 - 6), the two ticks stand between bounds of about the same
## width as before (the gun's top is the run's last tick).
## Re-measured for row 132 (retarget phase: the scan turn is the stagger, not the id; scenario data
## as row 131): 24 bombs, 218 shots of the aircraft gun, 11 of the Burst Stacks, 26 from the ground
## at aircraft, six aircraft left, the last bomb at tick 752 and the last aircraft-gun shot at 593
## (the air fight ends about tick 600 again, not at the run's end). The lower bounds are those
## counts less the margin (24 - 6, 218 - 55, 11 - 3, 26 - 7) and the two ticks stand between bounds
## of the width of row 131's (35 either side of the bomb, 30 either side of the gun's last shot).
## Re-measured for row 141 (a structural premise: a second Flight Yard for each side, a Torchjet
## queued at tick 420 and built by about tick 720, and an attack-move at tick 730 that sends the
## new Torchjets with everyone at the other side's aircraft over the middle, so the air fight does
## not depend on how long the first wave lives): 30 bombs, 241 shots of the aircraft gun, 27 of the
## Burst Stacks, 28 from the ground at aircraft, eight aircraft left, the last bomb at tick 814 and
## the last aircraft-gun shot at 892. The lower bounds are those counts less the margin (30 - 8,
## 241 - 61, 27 - 7, 28 - 7) and the last bomb stands between bounds 35 either side. The last
## aircraft-gun shot has no window of its own any more: it has a FLOOR, `LAST_AIR_GUN_FLOOR`, that
## fails as a premise failure (below), and its top is the run's last tick. Until row 141 the fight
## was the first wave's alone and ended where the first wave was shot down (tick 476 at row 125,
## 892 at row 131, 593 at row 132: the premise moved with the targeting and line-check phase).
const BOMBS_MIN: int = 22
const AIR_SHOTS_MIN: int = 180
const AA_SHOTS_MIN: int = 20
const GROUND_TO_AIR_MIN: int = 21
const LAST_BOMB_MIN: int = 779
const LAST_BOMB_MAX: int = 849
## The air fight must last to about the run's end: the last shot of the aircraft gun (the Torchjet's
## which fires at aircraft only) is at this tick or later. It lasts because of the arena's STRUCTURE
## (the late Torchjets and the order that sends them in), not because of a phase; if it fails, the
## arena's premise no longer holds: re-premise it (row 141), do not re-pin.
const LAST_AIR_GUN_FLOOR: int = 820
const BOMBS: StringName = &"drillhead_bombs"
const AIR_GUN: StringName = &"torchjet_gun"
const AA_GUN: StringName = &"burst_stack_gun"

var _gate: PerfGateDef
var _gd: Array[Run] = []
var _native: Array[Run] = []
var _gd_facts: Array[Facts] = []
var _native_facts: Array[Facts] = []
var _native_loaded: bool = false
var _ref_usec: PackedInt64Array = PackedInt64Array()
var _gd_report: Dictionary = {}
var _native_report: Dictionary = {}
var _tally_facts: Facts


## What a run counted from the World: the aircraft at start, at most and at the end, the dropped
## Commands, the bombs, the shots of the aircraft guns, the shots from the ground at an aircraft,
## the last tick of a bomb or an aircraft shot, and (the tally run only) the most rows one tick's
## separation walk passed for being on another layer.
class Facts:
	extends RefCounted
	var air_start: int = 0
	var air_peak: int = 0
	var air_end: int = 0
	var dropped: int = 0
	var bombs: int = 0
	var air_shots: int = 0
	var ground_to_air: int = 0
	var aa_shots: int = 0
	var last_bomb_tick: int = 0
	var last_air_gun_tick: int = 0
	var other_layer_max: int = 0
	var hash: int = 0


func before() -> void:
	_gate = load(GATE_PATH) as PerfGateDef
	_time_reference()
	_native_loaded = NativeKernels.create() != null
	for _run: int in RUNS:
		_gd.append(_play(false, _gd_facts))
		if _native_loaded:
			_native.append(_play(true, _native_facts))
	_time_reference()
	_gd_report = _make_report(_gd, false)
	if _native_loaded:
		_native_report = _make_report(_native, true)
	var tallied: Array[Facts] = []
	_play(false, tallied, true)
	_tally_facts = tallied[0]
	print(PerfReport.line(_gd_report, PerfReport.AIR_HEAD))
	print(_native_text())
	var facts: Facts = _gd_facts[0]
	var watch: String = (
		"WATCH air aircraft=%d air_end=%d bombs=%d air_shots=%d aa_shots=%d ground_to_air=%d "
		+ "last_bomb=%d last_air_gun=%d"
	)
	print(
		(
			watch
			% [
				facts.air_start,
				facts.air_end,
				facts.bombs,
				facts.air_shots,
				facts.aa_shots,
				facts.ground_to_air,
				facts.last_bomb_tick,
				facts.last_air_gun_tick
			]
		)
	)
	print("WATCH air other_layer_max=%d" % _tally_facts.other_layer_max)


## The six runs end on the same hash at every checkpoint (ticks 15 to 900): the GDScript twins with
## no kernels and the native ones with them. The seventh run, with the tally probe attached, ends on
## the same hash too: the probe only reads.
func test_the_runs_end_on_the_same_hash_at_every_checkpoint() -> void:
	assert_bool(_native_loaded).is_equal(ClassDB.class_exists(&"SimKernels"))
	assert_int(_gd.size()).is_equal(RUNS)
	assert_int(_native.size()).is_equal(RUNS if _native_loaded else 0)
	var twin: Run = _gd[0]
	assert_int(twin.checkpoint_hashes.size()).is_equal(TICKS / Replay.CHECKPOINT_PERIOD)
	for run: Run in _gd:
		assert_int(run.native_mask).is_equal(0)
	for run: Run in _native:
		assert_int(run.native_mask).is_equal(NativeKernels.create().phases())
	for run: Run in _gd + _native:
		assert_array(run.checkpoint_ticks).is_equal(twin.checkpoint_ticks)
		assert_array(run.checkpoint_hashes).is_equal(twin.checkpoint_hashes)
		assert_int(run.final_hash).is_equal(twin.final_hash)
		assert_array(run.stats_max).is_equal(twin.stats_max)
	for facts: Facts in _gd_facts + _native_facts:
		assert_int(facts.dropped).is_equal(0)
	assert_int(_tally_facts.hash).is_equal(twin.final_hash)
	assert_int(_tally_facts.dropped).is_equal(0)


## The run is the planned one and stays inside the counted bounds: this arena's own cost bounds, 150
## units, no projectile overflow, the pinned survivors and projectile peak, every bounded counter
## moved, and the rows past another layer within their bound (and above 0, so the walk was judged on
## something).
func test_the_air_arena_stays_inside_its_counted_bounds() -> void:
	for run: Run in _gd + _native:
		assert_array(run.air_bound_lines(ALIVE_END_PIN, PROJ_PEAK_PIN, BUILDINGS)).is_empty()
	var limit: int = PerfBounds.with_margin(PerfBounds.MEASURED_AIR_OTHER_LAYER)
	assert_int(_tally_facts.other_layer_max).is_greater(0)
	assert_int(_tally_facts.other_layer_max).is_less_equal(limit)


## What the aircraft do, the same in every run: 16 at the start and never more, the pinned number
## left; bombs dropped, shots of the aircraft guns, shots of the Burst Stacks and shots of the
## rocket squads at aircraft, each at least its measured count less the margin; and the last bomb
## inside the ticks it was last seen (the last aircraft-gun shot has its own guard test below).
func test_the_aircraft_bomb_fight_and_are_shot_at_by_the_ground_and_the_burst_stacks() -> void:
	var first: Facts = _gd_facts[0]
	for facts: Facts in _gd_facts + _native_facts:
		assert_int(facts.air_start).is_equal(AIRCRAFT)
		assert_int(facts.air_peak).is_equal(AIRCRAFT)
		assert_int(facts.air_end).is_equal(AIR_END_PIN)
		(
			assert_array(
				[
					facts.bombs,
					facts.air_shots,
					facts.aa_shots,
					facts.ground_to_air,
					facts.last_bomb_tick,
					facts.last_air_gun_tick
				]
			)
			. is_equal(
				[
					first.bombs,
					first.air_shots,
					first.aa_shots,
					first.ground_to_air,
					first.last_bomb_tick,
					first.last_air_gun_tick
				]
			)
		)
	assert_int(first.bombs).is_greater_equal(BOMBS_MIN)
	assert_int(first.air_shots).is_greater_equal(AIR_SHOTS_MIN)
	assert_int(first.aa_shots).is_greater_equal(AA_SHOTS_MIN)
	assert_int(first.ground_to_air).is_greater_equal(GROUND_TO_AIR_MIN)
	assert_int(first.last_bomb_tick).is_between(LAST_BOMB_MIN, LAST_BOMB_MAX)
	assert_int(first.last_air_gun_tick).is_less_equal(TICKS)
	for count: int in [BOMBS_MIN, AIR_SHOTS_MIN, AA_SHOTS_MIN, GROUND_TO_AIR_MIN]:
		assert_int(count).is_greater(0)


## The premise guard (row 141): the air fight lasts to about the run's end, and that is the
## arena's structure, not luck. The last shot of the aircraft gun (the Torchjet's, which fires at
## aircraft only) is at tick LAST_AIR_GUN_FLOOR or later, in every run. A failure here is a PREMISE
## failure, not a drifted number: the late Torchjets (queued at tick 420, sent in at tick 730) no
## longer fight, or the arena changed so that they cannot; re-premise the arena, do not re-pin.
func test_the_air_fight_lasts_to_the_runs_end_because_of_the_arenas_structure() -> void:
	for facts: Facts in _gd_facts + _native_facts:
		var last: int = facts.last_air_gun_tick
		var message: String = (
			(
				"the air fight ended at tick %d, before %d: the arena's premise no longer holds; "
				+ "re-premise it (row 141), don't re-pin"
			)
			% [last, LAST_AIR_GUN_FLOOR]
		)
		assert_int(last).override_failure_message(message).is_greater_equal(LAST_AIR_GUN_FLOOR)


## The `PERF air` lines have the keys of the `PERF sim` line in the same order under their own head,
## and the native line puts `impl=native` right after it. The facts come from the air arena: 158
## rows at tick 0 (150 mobile and the 8 buildings), 900 ticks, three runs, and the hash of the final
## state, the last of the gate's `air_golden_hex`. Neither is a `PERF sim` line (P51 selects those)
## and neither holds a newline. Without the library only the GDScript line is made.
func test_the_perf_air_lines_have_the_keys_of_perf_sim_under_their_own_head() -> void:
	var text: String = PerfReport.line(_gd_report, PerfReport.AIR_HEAD)
	assert_str(text).starts_with("PERF air units=")
	assert_bool("\n" in text).is_false()
	var expected: Array[String] = ["PERF", "air"]
	expected.append_array(PerfReport.LINE_KEYS)
	expected.append_array(["stats_max", "phases", "hash"])
	assert_array(_keys_of(text)).is_equal(expected)
	assert_int(_gd_report["units"]).is_equal(PerfBounds.ARENA_UNITS + BUILDINGS)
	assert_int(_gd_report["ticks"]).is_equal(TICKS)
	assert_int(_gd_report["runs"]).is_equal(RUNS)
	assert_str(text.get_slice("hash=", 1)).is_equal(World.hash_hex(_gd[0].final_hash))
	assert_str(text.get_slice("hash=", 1)).is_equal(_gate.air_golden_hex[-1])
	assert_bool(text.begins_with(PerfReport.HEAD)).is_false()
	assert_bool(text.begins_with(PerfReport.BASES_HEAD)).is_false()
	var native_text: String = _native_text()
	assert_bool("\n" in native_text).is_false()
	if _native_loaded:
		assert_str(native_text).starts_with("PERF air impl=native units=")
		expected.insert(2, "impl")
		assert_array(_keys_of(native_text)).is_equal(expected)
		assert_str(native_text.get_slice("hash=", 1)).is_equal(_gate.air_golden_hex[-1])


## The spawns are the 150 mobile units (16 aircraft of the frozen defs) and the six buildings, all
## from `data/dev/arena/`.
func test_the_scenario_holds_150_mobile_units_of_which_16_are_aircraft() -> void:
	var scenario: ScenarioDef = load(ARENA_PATH) as ScenarioDef
	var air: int = 0
	var mobile: int = 0
	var buildings: int = 0
	for spawn: SpawnDef in scenario.spawns:
		assert_str(spawn.unit.resource_path).starts_with("res://data/dev/arena/")
		if spawn.unit is BuildingDef:
			buildings += spawn.count
			continue
		mobile += spawn.count
		if spawn.unit.move_class == World.MoveClass.AIR:
			air += spawn.count
	assert_int(air).is_equal(AIRCRAFT)
	assert_int(mobile).is_equal(PerfBounds.ARENA_UNITS)
	assert_int(buildings).is_equal(BUILDINGS)


## One seed-42 run of TICKS ticks through TickJob. `native` attaches the kernels; `tally` attaches
## the separation tally probe (and no timing) and keeps its per-tick `other_layer` maximum.
func _play(native: bool, into: Array[Facts], tally: bool = false) -> Run:
	var scenario: ScenarioDef = load(ARENA_PATH) as ScenarioDef
	var world: World = World.from_scenario(scenario, DetRandom.create(SEED, DetRandom.STREAM_SIM))
	var loop: MatchLoop = MatchLoop.create(scenario, ARENA_PATH, SEED, world)
	if native:
		var kernels: Object = NativeKernels.create()
		world.kernels = kernels
		world.native_phases = kernels.phases()
	var probe: SimProbe = null
	var step_probe: StepProbe = StepProbe.new()
	step_probe.target = TimingProbe.new()
	probe = TallyProbe.new(world) if tally else step_probe
	var job: TickJob = TickJob.new()
	var published: MatchSnapshot = MatchSnapshot.new()
	published.match_serial = MATCH_SERIAL
	published.capture(world, null)
	var run: Run = Run.new()
	var facts: Facts = Facts.new()
	run.units = world.unit_count()
	run.flow_budget = world.flow_cells_per_tick
	run.sep_scan = world.separation_scan
	run.tick_ms.resize(TICKS)
	run.phase_usec.resize(SimProbe.Phase.COUNT)
	run.stats_max.resize(World.Stat.size())
	Buildings.rebuild_lists(world)
	facts.air_start = world.air_rows.size()
	var air_ids: Dictionary[int, bool] = _air_ids(world)
	var layers_before: int = 0
	for tick: int in TICKS:
		var next: MatchSnapshot = MatchSnapshot.new()
		next.match_serial = MATCH_SERIAL
		job.world = world
		job.loop = loop
		job.probe = probe
		job.snapshot = next
		job.previous = published
		job.post_usec = Time.get_ticks_usec()
		job.run()
		run.tick_ms[tick] = next.job_usec / 1000.0
		PerfReport.add_phases(run.phase_usec, next.phase_usec)
		PerfReport.raise_maxima(run.stats_max, world.stats)
		run.proj_peak = maxi(run.proj_peak, PerfReport.live_projectiles(world))
		facts.air_peak = maxi(facts.air_peak, world.air_rows.size())
		_count_shots(world, air_ids, facts)
		air_ids = _air_ids(world)
		if tally:
			var layers: int = (probe as TallyProbe).tally[&"other_layer"]
			facts.other_layer_max = maxi(facts.other_layer_max, layers - layers_before)
			layers_before = layers
		published = next
		if world.tick == PerfBounds.MEMORY_FIRST_TICK:
			run.memory_first = Run.static_memory()
		elif world.tick == PerfBounds.MEMORY_LAST_TICK:
			run.memory_last = Run.static_memory()
	run.alive_end = world.unit_count()
	run.overflow = world.projectile_overflow
	run.native_mask = world.native_phases
	run.checkpoint_ticks = loop.replay.checkpoint_ticks
	run.checkpoint_hashes = loop.replay.checkpoint_hashes
	run.final_hash = world.state_hash()
	facts.air_end = world.air_rows.size()
	facts.dropped = world.dropped_commands
	facts.hash = run.final_hash
	into.append(facts)
	return run


## The ids of the aircraft rows of `world`.
func _air_ids(world: World) -> Dictionary[int, bool]:
	var ids: Dictionary[int, bool] = {}
	for row: int in world.air_rows:
		ids[world.unit_id[row]] = true
	return ids


## Adds the SHOT records of the tick that just ran: a bomb, a shot of the aircraft gun, or a shot
## from anything else at a row that was an aircraft before the tick (`air_ids`).
func _count_shots(world: World, air_ids: Dictionary[int, bool], facts: Facts) -> void:
	var at: int = 0
	while at + World.EVENT_STRIDE <= world.events.size():
		if world.events[at] == World.Event.SHOT:
			var weapon: StringName = world.weapon_ids[world.events[at + 5]]
			if weapon == BOMBS:
				facts.bombs += 1
				facts.last_bomb_tick = world.tick
			elif weapon == AIR_GUN:
				facts.air_shots += 1
				facts.last_air_gun_tick = world.tick
			elif weapon == AA_GUN:
				facts.aa_shots += 1
			elif air_ids.has(world.events[at + 4]):
				facts.ground_to_air += 1
		at += World.EVENT_STRIDE


## The reference loop timed (report only), as test_base_arena_perf.gd does.
func _time_reference() -> void:
	var sink: int = RefLoop.run(_gate.ref_iterations)
	for _call: int in REF_SAMPLES:
		var started: int = Time.get_ticks_usec()
		sink += RefLoop.run(_gate.ref_iterations)
		_ref_usec.append(Time.get_ticks_usec() - started)
	assert_int(sink).is_greater(0)


## The report of `runs`: the facts are the first run's, the statistics and the phases the best of
## all of them. `native` makes the report of the runs with the kernels attached.
func _make_report(runs: Array[Run], native: bool) -> Dictionary:
	var stats: Array[Dictionary] = []
	var phases: Array[PackedFloat64Array] = []
	for run: Run in runs:
		stats.append(PerfReport.run_stats(run.tick_ms))
		phases.append(PerfReport.phase_means_ms(run.phase_usec, TICKS))
	var first: Run = runs[0]
	var facts: Dictionary = {
		"units": first.units,
		"ticks": TICKS,
		"runs": RUNS,
		"ref_ms": PerfReport.smallest(_ref_usec) / 1000.0,
		"alive_end": first.alive_end,
		"proj_peak": first.proj_peak,
		"projectile_overflow": first.overflow,
		"hash": World.hash_hex(first.final_hash),
	}
	return PerfReport.finish(
		facts,
		PerfReport.best_of(stats),
		PerfReport.best_phases(phases),
		first.stats_max,
		_gate,
		native
	)


## What the suite prints when the library is not loaded, in place of the native line.
func _native_text() -> String:
	if _native_report.is_empty():
		return "perf: no PERF air impl=native line, the SimKernels library is not loaded"
	return PerfReport.line(_native_report, PerfReport.AIR_HEAD)


## The key of every space-separated field of a PERF line.
func _keys_of(text: String) -> Array[String]:
	var keys: Array[String] = []
	for field: String in text.split(" "):
		keys.append(field.get_slice("=", 0))
	return keys
