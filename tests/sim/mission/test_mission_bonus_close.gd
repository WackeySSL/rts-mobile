extends GdUnitTestSuite
## The win's bonus close (plan row P892, ADR 0056 sections 4 and 13): at a win, a BONUS of a kind
## that can only fail (KEEP_GROUP, UNSEEN) that is still ACTIVE is checked once more and becomes
## DONE; one that failed stays FAILED, a loss leaves it ACTIVE, and a BONUS that is DONE by its own
## rule (DESTROY_GROUP) is never closed. On the P701 rig (player 1's barracks id 1 and rifles 2 and
## 3 in `force`, player 2's light tanks 4 to 6 in `guards` and power plant 7 in `target`), with the
## rig's objectives replaced and no trigger. Numbers are literals.

const Rig: GDScript = preload("res://tests/sim/mission/mission_rig.gd")
const KIND: Dictionary = MissionObjectiveDef.Kind
const ACTIVE: int = MissionObjectiveDef.State.ACTIVE
const DONE: int = MissionObjectiveDef.State.DONE
const FAILED: int = MissionObjectiveDef.State.FAILED
const HIDDEN: int = MissionObjectiveDef.State.HIDDEN
const PRIMARY: int = MissionObjectiveDef.Role.PRIMARY
const BONUS: int = MissionObjectiveDef.Role.BONUS
const FAIL: int = MissionObjectiveDef.Role.FAIL


## A won mission whose KEEP_GROUP bonus held reads DONE in the end state; a FAIL one is not closed.
func test_a_held_keep_group_bonus_is_done_at_the_win() -> void:
	var guard: MissionObjectiveDef = _def(KIND.KEEP_GROUP, FAIL, {"group": &"force", "count": 1})
	var world: World = _world([_keep(), _def(KIND.SURVIVE, PRIMARY, {"ticks": 3}), guard])
	world.tick = 3
	Mission.check(world)
	assert_array([world.match_end_tick, world.winner]).is_equal([4, 1])
	assert_array(world.mission_obj_state).is_equal([DONE, DONE, ACTIVE])


## A member lost before the winning check: the bonus failed and stays FAILED at the win.
func test_a_keep_group_bonus_with_a_member_lost_stays_failed_at_the_win() -> void:
	var world: World = _world([_keep(), _def(KIND.SURVIVE, PRIMARY, {"ticks": 3})])
	_kill(world, 3)
	world.tick = 3
	Mission.check(world)
	assert_int(world.winner).is_equal(1)
	assert_array(world.mission_obj_state).is_equal([FAILED, DONE])


## A trigger's END win between two checks re-checks the bonus first: a member that died since the
## last check fails it, and no loss follows from it.
func test_an_end_win_between_checks_checks_the_bonus_once_more() -> void:
	var held: World = _world([_keep(), _def(KIND.SURVIVE, PRIMARY, {"ticks": 99})])
	Mission.end_match(held, true)
	assert_array([held.winner, held.mission_obj_state[0]]).is_equal([1, DONE])
	var lost: World = _world([_keep(), _def(KIND.SURVIVE, PRIMARY, {"ticks": 99})])
	_kill(lost, 2)
	Mission.end_match(lost, true)
	assert_array([lost.winner, lost.mission_obj_state[0]]).is_equal([1, FAILED])
	assert_int(lost.mission_obj_progress[0]).is_equal(1)


## A loss leaves an open bonus ACTIVE.
func test_a_loss_leaves_the_bonus_active() -> void:
	var world: World = _world([_keep(), _def(KIND.SURVIVE, PRIMARY, {"ticks": 99})])
	Mission.end_match(world, false)
	assert_array([world.winner, world.mission_obj_state[0]]).is_equal([2, ACTIVE])


## A bonus of a kind that is DONE by its own rule is not closed (an open DESTROY_GROUP stays
## ACTIVE), nor checked is a KEEP_GROUP bonus that was never activated (it stays HIDDEN).
func test_an_open_destroy_group_and_a_hidden_bonus_are_not_closed() -> void:
	var kill: MissionObjectiveDef = _def(KIND.DESTROY_GROUP, BONUS, {"group": &"guards"})
	var hidden: MissionObjectiveDef = _keep()
	hidden.starts_hidden = true
	hidden.count = 3  # More than the group: a check would fail it.
	var survive: MissionObjectiveDef = _def(KIND.SURVIVE, PRIMARY, {"ticks": 3})
	var world: World = _world([kill, _keep(), survive, hidden])
	world.tick = 3
	Mission.check(world)
	assert_int(world.winner).is_equal(1)
	assert_array(world.mission_obj_state).is_equal([ACTIVE, DONE, DONE, HIDDEN])


## UNSEEN as a BONUS: never seen up to the win reads DONE; seen by the watcher reads FAILED.
func test_an_unseen_bonus_is_done_at_the_win_unless_seen() -> void:
	var quiet: World = _world([_unseen(), _def(KIND.SURVIVE, PRIMARY, {"ticks": 3})])
	quiet.fog.visible.fill(0)
	quiet.tick = 3
	Mission.check(quiet)
	assert_int(quiet.winner).is_equal(1)
	assert_array(quiet.mission_obj_state).is_equal([DONE, DONE])
	var spotted: World = _world([_unseen(), _def(KIND.SURVIVE, PRIMARY, {"ticks": 3})])
	var fog: FogGrid = spotted.fog
	fog.visible.fill(0)
	var row: int = spotted.index_of(2)
	var cell: int = (spotted.pos_y[row] / 1000) * fog.cols + spotted.pos_x[row] / 1000
	fog.visible[fog.cells + cell] = 1  # Player 2's block: the watcher sees rifle 2.
	spotted.tick = 3
	Mission.check(spotted)
	assert_int(spotted.winner).is_equal(1)
	assert_array(spotted.mission_obj_state).is_equal([FAILED, DONE])


## A mission won by the standard rule (`Outcome.run`: the enemy lost its last producer) closes the
## bonus too; a standard loss (the local player's barracks taken) does not.
func test_a_standard_win_by_outcome_closes_the_bonus() -> void:
	var world: World = _world([_keep(), _def(KIND.SURVIVE, PRIMARY, {"ticks": 99})])
	world.had_producer[2] = 1  # Player 2 owns no producer: beaten on the next Outcome.
	world.tick = 1
	Outcome.run(world)
	assert_array([world.match_end_tick, world.winner]).is_equal([2, 1])
	assert_int(world.mission_obj_state[0]).is_equal(DONE)
	var lost: World = _world([_keep(), _def(KIND.SURVIVE, PRIMARY, {"ticks": 99})])
	lost.had_producer[1] = 1
	lost.owner[lost.index_of(1)] = 2  # Player 1's only producer is now player 2's.
	lost.tick = 1
	Outcome.run(lost)
	assert_array([lost.match_end_tick, lost.winner]).is_equal([2, 2])
	assert_int(lost.mission_obj_state[0]).is_equal(ACTIVE)


func _keep() -> MissionObjectiveDef:
	return _def(KIND.KEEP_GROUP, BONUS, {"group": &"force", "count": 2})


func _unseen() -> MissionObjectiveDef:
	return _def(KIND.UNSEEN, BONUS, {"group": &"force", "watcher": 2})


## The rig with `objectives`, no trigger and a check every 3 ticks, loaded (no problem).
func _world(objectives: Array[MissionObjectiveDef]) -> World:
	var scenario: ScenarioDef = Rig.scenario()
	for at: int in objectives.size():
		objectives[at].id = StringName("o%d" % at)
	scenario.mission.objectives = objectives
	scenario.mission.triggers = []
	scenario.mission.check_period_ticks = 3
	assert_array(MissionRules.problems(scenario)).is_empty()
	return World.from_scenario(scenario, DetRandom.create(7, DetRandom.STREAM_SIM))


func _def(kind: int, role: int, fields: Dictionary) -> MissionObjectiveDef:
	var def: MissionObjectiveDef = Rig.objective(StringName("o%d" % kind), kind)
	def.role = role
	for field: String in fields:
		def.set(field, fields[field])
	return def


func _kill(world: World, id: int) -> void:
	world.hp[world.index_of(id)] = 0
