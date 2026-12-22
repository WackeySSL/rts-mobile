extends GdUnitTestSuite
## The support arena's counted bounds (P296's performance part, ADR 0037 section 14's "counted
## bounds on perf_bases with repairers, medics and 24 mines"). The seed-42 run of
## `data/scenarios/perf_support.tres` (150 mobile units, the base arena's buildings with a Weld Shed
## and a Drone Dock, on frozen defs) is played for 900 ticks through MatchLoop, once with the
## GDScript phases and once with the C++ kernels attached (mines, repair and Mend are GDScript in
## both). Nothing here reads a clock: every number is counted from the World.
##
## What is judged: the two runs agree on every checkpoint and every count and drop no Command; the
## cost counters stay inside this arena's own bounds (measured on it, plus P49a's margin); and the
## duties really run, to the run's end: 24 mines alive at once with some known to each side, hit
## points given by each of the four repairer types, and by Mend. The golden hashes are
## test_golden_hashes.gd's (`support_golden_*` of the gate file).

const PerfBounds: GDScript = preload("res://tests/perf/support/perf_bounds.gd")
const PerfReport: GDScript = preload("res://tests/perf/support/perf_report.gd")
const ARENA_PATH: String = "res://data/scenarios/perf_support.tres"
const TICKS: int = 900
const SEED: int = 42
## Beside the 150 mobile rows: the base arena's 28 buildings and the two repair buildings.
const BUILDINGS: int = 30
## Every mine of both sides: `mine_cap` (12) each.
const MINES: int = 24
## The per-tick maxima of the seed-42 run, equal under both implementations. The flow cells and the
## separation pairs have a rule instead (`PerfBounds.cost_bounds`).
const MEASURED: Dictionary[int, int] = {
	World.Stat.LINE_CHECKS: 30,
	World.Stat.TARGET_CANDIDATES: 1699,
	World.Stat.FOG_CELLS: 7445,
	World.Stat.ORE_SCANNED: 144,
	World.Stat.EXIT_SCANNED: 4,
	World.Stat.MEMORY_CHECKS: 30,
	World.Stat.REPAIR_CHECKS: 360,
	World.Stat.MINE_CHECKS: 170,
}
## The hit points each repairer type gave over the run; the floors are these less the margin.
const HEALED: Dictionary[StringName, int] = {
	&"fossil_patchers": 432,
	&"renew_menders": 715,
	&"fossil_weld_shed": 810,
	&"renew_drone_dock": 117,
}
## The hit points Mend gave to player 2's refinery and barracks over the run.
const MENDED: int = 720
## Every duty must still give hit points at this tick or later. That holds by the arena's STRUCTURE
## (its scenario file says how), so a failure is a PREMISE failure: re-premise the arena, do not
## lower the floor.
const LAST_FLOOR: int = 780


## What one run left, counted from the World.
class Facts:
	extends RefCounted
	var units: int = 0
	var mask: int = 0
	var checkpoints: PackedInt64Array = PackedInt64Array()
	var dropped: int = 0
	var stats_max: PackedInt32Array = PackedInt32Array()
	var flow_budget: int = 0
	var sep_scan: int = 0
	var mines_max: int = 0
	var mines_end: int = 0
	var known_max: Array[int] = [0, 0, 0]
	var healed: Dictionary[StringName, int] = {}
	var last_heal: Dictionary[StringName, int] = {}
	var mended: int = 0
	var last_mend: int = 0


var _runs: Array[Facts] = []


func before() -> void:
	_runs.append(_play(null))
	var kernels: Object = NativeKernels.create()
	if kernels != null:
		_runs.append(_play(kernels))
	var first: Facts = _runs[0]
	print(
		(
			"WATCH support mines=%d known=%s healed=%s last=%s mended=%d last_mend=%d stats_max=%s"
			% [
				first.mines_max,
				first.known_max.slice(1),
				first.healed,
				first.last_heal,
				first.mended,
				first.last_mend,
				first.stats_max
			]
		)
	)


func test_both_implementations_agree_and_drop_no_command() -> void:
	assert_int(_runs.size()).is_equal(2 if ClassDB.class_exists(&"SimKernels") else 1)
	var twin: Facts = _runs[0]
	assert_int(twin.mask).is_equal(0)
	assert_int(twin.checkpoints.size()).is_equal(TICKS / Replay.CHECKPOINT_PERIOD)
	for run: Facts in _runs:
		assert_int(run.dropped).is_equal(0)
		assert_array(run.checkpoints).is_equal(twin.checkpoints)
		assert_array(run.stats_max).is_equal(twin.stats_max)
		assert_dict(run.healed).is_equal(twin.healed)
		assert_dict(run.last_heal).is_equal(twin.last_heal)
		assert_array([run.mines_max, run.mended]).is_equal([twin.mines_max, twin.mended])
	if _runs.size() == 2:
		assert_int(_runs[1].mask).is_equal(NativeKernels.create().phases())


## 180 rows at tick 0, and each bounded counter moved and stayed within its bound; REPAIR_CHECKS and
## MINE_CHECKS are the two this arena is for.
func test_the_support_arena_stays_inside_its_counted_bounds() -> void:
	for run: Facts in _runs:
		assert_int(run.units).is_equal(PerfBounds.ARENA_UNITS + BUILDINGS)
		var bounds: Dictionary[int, int] = {
			World.Stat.FLOW_CELLS: run.flow_budget,
			World.Stat.SEP_PAIRS: run.sep_scan * run.units,
		}
		for stat: int in MEASURED:
			bounds[stat] = PerfBounds.with_margin(MEASURED[stat])
		assert_array(PerfBounds.cost_violations(run.stats_max, bounds)).is_empty()
		for stat: int in bounds:
			(
				assert_int(run.stats_max[stat])
				. override_failure_message("%s reads 0" % PerfReport.stat_names()[stat])
				. is_greater(0)
			)


## All 24 mines lie at once and still do at the run's end, and each player has found one of the
## other's.
func test_24_mines_lie_and_each_side_knows_an_enemy_one() -> void:
	for run: Facts in _runs:
		assert_int(run.mines_max).is_equal(MINES)
		assert_int(run.mines_end).is_equal(MINES)
		for player: int in [1, 2]:
			assert_int(run.known_max[player]).is_greater(0)


func test_every_repairer_and_mend_give_hit_points_to_the_runs_end() -> void:
	for run: Facts in _runs:
		for type: StringName in HEALED:
			var floor_hp: int = HEALED[type] - PerfBounds.margin(HEALED[type])
			assert_int(floor_hp).is_greater(0)
			(
				assert_int(run.healed.get(type, 0))
				. override_failure_message("%s healed %s" % [type, run.healed])
				. is_greater_equal(floor_hp)
			)
			_assert_lasts(type, run.last_heal.get(type, 0))
		assert_int(run.mended).is_greater_equal(MENDED - PerfBounds.margin(MENDED))
		_assert_lasts(&"Mend", run.last_mend)


## The spawns: 150 mobile units, with both medics and both minelayers, and 30 buildings with both
## repair buildings.
func test_the_scenario_holds_150_mobile_units_and_every_support_type() -> void:
	var scenario: ScenarioDef = load(ARENA_PATH) as ScenarioDef
	var counts: Dictionary[StringName, int] = {}
	var mobile: int = 0
	var buildings: int = 0
	for spawn: SpawnDef in scenario.spawns:
		counts[spawn.unit.type_id] = counts.get(spawn.unit.type_id, 0) + spawn.count
		if spawn.unit is BuildingDef:
			buildings += spawn.count
		else:
			mobile += spawn.count
	assert_int(mobile).is_equal(PerfBounds.ARENA_UNITS)
	assert_int(buildings).is_equal(BUILDINGS)
	for type: StringName in [&"fossil_patchers", &"renew_menders"]:
		assert_int(counts.get(type, 0)).is_equal(4)
	for type: StringName in [&"fossil_shot_truck", &"renew_seeder"]:
		assert_int(counts.get(type, 0)).is_equal(7)
	for type: StringName in [&"fossil_weld_shed", &"renew_drone_dock"]:
		assert_int(counts.get(type, 0)).is_equal(1)
	assert_int(scenario.rules.mine_cap * 2).is_equal(MINES)


func _assert_lasts(duty: StringName, last: int) -> void:
	var message: String = (
		(
			"%s last gave hit points at tick %d, before %d: the arena's premise no longer holds; "
			+ "re-premise it, don't lower the floor"
		)
		% [duty, last, LAST_FLOOR]
	)
	assert_int(last).override_failure_message(message).is_greater_equal(LAST_FLOOR)


func _play(kernels: Object) -> Facts:
	var scenario: ScenarioDef = load(ARENA_PATH) as ScenarioDef
	var world: World = World.from_scenario(scenario, DetRandom.create(SEED, DetRandom.STREAM_SIM))
	var loop: MatchLoop = MatchLoop.create(scenario, ARENA_PATH, SEED, world)
	if kernels != null:
		world.kernels = kernels
		world.native_phases = kernels.phases()
	var facts: Facts = Facts.new()
	facts.units = world.unit_count()
	facts.mask = world.native_phases
	facts.flow_budget = world.flow_cells_per_tick
	facts.sep_scan = world.separation_scan
	facts.stats_max.resize(World.Stat.size())
	var none: Array[Command] = []
	var before: Dictionary[int, int] = _building_hp(world)
	for _tick: int in TICKS:
		loop.step(world, none)
		PerfReport.raise_maxima(facts.stats_max, world.stats)
		facts.mines_max = maxi(facts.mines_max, world.mine_count)
		_count_heals(world, facts)
		var now: Dictionary[int, int] = _building_hp(world)
		for id: int in now:
			if now[id] > before.get(id, now[id]):
				facts.mended += now[id] - before[id]
				facts.last_mend = world.tick
		before = now
		if world.tick % Replay.CHECKPOINT_PERIOD == 0:
			for player: int in [1, 2]:
				var known: int = PlayerView.of(world, player).known_mines.size()
				facts.known_max[player] = maxi(facts.known_max[player], known)
	facts.mines_end = world.mine_count
	facts.dropped = world.dropped_commands
	facts.checkpoints = loop.replay.checkpoint_hashes
	return facts


## The hit points of the buildings by id (none is built in this arena, so only Mend adds any).
func _building_hp(world: World) -> Dictionary[int, int]:
	var out: Dictionary[int, int] = {}
	for row: int in world.unit_count():
		if world.type_foot_w[world.type_index[row]] > 0:
			out[world.unit_id[row]] = world.hp[row]
	return out


## Adds the REPAIRED records of the tick that just ran, by the repairer's type.
func _count_heals(world: World, facts: Facts) -> void:
	for at: int in range(0, world.events.size(), World.EVENT_STRIDE):
		if world.events[at] != World.Event.REPAIRED:
			continue
		var row: int = world.index_of(world.events[at + 1])
		if row < 0:
			continue
		var type: StringName = world.type_ids[world.type_index[row]]
		facts.healed[type] = facts.healed.get(type, 0) + world.events[at + 6]
		facts.last_heal[type] = world.tick
