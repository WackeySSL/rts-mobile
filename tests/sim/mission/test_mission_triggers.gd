extends GdUnitTestSuite
## The mission's triggers and actions (plan row P703, ADR 0056 section 5) on the P701 rig (player
## 1's barracks id 1 and rifles 2 and 3 in `force`, player 2's light tanks 4 to 6 in `guards` and
## power plant 7 in `target`; areas `yard`, tiles 9 to 11 by 9 to 10, and `home`, tile 0,0), with
## the rig's triggers replaced, five messages, a hidden objective 1 and a long SURVIVE so nothing
## ends by itself. Firing rules go through `Sim.step`, conditions and actions through
## `Mission.check` on hand-set state. Numbers are literals.

const Rig: GDScript = preload("res://tests/sim/mission/mission_rig.gd")
const SimImpls: GDScript = preload("res://tests/sim/support/sim_impls.gd")
const COND: Dictionary = MissionTriggerDef.Condition
const ACT: Dictionary = MissionActionDef.Kind
const ARTILLERY: String = "res://data/units/artillery.tres"


func _both() -> Array[Array]:
	return SimImpls.CASES.duplicate(true)


## Once (repeat 0, whatever `max_fires` says): the first check at or after its tick. Repeat 10,
## max 3: ticks 0, 10 and 20, then never.
func test_a_trigger_fires_once_or_again_after_its_cooldown_up_to_max_fires() -> void:
	var once: MissionTriggerDef = _trigger(COND.TICK, {"tick": 7, "max_fires": 3}, [_flag(0)])
	var again: MissionTriggerDef = _trigger(COND.TICK, {"repeat": 10, "max_fires": 3}, [_say(0)])
	var world: World = _world([once, again], 5)
	for _tick: int in 40:
		Sim.step(world, [])
	assert_array(world.mission_trig_fires).is_equal([1, 3])
	assert_array(world.mission_trig_last).is_equal([10, 20])
	assert_int(world.mission_flags[0]).is_equal(1)
	assert_array(world.mission_msg_id).is_equal([0, 0, 0, -1])
	assert_array(world.mission_msg_tick).is_equal([0, 10, 20, 0])


## `after` waits for the other trigger, in any index order, plus the delay from its fire; with no
## `after` the delay counts from tick 0.
func test_after_waits_for_the_other_trigger_and_its_delay() -> void:
	var later: MissionTriggerDef = _trigger(
		COND.TICK, {"after": &"t1", "delay_ticks": 15}, [_flag(1)]
	)
	var first: MissionTriggerDef = _trigger(COND.TICK, {"tick": 10}, [_flag(2)])
	var plain: MissionTriggerDef = _trigger(COND.TICK, {"delay_ticks": 12}, [_flag(3)])
	var eager: MissionTriggerDef = _trigger(COND.TICK, {"after": &"t1"}, [_flag(4)])
	var world: World = _world([later, first, plain, eager], 5)
	for _tick: int in 30:
		Sim.step(world, [])
	# `eager` (no delay, after t1, which comes before it) fires on t1's own check, not before.
	assert_array(world.mission_trig_last).is_equal([25, 10, 15, 10])


## Each condition of revision 1 at its edge: one trigger that holds and one a step past it.
func test_each_condition_holds_at_its_edge_and_not_one_past_it() -> void:
	var pairs: Array = [
		[COND.AREA_ENTERED, {"player": 2, "area": &"yard", "count": 2}, "count", 3],
		[
			COND.AREA_ENTERED,
			{"player": 1, "area": &"home", "count": 1, "unit_type": &"rifle_squad"},
			"count",
			2
		],
		[COND.GROUP_LOST, {"group": &"force", "count": 1}, "count", 0],
		[
			COND.OBJECTIVE,
			{"objective": &"o0", "objective_state": MissionObjectiveDef.State.DONE},
			"objective_state",
			MissionObjectiveDef.State.FAILED
		],
		[COND.FLAG, {"flag": 15}, "flag", 14],
		[COND.OWN_COUNT, {"player": 1, "unit_type": &"barracks", "count": 1}, "count", 2],
	]
	var triggers: Array[MissionTriggerDef] = []
	for pair: Array in pairs:
		var past: Dictionary = pair[1].duplicate()
		past[pair[2]] = pair[3]
		triggers.append(_trigger(pair[0], pair[1], [_flag(triggers.size())]))
		triggers.append(_trigger(pair[0], past, [_flag(triggers.size())]))
	var world: World = _world(triggers, 1)
	_place(world, 4, Vector2i(9, 9))
	_place(world, 5, Vector2i(11, 10))
	_place(world, 6, Vector2i(12, 10))
	_place(world, 2, Vector2i(0, 0))
	world.hp[world.index_of(3)] = 0
	world.mission_obj_state[0] = MissionObjectiveDef.State.DONE
	world.mission_flags[15] = 1
	var site: int = world.add_building(1, world.type_ids.find(&"barracks"), 5, 12)
	world.build_left[world.index_of(site)] = 40  # A site owns nothing yet.
	Mission.check(world)
	var holds: Array = []
	for at: int in pairs.size() * 2:
		holds.append(world.mission_flags[at])
	assert_array(holds).is_equal([1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0])


## SPAWN places the units from the arrival tile in columns, owned by the group's owner, gives them
## the arrival order and fills the group's next slots; a second fire finds the table full.
func test_spawn_joins_the_group_with_its_order_and_a_full_table_counts_refusals() -> void:
	var wave: MissionActionDef = _action(ACT.SPAWN, {"group": &"guards", "tile": Vector2i(12, 1)})
	wave.target_tile = Vector2i(8, 8)
	wave.order = World.Order.ATTACK_MOVE
	wave.spawns = [Rig.spawn(0, ARTILLERY, 3, Vector2i.ZERO, &"")]
	wave.spawns[0].columns = 2
	var world: World = _world([_trigger(COND.TICK, {"repeat": 1, "max_fires": 2}, [wave])], 1)
	Mission.check(world)
	assert_array(world.unit_id.slice(-3)).is_equal([8, 9, 10])
	var first: int = world.mission_groups[1 * 4 + 2]
	assert_array(world.mission_member_id.slice(first, first + 6)).is_equal([4, 5, 6, 8, 9, 10])
	assert_int(world.mission_group_size[1]).is_equal(6)
	var placed: Array[Vector2i] = []
	for id: int in [8, 9, 10]:
		var row: int = world.index_of(id)
		assert_array([world.owner[row], world.order[row]]).is_equal([2, World.Order.ATTACK_MOVE])
		placed.append(Vector2i(world.pos_x[row], world.pos_y[row]))
	assert_array(placed).is_equal(
		[Vector2i(12500, 1500), Vector2i(13500, 1500), Vector2i(12500, 2500)]
	)
	var refused: int = world.spawn_refused
	world.tick = 1
	Mission.check(world)
	assert_array([world.mission_trig_fires[0], world.spawn_refused]).is_equal([2, refused + 3])
	assert_int(world.unit_count()).is_equal(10)


## ORDER moves the group's living rows; on a dead group it does nothing and still fires.
func test_order_moves_a_living_group_and_a_dead_group_still_fires() -> void:
	var move: MissionActionDef = _action(
		ACT.ORDER, {"group": &"guards", "target_tile": Vector2i(3, 3)}
	)
	var stop: MissionActionDef = _action(ACT.ORDER, {"group": &"target", "order": World.Order.IDLE})
	var world: World = _world([_trigger(COND.TICK, {}, [move, stop])], 1)
	world.hp[world.index_of(6)] = 0
	world.hp[world.index_of(7)] = 0
	Mission.check(world)
	assert_int(world.mission_trig_fires[0]).is_equal(1)
	for id: int in [4, 5]:
		assert_int(world.order[world.index_of(id)]).is_equal(World.Order.MOVE)
	assert_int(world.order[world.index_of(6)]).is_equal(World.Order.IDLE)  # Dead: not ordered.


## ORDER skips a group member that sets up a deploy (`Deploy.setting_up`, ADR 0063 section 3):
## its deploy is committed, as for a player's orders.
func test_order_skips_a_member_in_set_up() -> void:
	var move: MissionActionDef = _action(
		ACT.ORDER, {"group": &"guards", "target_tile": Vector2i(3, 3)}
	)
	var world: World = _world([_trigger(COND.TICK, {}, [move])], 1)
	var held: int = world.index_of(5)
	world.carry_mode[held] = Deploy.DEPLOYING
	world.ready_tick[held] = world.tick + 30
	world.deploy_cell[held] = 9
	var order: int = world.order[held]
	Mission.check(world)
	assert_int(world.order[world.index_of(4)]).is_equal(World.Order.MOVE)
	assert_int(world.order[held]).is_equal(order)
	assert_int(world.carry_mode[held]).is_equal(Deploy.DEPLOYING)
	assert_int(world.deploy_cell[held]).is_equal(9)


func test_reveal_marks_the_area_explored_and_flags_a_full_redraw() -> void:
	var reveal: MissionActionDef = _action(ACT.REVEAL, {"player": 1, "area": &"yard"})
	var world: World = _world([_trigger(COND.TICK, {}, [reveal])], 1)
	var version: int = world.fog.version_of(1)
	world.fog.begin_update(1)  # As FOG leaves it: no overflow flagged yet.
	assert_bool(world.fog.dirty_overflowed(1)).is_false()
	var before: PackedByteArray = world.fog.explored.duplicate()
	Mission.check(world)
	var cells: int = world.fog.cells
	for cell: int in cells:
		var x: int = cell % world.map_cols
		@warning_ignore("integer_division")
		var y: int = cell / world.map_cols
		var in_yard: bool = x >= 9 and x < 12 and y >= 9 and y < 11
		var own: int = 1 if in_yard else before[cell]
		assert_int(world.fog.explored[cell]).override_failure_message(str(cell)).is_equal(own)
		assert_int(world.fog.explored[cells + cell]).is_equal(before[cells + cell])  # Player 2's.
	assert_bool(world.fog.dirty_overflowed(1)).is_true()
	assert_int(world.fog.version_of(1)).is_equal(version + 1)


## MESSAGE fills the ring oldest first, then the oldest leaves; OBJECTIVE never touches a final
## state; CREDITS never go below 0; ALLOW opens a forbidden type.
func test_message_objective_credits_and_allow() -> void:
	var actions: Array[MissionActionDef] = []
	for index: int in 5:
		actions.append(_say(index))
	actions.append(_action(ACT.OBJECTIVE, {"objective": &"o1"}))
	actions.append(_action(ACT.OBJECTIVE, {"objective": &"o2", "objective_op": 1}))
	actions.append(_action(ACT.OBJECTIVE, {"objective": &"o2", "objective_op": 2}))
	actions.append(_action(ACT.CREDITS, {"player": 1, "value": 250}))
	actions.append(_action(ACT.CREDITS, {"player": 2, "value": -999999}))
	actions.append(_action(ACT.ALLOW, {"player": 1, "unit_type": &"heavy_tank", "value": 1}))
	var world: World = _world([_trigger(COND.TICK, {}, actions)], 1)
	var credits: int = world.credits[1]
	var entry: int = 1 * world.type_ids.size() + world.type_ids.find(&"heavy_tank")
	assert_int(world.mission_allowed[entry]).is_equal(0)
	world.tick = 6
	Mission.check(world)
	assert_array(world.mission_msg_id).is_equal([1, 2, 3, 4])
	assert_array(world.mission_msg_tick).is_equal([6, 6, 6, 6])
	var done: int = MissionObjectiveDef.State.DONE
	assert_array(world.mission_obj_state.slice(1)).is_equal(
		[MissionObjectiveDef.State.ACTIVE, done]
	)
	assert_int(world.mission_obj_start[1]).is_equal(6)
	assert_array([world.credits[1], world.credits[2]]).is_equal([credits + 250, 0])
	assert_int(world.mission_allowed[entry]).is_equal(1)


## END ends the mission at once: the rest of its actions, the later triggers and the objectives
## are not run on that check.
func test_end_stops_its_actions_the_later_triggers_and_the_objectives() -> void:
	var end: MissionTriggerDef = _trigger(COND.TICK, {}, [_action(ACT.END, {"value": 0}), _flag(0)])
	var world: World = _world([end, _trigger(COND.TICK, {}, [_flag(1)])], 1)
	world.tick = 4
	Mission.check(world)
	assert_array([world.match_end_tick, world.winner, world.defeated_tick[1]]).is_equal([5, 2, 5])
	assert_array([world.mission_flags[0], world.mission_flags[1]]).is_equal([0, 0])
	assert_int(world.mission_obj_progress[0]).is_equal(0)  # SURVIVE was not checked (else 4).


## The rig's own mission (a wave SPAWN, a MESSAGE, a flag, an ALLOW, then an OBJECTIVE trigger)
## plays back to the same checkpoints and final hash, and the log holds no mission action.
func test_a_mission_replays_to_the_same_hash_with_no_mission_action_in_the_log() -> void:
	var scenario: ScenarioDef = Rig.scenario()
	var world: World = World.from_scenario(scenario, DetRandom.create(5, DetRandom.STREAM_SIM))
	var loop: MatchLoop = MatchLoop.create(scenario, "res://rig", 5, world)
	var queued: Array[Command] = []
	for _tick: int in 90:
		loop.step(world, queued)
	loop.replay.finish(world)
	assert_int(world.mission_trig_fires[0]).is_equal(1)  # The wave came.
	assert_array(loop.replay.commands).is_empty()
	var fresh: World = World.from_scenario(
		Rig.scenario(), DetRandom.create(5, DetRandom.STREAM_SIM)
	)
	assert_int(Replay.play(loop.replay, fresh, 90)).is_equal(Replay.PLAY_MATCHED)
	assert_int(fresh.state_hash()).is_equal(loop.replay.final_hash)


## A wave that drives in steps to the same hash under both implementations.
func test_both_implementations_step_a_wave_to_the_same_hash(
	impl: int, _test_parameters := _both()
) -> void:
	var hashes: Array[int] = []
	for run: int in [SimImpls.Impl.GDSCRIPT, impl]:
		var world: World = World.from_scenario(
			Rig.scenario(), DetRandom.create(9, DetRandom.STREAM_SIM)
		)
		assert_array(SimImpls.use(world, run)).is_empty()
		for _tick: int in 75:
			Sim.step(world, [])
		hashes.append(world.state_hash())
	assert_int(hashes[1]).is_equal(hashes[0])


## The rig with `triggers`, five messages, objectives o0 (SURVIVE 9999), o1 (hidden SURVIVE) and o2
## (SURVIVE 9999, a BONUS), a check every `period` ticks; loaded, so no problem.
func _world(triggers: Array[MissionTriggerDef], period: int) -> World:
	var scenario: ScenarioDef = Rig.scenario()
	var objectives: Array[MissionObjectiveDef] = []
	for at: int in 3:
		var def: MissionObjectiveDef = Rig.objective(
			StringName("o%d" % at), MissionObjectiveDef.Kind.SURVIVE
		)
		def.ticks = 9999
		objectives.append(def)
	objectives[1].starts_hidden = true
	objectives[2].role = MissionObjectiveDef.Role.BONUS
	scenario.mission.objectives = objectives
	for at: int in triggers.size():
		triggers[at].id = StringName("t%d" % at)
	scenario.mission.triggers = triggers
	scenario.mission.messages = [&"m.a", &"m.b", &"m.c", &"m.d", &"m.e"]
	scenario.mission.check_period_ticks = period
	assert_array(MissionRules.problems(scenario)).is_empty()
	return World.from_scenario(scenario, DetRandom.create(7, DetRandom.STREAM_SIM))


func _trigger(
	condition: int, fields: Dictionary, actions: Array[MissionActionDef]
) -> MissionTriggerDef:
	var def: MissionTriggerDef = MissionTriggerDef.new()
	def.condition = condition
	for field: String in fields:
		def.set(field, fields[field])
	def.actions = actions
	return def


func _action(kind: int, fields: Dictionary) -> MissionActionDef:
	var def: MissionActionDef = MissionActionDef.new()
	def.kind = kind
	for field: String in fields:
		def.set(field, fields[field])
	return def


func _flag(index: int) -> MissionActionDef:
	return _action(ACT.SET_FLAG, {"index": index, "value": 1})


func _say(index: int) -> MissionActionDef:
	return _action(ACT.MESSAGE, {"index": index})


func _place(world: World, id: int, tile: Vector2i) -> void:
	var row: int = world.index_of(id)
	world.pos_x[row] = tile.x * 1000 + 500
	world.pos_y[row] = tile.y * 1000 + 500
