extends GdUnitTestSuite
## Chapter 1's flat missions (plan row P714, ADR 0056 section 19) through the clear and loss
## harness.
## Cold Start (`c1m1`): its bot builds the Turbine Hall and the Oil Works and harvests 1,500
## credits well inside the frost's 12 minutes; with no orders the frost runs out. Night Crew
## (`c1m2`): its bot clears the guards, walks the four crew home and sends the force ahead to meet
## the Facet patrol; a reckless bot that lets the crew walk alone loses them. Each on the mission's
## seed and two more; a seed plays the same twice (the replay); the mission's setup applies (the
## restart path); neither is a mixed match (one field kind, Michael 2026-12-01).

const Harness: GDScript = preload("res://tests/missions/support/mission_harness.gd")
const BOTS: String = "res://tests/missions/bots/%s.tres"
const IDS: Array[StringName] = [&"c1m1", &"c1m2"]
const SEEDS: Array[int] = [7, 41]
const FROST_TICKS: int = 12 * 60 * Sim.TICK_RATE
const CLEAR_MAX_TICKS: int = 4 * 60 * Sim.TICK_RATE  ## Each bot clears well inside this.
const CAP: int = FROST_TICKS + 60


func test_each_bot_clears_its_mission_on_three_seeds() -> void:
	for id: StringName in IDS:
		var mission: MissionDef = _mission(id)
		for match_seed: int in [mission.match_seed] + SEEDS:
			var won: Dictionary = _play(mission, load(BOTS % id) as AiDef, match_seed)
			var label: String = "%s %s" % [id, won]
			assert_str(won["end"]).override_failure_message(label).is_equal("win")
			assert_int(won["ticks"]).override_failure_message(label).is_less(CLEAR_MAX_TICKS)


func test_cold_start_is_lost_to_the_frost_with_no_orders() -> void:
	var lost: Dictionary = _play(_mission(&"c1m1"), null, _mission(&"c1m1").match_seed)
	assert_str(lost["end"]).override_failure_message(str(lost)).is_equal("loss")
	assert_int(lost["ticks"]).is_between(FROST_TICKS, CAP)


func test_night_crew_is_lost_when_the_crew_walk_alone() -> void:
	var mission: MissionDef = _mission(&"c1m2")
	var reckless: AiDef = load(BOTS % "c1m2_reckless") as AiDef
	var lost: Dictionary = _play(mission, reckless, mission.match_seed)
	assert_str(lost["end"]).override_failure_message(str(lost)).is_equal("loss")
	assert_int(lost["winner"]).is_equal(2)


func test_a_seed_plays_the_same_twice_and_the_setup_applies() -> void:
	for id: StringName in IDS:
		var mission: MissionDef = _mission(id)
		var bot: AiDef = load(BOTS % id) as AiDef
		assert_dict(_play(mission, bot, 7)).is_equal(_play(mission, bot, 7))
		var runner: MatchRunner = auto_free(MatchRunner.new())
		assert_int(MenuFlow.mission_setup(mission).apply(runner)).is_equal(OK)


func test_neither_is_a_mixed_match() -> void:
	for id: StringName in IDS:
		var world: World = World.from_scenario(
			load(_mission(id).scenario_path) as ScenarioDef,
			DetRandom.create(1, DetRandom.STREAM_SIM)
		)
		assert_int(world.ore_mixed).override_failure_message(String(id)).is_equal(0)


func _mission(id: StringName) -> MissionDef:
	return load("res://data/missions/%s.tres" % id) as MissionDef


func _play(mission: MissionDef, bot: AiDef, match_seed: int) -> Dictionary:
	var scenario: ScenarioDef = load(mission.scenario_path) as ScenarioDef
	return Harness.play(mission, scenario, bot, match_seed, CAP)
