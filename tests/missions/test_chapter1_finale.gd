extends GdUnitTestSuite
## Chapter 1's last missions (plan row P716, ADR 0056 section 19) through the clear and loss
## harness. Black Box (`c1m5`): its bot takes the party into the hamlet, lifts the recorder and
## brings it to the Signal Mast past Facet's hunters; a reckless bot that wanders off with it loses
## the Mast to the hunters. The Treadline (`c1m6`): its bot trains Flarejacks and Rig Hands at the
## camp and sends them at Facet's base until nothing of it stands; with no orders Facet breaks the
## camp. Each clear on the mission's seed and two more; a seed plays the same twice (the replay);
## the setup applies (the restart path). Black Box is all oil; The Treadline's fields are checked
## in tests/sim/test_ore_kinds.gd. Chapter 1 now lists its six planned missions.

const Harness: GDScript = preload("res://tests/missions/support/mission_harness.gd")
const BOTS: String = "res://tests/missions/bots/%s.tres"
const IDS: Array[StringName] = [&"c1m5", &"c1m6"]
const SEEDS: Array[int] = [7, 41]
const CLEAR_MAX_TICKS: Dictionary[StringName, int] = {&"c1m5": 6 * 900, &"c1m6": 15 * 900}
const CAP: int = 20 * 60 * Sim.TICK_RATE


func test_each_bot_clears_its_mission_on_three_seeds() -> void:
	for id: StringName in IDS:
		var mission: MissionDef = _mission(id)
		for match_seed: int in [mission.match_seed] + SEEDS:
			var won: Dictionary = _play(mission, load(BOTS % id) as AiDef, match_seed)
			var label: String = "%s %s" % [id, won]
			assert_str(won["end"]).override_failure_message(label).is_equal("win")
			assert_int(won["ticks"]).override_failure_message(label).is_less(CLEAR_MAX_TICKS[id])


func test_black_box_is_lost_when_the_mast_is_left_alone() -> void:
	var mission: MissionDef = _mission(&"c1m5")
	var lost: Dictionary = _play(mission, load(BOTS % "c1m5_reckless") as AiDef, mission.match_seed)
	assert_str(lost["end"]).override_failure_message(str(lost)).is_equal("loss")
	assert_int(lost["winner"]).is_equal(2)


func test_the_treadline_is_lost_with_no_orders() -> void:
	var mission: MissionDef = _mission(&"c1m6")
	var lost: Dictionary = _play(mission, null, mission.match_seed)
	assert_str(lost["end"]).override_failure_message(str(lost)).is_equal("loss")
	assert_int(lost["winner"]).is_equal(2)


func test_a_seed_plays_the_same_twice_and_the_setup_applies() -> void:
	for id: StringName in IDS:
		var mission: MissionDef = _mission(id)
		var bot: AiDef = load(BOTS % id) as AiDef
		assert_dict(_play(mission, bot, 7)).is_equal(_play(mission, bot, 7))
		var runner: MatchRunner = auto_free(MatchRunner.new())
		assert_int(MenuFlow.mission_setup(mission).apply(runner)).is_equal(OK)


func test_black_box_is_all_oil_and_the_chapter_is_complete() -> void:
	var world: World = World.from_scenario(
		load(_mission(&"c1m5").scenario_path) as ScenarioDef,
		DetRandom.create(1, DetRandom.STREAM_SIM)
	)
	assert_int(world.ore_mixed).is_equal(0)
	var chapter: MissionChapterDef = MissionCatalog.load_default().chapters[0]
	assert_int(chapter.missions.size()).is_equal(chapter.planned)
	var map: MapDef = (load(_mission(&"c1m5").scenario_path) as ScenarioDef).map
	assert_array(map.decal_looks).is_equal([&"wreck"])


func _mission(id: StringName) -> MissionDef:
	return load("res://data/missions/%s.tres" % id) as MissionDef


func _play(mission: MissionDef, bot: AiDef, match_seed: int) -> Dictionary:
	var scenario: ScenarioDef = load(mission.scenario_path) as ScenarioDef
	return Harness.play(mission, scenario, bot, match_seed, CAP)
