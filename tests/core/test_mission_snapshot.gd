extends GdUnitTestSuite
## The mission in the view's snapshot and the result's summary (plan row P705, ADR 0056 sections 13
## and 14): MatchSnapshot.capture copies the mission's area and objective records, the objectives'
## state, progress and start, the message ring, `mission_allowed` and the two def ints after every
## step, as copies the World's next write does not reach; MatchSummary.from_snapshot fills the
## objective states and `bonus_done` for a mission only; a restart of a mission with the same
## Commands gives the same checkpoints. SYNC and WORKER take the same capture(), and the WORKER
## lockstep of test_match_runner_worker compares every COPIED field on the perf arena.

const Rig: GDScript = preload("res://tests/sim/mission/mission_rig.gd")
const MISSION_FIELDS: Array[StringName] = [
	&"mission_areas",
	&"mission_objectives",
	&"mission_obj_state",
	&"mission_obj_progress",
	&"mission_obj_start",
	&"mission_msg_id",
	&"mission_msg_tick",
	&"mission_allowed",
	&"mission_groups",
	&"mission_group_size",
	&"mission_member_id",
	&"mission_obj_list",  # VISIT's areas for the markers (P723b).
	&"mission_member_state",  # The mechanics (P726).
	&"mission_site_freed",
	&"mission_item_state",
	&"mission_item_x",
	&"mission_item_y",
	&"mission_item_holder",
	&"mission_item_found",
	&"mission_plant_progress",
	&"mission_claim_progress",
	&"mission_sites",
	&"mission_items",
	&"mission_routes",  # The convoys (P725).
	&"mission_route_tiles",
	&"mission_route_index",
]


func test_the_copied_lists_name_the_mission_fields_the_view_reads() -> void:
	assert_array(MatchSnapshot.COPIED.slice(-MISSION_FIELDS.size())).is_equal(MISSION_FIELDS)
	assert_array(MatchSnapshot.COPIED_SCALARS.slice(0, 2)).is_equal(
		[&"mission_period", &"mission_player"]
	)
	for name: StringName in MISSION_FIELDS:
		assert_bool(MatchSnapshot.NOT_COPIED.has(name)).override_failure_message(name).is_false()


## After every step of the rig's mission the snapshot's mission fields equal the World's; the
## World's next steps change none of an earlier snapshot's.
func test_every_capture_copies_the_mission_state() -> void:
	var world: World = World.from_scenario(
		Rig.scenario(), DetRandom.create(3, DetRandom.STREAM_SIM)
	)
	var previous: MatchSnapshot = null
	var kept: MatchSnapshot = null
	var kept_progress: PackedInt32Array = PackedInt32Array()
	for tick: int in 12:
		Sim.step(world, [])
		var snapshot: MatchSnapshot = MatchSnapshot.new()
		snapshot.capture(world, previous)
		for name: StringName in MISSION_FIELDS:
			assert_array(snapshot.get(name)).override_failure_message(name).is_equal(
				world.get(name)
			)
		assert_array([snapshot.mission_period, snapshot.mission_player]).is_equal([3, 1])
		if tick == 2:
			kept = snapshot
			kept_progress = world.mission_obj_progress.duplicate()
		previous = snapshot
	assert_array(kept.mission_obj_progress).is_equal(kept_progress)
	world.mission_obj_state[0] = MissionObjectiveDef.State.FAILED
	world.mission_allowed[0] = 0
	assert_int(previous.mission_obj_state[0]).is_not_equal(MissionObjectiveDef.State.FAILED)
	assert_int(previous.mission_allowed[0]).is_equal(1)


## Without a mission the fields are empty, every type is allowed and the period is 0.
func test_a_capture_without_a_mission_has_empty_fields_and_every_type_allowed() -> void:
	var plain: ScenarioDef = Rig.scenario()
	plain.mission = null
	var world: World = World.from_scenario(plain, DetRandom.create(3, DetRandom.STREAM_SIM))
	Sim.step(world, [])
	var snapshot: MatchSnapshot = MatchSnapshot.new()
	snapshot.capture(world, null)
	for name: StringName in MISSION_FIELDS:
		if name != &"mission_allowed":
			assert_array(snapshot.get(name)).override_failure_message(name).is_empty()
	assert_int(snapshot.mission_allowed.count(1)).is_equal(snapshot.mission_allowed.size())
	assert_int(snapshot.mission_allowed.size()).is_greater(0)
	assert_int(snapshot.mission_period).is_equal(0)


## For a mission the summary carries each objective's end state and whether every BONUS is DONE;
## a mission with no BONUS gets no second star; a skirmish's summary leaves both empty.
func test_the_summary_takes_the_objective_states_and_the_bonus() -> void:
	var world: World = World.from_scenario(
		Rig.scenario(), DetRandom.create(3, DetRandom.STREAM_SIM)
	)
	var done: int = MissionObjectiveDef.State.DONE
	world.mission_obj_state = PackedInt32Array([done, 1, 3, 1, done])  # Objective 3 is the BONUS.
	world.match_end_tick = 40
	world.winner = 1
	var open: MatchSummary = _summary(world, &"c1m1")
	assert_array(open.objective_states).is_equal([done, 1, 3, 1, done])
	assert_bool(open.bonus_done).is_false()
	world.mission_obj_state[3] = done
	assert_bool(_summary(world, &"c1m1").bonus_done).is_true()
	var objectives: PackedInt32Array = world.mission_objectives.duplicate()
	objectives[3 * MissionLoad.Obj.STRIDE + MissionLoad.Obj.ROLE] = MissionObjectiveDef.Role.PRIMARY
	world.mission_objectives = objectives
	world.mission_obj_state[3] = 1
	assert_bool(_summary(world, &"c1m1").bonus_done).is_false()  # No BONUS left.
	var skirmish: MatchSummary = _summary(world, &"")
	assert_array(skirmish.objective_states).is_empty()
	assert_bool(skirmish.bonus_done).is_false()


## A restart: the mission played twice from the same scenario and seed, with the same Commands,
## records the same checkpoints.
func test_a_restart_with_the_same_commands_gives_the_same_checkpoints() -> void:
	var runs: Array[PackedInt64Array] = []
	for _run: int in 2:
		var scenario: ScenarioDef = Rig.scenario()
		var world: World = World.from_scenario(scenario, DetRandom.create(5, DetRandom.STREAM_SIM))
		var loop: MatchLoop = MatchLoop.create(scenario, "res://rig", 5, world)
		var order: Command = Command.move(1, PackedInt32Array([2, 3]), 10500, 9500)
		var queued: Array[Command] = [order]
		for _tick: int in 60:
			loop.step(world, queued)
			queued = []
		runs.append(loop.replay.checkpoint_hashes)
	assert_int(runs[0].size()).is_equal(4)
	assert_array(runs[1]).is_equal(runs[0])


func _summary(world: World, mission_id: StringName) -> MatchSummary:
	var snapshot: MatchSnapshot = MatchSnapshot.new()
	snapshot.capture(world, null)
	return MatchSummary.from_snapshot(
		snapshot, &"normal", &"m", 1, false, &"", &"fossil", mission_id
	)
