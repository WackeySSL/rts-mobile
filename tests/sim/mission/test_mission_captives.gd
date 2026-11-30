extends GdUnitTestSuite
## Captives held and freed (plan row P720, ADR 0056 section 6). 16 x 16 open grass: player 1 (local)
## with a barracks at (1, 1) and two rifle squads in `force` at (2, 5); player 2 with a 2 x 2 lockup
## (no tab, 3 slots, ejects at 50 %, 1000 hp) at (10, 10) in group `hold` and two light tanks in
## `guards` at (13, 2). Site `cells` holds three rifle squads of player 1 for group `crew`, freed
## by `release` (GUARDS and BREACH at 40 % by default); its yard is tiles 9..12 x 12, its muster
## tile (5, 13), its extraction area `home`. A long SURVIVE keeps the match going. Conditions are
## set by hand and run through `Mission.check`; the rest goes through `Sim.step`.

const Rig: GDScript = preload("res://tests/sim/mission/mission_rig.gd")
const SimImpls: GDScript = preload("res://tests/sim/support/sim_impls.gd")
const GUARDS: int = MissionCaptiveDef.Release.GUARDS
const BREACH: int = MissionCaptiveDef.Release.BREACH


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
	def.carry_eject_percent = 50
	return def


func _scenario(release: int = GUARDS | BREACH) -> ScenarioDef:
	var scenario: ScenarioDef = ScenarioDef.new()
	scenario.map_size_tiles = Vector2i(16, 16)
	scenario.rules = load(Rig.RULES) as RulesDef
	scenario.player_count = 2
	var lockup: SpawnDef = Rig.spawn(2, Rig.BARRACKS, 1, Vector2i(10, 10), &"hold")
	lockup.unit = _lockup()
	scenario.spawns = [
		Rig.spawn(1, Rig.BARRACKS, 1, Vector2i(1, 1), &""),
		Rig.spawn(1, Rig.RIFLE, 2, Vector2i(2, 5), &"force"),
		lockup,
		Rig.spawn(2, Rig.TANK, 2, Vector2i(13, 2), &"guards"),
	]
	var mission: MissionRulesDef = MissionRulesDef.new()
	mission.check_period_ticks = 3
	mission.areas = [
		Rig.area(&"yard", Vector2i(9, 12), Vector2i(4, 1)), Rig.area(&"home", Vector2i.ZERO)
	]
	mission.groups = [
		Rig.group(&"force", 1, 0),
		Rig.group(&"hold", 2, 0),
		Rig.group(&"guards", 2, 0),
		Rig.group(&"crew", 1, 0),
	]
	var site: MissionCaptiveDef = MissionCaptiveDef.new()
	site.id = &"cells"
	site.unit_type = &"rifle_squad"
	site.count = 3
	site.holding_group = &"hold"
	site.guard_group = &"guards"
	site.yard = &"yard"
	site.muster_tile = Vector2i(5, 13)
	site.release = release
	site.breach_percent = 40
	site.extraction = &"home"
	site.group = &"crew"
	mission.captives = [site]
	var survive: MissionObjectiveDef = Rig.objective(&"last", MissionObjectiveDef.Kind.SURVIVE)
	survive.ticks = 9999
	mission.objectives = [survive]
	scenario.mission = mission
	return scenario


func _world(scenario: ScenarioDef = _scenario()) -> World:
	assert_array(MissionRules.problems(scenario)).is_empty()
	return World.from_scenario(scenario, DetRandom.create(7, DetRandom.STREAM_SIM))


func _hold_id(world: World) -> int:
	return Mission.holding_id(world, 0)


func _place(world: World, id: int, tile: Vector2i) -> void:
	var row: int = world.index_of(id)
	world.pos_x[row] = tile.x * 1000 + 500
	world.pos_y[row] = tile.y * 1000 + 500


func _kill_guards(world: World) -> void:
	for row: int in world.unit_count():
		if world.owner[row] == 2 and world.type_ids[world.type_index[row]] == &"light_tank":
			world.hp[row] = 0


## The ids of the crew group's members.
func _crew(world: World) -> Array[int]:
	var first: int = world.mission_groups[3 * Mission.GROUP + MissionLoad.Group.FIRST]
	var ids: Array[int] = []
	for slot: int in world.mission_group_size[3]:
		ids.append(world.mission_member_id[first + slot])
	return ids


func test_the_captives_are_records_of_the_local_player_in_the_lockup() -> void:
	var world: World = _world()
	var rows: int = world.unit_count()
	assert_int(world.pass_count).is_equal(3)
	assert_array(_crew(world)).is_equal(Array(world.pass_id.slice(0, 3)))
	for at: int in 3:
		assert_int(world.pass_carrier[at]).is_equal(_hold_id(world))
		assert_int(world.pass_owner[at]).is_equal(1)
		assert_int(world.pass_hp[at]).is_equal(world.type_max_hp[world.pass_type[at]])
		assert_int(world.index_of(world.pass_id[at])).is_equal(-1)  # No row: not seen, not shot.
	assert_int(world.next_id).is_equal(world.pass_id[2] + 1)
	assert_int(Carry.passengers_of(world, 1)).is_equal(3)  # They count toward the unit cap.
	assert_int(Mission.alive_members(world, 3, -1)).is_equal(3)
	assert_array(Array(world.mission_site_freed)).is_equal([-1])
	for _tick: int in 9:
		Sim.step(world, [])
	assert_int(world.unit_count()).is_equal(rows)
	assert_int(world.pass_count).is_equal(3)


func test_neither_side_loads_or_unloads_the_lockup() -> void:
	var world: World = _world()
	var tanks: PackedInt32Array = PackedInt32Array()
	for row: int in world.unit_count():
		if world.owner[row] == 2 and world.type_foot_w[world.type_index[row]] == 0:
			tanks.append(world.unit_id[row])
	var hold: int = _hold_id(world)
	assert_bool(Carry.apply_load(world, Command.board(2, tanks, hold))).is_false()
	(
		assert_bool(Carry.apply_unload(world, Command.unload(2, PackedInt32Array([hold]), 0, 0)))
		. is_false()
	)
	(
		assert_bool(Carry.apply_unload(world, Command.unload(1, PackedInt32Array([hold]), 0, 0)))
		. is_false()
	)
	assert_int(world.pass_count).is_equal(3)


## GUARDS: a living guard, or nobody of player 1 in the yard, keeps them inside.
func test_guards_frees_only_with_the_guards_dead_and_an_own_unit_in_the_yard() -> void:
	var world: World = _world(_scenario(GUARDS))
	_place(world, 2, Vector2i(10, 12))
	Mission.check(world)
	assert_int(world.pass_count).is_equal(3)  # Both guards live.
	world.hp[world.index_of(5)] = 0
	Mission.check(world)
	assert_int(world.pass_count).is_equal(3)  # One guard lives.
	_place(world, 2, Vector2i(10, 13))
	_kill_guards(world)
	Mission.check(world)
	assert_int(world.pass_count).is_equal(3)  # Nobody in the yard.
	_place(world, 2, Vector2i(12, 12))
	world.tick = 6
	Mission.check(world)
	assert_int(world.pass_count).is_equal(0)
	assert_array(Array(world.mission_site_freed)).is_equal([6])
	for id: int in _crew(world):
		var row: int = world.index_of(id)
		assert_int(row).is_greater_equal(0)
		assert_int(world.owner[row]).is_equal(1)
		assert_int(world.hp[row]).is_equal(world.type_max_hp[world.type_index[row]])
		assert_int(world.order[row]).is_equal(World.Order.MOVE)
		var goal: Vector2i = Vector2i(world.goal_x[row], world.goal_y[row])
		assert_int(goal.distance_squared_to(Vector2i(5500, 13500))).is_less(2000 * 2000)
	assert_int(Mission.alive_members(world, 3, -1)).is_equal(3)


## BREACH at 40 % of 1000 hp: 401 keeps them, 400 frees them.
func test_breach_frees_at_the_percent_and_not_one_hp_above() -> void:
	var world: World = _world(_scenario(BREACH))
	var row: int = world.index_of(_hold_id(world))
	world.hp[row] = 401
	Mission.check(world)
	assert_int(world.pass_count).is_equal(3)
	world.hp[world.index_of(_hold_id(world))] = 400
	Mission.check(world)
	assert_int(world.pass_count).is_equal(0)
	assert_int(world.mission_site_freed[0]).is_equal(0)


## A lockup that goes from full hp to 0 at once ejects them through Carry.perish at its 50 %.
func test_a_lockup_killed_in_one_hit_ejects_them_at_its_eject_percent() -> void:
	var world: World = _world(_scenario(GUARDS))
	world.hp[world.index_of(_hold_id(world))] = 0
	Sim.step(world, [])
	assert_int(world.pass_count).is_equal(0)
	assert_int(world.index_of(_hold_id(world))).is_equal(-1)
	for id: int in _crew(world):
		var row: int = world.index_of(id)
		assert_int(world.hp[row]).is_equal(world.type_max_hp[world.type_index[row]] / 2)
	assert_int(world.mission_site_freed[0]).is_equal(-1)
	assert_int(Mission.alive_members(world, 3, -1)).is_equal(3)


## No free cell in reach: they stay inside, freed, and come out on a later check.
func test_a_captive_with_no_cell_comes_out_on_a_later_check() -> void:
	var world: World = _world(_scenario(BREACH))
	world.hp[world.index_of(_hold_id(world))] = 300
	world.unload_reach_tiles = 0
	Mission.check(world)
	assert_int(world.pass_count).is_equal(3)
	assert_int(world.mission_site_freed[0]).is_equal(0)
	world.unload_reach_tiles = 2
	world.hp[world.index_of(_hold_id(world))] = 1000  # Mended: a freed site stays freed.
	world.tick = 3
	Mission.check(world)
	assert_int(world.pass_count).is_equal(0)
	assert_int(world.mission_site_freed[0]).is_equal(0)


## RELEASE frees them whatever the bits say (none here); a later CAPTIVES_FREED trigger holds on
## the same check, and not before.
func test_release_frees_them_and_captives_freed_holds_after() -> void:
	var scenario: ScenarioDef = _scenario(0)
	var freed: MissionTriggerDef = MissionTriggerDef.new()
	freed.id = &"freed"
	freed.condition = MissionTriggerDef.Condition.CAPTIVES_FREED
	freed.site = &"cells"
	var flag: MissionActionDef = MissionActionDef.new()
	flag.kind = MissionActionDef.Kind.SET_FLAG
	flag.index = 2
	flag.value = 1
	freed.actions = [flag]
	var open: MissionTriggerDef = MissionTriggerDef.new()
	open.id = &"open"
	open.condition = MissionTriggerDef.Condition.FLAG
	open.flag = 5
	var release: MissionActionDef = MissionActionDef.new()
	release.kind = MissionActionDef.Kind.RELEASE
	release.site = &"cells"
	open.actions = [release]
	scenario.mission.triggers = [open, freed]
	var world: World = _world(scenario)
	Mission.check(world)
	assert_int(world.pass_count).is_equal(3)
	assert_int(world.mission_flags[2]).is_equal(0)
	var hold: int = _hold_id(world)
	world.pass_carrier[0] = 999  # One left inside is not freed either.
	world.pass_carrier[1] = 999
	Mission.check(world)
	assert_int(world.mission_flags[2]).is_equal(0)
	world.pass_carrier[0] = hold
	world.pass_carrier[1] = hold
	world.mission_flags[5] = 1
	world.tick = 3
	Mission.check(world)
	assert_int(world.pass_count).is_equal(0)
	assert_int(world.mission_site_freed[0]).is_equal(3)
	assert_int(world.mission_flags[2]).is_equal(1)


## KEEP_GROUP on the crew counts the held records, then the freed rows; one dead row fails it.
func test_keep_group_counts_held_and_freed_captives() -> void:
	var scenario: ScenarioDef = _scenario(BREACH)
	var keep: MissionObjectiveDef = Rig.objective(&"keep", MissionObjectiveDef.Kind.KEEP_GROUP)
	keep.role = MissionObjectiveDef.Role.FAIL
	keep.group = &"crew"
	keep.count = 3
	scenario.mission.objectives.append(keep)
	var world: World = _world(scenario)
	Mission.check(world)
	assert_int(world.mission_obj_progress[1]).is_equal(3)
	assert_int(world.mission_obj_state[1]).is_equal(MissionObjectiveDef.State.ACTIVE)
	world.hp[world.index_of(_hold_id(world))] = 100
	world.tick = 3
	Mission.check(world)
	assert_int(world.mission_obj_progress[1]).is_equal(3)
	assert_int(world.mission_obj_state[1]).is_equal(MissionObjectiveDef.State.ACTIVE)
	world.hp[world.index_of(_crew(world)[1])] = 0
	world.tick = 6
	Mission.check(world)
	assert_int(world.mission_obj_state[1]).is_equal(MissionObjectiveDef.State.FAILED)
	Sim.step(world, [])  # REMOVE takes the dead row: neither a row nor a record is dead.
	assert_int(world.index_of(_crew(world)[1])).is_equal(-1)
	assert_int(Mission.alive_members(world, 3, -1)).is_equal(2)


## Each broken rule is reported; the suite's own scenario has none.
func test_the_data_rules_of_a_site() -> void:
	var breaks: Dictionary = {
		"count": func(s: ScenarioDef) -> void: s.mission.captives[0].count = 0,
		"enemy crew": func(s: ScenarioDef) -> void: s.mission.captives[0].group = &"guards",
		"no yard": func(s: ScenarioDef) -> void: s.mission.captives[0].yard = &"",
		"bits": func(s: ScenarioDef) -> void: s.mission.captives[0].release = 4,
		"percent": func(s: ScenarioDef) -> void: s.mission.captives[0].breach_percent = 9,
		"muster": func(s: ScenarioDef) -> void: s.mission.captives[0].muster_tile = Vector2i(16, 0),
		"slots": func(s: ScenarioDef) -> void: s.spawns[2].unit.carry_slots = 2,
		"producer": func(s: ScenarioDef) -> void: s.spawns[2].unit.produces = World.Tab.INFANTRY,
		"own lockup": func(s: ScenarioDef) -> void: s.mission.groups[1].owner = 1,
		"cap": func(s: ScenarioDef) -> void: _rules(s).passenger_cap = 2,
		"reach": func(s: ScenarioDef) -> void: _rules(s).unload_reach_tiles = 0,
		"release": func(s: ScenarioDef) -> void: _add_release(s, &"nowhere"),
		"freed": func(s: ScenarioDef) -> void: _add_freed(s, &""),
		"objective": func(s: ScenarioDef) -> void: s.mission.objectives[0].site = &"nowhere",
	}
	assert_array(MissionRules.problems(_scenario())).is_empty()
	for edge: Array in [[10, 2], [90, 1]]:  # The percent's ends; a reach of 1 clears 2 x 2.
		var fine: ScenarioDef = _scenario()
		fine.mission.captives[0].breach_percent = edge[0]
		_rules(fine).unload_reach_tiles = edge[1]
		assert_array(MissionRules.problems(fine)).is_empty()
	for name: String in breaks:
		var scenario: ScenarioDef = _scenario()
		(breaks[name] as Callable).call(scenario)
		(
			assert_bool(MissionRules.problems(scenario).is_empty())
			. override_failure_message(name)
			. is_false()
		)


func _rules(scenario: ScenarioDef) -> RulesDef:
	scenario.rules = scenario.rules.duplicate() as RulesDef
	return scenario.rules


func _add_release(scenario: ScenarioDef, site: StringName) -> void:
	var trigger: MissionTriggerDef = MissionTriggerDef.new()
	trigger.id = &"t"
	var action: MissionActionDef = MissionActionDef.new()
	action.kind = MissionActionDef.Kind.RELEASE
	action.site = site
	trigger.actions = [action]
	scenario.mission.triggers = [trigger]


func _add_freed(scenario: ScenarioDef, site: StringName) -> void:
	var trigger: MissionTriggerDef = MissionTriggerDef.new()
	trigger.id = &"t"
	trigger.condition = MissionTriggerDef.Condition.CAPTIVES_FREED
	trigger.site = site
	scenario.mission.triggers = [trigger]


## A RELEASE at tick 15 and the walk to the muster tile: the same hash under both implementations,
## and a replay of it matches.
func test_both_implementations_free_and_walk_the_crew_to_the_same_hash(
	impl: int, _test_parameters := _both()
) -> void:
	var hashes: Array[int] = []
	for run: int in [SimImpls.Impl.GDSCRIPT, impl]:
		var world: World = World.from_scenario(_timed(), DetRandom.create(9, DetRandom.STREAM_SIM))
		assert_array(SimImpls.use(world, run)).is_empty()
		for _tick: int in 60:
			Sim.step(world, [])
		assert_int(world.pass_count).is_equal(0)
		hashes.append(world.state_hash())
	assert_int(hashes[1]).is_equal(hashes[0])


func test_a_release_replays_to_the_same_hash() -> void:
	var scenario: ScenarioDef = _timed()
	var world: World = World.from_scenario(scenario, DetRandom.create(5, DetRandom.STREAM_SIM))
	var loop: MatchLoop = MatchLoop.create(scenario, "res://captives", 5, world)
	var queued: Array[Command] = []
	for _tick: int in 60:
		loop.step(world, queued)
	loop.replay.finish(world)
	assert_int(world.mission_site_freed[0]).is_equal(15)
	var fresh: World = World.from_scenario(_timed(), DetRandom.create(5, DetRandom.STREAM_SIM))
	assert_int(Replay.play(loop.replay, fresh, 60)).is_equal(Replay.PLAY_MATCHED)
	assert_int(fresh.state_hash()).is_equal(loop.replay.final_hash)


## The suite's scenario with no release bits and a TICK 15 trigger that releases the site.
func _timed() -> ScenarioDef:
	var scenario: ScenarioDef = _scenario(0)
	var trigger: MissionTriggerDef = MissionTriggerDef.new()
	trigger.id = &"t"
	trigger.tick = 15
	var action: MissionActionDef = MissionActionDef.new()
	action.kind = MissionActionDef.Kind.RELEASE
	action.site = &"cells"
	trigger.actions = [action]
	scenario.mission.triggers = [trigger]
	return scenario
