extends GdUnitTestSuite
## MissionRules.problems rule by rule (plan row P701, ADR 0056 sections 3 to 5, 10 and 12): the
## rig's mission has none, and each case breaks one rule and finds exactly its line. A scenario
## without a mission has none either.

const Rig: GDScript = preload("res://tests/sim/mission/mission_rig.gd")


func test_the_rig_and_a_scenario_without_a_mission_have_no_problem() -> void:
	assert_array(MissionRules.problems(Rig.scenario())).is_empty()
	var plain: ScenarioDef = Rig.scenario()
	plain.mission = null
	assert_array(MissionRules.problems(plain)).is_empty()
	assert_array(MissionRules.problems(null)).is_empty()


func test_the_check_period_is_one_to_fifteen() -> void:
	for period: int in [1, 15]:
		var fine: ScenarioDef = Rig.scenario()
		fine.mission.check_period_ticks = period
		assert_array(MissionRules.problems(fine)).is_empty()
	for period: int in [0, 16]:
		var bad: ScenarioDef = Rig.scenario()
		bad.mission.check_period_ticks = period
		_assert_one(bad, "check_period_ticks %d is outside 1..15" % period)


func test_the_local_player_is_a_player() -> void:
	var bad: ScenarioDef = Rig.scenario()
	bad.local_player = 3  # Player 3 has no base either, so the no-base line comes with it.
	assert_str(_text(bad)).contains("local_player 3 is not a player")
	bad.local_player = 0
	assert_str(_text(bad)).contains("local_player 0 is not a player")


## Inside the map up to its last tile and not one past; at least one tile.
func test_an_area_lies_inside_the_map_and_holds_a_tile() -> void:
	var edge: ScenarioDef = Rig.scenario()
	edge.mission.areas[0].origin_tile = Vector2i(13, 14)
	assert_array(MissionRules.problems(edge)).is_empty()
	for origin: Vector2i in [Vector2i(14, 9), Vector2i(9, 15), Vector2i(-1, 0)]:
		var out: ScenarioDef = Rig.scenario()
		out.mission.areas[0].origin_tile = origin
		_assert_one(out, "area yard is not inside the map")
	var empty: ScenarioDef = Rig.scenario()
	empty.mission.areas[1].size_tiles = Vector2i(1, 0)
	_assert_one(empty, "area home is empty")


func test_ids_are_set_unique_and_within_the_caps() -> void:
	var twice: ScenarioDef = Rig.scenario()
	twice.mission.areas[1].id = &"yard"
	assert_str(_text(twice)).contains("area 1 has no id or a repeated one")
	var unnamed: ScenarioDef = Rig.scenario()
	unnamed.mission.triggers[1].id = &""
	_assert_one(unnamed, "trigger 1 has no id or a repeated one")
	var many: ScenarioDef = Rig.scenario()
	for index: int in 11:
		many.mission.areas.append(Rig.area(StringName("a%d" % index), Vector2i(index, 15)))
	_assert_one(many, "13 areas, more than 12")
	var groups: ScenarioDef = Rig.scenario()
	for index: int in 14:
		groups.mission.groups.append(Rig.group(StringName("g%d" % index), 2, 0))
	_assert_one(groups, "17 groups, more than 16")


func test_a_group_has_an_owner_and_known_flags_and_its_spawns_are_that_owners() -> void:
	var owner: ScenarioDef = Rig.scenario()
	owner.mission.groups[2].owner = 3
	assert_str(_text(owner)).contains("group target has a bad owner or flags")
	var flags: ScenarioDef = Rig.scenario()
	flags.mission.groups[0].flags = 4
	_assert_one(flags, "group force has a bad owner or flags")
	var other: ScenarioDef = Rig.scenario()
	other.spawns[1].owner = 2
	_assert_one(other, "a spawn names group force of another owner or none")
	var unknown: ScenarioDef = Rig.scenario()
	unknown.spawns[0].group = &"nobody"
	_assert_one(unknown, "a spawn names group nobody of another owner or none")


## The spawns' and SPAWN actions' units of all groups: 64 at most.
func test_the_member_table_holds_at_most_64() -> void:
	var full: ScenarioDef = Rig.scenario()
	full.mission.triggers[0].actions[0].spawns[0].count = 64 - 6 - 2 + 2
	assert_array(MissionRules.problems(full)).is_empty()
	var over: ScenarioDef = Rig.scenario()
	over.mission.triggers[0].actions[0].spawns[0].count = 64 - 6 + 1
	_assert_one(over, "65 group members, more than 64")


func test_an_objective_names_what_its_kind_needs() -> void:
	var group: ScenarioDef = Rig.scenario()
	group.mission.objectives[0].group = &""
	_assert_one(group, "objective kill names no group")
	var area: ScenarioDef = Rig.scenario()
	area.mission.objectives[1].area = &""
	_assert_one(area, "objective hold names no area")
	var unknown: ScenarioDef = Rig.scenario()
	unknown.mission.objectives[4].area = &"moon"
	_assert_one(unknown, "objective collect names an unknown area or group")
	var type: ScenarioDef = Rig.scenario()
	type.mission.objectives[3].unit_type = &"dragon"
	_assert_one(type, "objective visit names an unknown type")
	var negative: ScenarioDef = Rig.scenario()
	negative.mission.objectives[1].ticks = -1
	_assert_one(negative, "objective hold has a negative number")


func test_visit_lists_one_to_eight_known_areas() -> void:
	var none: ScenarioDef = Rig.scenario()
	none.mission.objectives[3].areas = []
	_assert_one(none, "objective visit visits no area or more than 8")
	var nine: ScenarioDef = Rig.scenario()
	var areas: Array[StringName] = []
	for _i: int in 9:
		areas.append(&"home")
	nine.mission.objectives[3].areas = areas
	_assert_one(nine, "objective visit visits no area or more than 8")
	var unknown: ScenarioDef = Rig.scenario()
	unknown.mission.objectives[3].areas = [&"home", &"moon"]
	_assert_one(unknown, "objective visit visits an unknown area")


## KEEP_GROUP and UNSEEN fail or are a bonus; TIME_LIMIT and AREA_LOST only fail.
func test_the_fail_kinds_keep_their_roles() -> void:
	var keep: ScenarioDef = Rig.scenario()
	keep.mission.objectives[2].role = MissionObjectiveDef.Role.BONUS  # The base stands: fine.
	assert_array(MissionRules.problems(keep)).is_empty()
	keep.mission.objectives[2].role = MissionObjectiveDef.Role.PRIMARY
	_assert_one(keep, "objective keep is a FAIL or BONUS kind")
	for kind: int in [MissionObjectiveDef.Kind.TIME_LIMIT, MissionObjectiveDef.Kind.AREA_LOST]:
		var timer: ScenarioDef = Rig.scenario()
		var objective: MissionObjectiveDef = Rig.objective(&"clock", kind)
		objective.area = &"yard"
		objective.role = MissionObjectiveDef.Role.BONUS
		timer.mission.objectives.append(objective)
		_assert_one(timer, "objective clock is a FAIL kind")
		objective.role = MissionObjectiveDef.Role.FAIL
		assert_array(MissionRules.problems(timer)).is_empty()


func test_a_trigger_names_known_defs_a_flag_and_fires() -> void:
	var after: ScenarioDef = Rig.scenario()
	after.mission.triggers[1].after = &"reveal"
	var unknown: String = "trigger reveal names an unknown area, group, objective, type or trigger"
	_assert_one(after, unknown)
	var objective: ScenarioDef = Rig.scenario()
	objective.mission.triggers[1].objective = &"nothing"
	_assert_one(objective, unknown)
	var flag: ScenarioDef = Rig.scenario()
	flag.mission.triggers[0].flag = 16
	_assert_one(flag, "trigger wave names a flag outside 0..15")
	var fires: ScenarioDef = Rig.scenario()
	fires.mission.triggers[1].max_fires = 0
	_assert_one(fires, "trigger reveal has a negative delay or repeat, or no fire")


## SPAWN: units only, no jitter, into a group, with MOVE or ATTACK_MOVE.
func test_a_spawn_brings_units_with_no_jitter_into_a_group() -> void:
	var jitter: ScenarioDef = Rig.scenario()
	jitter.mission.triggers[0].actions[0].spawns[0].jitter = 1
	_assert_one(jitter, "action 0 spawns with a jitter or no unit")
	var building: ScenarioDef = Rig.scenario()
	building.mission.triggers[0].actions[0].spawns[0].unit = load(Rig.POWER) as UnitDef
	_assert_one(building, "action 0 spawns no unit or a building")
	var order: ScenarioDef = Rig.scenario()
	order.mission.triggers[0].actions[0].order = World.Order.IDLE
	_assert_one(order, "action 0 spawns no block, into no group or with no arrival order")
	var no_group: ScenarioDef = Rig.scenario()
	no_group.mission.triggers[0].actions[0].group = &""
	_assert_one(no_group, "action 0 spawns no block, into no group or with no arrival order")


## ORDER never names the local player's group, and gives STOP, MOVE or ATTACK_MOVE only.
func test_an_order_names_an_enemy_group_and_a_plain_order() -> void:
	var order: MissionActionDef = MissionActionDef.new()
	order.kind = MissionActionDef.Kind.ORDER
	order.group = &"guards"
	order.order = World.Order.ATTACK_MOVE
	var scenario: ScenarioDef = Rig.scenario()
	scenario.mission.triggers[0].actions.append(order)
	assert_array(MissionRules.problems(scenario)).is_empty()
	order.group = &"force"
	_assert_one(scenario, "action 1 orders no group or the local player's")
	order.group = &"guards"
	order.order = World.Order.ATTACK
	_assert_one(scenario, "action 1 gives an order other than STOP, MOVE or ATTACK_MOVE")


func test_the_other_actions_name_what_they_change() -> void:
	var message: ScenarioDef = Rig.scenario()
	message.mission.triggers[0].actions[1].index = 2
	_assert_one(message, "action 3 names no message")
	var flag: ScenarioDef = Rig.scenario()
	flag.mission.triggers[0].actions[2].index = 16
	_assert_one(flag, "action 4 names a flag outside 0..15")
	var objective: ScenarioDef = Rig.scenario()
	objective.mission.triggers[1].actions[0].objective = &""
	_assert_one(objective, "action 5 names no objective")
	var allow: ScenarioDef = Rig.scenario()
	allow.mission.triggers[0].actions[3].player = 0
	_assert_one(allow, "action 7 names no player, area or type")
	var reveal: ScenarioDef = Rig.scenario()
	var show: MissionActionDef = MissionActionDef.new()
	show.kind = MissionActionDef.Kind.REVEAL
	show.player = 1
	reveal.mission.triggers[0].actions.append(show)
	_assert_one(reveal, "action 2 names no player, area or type")
	show.area = &"yard"
	assert_array(MissionRules.problems(reveal)).is_empty()


func test_a_forbidden_entry_names_a_player_and_a_type_in_pairs() -> void:
	var sizes: ScenarioDef = Rig.scenario()
	sizes.mission.forbidden_players.append(2)
	_assert_one(sizes, "forbidden_players and forbidden_types differ in size")
	var player: ScenarioDef = Rig.scenario()
	player.mission.forbidden_players[0] = 0
	_assert_one(player, "forbidden entry 0 names no player or type")
	var type: ScenarioDef = Rig.scenario()
	type.mission.forbidden_types[0] = &"dragon"
	_assert_one(type, "forbidden entry 0 names no player or type")


## With no producer of the local player's, a KEEP_GROUP FAIL on one of its groups is required.
func test_a_mission_with_no_base_must_be_losable() -> void:
	var line: String = "a mission with no base needs a KEEP_GROUP FAIL on the local player's group"
	var commando: ScenarioDef = Rig.scenario()
	commando.spawns[0].owner = 2  # The barracks is the enemy's now.
	assert_array(MissionRules.problems(commando)).is_empty()  # The FAIL watches `force`.
	commando.mission.objectives[2].group = &"guards"
	_assert_one(commando, line)
	var headquarters: ScenarioDef = Rig.scenario()  # A STRUCTURES producer (tab 0) is a base too.
	headquarters.spawns[0].unit = load("res://data/units/headquarters.tres") as UnitDef
	headquarters.mission.objectives[2].role = MissionObjectiveDef.Role.BONUS
	assert_array(MissionRules.problems(headquarters)).is_empty()
	var no_count: ScenarioDef = Rig.scenario()
	no_count.spawns[0].count = 0
	no_count.mission.objectives[2].role = MissionObjectiveDef.Role.BONUS
	_assert_one(no_count, line)


func _assert_one(scenario: ScenarioDef, line: String) -> void:
	assert_array(Array(MissionRules.problems(scenario))).is_equal([line])


func _text(scenario: ScenarioDef) -> String:
	return "\n".join(MissionRules.problems(scenario))
