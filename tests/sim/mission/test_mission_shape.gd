extends GdUnitTestSuite
## The mission's World layout (plan row P701a, ADR 0056 sections 3 to 10, exceptions 10 and 29):
## the def classes' enums and bounds, every mission array and int declared and listed once, the
## section `mission` (each MISSION_ARRAYS array moves it and nothing else), `defs_hash` over
## MISSION_DEF_ARRAYS and MISSION_DEF_SCALARS, and a World without a mission: empty tables, period
## 0, every type allowed. Numbers are literals, so no layout can agree with itself. The copy of a
## mission into the tables is P701c's (test_mission_load).

const SCENARIO_PATH: String = "res://data/scenarios/controls_test.tres"


func test_the_def_enums_and_bounds_are_the_contract() -> void:
	assert_dict(MissionGroupDef.Flag).is_equal({"AI_KEEP": 1, "LOCKED": 2})
	assert_dict(MissionGroupDef.MemberState).is_equal({"LIVE": 0, "EXTRACTED": 1, "CLAIMED": 2})
	var states: Dictionary = {"HIDDEN": 0, "ACTIVE": 1, "DONE": 2, "FAILED": 3}
	assert_dict(MissionObjectiveDef.State).is_equal(states)
	assert_dict(MissionObjectiveDef.Role).is_equal({"PRIMARY": 0, "BONUS": 1, "FAIL": 2})
	assert_int(MissionObjectiveDef.Kind.size()).is_equal(16)
	(
		assert_array([MissionObjectiveDef.Kind.DESTROY_ALL, MissionObjectiveDef.Kind.AREA_LOST])
		. is_equal([0, 9])
	)
	assert_array([MissionObjectiveDef.Kind.RESCUE, MissionObjectiveDef.Kind.CLAIM]).is_equal(
		[10, 15]
	)
	assert_int(MissionTriggerDef.Condition.size()).is_equal(9)
	assert_int(MissionTriggerDef.Condition.GROUP_SEEN).is_equal(8)
	assert_int(MissionActionDef.Kind.size()).is_equal(11)
	assert_array([MissionActionDef.Kind.SPAWN, MissionActionDef.Kind.ROUTE]).is_equal([0, 10])
	assert_dict(MissionActionDef.ObjectiveOp).is_equal({"ACTIVATE": 0, "COMPLETE": 1, "FAIL": 2})
	var bounds: Array[int] = [MissionRulesDef.AREAS_MAX, MissionRulesDef.GROUPS_MAX]
	bounds.append_array([MissionRulesDef.MEMBERS_MAX, MissionRulesDef.FLAGS_MAX])
	bounds.append_array([MissionRulesDef.VISIT_AREAS_MAX, MissionRulesDef.MESSAGE_RING])
	bounds.append(MissionRulesDef.CHECK_PERIOD_MAX)
	assert_array(bounds).is_equal([12, 16, 64, 16, 8, 4, 15])
	# The defaults: no mission on a scenario, no group on a spawn, a check every 5 ticks.
	assert_object(ScenarioDef.new().mission).is_null()
	assert_str(String(SpawnDef.new().group)).is_empty()
	assert_int(MissionRulesDef.new().check_period_ticks).is_equal(5)


func test_the_mission_lists_name_their_arrays_in_order() -> void:
	var hashed: Array[String] = ["mission_obj_state", "mission_obj_progress", "mission_obj_start"]
	hashed.append_array(["mission_trig_fires", "mission_trig_last", "mission_flags"])
	hashed.append_array(["mission_group_size", "mission_member_id", "mission_member_state"])
	hashed.append_array(["mission_msg_id", "mission_msg_tick", "mission_allowed"])
	hashed.append_array(["mission_site_freed", "mission_item_state", "mission_item_x"])
	hashed.append_array(["mission_item_y", "mission_item_holder", "mission_item_found"])
	hashed.append_array(["mission_plant_progress", "mission_claim_progress", "mission_route_index"])
	assert_array(World.MISSION_ARRAYS).is_equal(hashed)
	var defs: Array[String] = ["mission_areas", "mission_groups", "mission_objectives"]
	defs.append_array(["mission_obj_list", "mission_triggers", "mission_actions"])
	defs.append_array(["mission_spawns", "mission_forbidden", "mission_sites", "mission_items"])
	defs.append_array(["mission_routes", "mission_route_tiles"])
	assert_array(World.MISSION_DEF_ARRAYS).is_equal(defs)
	assert_array(World.MISSION_DEF_SCALARS).is_equal([&"mission_period", &"mission_player"])
	assert_array(World.DERIVED_ARRAYS.slice(-1)).is_equal([&"mission_area_count"])
	var claims: Array[String] = ["mission_claim_id", "mission_claim_type", "mission_claim_hp"]
	claims.append_array(["mission_claim_x", "mission_claim_y"])
	assert_array(World.RUNTIME_ARRAYS.slice(2)).is_equal(claims)


## A World without a mission: every mission table empty, the period 0 and every type allowed to
## every player (`(player_count + 1) * types` entries); a hand-built World too, once prepared.
func test_a_world_without_a_mission_has_empty_tables_and_allows_every_type() -> void:
	var bare: World = World.new()
	bare.type_ids.append_array([&"a", &"b"])
	bare.player_count = 2
	bare.prepare()
	assert_int(bare.mission_allowed.size()).is_equal(6)
	var loaded: World = _world()
	for world: World in [loaded, bare]:
		assert_array([world.mission_period, world.mission_player]).is_equal([0, 0])
		for name: StringName in World.MISSION_ARRAYS + World.MISSION_DEF_ARRAYS:
			if name != &"mission_allowed":
				assert_array(world.get(name)).override_failure_message(name).is_empty()
		assert_int(world.mission_allowed.size()).is_equal(
			(world.player_count + 1) * world.type_ids.size()
		)
		assert_int(world.mission_allowed.count(1)).is_equal(world.mission_allowed.size())
		assert_array(world.mission_area_count).is_empty()
		for name: StringName in World.RUNTIME_ARRAYS.slice(2):
			assert_array(world.get(name)).override_failure_message(name).is_empty()
	assert_int(loaded.mission_allowed.size()).is_greater(0)


## A scenario's mission is not read yet (P701c copies it): the World is the one without it.
func test_a_scenario_mission_changes_nothing_before_the_loader() -> void:
	var scenario: ScenarioDef = load(SCENARIO_PATH) as ScenarioDef
	var with_mission: ScenarioDef = scenario.duplicate()
	with_mission.mission = MissionRulesDef.new()
	var plain: World = World.from_scenario(scenario, DetRandom.create(1, DetRandom.STREAM_SIM))
	var other: World = World.from_scenario(with_mission, DetRandom.create(1, DetRandom.STREAM_SIM))
	assert_int(other.state_hash()).is_equal(plain.state_hash())
	assert_int(other.defs_hash()).is_equal(plain.defs_hash())


## Each hashed mission array moves the section `mission` and no other one, and not `defs_hash`.
func test_each_mission_array_moves_the_mission_section_alone() -> void:
	var names: PackedStringArray = World.hash_section_names()
	assert_str(names[-1]).is_equal("mission")
	var base: World = _world()
	var parts: PackedInt64Array = base.hash_parts()
	for name: StringName in World.MISSION_ARRAYS:
		var world: World = _world()
		var column: Variant = world.get(name)
		if column.is_empty():
			column.append(1)
		else:
			column[column.size() - 1] = 0
		var moved: Array[String] = []
		var other: PackedInt64Array = world.hash_parts()
		for section: int in names.size():
			if other[section] != parts[section]:
				moved.append(names[section])
		assert_array(moved).override_failure_message(name).is_equal(["mission"])
		assert_int(world.defs_hash()).override_failure_message(name).is_equal(base.defs_hash())


## Each def table and def int is in `defs_hash` and out of the state hash.
func test_defs_hash_follows_every_mission_def_and_not_the_state() -> void:
	var base: World = _world()
	var defs: int = base.defs_hash()
	assert_int(_world().defs_hash()).is_equal(defs)
	for name: StringName in World.MISSION_DEF_ARRAYS + World.MISSION_DEF_SCALARS:
		var world: World = _world()
		var value: Variant = world.get(name)
		if value is int:
			world.set(name, int(value) + 1)
		else:
			value.append(1)
		assert_int(world.defs_hash()).override_failure_message(name).is_not_equal(defs)
		assert_int(world.state_hash()).override_failure_message(name).is_equal(base.state_hash())
	# One value moved from one table to the next is another defs_hash: each table is its own block.
	var first: World = _world()
	first.mission_areas.append(1)
	var second: World = _world()
	second.mission_groups.append(1)
	assert_int(first.defs_hash()).is_not_equal(second.defs_hash())


## controls_test with seed 1.
func _world() -> World:
	var scenario: ScenarioDef = load(SCENARIO_PATH) as ScenarioDef
	return World.from_scenario(scenario, DetRandom.create(1, DetRandom.STREAM_SIM))
