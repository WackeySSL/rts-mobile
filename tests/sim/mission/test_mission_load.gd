extends GdUnitTestSuite
## Mission data in the sim (plan row P701, ADR 0056 sections 1, 3, 9 and 10): WorldLoad copies
## every def field of a MissionRulesDef into the World's mission tables, writes the spawns' ids into
## the member table at load, sizes the state; the section `mission` hashes MISSION_ARRAYS and
## `defs_hash` the copied defs. Records are written out as literals, so no layout can agree with
## itself. The mission's rules (P702 on) are not here: nothing in this suite steps a mission.

const Rig: GDScript = preload("res://tests/sim/mission/mission_rig.gd")
const HIDDEN: int = MissionObjectiveDef.State.HIDDEN
const ACTIVE: int = MissionObjectiveDef.State.ACTIVE
## The arrays Mission.check writes (P702).
const OBJECTIVE_ARRAYS: Array[StringName] = [&"mission_obj_state", &"mission_obj_progress"]


func test_the_record_layouts_are_the_contract() -> void:
	var strides: Array[int] = [MissionLoad.Area.STRIDE, MissionLoad.Group.STRIDE]
	strides.append_array([MissionLoad.Obj.STRIDE, MissionLoad.Trig.STRIDE, MissionLoad.Act.STRIDE])
	strides.append(MissionLoad.Spawn.STRIDE)
	assert_array(strides).is_equal([4, 4, 16, 19, 18, 4])
	assert_dict(MissionLoad.ObjFlag).is_equal({"BUILDINGS_ONLY": 1, "CONSECUTIVE": 2})
	# The def enums and bounds are pinned in test_mission_shape (P701a).


func test_every_def_field_is_copied_into_its_record() -> void:
	var world: World = World.from_scenario(Rig.scenario())
	var rifle: int = world.type_ids.find(&"rifle_squad")
	var heavy: int = world.type_ids.find(&"heavy_tank")
	var artillery: int = world.type_ids.find(&"artillery")
	assert_int(artillery).is_greater(world.type_ids.find(&"heavy_tank"))  # SPAWN types come last.
	assert_array([world.mission_period, world.mission_player]).is_equal([3, 1])
	assert_array(world.mission_areas).is_equal([9, 9, 12, 11, 0, 0, 1, 1])
	assert_array(world.mission_objectives).is_equal(
		(
			[0, 1, 0, 0, 0, -1, 2, -1, 0, 0, 0, 0, 0, -1, 0, 0]
			+ [0, 3, 1, 0, 2, 0, -1, -1, 0, 90, 0, 0, 0, -1, 0, 0]
			+ [2, 7, 0, 0, 0, -1, 0, -1, 1, 0, 0, 0, 0, -1, 0, 0]
			+ [1, 12, 0, 0, 0, -1, -1, rifle, 0, 0, 0, 0, 0, -1, 0, 2]
			+ [0, 0, 0, 2, 1, 0, -1, -1, 0, 0, 0, 0, 0, -1, 2, 0]
		)
	)
	assert_array(world.mission_obj_list).is_equal([1, 0])
	assert_array(world.mission_triggers).is_equal(
		(
			[0, 30, 0, -1, 0, -1, -1, -1, 2, 0, -1, -1, 0, -1, 0, 0, 1, 0, 4]
			+ [3, 0, 0, -1, 0, -1, -1, 0, 2, 0, -1, -1, 0, 0, 15, 45, 2, 4, 1]
		)
	)
	assert_array(world.mission_actions).is_equal(
		(
			[0, 1, 15, 0, 8, 8, 1, 0, -1, 0, 0, -1, 0, -1, -1, -1, 0, 1]
			+ [3, -1, 0, 0, 0, 0, 2, 0, -1, 1, 0, -1, 0, -1, -1, -1, 1, 0]
			+ [4, -1, 0, 0, 0, 0, 2, 0, -1, 3, 1, -1, 0, -1, -1, -1, 1, 0]
			+ [7, -1, 0, 0, 0, 0, 2, 1, -1, 0, 1, -1, 0, heavy, -1, -1, 1, 0]
			+ [5, -1, 0, 0, 0, 0, 2, 0, -1, 0, 0, 1, 0, -1, -1, -1, 1, 0]
		)
	)
	assert_array(world.mission_spawns).is_equal([artillery, 2, 2, 1000])
	assert_array(world.mission_forbidden).is_equal([1, heavy])
	for empty: StringName in [&"mission_sites", &"mission_items", &"mission_routes"]:
		assert_array(world.get(empty)).override_failure_message(empty).is_empty()
	assert_array(world.mission_route_tiles).is_empty()


## Ids come from the spawns in scenario order (the barracks takes 1); a group's stretch holds its
## spawns' ids, then one empty slot per unit its SPAWN actions bring; every member starts LIVE.
func test_the_spawns_ids_fill_the_member_table_at_load() -> void:
	var world: World = World.from_scenario(Rig.scenario())
	assert_array(world.unit_id).is_equal([1, 2, 3, 4, 5, 6, 7])
	assert_array(world.mission_groups).is_equal([1, 0, 0, 2, 2, 1, 2, 5, 2, 0, 7, 1])
	assert_array(world.mission_group_size).is_equal([2, 3, 1])
	assert_array(world.mission_member_id).is_equal([2, 3, 4, 5, 6, 0, 0, 7])
	assert_array(world.mission_member_state).is_equal([0, 0, 0, 0, 0, 0, 0, 0])
	for group: int in 3:
		var first: int = world.mission_groups[group * 4 + 2]
		for slot: int in world.mission_group_size[group]:
			var row: int = world.index_of(world.mission_member_id[first + slot])
			assert_int(world.owner[row]).is_equal(world.mission_groups[group * 4])


func test_the_state_starts_at_its_start_values() -> void:
	var world: World = World.from_scenario(Rig.scenario())
	assert_array(world.mission_obj_state).is_equal([ACTIVE, HIDDEN, ACTIVE, ACTIVE, ACTIVE])
	assert_array(world.mission_obj_progress).is_equal([0, 0, 0, 0, 0])
	assert_array(world.mission_obj_start).is_equal([0, 0, 0, 0, 0])
	assert_array(world.mission_trig_fires).is_equal([0, 0])
	assert_array(world.mission_trig_last).is_equal([0, 0])
	assert_int(world.mission_flags.size()).is_equal(16)
	assert_int(world.mission_flags.count(0)).is_equal(16)
	assert_array(world.mission_msg_id).is_equal([-1, -1, -1, -1])
	assert_array(world.mission_msg_tick).is_equal([0, 0, 0, 0])
	assert_int(world.mission_area_count.size()).is_equal(2 * 3)  # Areas times players 0 to 2.
	var types: int = world.type_ids.size()
	assert_int(world.mission_allowed.size()).is_equal(3 * types)
	var heavy: int = world.type_ids.find(&"heavy_tank")
	for entry: int in world.mission_allowed.size():
		var forbidden: bool = entry == types + heavy
		assert_int(world.mission_allowed[entry]).override_failure_message(str(entry)).is_equal(
			0 if forbidden else 1
		)
	for name: StringName in World.MISSION_ARRAYS.slice(
		World.MISSION_ARRAYS.find(&"mission_allowed") + 1
	):
		assert_array(world.get(name)).override_failure_message(name).is_empty()
	for name: StringName in World.RUNTIME_ARRAYS.slice(2):
		assert_array(world.get(name)).override_failure_message(name).is_empty()


## A mission with a problem loads no mission at all (and no SPAWN type); the rest of the scenario
## loads as it would without one.
func test_a_mission_with_a_problem_loads_none() -> void:
	var scenario: ScenarioDef = Rig.scenario()
	scenario.mission.check_period_ticks = 0
	assert_array(MissionRules.problems(scenario)).is_not_empty()
	var world: World = World.from_scenario(scenario)
	var plain: ScenarioDef = Rig.scenario()
	plain.mission = null
	var without: World = World.from_scenario(plain)
	assert_int(world.mission_period).is_equal(0)
	assert_array(world.mission_member_id).is_empty()
	assert_bool(world.type_ids.has(&"artillery")).is_false()
	assert_int(world.state_hash()).is_equal(without.state_hash())
	assert_int(world.defs_hash()).is_equal(without.defs_hash())


func test_each_mission_array_moves_the_mission_section_alone() -> void:
	var names: PackedStringArray = World.hash_section_names()
	assert_str(names[-1]).is_equal("mission")
	var base: World = World.from_scenario(Rig.scenario())
	var parts: PackedInt64Array = base.hash_parts()
	for name: StringName in World.MISSION_ARRAYS:
		var world: World = World.from_scenario(Rig.scenario())
		var column: Variant = world.get(name)
		if column.is_empty():
			column.append(1)
		else:
			column[column.size() - 1] += 1
		var moved: Array[String] = []
		var other: PackedInt64Array = world.hash_parts()
		for section: int in names.size():
			if other[section] != parts[section]:
				moved.append(names[section])
		assert_array(moved).override_failure_message(name).is_equal(["mission"])
		assert_int(world.defs_hash()).override_failure_message(name).is_equal(base.defs_hash())


## Each def table and def int is in `defs_hash` and out of the state hash; a mission edit in the
## data moves `defs_hash`, and the same data gives the same one.
func test_defs_hash_follows_every_mission_def_and_not_the_state() -> void:
	var base: World = World.from_scenario(Rig.scenario())
	var defs: int = base.defs_hash()
	assert_int(World.from_scenario(Rig.scenario()).defs_hash()).is_equal(defs)
	for name: StringName in World.MISSION_DEF_ARRAYS + World.MISSION_DEF_SCALARS:
		var world: World = World.from_scenario(Rig.scenario())
		var value: Variant = world.get(name)
		if value is int:
			world.set(name, int(value) + 1)
		elif value.is_empty():
			value.append(1)
		else:
			value[value.size() - 1] += 1
		assert_int(world.defs_hash()).override_failure_message(name).is_not_equal(defs)
		assert_int(world.state_hash()).override_failure_message(name).is_equal(base.state_hash())
	var edited: ScenarioDef = Rig.scenario()
	edited.mission.objectives[2].count = 2
	assert_int(World.from_scenario(edited).defs_hash()).is_not_equal(defs)
	var none: ScenarioDef = Rig.scenario()
	none.mission = null
	assert_int(World.from_scenario(none).defs_hash()).is_not_equal(defs)


## A World with the mission steps like itself twice. The objectives' state and progress move from
## P702 on (test_mission_objectives); every other mission array stays at its start values until
## P703.
func test_a_mission_world_steps_the_same_twice_and_keeps_its_state() -> void:
	var hashes: Array[int] = []
	for _run: int in 2:
		var world: World = World.from_scenario(Rig.scenario(), DetRandom.create(7, 1))
		var start: Array = []
		for name: StringName in World.MISSION_ARRAYS:
			start.append(world.get(name).duplicate())
		for _tick: int in 45:
			Sim.step(world, [])
		for at: int in World.MISSION_ARRAYS.size():
			var name: StringName = World.MISSION_ARRAYS[at]
			if OBJECTIVE_ARRAYS.has(name):
				continue
			assert_array(world.get(name)).override_failure_message(name).is_equal(start[at])
		hashes.append(world.state_hash())
	assert_int(hashes[1]).is_equal(hashes[0])
