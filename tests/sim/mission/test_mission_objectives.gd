extends GdUnitTestSuite
## The mission's objectives and end (plan row P702, ADR 0056 sections 2 and 4): the ten kinds of
## revision 1 on the P701 rig (16 x 16; player 1's barracks id 1 and rifles 2 and 3 in `force`,
## player 2's light tanks 4 to 6 in `guards` and power plant 7 in `target`; areas `yard`, tiles 9 to
## 11 by 9 to 10, and `home`, tile 0,0), with the rig's objectives replaced and no trigger. The
## kinds are driven through `Mission.check` on hand-set positions and hit points; the cadence, the
## end and the dropped Commands through `Sim.step`. Numbers are literals.

const Rig: GDScript = preload("res://tests/sim/mission/mission_rig.gd")
const SimImpls: GDScript = preload("res://tests/sim/support/sim_impls.gd")
const KIND: Dictionary = MissionObjectiveDef.Kind
const ACTIVE: int = MissionObjectiveDef.State.ACTIVE
const DONE: int = MissionObjectiveDef.State.DONE
const FAILED: int = MissionObjectiveDef.State.FAILED
const HIDDEN: int = MissionObjectiveDef.State.HIDDEN
const PRIMARY: int = MissionObjectiveDef.Role.PRIMARY
const BONUS: int = MissionObjectiveDef.Role.BONUS
const FAIL: int = MissionObjectiveDef.Role.FAIL

## The GDScript run's final hash, taken once for the suite.
var _reference: String = ""


func _both() -> Array[Array]:
	return SimImpls.CASES.duplicate(true)


## A check runs on the multiples of the period only, tick 0 included: SURVIVE 4 with a period of 3
## is done on tick 6's check, and the win stamps tick 7, beats player 2 and wins for player 1.
func test_a_check_runs_only_on_the_multiples_of_the_period() -> void:
	var world: World = _world([_def(KIND.SURVIVE, PRIMARY, {"ticks": 4})], 3)
	for tick: int in 6:
		Sim.step(world, [])
		assert_int(world.mission_obj_state[0]).override_failure_message(str(tick)).is_equal(ACTIVE)
	assert_int(world.mission_obj_progress[0]).is_equal(3)
	Sim.step(world, [])
	assert_array([world.mission_obj_state[0], world.mission_obj_progress[0]]).is_equal([DONE, 4])
	assert_array([world.match_end_tick, world.winner]).is_equal([7, 1])
	assert_array(world.defeated_tick).is_equal([0, 0, 7])


## After a mission's end every Command is dropped, and `Outcome.run` changes nothing more.
func test_a_mission_win_drops_every_later_command() -> void:
	var world: World = _world([_def(KIND.SURVIVE, PRIMARY, {})], 1)
	Sim.step(world, [])
	assert_int(world.match_end_tick).is_equal(1)
	var order: Command = Command.move(1, PackedInt32Array([2]), 500, 500)
	order.tick = world.tick
	var dropped: int = world.dropped_commands
	Sim.step(world, [order])
	assert_int(world.dropped_commands).is_equal(dropped + 1)
	assert_array([world.match_end_tick, world.winner]).is_equal([1, 1])


func test_destroy_group_and_destroy_all_count_what_is_left() -> void:
	var group: MissionObjectiveDef = _def(KIND.DESTROY_GROUP, PRIMARY, {"group": &"target"})
	var buildings: MissionObjectiveDef = _def(KIND.DESTROY_ALL, PRIMARY, {"owner": 2})
	buildings.buildings_only = true
	var yard: MissionObjectiveDef = _def(KIND.DESTROY_ALL, PRIMARY, {"owner": 2, "area": &"yard"})
	var world: World = _world([group, buildings, yard], 1)
	_place(world, 4, Vector2i(9, 9))
	_place(world, 5, Vector2i(11, 10))
	_place(world, 6, Vector2i(12, 10))
	world.pos_x[world.index_of(6)] = 12000  # The first milli-tile past the yard's last column.
	Mission.check(world)
	assert_array(world.mission_obj_progress).is_equal([1, 1, 2])
	_kill(world, 7)
	_kill(world, 4)
	Mission.check(world)
	assert_array(world.mission_obj_progress).is_equal([0, 0, 1])
	assert_array(world.mission_obj_state).is_equal([DONE, DONE, ACTIVE])  # The tanks are units.
	_kill(world, 5)
	Mission.check(world)
	assert_array(world.mission_obj_state).is_equal([DONE, DONE, DONE])  # Tank 6 stands outside.


func test_survive_is_done_at_its_tick_and_time_limit_fails_one_tick_after() -> void:
	var survive: MissionObjectiveDef = _def(KIND.SURVIVE, BONUS, {"ticks": 30})
	var limit: MissionObjectiveDef = _def(KIND.TIME_LIMIT, FAIL, {"ticks": 30})
	var world: World = _world([survive, limit], 1)
	world.tick = 29
	Mission.check(world)
	assert_array(world.mission_obj_state).is_equal([ACTIVE, ACTIVE])
	world.tick = 30
	Mission.check(world)
	assert_array(world.mission_obj_state).is_equal([DONE, ACTIVE])
	assert_int(world.match_end_tick).is_equal(0)  # A BONUS done ends nothing.
	world.tick = 31
	Mission.check(world)
	assert_array([world.mission_obj_state[1], world.mission_obj_progress[1]]).is_equal([FAILED, 30])
	assert_array([world.match_end_tick, world.winner]).is_equal([32, 2])
	assert_array(world.defeated_tick).is_equal([0, 32, 0])


## HOLD_AREA, CONSECUTIVE: held adds the period, contested pauses, the enemy's alone and nobody's
## set it back to 0. Without CONSECUTIVE only the held checks count.
func test_hold_area_pauses_when_contested_and_resets_in_a_row_only() -> void:
	var steps: Array[Vector2i] = [Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(1, 0)]
	steps.append_array([Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 0), Vector2i(1, 0)])
	var expected: Dictionary = {
		true: [5, 5, 0, 5, 0, 5, 10, 15], false: [5, 5, 5, 10, 10, 15, 20, 20]
	}
	for in_a_row: bool in [true, false]:
		var hold: MissionObjectiveDef = _def(KIND.HOLD_AREA, PRIMARY, {"area": &"yard"})
		hold.ticks = 20
		hold.consecutive = in_a_row
		var world: World = _area_world([hold], 5)
		var seen: Array = []
		for step: Vector2i in steps:
			_hold_step(world, step)
			seen.append(world.mission_obj_progress[0])
		assert_array(seen).override_failure_message(str(in_a_row)).is_equal(expected[in_a_row])
		assert_int(world.mission_obj_state[0]).is_equal(ACTIVE if in_a_row else DONE)


## AREA_LOST fails once an enemy has held the area for its ticks in a row; the loss wins for 2.
func test_area_lost_fails_after_an_enemy_holds_the_area_in_a_row() -> void:
	var lost: MissionObjectiveDef = _def(KIND.AREA_LOST, FAIL, {"area": &"yard", "ticks": 10})
	var world: World = _area_world([lost, _def(KIND.SURVIVE, PRIMARY, {"ticks": 99})], 5)
	var seen: Array = []
	for step: Vector2i in [Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, 0), Vector2i(0, 1)]:
		_hold_step(world, step)
		seen.append(world.mission_obj_progress[0])
	_hold_step(world, Vector2i(0, 1))
	seen.append(world.mission_obj_progress[0])
	assert_array(seen).is_equal([5, 5, 0, 5, 10])
	assert_array([world.mission_obj_state[0], world.winner]).is_equal([FAILED, 2])


func test_reach_area_counts_a_groups_living_rows_or_the_own_rows_of_a_type() -> void:
	var group: MissionObjectiveDef = _def(KIND.REACH_AREA, PRIMARY, {"area": &"home"})
	group.group = &"force"
	group.count = 2
	var type: MissionObjectiveDef = _def(KIND.REACH_AREA, PRIMARY, {"area": &"yard"})
	type.unit_type = &"light_tank"  # Player 2's type: only the local player's own rows count.
	type.count = 1
	var world: World = _world([group, type], 1)
	_place(world, 2, Vector2i(0, 0))
	_place(world, 4, Vector2i(10, 10))
	Mission.check(world)
	assert_array(world.mission_obj_progress).is_equal([1, 0])
	_place(world, 3, Vector2i(0, 0))
	world.add_unit(1, world.type_ids.find(&"light_tank"), 9500, 9500)
	Mission.check(world)
	assert_array(world.mission_obj_progress).is_equal([2, 1])
	assert_array(world.mission_obj_state).is_equal([DONE, DONE])


## COLLECT counts the harvest since its start (the total at `activate`); BUILD counts complete rows.
func test_collect_counts_from_its_start_and_build_counts_complete_rows() -> void:
	var collect: MissionObjectiveDef = _def(KIND.COLLECT, PRIMARY, {"amount": 100})
	collect.starts_hidden = true
	var build: MissionObjectiveDef = _def(KIND.BUILD, PRIMARY, {"count": 2})
	build.unit_type = &"barracks"
	var world: World = _world([collect, build], 1)
	world.stat_harvested[1] = 70
	world.tick = 12
	Mission.check(world)
	assert_array(world.mission_obj_state).is_equal([HIDDEN, ACTIVE])
	Mission.activate(world, 0)
	assert_array([world.mission_obj_start[0], world.mission_obj_progress[0]]).is_equal([70, 0])
	world.stat_harvested[1] = 169
	var site: int = world.add_building(1, world.type_ids.find(&"barracks"), 5, 12)
	world.build_left[world.index_of(site)] = 40
	Mission.check(world)
	assert_array(world.mission_obj_progress).is_equal([99, 1])
	world.stat_harvested[1] = 170
	world.build_left[world.index_of(site)] = 0
	Mission.check(world)
	assert_array(world.mission_obj_progress).is_equal([100, 2])
	assert_array(world.mission_obj_state).is_equal([DONE, DONE])
	assert_int(world.winner).is_equal(1)


## KEEP_GROUP counts an EXTRACTED member as alive; when it fails on the check that also completes
## the last primary, the loss comes first.
func test_keep_group_fails_below_its_count_and_a_loss_comes_before_a_win() -> void:
	var keep: MissionObjectiveDef = _def(KIND.KEEP_GROUP, FAIL, {"group": &"force", "count": 2})
	var world: World = _world([keep, _def(KIND.SURVIVE, PRIMARY, {"ticks": 9})], 1)
	_kill(world, 2)
	world.mission_member_state[0] = MissionGroupDef.MemberState.EXTRACTED
	world.tick = 3
	Mission.check(world)
	assert_array([world.mission_obj_state[0], world.mission_obj_progress[0]]).is_equal([ACTIVE, 2])
	world.mission_member_state[0] = MissionGroupDef.MemberState.LIVE
	world.tick = 9
	Mission.check(world)
	assert_array(world.mission_obj_state).is_equal([FAILED, DONE])
	assert_array([world.match_end_tick, world.winner]).is_equal([10, 2])


## A BONUS never ends the match, done or failed; a hidden primary holds the win until it is
## activated and done.
func test_a_bonus_never_ends_the_match_and_a_hidden_primary_holds_the_win() -> void:
	var bonus: MissionObjectiveDef = _def(KIND.KEEP_GROUP, BONUS, {"group": &"force", "count": 2})
	var hidden: MissionObjectiveDef = _def(KIND.SURVIVE, PRIMARY, {"ticks": 4})
	hidden.starts_hidden = true
	var world: World = _world([bonus, hidden, _def(KIND.SURVIVE, PRIMARY, {})], 1)
	_kill(world, 3)
	world.tick = 2
	Mission.check(world)
	assert_array(world.mission_obj_state).is_equal([FAILED, HIDDEN, DONE])
	assert_int(world.match_end_tick).is_equal(0)
	Mission.activate(world, 1)
	assert_int(world.mission_obj_start[1]).is_equal(2)
	world.tick = 5
	Mission.check(world)
	assert_int(world.match_end_tick).is_equal(0)
	world.tick = 6
	Mission.check(world)
	assert_array([world.mission_obj_state[1], world.match_end_tick, world.winner]).is_equal(
		[DONE, 7, 1]
	)


## The seam of ADR 0056 section 10: the row pass costs one comparison per row and area and per row
## and counting objective, a group objective one per filled member slot; no pass without an
## objective that needs it.
func test_a_check_costs_the_rows_by_areas_and_counters_plus_the_members() -> void:
	var defs: Array[MissionObjectiveDef] = [_def(KIND.DESTROY_ALL, PRIMARY, {"owner": 2})]
	defs.append(_def(KIND.HOLD_AREA, PRIMARY, {"area": &"yard", "ticks": 99}))
	defs.append(_def(KIND.DESTROY_GROUP, PRIMARY, {"group": &"guards"}))
	defs.append(_def(KIND.KEEP_GROUP, FAIL, {"group": &"force", "count": 1}))
	var world: World = _world(defs, 1)
	assert_int(world.unit_count()).is_equal(7)
	assert_int(Mission.check(world)).is_equal(7 * (2 + 1) + 3 + 2)
	assert_int(Mission.check(_world([_def(KIND.SURVIVE, PRIMARY, {"ticks": 9})], 1))).is_equal(0)


## Mission is GDScript only: both implementations step a mission to the same hash and the same end.
func test_both_implementations_end_a_mission_on_the_same_hash(
	impl: int, _test_parameters := _both()
) -> void:
	var keep: MissionObjectiveDef = _def(KIND.KEEP_GROUP, FAIL, {"group": &"force", "count": 2})
	var world: World = _world([keep, _def(KIND.SURVIVE, PRIMARY, {"ticks": 90})], 3)
	assert_array(SimImpls.use(world, impl)).is_empty()
	var order: Command = Command.attack_move(2, PackedInt32Array([4, 5, 6]), 2500, 5500)
	order.tick = 0
	Sim.step(world, [order])
	for _tick: int in 120:
		Sim.step(world, [])
	assert_int(world.match_end_tick).is_greater(0)
	assert_str(World.hash_hex(world.state_hash())).is_equal(_reference_hash())


func _reference_hash() -> String:
	if _reference.is_empty():
		var keep: MissionObjectiveDef = _def(KIND.KEEP_GROUP, FAIL, {"group": &"force", "count": 2})
		var world: World = _world([keep, _def(KIND.SURVIVE, PRIMARY, {"ticks": 90})], 3)
		var order: Command = Command.attack_move(2, PackedInt32Array([4, 5, 6]), 2500, 5500)
		order.tick = 0
		Sim.step(world, [order])
		for _tick: int in 120:
			Sim.step(world, [])
		_reference = World.hash_hex(world.state_hash())
	return _reference


## The rig with `objectives`, no trigger and a check every `period` ticks, loaded (no problem).
func _world(objectives: Array[MissionObjectiveDef], period: int) -> World:
	var scenario: ScenarioDef = Rig.scenario()
	for at: int in objectives.size():
		objectives[at].id = StringName("o%d" % at)  # Unique ids, whatever the kinds.
	scenario.mission.objectives = objectives
	scenario.mission.triggers = []
	scenario.mission.check_period_ticks = period
	assert_array(MissionRules.problems(scenario)).is_empty()
	return World.from_scenario(scenario, DetRandom.create(7, DetRandom.STREAM_SIM))


## `_world` with tanks 5 and 6 moved out of the yard, where they spawn.
func _area_world(objectives: Array[MissionObjectiveDef], period: int) -> World:
	var world: World = _world(objectives, period)
	_place(world, 5, Vector2i(14, 3))
	_place(world, 6, Vector2i(14, 4))
	return world


## One area check with rifle 2 in the yard when `step.x` is 1 and tank 4 in it when `step.y` is 1.
func _hold_step(world: World, step: Vector2i) -> void:
	_place(world, 2, Vector2i(10, 9) if step.x == 1 else Vector2i(2, 2))
	_place(world, 4, Vector2i(11, 10) if step.y == 1 else Vector2i(14, 2))
	Mission.check(world)


func _def(kind: int, role: int, fields: Dictionary) -> MissionObjectiveDef:
	var def: MissionObjectiveDef = Rig.objective(StringName("o%d" % kind), kind)
	def.role = role
	for field: String in fields:
		def.set(field, fields[field])
	return def


func _place(world: World, id: int, tile: Vector2i) -> void:
	var row: int = world.index_of(id)
	world.pos_x[row] = tile.x * 1000 + 500
	world.pos_y[row] = tile.y * 1000 + 500


func _kill(world: World, id: int) -> void:
	world.hp[world.index_of(id)] = 0
