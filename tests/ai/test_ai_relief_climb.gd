extends "res://tests/ai/support/relief_suite.gd"
## The plateau climb's gate with the assembly on (the lead's row after the M1b probe: in curlew-56
## seed 5 the stall's scouts and the joining units kept 3-5 members busy, so "every unit idle" never
## held and the wave stood at the foot to the timeout): `AiAssembly.climbs` lets the wave climb once
## `assembly_percent` of its value stands within `assembly_reach_tiles` of the foot, or
## `assembly_ticks` after its first unit came that close; one stuck mover or one shooter no longer
## holds it. With the assembly off (the relief suite's level, the frozen files) only every unit idle
## climbs (`test_ai_relief_army`).

const REACH: int = 3
const PERCENT: int = 75
const TIMEOUT: int = 600


func before_test() -> void:
	super()
	var level: AiDifficultyDef = _level()
	level.assembly_tiles = 4
	level.assembly_reach_tiles = REACH
	level.assembly_percent = PERCENT
	level.assembly_ticks = TIMEOUT
	_arm_waves(level)
	_relieve()


## The first launch against the plateau: the wave's units, staged at the straight ramp's foot.
func _staged() -> PackedInt32Array:
	_target_at(PLATEAU_TARGET)
	var tank: int = _tank()
	_settle()
	_until(LAUNCH)
	assert_int(_memory.wave_count).is_equal(1)
	assert_object(_goal()).is_equal(ReliefRig.A_FOOT)
	_out.clear()
	return _all_ids(tank)


func _goal() -> Vector2i:
	return Vector2i(_memory.squad_goal_x[AiArmy.WAVE], _memory.squad_goal_y[AiArmy.WAVE])


## Every unit of `ids` on the foot's cell centre.
func _all_at_foot(ids: PackedInt32Array) -> void:
	for id: int in ids:
		_put(id, ReliefRig.A_FOOT.x * 1000 + 500, ReliefRig.A_FOOT.y * 1000 + 500)


func _climbed() -> bool:
	return _memory.wave_climbed == 0 and _goal() == PLATEAU_TARGET


func test_one_stuck_mover_at_the_foot_does_not_hold_the_wave() -> void:
	var ids: PackedInt32Array = _staged()
	_all_at_foot(ids)
	_world.order[_row_in_world(ids[ids.size() - 1])] = World.Order.MOVE
	_think(LAUNCH + 15)
	assert_bool(_climbed()).is_true()
	var sent: Array[Command] = _of(Command.Type.ATTACK_MOVE)
	assert_int(sent.size()).is_equal(1)
	assert_array(sent[0].unit_ids).is_equal(ids)  # Still one group, the mover included.


func test_one_shooter_at_the_foot_does_not_hold_the_wave() -> void:
	var ids: PackedInt32Array = _staged()
	_all_at_foot(ids)
	var shooter: int = _row_in_world(ids[0])
	_world.order[shooter] = World.Order.ATTACK
	_world.target[shooter] = ids[1]
	_think(LAUNCH + 15)
	assert_bool(_climbed()).is_true()


## Too little of the wave at the foot and one unit still moving: it waits, and climbs
## `assembly_ticks` after its first unit came within reach of the foot.
func test_a_wave_short_of_the_share_climbs_after_the_timeout() -> void:
	var ids: PackedInt32Array = _staged()
	_put(ids[0], ReliefRig.A_FOOT.x * 1000 + 500, ReliefRig.A_FOOT.y * 1000 + 500)
	_world.order[_row_in_world(ids[ids.size() - 1])] = World.Order.MOVE
	_think(LAUNCH + 15)
	assert_bool(_climbed()).is_false()
	assert_int(_memory.stage_arrived).is_equal(LAUNCH + 15)
	_think(LAUNCH + 15 + TIMEOUT - 15)
	assert_bool(_climbed()).is_false()
	_think(LAUNCH + 15 + TIMEOUT)
	assert_bool(_climbed()).is_true()
	assert_int(_memory.stage_arrived).is_equal(AiMemory.NONE)


## No unit near the foot yet: no arrival, so no timeout either, however long it waits.
func test_a_wave_not_yet_at_the_foot_never_times_out() -> void:
	var ids: PackedInt32Array = _staged()
	_world.order[_row_in_world(ids[0])] = World.Order.MOVE
	for step: int in range(1, 6):
		_think(LAUNCH + step * TIMEOUT)
		assert_bool(_climbed()).is_false()
	assert_int(_memory.stage_arrived).is_equal(AiMemory.NONE)


## A new foot (the target moved to another mouth's plateau side) starts the timeout over.
func test_a_new_stage_forgets_the_arrival() -> void:
	_staged()
	_memory.stage_arrived = LAUNCH
	_memory.wave_stage = 5  # Not the mouth `_aim` picks.
	_think(LAUNCH + 15)
	assert_int(_memory.wave_stage).is_equal(0)
	assert_int(_memory.stage_arrived).is_equal(AiMemory.NONE)


## With the assembly off (the frozen files) the same stuck mover holds the wave at the foot: only
## every unit idle climbs there.
func test_with_the_assembly_off_one_stuck_mover_still_holds_the_wave() -> void:
	_army.assembly.assembly_tiles = 0
	var ids: PackedInt32Array = _staged()
	_all_at_foot(ids)
	_world.order[_row_in_world(ids[ids.size() - 1])] = World.Order.MOVE
	for step: int in range(1, 4):
		_think(LAUNCH + step * TIMEOUT)
		assert_bool(_climbed()).is_false()


## Lens 1, A3: with `assembly_percent` 0 the share rule needs someone at the foot; a wave nowhere
## near it does not climb.
func test_a_zero_percent_climbs_only_with_someone_at_the_foot() -> void:
	_army.assembly.release_percent = 0
	var ids: PackedInt32Array = _staged()
	_world.order[_row_in_world(ids[0])] = World.Order.MOVE
	_think(LAUNCH + 15)
	assert_bool(_climbed()).is_false()
	_put(ids[1], ReliefRig.A_FOOT.x * 1000 + 500, ReliefRig.A_FOOT.y * 1000 + 500)
	_think(LAUNCH + 30)
	assert_bool(_climbed()).is_true()


func test_the_levels_keep_their_assembly_numbers() -> void:
	# The climb adds no number: it reads the assembly's own (frozen files: assembly off).
	for level: String in ["easy", "normal", "hard"]:
		assert_int(Rig.level_of(level).assembly_tiles).is_greater(0)
	for frozen: String in Rig.LEVELS:
		var path: String = "res://data/dev/arena/ai_4b/difficulty/%s.tres" % frozen
		assert_int((load(path) as AiDifficultyDef).assembly_tiles).is_equal(0)
