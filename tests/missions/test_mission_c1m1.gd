extends GdUnitTestSuite
## Cold Start (`c1m1`, plan row P714, ADR 0056 section 19) through the clear and loss harness: its
## bot builds the Turbine Hall and the Oil Works and harvests 1,500 credits well inside the frost's
## 12 minutes on the mission's seed and two more; with no orders the mission is lost (the scouts
## break the camp, or the frost runs out). Fields stay one kind: no harvester on the Facet side,
## so `ore_mixed` is 0.

const Harness: GDScript = preload("res://tests/missions/support/mission_harness.gd")
const MISSION: String = "res://data/missions/c1m1.tres"
const BOT: String = "res://tests/missions/bots/c1m1.tres"
const FROST_TICKS: int = 12 * 60 * Sim.TICK_RATE
const CAP: int = FROST_TICKS + 30
const CLEAR_MAX_TICKS: int = 4 * 60 * Sim.TICK_RATE  ## Well inside the frost.


func test_the_bot_clears_it_and_no_orders_lose_it() -> void:
	var mission: MissionDef = load(MISSION) as MissionDef
	var scenario: ScenarioDef = load(mission.scenario_path) as ScenarioDef
	for match_seed: int in [mission.match_seed, 7, 41]:
		var won: Dictionary = Harness.play(mission, scenario, load(BOT) as AiDef, match_seed, CAP)
		assert_str(won["end"]).override_failure_message(str(won)).is_equal("win")
		assert_int(won["ticks"]).is_less(CLEAR_MAX_TICKS)
	var lost: Dictionary = Harness.play(mission, scenario, null, mission.match_seed, CAP)
	assert_str(lost["end"]).override_failure_message(str(lost)).is_equal("loss")
	assert_int(lost["ticks"]).is_less_equal(FROST_TICKS)


func test_the_fields_are_one_kind() -> void:
	var mission: MissionDef = load(MISSION) as MissionDef
	var world: World = World.from_scenario(
		load(mission.scenario_path) as ScenarioDef, DetRandom.create(1, DetRandom.STREAM_SIM)
	)
	assert_int(world.ore_mixed).is_equal(0)
