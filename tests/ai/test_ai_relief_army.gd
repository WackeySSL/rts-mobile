extends "res://tests/ai/support/relief_suite.gd"
## `AiArmy` on relief (ADR 0055 section 11 and amendment R7, plan row P683): a wave sent against a
## target on a plateau stages at the foot of the mouth with the least ground distance, waits until
## every unit is there and climbs as one group. The crafted relief has a straight ramp, an 8-wide
## ramp and a corner ramp n, and the crafted World is not stepped by these cases, so a unit's order
## is set by hand where it matters.


## The first launch against a target on the plateau, with the memory's facts made from `home`
## (a tile) when given: returns the wave's units and leaves the launch Command in `_out`.
func _launch_at(home: Vector2i = Vector2i(-1, -1)) -> PackedInt32Array:
	if home.x >= 0:
		_memory.relief = _view().relief_facts(ReliefRig.cell(home))
	_target_at(PLATEAU_TARGET)
	var tank: int = _tank()
	_settle()
	_until(LAUNCH)
	assert_int(_memory.wave_count).is_equal(1)
	return _all_ids(tank)


func _goal() -> Vector2i:
	return Vector2i(_memory.squad_goal_x[AiArmy.WAVE], _memory.squad_goal_y[AiArmy.WAVE])


func _wave_order() -> Array[int]:
	var sent: Array[Command] = _of(Command.Type.ATTACK_MOVE)
	assert_int(sent.size()).is_equal(1)
	return [sent[0].target_x, sent[0].target_y]


func test_the_wave_stages_at_the_foot_of_the_nearest_mouth() -> void:
	var ids: PackedInt32Array = _launch_at()
	var sent: Array[Command] = _of(Command.Type.ATTACK_MOVE)
	assert_int(sent.size()).is_equal(1)
	assert_array(sent[0].unit_ids).is_equal(ids)
	# The straight ramp A is the shortest way from the Headquarters: its foot, not the target.
	assert_array(_wave_order()).is_equal([27500, 19500])
	assert_object(_goal()).is_equal(ReliefRig.A_FOOT)
	assert_int(_memory.wave_stage).is_equal(0)
	assert_int(_memory.wave_climbed).is_equal(-1)
	assert_array(_members(AiArmy.WAVE)).is_equal(ids)


func test_the_wave_waits_at_the_foot_until_every_unit_is_there() -> void:
	var ids: PackedInt32Array = _launch_at()
	var straggler: int = _row_in_world(ids[ids.size() - 1])
	_world.order[straggler] = World.Order.MOVE
	for tick: int in [LAUNCH + 15, LAUNCH + 30, LAUNCH + 45]:
		_think(tick)
		assert_array(_of(Command.Type.ATTACK_MOVE)).is_empty()
		assert_object(_goal()).is_equal(ReliefRig.A_FOOT)
	assert_int(_memory.wave_climbed).is_equal(-1)


func test_the_gathered_wave_climbs_as_one_group_in_one_command() -> void:
	var ids: PackedInt32Array = _launch_at()
	_think(LAUNCH + 15)
	var sent: Array[Command] = _of(Command.Type.ATTACK_MOVE)
	assert_int(sent.size()).is_equal(1)
	# One order for the whole wave, to the target itself: no unit goes up alone.
	assert_array(sent[0].unit_ids).is_equal(ids)
	assert_array([sent[0].target_x, sent[0].target_y]).is_equal([27500, 27500])
	assert_object(_goal()).is_equal(PLATEAU_TARGET)
	assert_int(_memory.wave_climbed).is_equal(0)
	assert_int(_memory.wave_stage).is_equal(-1)
	# Nothing again while it climbs.
	_think(LAUNCH + 30)
	assert_array(_of(Command.Type.ATTACK_MOVE)).is_empty()
	assert_object(_goal()).is_equal(PLATEAU_TARGET)


func test_a_wave_beside_the_eight_wide_ramp_stages_at_its_mouth() -> void:
	_launch_at(Vector2i(12, 29))
	assert_array(_wave_order()).is_equal([19500, 29500])
	assert_object(_goal()).is_equal(ReliefRig.B_FOOT)
	_think(LAUNCH + 15)
	assert_array(_wave_order()).is_equal([27500, 27500])


func test_a_wave_beside_the_corner_stages_at_its_nose_and_climbs() -> void:
	_launch_at(Vector2i(38, 37))
	assert_array(_wave_order()).is_equal([36500, 37500])
	assert_object(_goal()).is_equal(ReliefRig.NOSE_FOOT)
	_think(LAUNCH + 15)
	assert_array(_wave_order()).is_equal([27500, 27500])


func test_a_target_on_low_ground_is_ordered_directly() -> void:
	_target_at(Vector2i(32, 12))
	_tank()
	_settle()
	_until(LAUNCH)
	assert_array(_wave_order()).is_equal([32500, 12500])
	assert_int(_memory.wave_stage).is_equal(-1)
	assert_int(_memory.wave_climbed).is_equal(-1)


func test_a_target_on_the_plateau_of_the_own_base_is_ordered_directly() -> void:
	# The Headquarters stands on the plateau (the facts are made from a cell on it): nothing to climb.
	_memory.relief = _view().relief_facts(ReliefRig.cell(Vector2i(25, 25)))
	_target_at(PLATEAU_TARGET)
	_tank()
	_settle()
	_until(LAUNCH)
	assert_array(_wave_order()).is_equal([27500, 27500])
	assert_int(_memory.wave_stage).is_equal(-1)


func test_without_relief_facts_the_wave_goes_straight_to_its_target() -> void:
	_memory.relief = null
	_target_at(PLATEAU_TARGET)
	_tank()
	_settle()
	_until(LAUNCH)
	assert_array(_wave_order()).is_equal([27500, 27500])
	assert_int(_memory.wave_stage).is_equal(-1)
	# Inactive facts (a flat map) read the same.
	_memory.relief = ReliefFacts.new()
	_think(LAUNCH + 15)
	assert_array(_of(Command.Type.ATTACK_MOVE)).is_empty()


func test_a_disbanded_wave_forgets_its_climb() -> void:
	_launch_at()
	_think(LAUNCH + 15)
	assert_int(_memory.wave_climbed).is_equal(0)
	_army._disband(_memory)
	assert_array([_memory.wave_stage, _memory.wave_climbed]).is_equal([-1, -1])
