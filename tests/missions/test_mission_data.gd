extends GdUnitTestSuite
## The mission data test (plan row P713, ADR 0056 section 12): every mission of the shipped catalog
## passes `MissionChecks` (empty until the content rows, P714 on), the crafted fixture passes them,
## and each rule fails a fixture broken for it.

const Checks: GDScript = preload("res://tests/missions/support/mission_checks.gd")
const Fixture: GDScript = preload("res://tests/missions/support/fixture_mission.gd")
const TERRAIN: String = "res://data/terrain/standard.tres"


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
	words = Fixture.words()
	words[&"mission.fixture.brief"] = "Take the {no_such_unit} home."
	var named: PackedStringArray = Checks.problems(Fixture.mission(), Fixture.scenario(), words)
	assert_array(Array(named)).contains(
		["mission.fixture.brief names {no_such_unit}, no unit's type id"]
	)
	words = Fixture.words()
	words[&"mission.fixture.keep"] = "Keep 2 of your 4 tanks"  # The data says 1.
	var counted: PackedStringArray = Checks.problems(Fixture.mission(), Fixture.scenario(), words)
	assert_array(Array(counted)).contains(
		["mission.fixture.keep says 2, not a target of its objective"]
	)
	words[&"mission.fixture.keep"] = "Keep 1 tank of 5, within 1,000 ticks"  # The group has 4.
	counted = Checks.problems(Fixture.mission(), Fixture.scenario(), words)
	(
		assert_array(Array(counted))
		. contains(
			[
				"mission.fixture.keep says 5, not a target of its objective",
				"mission.fixture.keep says 1000, not a target of its objective",
			]
		)
	)
	words[&"mission.fixture.keep"] = "Keep 1 of your 4 tanks"  # The count and the group's size.
	counted = Checks.problems(Fixture.mission(), Fixture.scenario(), words)
	var said: Array = Array(counted).filter(
		func(line: String) -> bool: return line.contains("says")
	)
	assert_array(said).is_empty()


## A scenario's buildings stand where a player could build: on the map, on buildable ground, on
## no ore, on one level and off ramps, and never on each other (P716).
func test_buildings_stand_on_clear_buildable_ground() -> void:
	var scenario: ScenarioDef = ScenarioDef.new()
	var map: MapDef = MapDef.new()
	map.rows = PackedStringArray(["....^", ".....", "....o", "....."])
	map.heights = PackedStringArray(["00000", "00000", "00000", "11rr0"])
	map.terrain = load("res://data/terrain/standard.tres") as TerrainSetDef
	scenario.map = map
	var hq: String = "res://data/units/headquarters.tres"
	var plant: String = "res://data/units/power_plant.tres"
	var cases: Dictionary[String, Array] = {
		"": [[hq, Vector2i(0, 0)]],
		"spans two levels": [[hq, Vector2i(0, 1)]],
		"is on a ramp": [[plant, Vector2i(2, 2)]],
		"is not buildable ground": [[plant, Vector2i(3, 0)]],
		"cell (4, 2) is not buildable ground": [[plant, Vector2i(3, 1)]],
		"is under": [[hq, Vector2i(0, 0)], [plant, Vector2i(2, 1)]],
		"is off the map": [[plant, Vector2i(4, 3)]],
	}
	for want: String in cases:
		scenario.spawns = []
		for block: Array in cases[want]:
			scenario.spawns.append(Fixture.spawn(1, block[0], 1, block[1], &""))
		var out: PackedStringArray = PackedStringArray()
		Checks._check_buildings(scenario, out)
		if want == "":
			assert_array(Array(out)).override_failure_message(str(out)).is_empty()
		else:
			assert_str(" ".join(out)).override_failure_message(want).contains(want)


## `{type_id}` becomes the display name, from both factions; the card's `{0}` stays.
func test_type_ids_become_display_names() -> void:
	var names: Dictionary[String, String] = MissionText.names()
	assert_str(names["power_plant"]).is_equal("Turbine Hall")
	assert_str(names["renew_barracks"]).is_equal("Crew Hall")
	var table: Dictionary[StringName, String] = {
		&"a": "Build a {power_plant}, then {0} more.", &"b": "{light_tank}{light_tank}"
	}
	var out: Dictionary[StringName, String] = MissionText.resolve(table, names)
	assert_str(out[&"a"]).is_equal("Build a Turbine Hall, then {0} more.")
	assert_str(out[&"b"]).is_equal("FlarejackFlarejack")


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
	map.terrain = load(TERRAIN) as TerrainSetDef
	var rows: PackedStringArray = PackedStringArray()
	for _line: int in 16:
		rows.append(".........#......")
	map.rows = rows
	scenario.map = map
	scenario.spawns[1].origin_tile = Vector2i(12, 12)


## P713b: the captives count on the local player's side (4 tanks + 100 rifles + 6 held = 110 is
## fine, 7 held is one over), and a site musters on a cell a foot unit can stand on.
func test_captives_count_in_the_budget_and_muster_on_foot_ground() -> void:
	var fine: ScenarioDef = _held(6)
	assert_array(Checks.problems(Fixture.mission(), fine, Fixture.words())).is_empty()
	assert_array(Checks.problems(Fixture.mission(), _held(7), Fixture.words())).is_not_empty()
	var blocked: ScenarioDef = _held(6)
	blocked.mission.captives[0].muster_tile = Vector2i(12, 1)  # On the lockup.
	assert_array(Checks.problems(Fixture.mission(), blocked, Fixture.words())).is_not_empty()


## P713b: an item is taken from a cell a foot unit reaches within its pick reach; on a house cell
## that reach is at least 1,500.
func test_an_item_is_within_reach_of_foot_ground_and_a_house_item_from_beside_it() -> void:
	var open: ScenarioDef = _with_item(Vector2i(8, 8), 500)
	assert_array(Checks.problems(Fixture.mission(), open, Fixture.words())).is_empty()
	var ringed: ScenarioDef = _with_item(Vector2i(5, 8), 500)  # A rock ring round its cell.
	var ring: MapDef = MapDef.new()
	ring.terrain = load(TERRAIN) as TerrainSetDef
	var lines: PackedStringArray = PackedStringArray()
	for line: int in 16:
		lines.append("....###........." if line == 7 or line == 9 else "................")
	lines[8] = "....#.#........."
	ring.rows = lines
	ringed.map = ring
	var ringed_problems: PackedStringArray = Checks.problems(
		Fixture.mission(), ringed, Fixture.words()
	)
	assert_array(ringed_problems).is_equal(["item box cannot be picked up by a foot unit"])
	for reach: int in [1000, 1500]:
		var house: ScenarioDef = _with_item(Vector2i(5, 8), reach)
		var map: MapDef = MapDef.new()
		map.terrain = load(TERRAIN) as TerrainSetDef
		var rows: PackedStringArray = PackedStringArray()
		for line: int in 16:
			rows.append("................" if line != 8 else ".....H..........")
		map.rows = rows
		house.map = map
		var problems: PackedStringArray = Checks.problems(Fixture.mission(), house, Fixture.words())
		assert_bool(problems.is_empty()).override_failure_message(str(problems)).is_equal(
			reach >= 1500
		)


## The fixture with 100 more rifles of player 1 (no group) and a site holding `count` rifle squads
## of player 1 in player 2's lockup at (12, 1).
func _held(count: int) -> ScenarioDef:
	var scenario: ScenarioDef = Fixture.scenario()
	var rifles: SpawnDef = Fixture.spawn(1, Fixture.RIFLE, 100, Vector2i(0, 4), &"")
	rifles.columns = 10
	rifles.spacing = 1000
	var lockup: BuildingDef = BuildingDef.new()
	lockup.type_id = &"test_lockup"
	lockup.max_hp = 1000
	lockup.armour = World.Armour.BUILDING
	lockup.footprint = Vector2i(2, 2)
	lockup.carry_slots = 10
	var hold: SpawnDef = Fixture.spawn(2, Fixture.RIFLE, 1, Vector2i(12, 1), &"hold")
	hold.unit = lockup
	scenario.spawns.append_array([rifles, hold])
	scenario.mission.groups.append_array([Fixture.group(&"hold", 2), Fixture.group(&"crew", 1)])
	var site: MissionCaptiveDef = MissionCaptiveDef.new()
	site.id = &"cells"
	site.unit_type = &"rifle_squad"
	site.count = count
	site.holding_group = &"hold"
	site.release = 0
	site.muster_tile = Vector2i(10, 4)
	site.extraction = &"camp_yard"
	site.group = &"crew"
	scenario.mission.captives = [site]
	return scenario


## The fixture with an item `box` on `cell`, picked up within `reach` milli, delivered in the yard.
func _with_item(cell: Vector2i, reach: int) -> ScenarioDef:
	var scenario: ScenarioDef = Fixture.scenario()
	var item: MissionItemDef = MissionItemDef.new()
	item.id = &"box"
	item.cell = cell
	item.pick_reach = reach
	item.delivery = &"camp_yard"
	scenario.mission.items = [item]
	return scenario
