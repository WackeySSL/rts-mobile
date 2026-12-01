extends GdUnitTestSuite
## Night Crew (`c1m2`, plan row P714, ADR 0056 section 19) through the clear and loss harness: its
## bot takes the force up the track to the Facet post, clears the guards, and walks the four crew
## home to the flare at the camp on the mission's seed and two more. Fields stay one kind.

const Harness: GDScript = preload("res://tests/missions/support/mission_harness.gd")
const MISSION: String = "res://data/missions/c1m2.tres"
const BOT: String = "res://tests/missions/bots/c1m2.tres"
const CAP: int = 15 * 60 * Sim.TICK_RATE


func test_the_bot_clears_it() -> void:
	var mission: MissionDef = load(MISSION) as MissionDef
	var scenario: ScenarioDef = load(mission.scenario_path) as ScenarioDef
	for match_seed: int in [mission.match_seed, 7, 41]:
		var won: Dictionary = Harness.play(mission, scenario, load(BOT) as AiDef, match_seed, CAP)
		prints("c1m2 clear", won)
		assert_str(won["end"]).override_failure_message(str(won)).is_equal("win")


func test_the_fields_are_one_kind() -> void:
	var mission: MissionDef = load(MISSION) as MissionDef
	var world: World = World.from_scenario(
		load(mission.scenario_path) as ScenarioDef, DetRandom.create(1, DetRandom.STREAM_SIM)
	)
	assert_int(world.ore_mixed).is_equal(0)
