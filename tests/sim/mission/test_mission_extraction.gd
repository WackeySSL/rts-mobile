extends GdUnitTestSuite
## Extraction and RESCUE (plan row P721, ADR 0056 section 6). The P720 captive layout on 16 x 16
## open grass: player 1 (local) with a barracks (id 1), rifles 2 and 3 in `force` and a bunk wagon
## (id 4, an own carrier); player 2 with a 2 x 2 lockup (id 5, group `hold`). Site `cells` holds
## three rifle squads (ids 6 to 8) for group `crew`, freed by a RELEASE at tick 0; its extraction
## area `home` is tiles 0..2 x 13..15. Checks every 3 ticks. Rows are placed by hand and stepped
## through `Sim.step` (extraction runs in REMOVE), or checked through `Mission.remove_step`.

const Rig: GDScript = preload("res://tests/sim/mission/mission_rig.gd")
const SimImpls: GDScript = preload("res://tests/sim/support/sim_impls.gd")
const WAGON: String = "res://data/units/fossil_bunk_wagon.tres"
const EXTRACTED: int = MissionGroupDef.MemberState.EXTRACTED
const HOME: Vector2i = Vector2i(1500, 14500)
const AWAY: Vector2i = Vector2i(6500, 2500)


func _both() -> Array[Array]:
	return SimImpls.CASES.duplicate(true)


func _lockup() -> BuildingDef:
	var def: BuildingDef = BuildingDef.new()
	def.type_id = &"test_lockup"
	def.max_hp = 1000
	def.armour = World.Armour.BUILDING
	def.sight_range = 3000
	def.footprint = Vector2i(2, 2)
	def.carry_slots = 3
	return def


## The layout above; `rescue` adds a PRIMARY RESCUE of `rescue` captives (0: none, a long SURVIVE
## keeps the match going).
func _scenario(rescue: int = 0) -> ScenarioDef:
	var scenario: ScenarioDef = ScenarioDef.new()
	scenario.map_size_tiles = Vector2i(16, 16)
	scenario.rules = load(Rig.RULES) as RulesDef
	scenario.player_count = 2
	var lockup: SpawnDef = Rig.spawn(2, Rig.BARRACKS, 1, Vector2i(10, 10), &"hold")
	lockup.unit = _lockup()
	scenario.spawns = [
		Rig.spawn(1, Rig.BARRACKS, 1, Vector2i(1, 1), &""),
		Rig.spawn(1, Rig.RIFLE, 2, Vector2i(2, 5), &"force"),
		Rig.spawn(1, WAGON, 1, Vector2i(6, 6), &""),
		lockup,
	]
	var mission: MissionRulesDef = MissionRulesDef.new()
	mission.check_period_ticks = 3
	mission.areas = [Rig.area(&"home", Vector2i(0, 13), Vector2i(3, 3))]
	mission.groups = [Rig.group(&"force", 1, 0), Rig.group(&"hold", 2, 0), Rig.group(&"crew", 1, 0)]
	var site: MissionCaptiveDef = MissionCaptiveDef.new()
	site.id = &"cells"
	site.unit_type = &"rifle_squad"
	site.count = 3
	site.holding_group = &"hold"
	site.release = 0
	site.muster_tile = Vector2i(7, 12)
	site.extraction = &"home"
	site.group = &"crew"
	mission.captives = [site]
	var open: MissionTriggerDef = MissionTriggerDef.new()
	open.id = &"open"
	var release: MissionActionDef = MissionActionDef.new()
	release.kind = MissionActionDef.Kind.RELEASE
	release.site = &"cells"
	open.actions = [release]
	mission.triggers = [open]
	var survive: MissionObjectiveDef = Rig.objective(&"last", MissionObjectiveDef.Kind.SURVIVE)
	survive.ticks = 9999
	mission.objectives = [survive]
	if rescue > 0:
		var save: MissionObjectiveDef = Rig.objective(&"save", MissionObjectiveDef.Kind.RESCUE)
		save.site = &"cells"
		save.count = rescue
		mission.objectives = [save]
	scenario.mission = mission
	return scenario


## A loaded world stepped once: the RELEASE at tick 0 has freed the crew (ids 6 to 8).
func _world(scenario: ScenarioDef = _scenario()) -> World:
	assert_array(MissionRules.problems(scenario)).is_empty()
	var world: World = World.from_scenario(scenario, DetRandom.create(7, DetRandom.STREAM_SIM))
	Sim.step(world, [])
	assert_int(world.pass_count).is_equal(0)
	for id: int in [6, 7, 8]:
		_place(world, id, AWAY)
	return world


func _place(world: World, id: int, at: Vector2i) -> void:
	var row: int = world.index_of(id)
	world.pos_x[row] = at.x
	world.pos_y[row] = at.y


func _states(world: World) -> Array[int]:
	return Array(world.mission_member_state.slice(world.mission_member_state.size() - 3))


## Steps to the next check tick (a multiple of 3) and through it.
func _to_check(world: World) -> void:
	while world.tick % 3 != 0:
		Sim.step(world, [])
	Sim.step(world, [])


## The DIED records of the last step, as [id, flag].
func _deaths(world: World) -> Array[Array]:
	var found: Array[Array] = []
	for at: int in range(0, world.events.size(), World.EVENT_STRIDE):
		if world.events[at] == World.Event.DIED:
			found.append([world.events[at + 1], world.events[at + Removal.DIED_FLAG_AT]])
	return found


## In the area on a check tick: out in the same REMOVE with DIED flag 4, no loss, still alive for
## KEEP_GROUP; outside the area, or between checks, nothing happens.
func test_a_captive_in_the_area_is_lifted_out_on_a_check_tick() -> void:
	var world: World = _world()
	_place(world, 7, HOME)
	assert_int(world.tick % 3).is_not_equal(0)
	Sim.step(world, [])  # Tick 1 or 2: no check.
	assert_int(world.index_of(7)).is_greater_equal(0)
	_place(world, 7, HOME)
	while world.tick % 3 != 0:
		Sim.step(world, [])
		_place(world, 7, HOME)
	var lost: int = world.stat_lost_units[1]
	Sim.step(world, [])
	assert_int(world.index_of(7)).is_equal(-1)
	assert_array(_deaths(world)).contains([[7, Removal.FLAG_EXTRACTED]])
	assert_int(world.stat_lost_units[1]).is_equal(lost)
	assert_array(_states(world)).is_equal([0, EXTRACTED, 0])
	assert_int(world.index_of(6)).is_greater_equal(0)  # Away: not extracted.
	assert_int(Mission.alive_members(world, 2, -1)).is_equal(3)
	# In an area only LIVE members count (P717's mutant): the extracted one is not in `home`.
	assert_bool(Mission.in_area(world.mission_areas, 0, HOME.x, HOME.y)).is_true()
	assert_int(Mission.alive_members(world, 2, 0)).is_equal(0)


## A captive aboard an own carrier in the area leaves with its record; not aboard a carrier outside.
func test_a_captive_aboard_an_own_carrier_in_the_area_is_extracted() -> void:
	var world: World = _world()
	for id: int in [6, 8]:
		var row: int = world.index_of(id)
		world.pass_carrier[world.pass_count] = 4
		world.pass_id[world.pass_count] = id
		world.pass_type[world.pass_count] = world.type_index[row]
		world.pass_hp[world.pass_count] = world.hp[row]
		world.pass_owner[world.pass_count] = 1
		world.pass_count += 1
		world.hp[row] = 0
		world.build_left[row] = Carry.BOARDED
	world.remove_dead()
	_place(world, 4, AWAY)
	_to_check(world)
	assert_int(world.pass_count).is_equal(2)
	assert_array(_states(world)).is_equal([0, 0, 0])
	_place(world, 4, HOME)
	_to_check(world)
	assert_int(world.pass_count).is_equal(0)
	assert_array(_states(world)).is_equal([EXTRACTED, 0, EXTRACTED])
	assert_int(world.index_of(4)).is_greater_equal(0)  # The wagon stays.


## A record in an enemy's carrier (the lockup itself, standing in the area) is not extracted.
func test_a_record_held_by_the_enemy_is_not_extracted() -> void:
	var scenario: ScenarioDef = _scenario()
	scenario.mission.triggers = []
	scenario.spawns[3].origin_tile = Vector2i(0, 13)
	var world: World = World.from_scenario(scenario, DetRandom.create(7, DetRandom.STREAM_SIM))
	for _tick: int in 7:
		Sim.step(world, [])
	assert_int(world.pass_count).is_equal(3)
	assert_array(_states(world)).is_equal([0, 0, 0])


## RESCUE 2 counts only the extracted ones and wins when two are out.
func test_rescue_counts_only_extracted_captives() -> void:
	var world: World = _world(_scenario(2))
	_place(world, 6, HOME)
	_to_check(world)  # REMOVE lifts it out before PRODUCTION's check of the same tick.
	assert_int(world.mission_obj_progress[0]).is_equal(1)
	assert_int(world.mission_obj_state[0]).is_equal(MissionObjectiveDef.State.ACTIVE)
	_place(world, 8, HOME)
	_to_check(world)
	assert_int(world.mission_obj_progress[0]).is_equal(2)
	assert_int(world.winner).is_equal(1)


## remove_step does nothing without a site, off a check tick, or after the end.
func test_remove_step_runs_only_on_check_ticks_of_a_world_with_a_site() -> void:
	var world: World = _world()
	_place(world, 7, HOME)
	world.tick = 4
	Mission.remove_step(world)
	assert_int(world.hp[world.index_of(7)]).is_greater(0)
	world.tick = 6
	world.match_end_tick = 5
	Mission.remove_step(world)
	assert_int(world.hp[world.index_of(7)]).is_greater(0)
	world.match_end_tick = 0
	Mission.remove_step(world)
	assert_int(world.build_left[world.index_of(7)]).is_equal(Mission.EXTRACTED)
	var plain: World = World.from_scenario(Rig.scenario(), DetRandom.create(7, 1))
	plain.tick = 0
	Mission.remove_step(plain)  # A mission with no site: nothing to do, no error.
	assert_int(plain.unit_count()).is_greater(0)


func test_the_data_rules_of_extraction_and_rescue() -> void:
	var breaks: Dictionary = {
		"no area": func(s: ScenarioDef) -> void: s.mission.captives[0].extraction = &"",
		"none": func(s: ScenarioDef) -> void: s.mission.objectives[0].count = 0,
		"more": func(s: ScenarioDef) -> void: s.mission.objectives[0].count = 4,
		"no site": func(s: ScenarioDef) -> void: s.mission.objectives[0].site = &"",
	}
	assert_array(MissionRules.problems(_scenario(3))).is_empty()
	for name: String in breaks:
		var scenario: ScenarioDef = _scenario(2)
		(breaks[name] as Callable).call(scenario)
		(
			assert_bool(MissionRules.problems(scenario).is_empty())
			. override_failure_message(name)
			. is_false()
		)


## The crew walks home and is lifted out: the same hash under both implementations.
func test_both_implementations_lift_the_crew_out_to_the_same_hash(
	impl: int, _test_parameters := _both()
) -> void:
	var hashes: Array[int] = []
	for run: int in [SimImpls.Impl.GDSCRIPT, impl]:
		var world: World = World.from_scenario(_scenario(3), DetRandom.create(9, 1))
		assert_array(SimImpls.use(world, run)).is_empty()
		_walk(world, func(commands: Array[Command]) -> void: Sim.step(world, commands))
		assert_int(world.winner).is_equal(1)
		hashes.append(world.state_hash())
	assert_int(hashes[1]).is_equal(hashes[0])


## A rescue replays to the same hash; so does the P701 rig (a mission with no site), whose hash
## remove_step leaves as it was.
func test_a_rescue_and_a_mission_with_no_site_replay_to_the_same_hash() -> void:
	for scenario: ScenarioDef in [_scenario(3), Rig.scenario()]:
		var world: World = World.from_scenario(scenario, DetRandom.create(5, 1))
		var loop: MatchLoop = MatchLoop.create(scenario, "res://extraction", 5, world)
		_walk(world, func(commands: Array[Command]) -> void: loop.step(world, commands))
		loop.replay.finish(world)
		var fresh: World = World.from_scenario(scenario, DetRandom.create(5, 1))
		assert_int(Replay.play(loop.replay, fresh, world.tick)).is_equal(Replay.PLAY_MATCHED)
		assert_int(fresh.state_hash()).is_equal(loop.replay.final_hash)


## 400 ticks; at tick 30 the crew (ids 6 to 8) is sent home.
func _walk(world: World, step: Callable) -> void:
	for tick: int in 400:
		var commands: Array[Command] = []
		if tick == 30 and world.mission_site_freed.size() > 0:
			commands.append(Command.move(1, PackedInt32Array([6, 7, 8]), 1500, 14500))
		for command: Command in commands:
			command.tick = world.tick
		step.call(commands)
		if world.match_end_tick > 0:
			return
