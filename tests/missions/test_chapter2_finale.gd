extends GdUnitTestSuite
## Chapter 2's missions 5 and 6 (plan row P732, ADR 0056 section 19) through the clear and loss
## harness.
## Quiet Charge (`c2m5`, relief, no base): its bot walks the Linemen up the woods to the hamlet's
## pump head, plants unseen, climbs to the outpost's pump head (the alarm goes there), plants, and
## gets out the way it came; Linemen that walk down the road into the hamlet's guards are lost to
## the alarm's Bullheads. Still Air (`c2m6`, relief): its bot sends waves of Torques and Breakers
## up the plateau and destroys the Deep Bore inside the 12 minutes; an army that stays home
## loses. Each on the mission's seed and two more; a seed plays the same twice (the replay); the
## mission's setup applies (the restart path); Quiet Charge is not mixed, Still Air is (a full
## Ironward base harvests oil); chapter 2 lists all six.

const Harness: GDScript = preload("res://tests/missions/support/mission_harness.gd")
const BOTS: String = "res://tests/missions/bots/%s.tres"
const IDS: Array[StringName] = [&"c2m5", &"c2m6"]
const SEEDS: Array[int] = [7, 41]
const CLOCK_TICKS: int = 12 * 60 * Sim.TICK_RATE
const CAP: int = CLOCK_TICKS + 60


func test_each_bot_clears_its_mission_on_three_seeds() -> void:
	for id: StringName in IDS:
		var mission: MissionDef = _mission(id)
		for match_seed: int in [mission.match_seed] + SEEDS:
			var won: Dictionary = _play(mission, load(BOTS % id) as AiDef, match_seed)
			var label: String = "%s %s" % [id, won]
			assert_str(won["end"]).override_failure_message(label).is_equal("win")
			assert_int(won["ticks"]).override_failure_message(label).is_less(CLOCK_TICKS)


func test_quiet_charge_is_lost_when_the_linemen_walk_into_the_alarm() -> void:
	var mission: MissionDef = _mission(&"c2m5")
	var lost: Dictionary = _play(mission, load(BOTS % "c2m5_reckless") as AiDef, mission.match_seed)
	assert_str(lost["end"]).override_failure_message(str(lost)).is_equal("loss")
	assert_int(lost["winner"]).is_equal(2)


func test_still_air_is_lost_when_the_army_stays_home() -> void:
	var mission: MissionDef = _mission(&"c2m6")
	var lost: Dictionary = _play(mission, load(BOTS % "c2m6_reckless") as AiDef, mission.match_seed)
	assert_str(lost["end"]).override_failure_message(str(lost)).is_equal("loss")
	assert_int(lost["ticks"]).is_less_equal(CLOCK_TICKS + 1)


## Quiet Charge: being seen calls the Bullheads and loses the bonus, never the mission by itself.
func test_quiet_charges_alarm_is_a_spawn_and_unseen_is_a_bonus() -> void:
	var rules: MissionRulesDef = (load(_mission(&"c2m5").scenario_path) as ScenarioDef).mission
	var spawned: int = 0
	for trigger: MissionTriggerDef in rules.triggers:
		if trigger.condition == MissionTriggerDef.Condition.GROUP_SEEN:
			for action: MissionActionDef in trigger.actions:
				if action.kind == MissionActionDef.Kind.SPAWN:
					spawned += 1
	assert_int(spawned).is_equal(1)
	for objective: MissionObjectiveDef in rules.objectives:
		if objective.kind == MissionObjectiveDef.Kind.UNSEEN:
			assert_int(objective.role).is_equal(MissionObjectiveDef.Role.BONUS)


## Still Air's Ironward never fires the Deep Bore: the mission's clock is the only clock.
func test_still_airs_enemy_never_fires_the_deep_bore() -> void:
	var mission: MissionDef = _mission(&"c2m6")
	assert_int(mission.opponent_levels.size()).is_equal(1)
	assert_int(mission.opponent_levels[0].uses_strike).is_equal(0)


func test_a_seed_plays_the_same_twice_and_the_setup_applies() -> void:
	for id: StringName in IDS:
		var mission: MissionDef = _mission(id)
		var bot: AiDef = load(BOTS % id) as AiDef
		assert_dict(_play(mission, bot, 7)).is_equal(_play(mission, bot, 7))
		var runner: MatchRunner = auto_free(MatchRunner.new())
		assert_int(MenuFlow.mission_setup(mission).apply(runner)).is_equal(OK)


func test_fields_and_the_whole_chapter() -> void:
	var quiet: World = World.from_scenario(
		load(_mission(&"c2m5").scenario_path) as ScenarioDef,
		DetRandom.create(1, DetRandom.STREAM_SIM)
	)
	assert_int(quiet.ore_mixed).is_equal(0)
	var catalog: MissionCatalog = load("res://data/missions/catalog.tres") as MissionCatalog
	var chapter: MissionChapterDef = catalog.chapters[1]
	assert_int(chapter.missions.size()).is_equal(chapter.planned)
	for i: int in IDS.size():
		assert_str(String(chapter.missions[i + 4].id)).is_equal(String(IDS[i]))
		assert_int(chapter.missions[i + 4].place).is_equal(i + 5)
	var pump: BuildingDef = load("res://data/missions/units/mission_pump_head.tres") as BuildingDef
	assert_int(pump.tab).is_equal(-1)
	assert_int(pump.power).is_equal(0)
	assert_int(pump.sight_range).is_less_equal(pump.footprint.x * 1000)


func _mission(id: StringName) -> MissionDef:
	return load("res://data/missions/%s.tres" % id) as MissionDef


func _play(mission: MissionDef, bot: AiDef, match_seed: int) -> Dictionary:
	var scenario: ScenarioDef = load(mission.scenario_path) as ScenarioDef
	return Harness.play(mission, scenario, bot, match_seed, CAP)
