extends GdUnitTestSuite
## The mission data test (plan row P713, ADR 0056 section 12): every mission of the shipped catalog
## passes `MissionChecks` (empty until the content rows, P714 on), the crafted fixture passes them,
## and each rule fails a fixture broken for it.

const Checks: GDScript = preload("res://tests/missions/support/mission_checks.gd")
const Fixture: GDScript = preload("res://tests/missions/support/fixture_mission.gd")


func test_the_shipped_catalog_and_its_missions_pass() -> void:
	assert_array(Checks.catalog_problems(MissionCatalog.load_default())).is_empty()


func test_the_fixture_passes() -> void:
	assert_array(Checks.problems(Fixture.mission(), Fixture.scenario(), Fixture.words())).is_empty()


## One break per rule; each is reported.
func test_each_rule_fails_a_fixture_broken_for_it() -> void:
	var breaks: Dictionary = {
		"rules": func(s: ScenarioDef, _m: MissionDef) -> void: s.mission.check_period_ticks = 0,
		"jitter": func(s: ScenarioDef, _m: MissionDef) -> void: s.spawns[0].jitter = 300,
		"off map":
		func(s: ScenarioDef, _m: MissionDef) -> void: s.spawns[1].origin_tile = Vector2i(15, 15),
		"budget": func(s: ScenarioDef, _m: MissionDef) -> void: s.spawns[1].count = 111,
		"opponents":
		func(_s: ScenarioDef, m: MissionDef) -> void: m.opponents = [AiDef.new(), AiDef.new()],
		"null opponent": func(_s: ScenarioDef, m: MissionDef) -> void: m.opponents = [null],
		"words":
		func(s: ScenarioDef, _m: MissionDef) -> void: s.mission.objectives[0].text_key = &"x",
		"message": func(s: ScenarioDef, _m: MissionDef) -> void: s.mission.messages = [&"y"],
		"area": func(s: ScenarioDef, _m: MissionDef) -> void: _wall(s),
	}
	for name: String in breaks:
		var scenario: ScenarioDef = Fixture.scenario()
		var mission: MissionDef = Fixture.mission()
		(breaks[name] as Callable).call(scenario, mission)
		(
			assert_bool(Checks.problems(mission, scenario, Fixture.words()).is_empty())
			. override_failure_message(name)
			. is_false()
		)
	var words: Dictionary[StringName, String] = Fixture.words()
	words.erase(&"mission.fixture.brief")
	assert_array(Checks.problems(Fixture.mission(), Fixture.scenario(), words)).is_not_empty()


## No two missions of a chapter share a main goal kind (the first PRIMARY's).
func test_the_main_goal_rule() -> void:
	var kill: int = MissionObjectiveDef.Kind.DESTROY_GROUP
	var rescue: int = MissionObjectiveDef.Kind.RESCUE
	assert_int(Checks.main_goal(Fixture.scenario())).is_equal(kill)
	var apart: Array[int] = [kill, rescue]
	var twice: Array[int] = [kill, rescue, kill]
	assert_array(Checks.main_goal_problems(1, apart)).is_empty()
	assert_array(Checks.main_goal_problems(2, twice)).has_size(1)


## A rock wall on column 9 from edge to edge: the camp's yard lies behind it.
func _wall(scenario: ScenarioDef) -> void:
	var map: MapDef = MapDef.new()
	map.terrain = load("res://data/terrain/standard.tres") as TerrainSetDef
	var rows: PackedStringArray = PackedStringArray()
	for _line: int in 16:
		rows.append(".........#......")
	map.rows = rows
	scenario.map = map
	scenario.spawns[1].origin_tile = Vector2i(12, 12)
