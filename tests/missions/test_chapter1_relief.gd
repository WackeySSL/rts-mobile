extends GdUnitTestSuite
## Chapter 1's first relief missions (plan row P715, ADR 0056 section 19) through the clear and
## loss harness. Ridge Watch (`c1m3`): its bot takes the ridge, trains Rig Hands and Wildcatters at
## the camp and holds the ridge for five minutes through three waves; a reckless bot that takes
## the ridge and leaves it loses it to Facet. Ford Run (`c1m4`): its bot clears the bridge, the
## ford's woods and the ford ahead of the three self-driving tankers; a reckless bot that wanders
## off loses the tankers to the bridge's guards. Each on the mission's seed and two more; a seed
## plays the same twice (the replay); the mission's setup applies (the restart path); neither is a
## mixed match (one field kind, Michael 2026-12-01).

const Harness: GDScript = preload("res://tests/missions/support/mission_harness.gd")
const BOTS: String = "res://tests/missions/bots/%s.tres"
const IDS: Array[StringName] = [&"c1m3", &"c1m4"]
const SEEDS: Array[int] = [7, 41]
const CLEAR_MAX_TICKS: int = 8 * 60 * Sim.TICK_RATE  ## Each bot clears well inside this.
const CAP: int = 10 * 60 * Sim.TICK_RATE


func test_each_bot_clears_its_mission_on_three_seeds() -> void:
	for id: StringName in IDS:
		var mission: MissionDef = _mission(id)
		for match_seed: int in [mission.match_seed] + SEEDS:
			var won: Dictionary = _play(mission, load(BOTS % id) as AiDef, match_seed)
			var label: String = "%s %s" % [id, won]
			assert_str(won["end"]).override_failure_message(label).is_equal("win")
			assert_int(won["ticks"]).override_failure_message(label).is_less(CLEAR_MAX_TICKS)


func test_each_reckless_bot_loses_by_the_missions_own_rule() -> void:
	for id: StringName in IDS:
		var mission: MissionDef = _mission(id)
		var lost: Dictionary = _play(
			mission, load(BOTS % (String(id) + "_reckless")) as AiDef, mission.match_seed
		)
		var label: String = "%s %s" % [id, lost]
		assert_str(lost["end"]).override_failure_message(label).is_equal("loss")
		assert_int(lost["winner"]).override_failure_message(label).is_equal(2)


func test_a_seed_plays_the_same_twice_and_the_setup_applies() -> void:
	for id: StringName in IDS:
		var mission: MissionDef = _mission(id)
		var bot: AiDef = load(BOTS % id) as AiDef
		assert_dict(_play(mission, bot, 7)).is_equal(_play(mission, bot, 7))
		var runner: MatchRunner = auto_free(MatchRunner.new())
		assert_int(MenuFlow.mission_setup(mission).apply(runner)).is_equal(OK)


## Ridge Watch keeps the Skyhauler and the Hoist Crew from the player for the whole mission (P266,
## Michael 2026-12-15): the ridge is taken up its ramps, never dropped onto from the air. No trigger
## opens them; the jets stay as they were.
func test_ridge_watch_forbids_the_transport_and_the_drone_squad() -> void:
	var rules: MissionRulesDef = (load(_mission(&"c1m3").scenario_path) as ScenarioDef).mission
	assert_array(Array(rules.forbidden_players)).is_equal([1, 1])
	assert_array(rules.forbidden_types).is_equal([&"fossil_transport", &"fossil_drone"])
	for trigger: MissionTriggerDef in rules.triggers:
		for action: MissionActionDef in trigger.actions:
			assert_int(action.kind).is_not_equal(MissionActionDef.Kind.ALLOW)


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
