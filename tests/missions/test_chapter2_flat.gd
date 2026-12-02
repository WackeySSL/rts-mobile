extends GdUnitTestSuite
## Chapter 2's flat missions (plan row P730, ADR 0056 section 19) through the clear and loss
## harness.
## Silent Parks (`c2m1`): its bot drives the Swifts round the Ironward crews to the three parks,
## then builds the Relay Post; a reckless bot that sends the Swifts into the survey camp loses
## them all. Open the Yard (`c2m2`): its bot breaks the guards and the Bunkhouse and walks the
## Line Crew to the pick-up well inside the 7 minutes; a bot that sets out too late, and no
## orders at all, lose to the column. Each on the mission's seed and two more; a seed plays the
## same twice (the replay); the mission's setup applies (the restart path); neither is a mixed
## match (one field kind).

const Harness: GDScript = preload("res://tests/missions/support/mission_harness.gd")
const BOTS: String = "res://tests/missions/bots/%s.tres"
const IDS: Array[StringName] = [&"c2m1", &"c2m2"]
const SEEDS: Array[int] = [7, 41]
const COLUMN_TICKS: int = 7 * 60 * Sim.TICK_RATE
const CLEAR_MAX_TICKS: int = 4 * 60 * Sim.TICK_RATE  ## Each bot clears well inside this.
const CAP: int = COLUMN_TICKS + 60


func test_each_bot_clears_its_mission_on_three_seeds() -> void:
	for id: StringName in IDS:
		var mission: MissionDef = _mission(id)
		for match_seed: int in [mission.match_seed] + SEEDS:
			var won: Dictionary = _play(mission, load(BOTS % id) as AiDef, match_seed)
			var label: String = "%s %s" % [id, won]
			assert_str(won["end"]).override_failure_message(label).is_equal("win")
			assert_int(won["ticks"]).override_failure_message(label).is_less(CLEAR_MAX_TICKS)


func test_silent_parks_is_lost_when_the_swifts_charge_the_camp() -> void:
	var mission: MissionDef = _mission(&"c2m1")
	var lost: Dictionary = _play(mission, load(BOTS % "c2m1_reckless") as AiDef, mission.match_seed)
	assert_str(lost["end"]).override_failure_message(str(lost)).is_equal("loss")
	assert_int(lost["winner"]).is_equal(2)


func test_open_the_yard_is_lost_to_the_column_late_or_idle() -> void:
	var mission: MissionDef = _mission(&"c2m2")
	for bot: AiDef in [load(BOTS % "c2m2_reckless") as AiDef, null]:
		var lost: Dictionary = _play(mission, bot, mission.match_seed)
		assert_str(lost["end"]).override_failure_message(str(lost)).is_equal("loss")
		assert_int(lost["ticks"]).is_between(COLUMN_TICKS, CAP)


func test_a_seed_plays_the_same_twice_and_the_setup_applies() -> void:
	for id: StringName in IDS:
		var mission: MissionDef = _mission(id)
		var bot: AiDef = load(BOTS % id) as AiDef
		assert_dict(_play(mission, bot, 7)).is_equal(_play(mission, bot, 7))
		var runner: MatchRunner = auto_free(MatchRunner.new())
		assert_int(MenuFlow.mission_setup(mission).apply(runner)).is_equal(OK)


func test_neither_is_a_mixed_match_and_chapter_2_opens_with_both() -> void:
	for id: StringName in IDS:
		var world: World = World.from_scenario(
			load(_mission(id).scenario_path) as ScenarioDef,
			DetRandom.create(1, DetRandom.STREAM_SIM)
		)
		assert_int(world.ore_mixed).override_failure_message(String(id)).is_equal(0)
	var catalog: MissionCatalog = load("res://data/missions/catalog.tres") as MissionCatalog
	var chapter: MissionChapterDef = catalog.chapters[1]
	assert_str(String(chapter.side)).is_equal("renew")
	assert_int(chapter.missions.size()).is_greater_equal(IDS.size())
	for i: int in IDS.size():
		assert_str(String(chapter.missions[i].id)).is_equal(String(IDS[i]))
		assert_int(chapter.missions[i].place).is_equal(i + 1)


## The mission-only types: a silent park makes no power and sees no further than its footprint, so
## its valley stays dark until a Swift drives in; the Bunkhouse holds the three Line Crew and wears
## Ironward's barracks; the Line Crew are no one's to build.
func test_the_mission_only_types() -> void:
	var park: BuildingDef = (
		load("res://data/missions/units/mission_silent_park.tres") as BuildingDef
	)
	assert_int(park.power).is_equal(0)
	assert_int(park.sight_range).is_less_equal(park.footprint.x * 1000)
	assert_str(String(park.art_type_id)).is_equal("renew_power")
	var post: BuildingDef = (
		load("res://data/missions/units/mission_fossil_post.tres") as BuildingDef
	)
	assert_int(post.carry_slots).is_equal(3)
	assert_str(String(post.art_type_id)).is_equal("barracks")
	var crew: UnitDef = load("res://data/missions/units/facet_engineers.tres") as UnitDef
	for def: UnitDef in [park, post, crew]:
		assert_int(def.tab).is_equal(-1)
		assert_int(def.cost).is_equal(0)


func _mission(id: StringName) -> MissionDef:
	return load("res://data/missions/%s.tres" % id) as MissionDef


func _play(mission: MissionDef, bot: AiDef, match_seed: int) -> Dictionary:
	var scenario: ScenarioDef = load(mission.scenario_path) as ScenarioDef
	return Harness.play(mission, scenario, bot, match_seed, CAP)
