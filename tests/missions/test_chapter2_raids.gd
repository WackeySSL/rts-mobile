extends GdUnitTestSuite
## Chapter 2's missions 3 and 4 (plan row P731, ADR 0056 section 19) through the clear and loss
## harness.
## Glass Farm (`c2m3`, flat): its bot trains Breakers, meets each Ironward raid at the first park
## on its road and builds a Motor Hall once it opens at 4:00; it holds the valley for 8 minutes with
## every Wind Park standing. An army that walks off loses the parks. Salvage (`c2m4`, relief): its
## bot takes the force over the ford, claims the Bore Rig before the salvage team holds it and
## drives it home to the Motor Hall; a force that stays home loses the rig to the team. Each on the
## mission's seed and two more; a seed plays the same twice (the replay); the mission's setup
## applies (the restart path); neither is a mixed match; chapter 2 lists them at places 3 and 4.

const Harness: GDScript = preload("res://tests/missions/support/mission_harness.gd")
const BOTS: String = "res://tests/missions/bots/%s.tres"
const IDS: Array[StringName] = [&"c2m3", &"c2m4"]
const SEEDS: Array[int] = [7, 41]
const HOLD_TICKS: int = 8 * 60 * Sim.TICK_RATE
const CAP: int = HOLD_TICKS + 60
const FOUR_MINUTES: int = 4 * 60 * Sim.TICK_RATE


func test_each_bot_clears_its_mission_on_three_seeds() -> void:
	for id: StringName in IDS:
		var mission: MissionDef = _mission(id)
		for match_seed: int in [mission.match_seed] + SEEDS:
			var won: Dictionary = _play(mission, load(BOTS % id) as AiDef, match_seed)
			var label: String = "%s %s" % [id, won]
			assert_str(won["end"]).override_failure_message(label).is_equal("win")
			assert_int(won["ticks"]).override_failure_message(label).is_less_equal(HOLD_TICKS + 1)


func test_glass_farm_is_lost_when_the_army_walks_off() -> void:
	var mission: MissionDef = _mission(&"c2m3")
	var lost: Dictionary = _play(mission, load(BOTS % "c2m3_reckless") as AiDef, mission.match_seed)
	assert_str(lost["end"]).override_failure_message(str(lost)).is_equal("loss")
	assert_int(lost["ticks"]).is_less(HOLD_TICKS)


func test_salvage_is_lost_when_the_team_holds_the_rig() -> void:
	var mission: MissionDef = _mission(&"c2m4")
	for bot: AiDef in [load(BOTS % "c2m4_reckless") as AiDef, null]:
		var lost: Dictionary = _play(mission, bot, mission.match_seed)
		assert_str(lost["end"]).override_failure_message(str(lost)).is_equal("loss")
		assert_int(lost["winner"]).is_equal(2)


## Glass Farm closes the Motor Hall and the Kite Crew to the player at the start and opens both at
## 4:00 (the Kite Crew since P266, Michael 2026-12-15: the early raids are tanks, which cannot hit a
## drone squad, so it would make the hold free).
func test_glass_farm_opens_the_motor_hall_and_the_kite_crew_at_four_minutes() -> void:
	var scenario: ScenarioDef = load(_mission(&"c2m3").scenario_path) as ScenarioDef
	var rules: MissionRulesDef = scenario.mission
	assert_array(Array(rules.forbidden_players)).is_equal([1, 1])
	assert_array(rules.forbidden_types).is_equal([&"renew_factory", &"renew_drone"])
	var opened: Dictionary[StringName, int] = {}
	for trigger: MissionTriggerDef in rules.triggers:
		for action: MissionActionDef in trigger.actions:
			if action.kind == MissionActionDef.Kind.ALLOW:
				assert_int(action.value).is_equal(1)
				assert_int(action.player).is_equal(1)
				opened[action.unit_type] = trigger.tick
	assert_dict(opened).is_equal({&"renew_factory": FOUR_MINUTES, &"renew_drone": FOUR_MINUTES})
	# The transport stays open: it carries squads only, and the valley has no barrier to skip.
	assert_bool(rules.forbidden_types.has(&"renew_transport")).is_false()


## Salvage's claim ends the race: it completes the AREA_LOST fail (the rig has left its clearing)
## and opens the drive home and the rig's keep.
func test_the_claim_completes_the_race_and_opens_the_drive_home() -> void:
	var rules: MissionRulesDef = (load(_mission(&"c2m4").scenario_path) as ScenarioDef).mission
	var ops: Dictionary = {}
	for trigger: MissionTriggerDef in rules.triggers:
		if (
			trigger.condition == MissionTriggerDef.Condition.OBJECTIVE
			and trigger.objective == &"claim"
		):
			for action: MissionActionDef in trigger.actions:
				if action.kind == MissionActionDef.Kind.OBJECTIVE:
					ops[action.objective] = action.objective_op
	(
		assert_dict(ops)
		. is_equal(
			{
				&"lost": MissionActionDef.ObjectiveOp.COMPLETE,
				&"home": MissionActionDef.ObjectiveOp.ACTIVATE,
				&"keep": MissionActionDef.ObjectiveOp.ACTIVATE,
			}
		)
	)


func test_a_seed_plays_the_same_twice_and_the_setup_applies() -> void:
	for id: StringName in IDS:
		var mission: MissionDef = _mission(id)
		var bot: AiDef = load(BOTS % id) as AiDef
		assert_dict(_play(mission, bot, 7)).is_equal(_play(mission, bot, 7))
		var runner: MatchRunner = auto_free(MatchRunner.new())
		assert_int(MenuFlow.mission_setup(mission).apply(runner)).is_equal(OK)


func test_neither_is_mixed_and_chapter_2_lists_them_at_places_3_and_4() -> void:
	for id: StringName in IDS:
		var world: World = World.from_scenario(
			load(_mission(id).scenario_path) as ScenarioDef,
			DetRandom.create(1, DetRandom.STREAM_SIM)
		)
		assert_int(world.ore_mixed).override_failure_message(String(id)).is_equal(0)
	var catalog: MissionCatalog = load("res://data/missions/catalog.tres") as MissionCatalog
	var chapter: MissionChapterDef = catalog.chapters[1]
	for i: int in IDS.size():
		assert_str(String(chapter.missions[i + 2].id)).is_equal(String(IDS[i]))
		assert_int(chapter.missions[i + 2].place).is_equal(i + 3)
	var rig: UnitDef = load("res://data/missions/units/mission_bore_rig.tres") as UnitDef
	assert_object(rig.weapon).is_null()
	assert_object(rig.deploys_to).is_null()
	assert_int(rig.tab).is_equal(-1)


func _mission(id: StringName) -> MissionDef:
	return load("res://data/missions/%s.tres" % id) as MissionDef


func _play(mission: MissionDef, bot: AiDef, match_seed: int) -> Dictionary:
	var scenario: ScenarioDef = load(mission.scenario_path) as ScenarioDef
	return Harness.play(mission, scenario, bot, match_seed, CAP)
