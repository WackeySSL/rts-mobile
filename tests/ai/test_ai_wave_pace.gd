extends "res://tests/ai/support/wave_suite.gd"
## The wave's pace (review row AI2a, `AiPace`): a wave whose fastest member is more than
## `wave_pace_percent` faster than its slowest goes first to a gather point `wave_gather_tiles`
## short of its goal, on the line from the staging point, and on to the goal with one
## `ATTACK_MOVE` once its slowest member is within `wave_gather_tiles` of the point (or gone). The
## wave suite's World: staging point (11, 11), target (32, 32), two rifle squads (speed 67); a light
## tank (120) makes the wave uneven, a heavy tank (73) does not (9 % over the rifles).

## The pace numbers of the suite's level (Normal's shipped values, copied so a tuning row of
## `data/ai/` cannot move the expected tiles).
const PACE: int = 15
const GATHER: int = 6
## (32, 32) less (21, 21) x 6 / isqrt(882) = 29 in integers: 4 tiles each way.
const POINT: Vector2i = Vector2i(28, 28)


func before_test() -> void:
	super()
	_arm_waves(_paced())
	_free_the_light_tank()


## The fossil scout type is the light tank, which the army leaves out; the suite's own scout type
## is none, so a light tank joins the squads as a fast member.
func _free_the_light_tank() -> void:
	_intel.scout_type = &""


## The suite's wave level with the pace numbers.
func _paced(percent: int = PACE, tiles: int = GATHER) -> AiDifficultyDef:
	var level: AiDifficultyDef = _level()
	level.wave_pace_percent = percent
	level.wave_gather_tiles = tiles
	return level


## An own light tank (speed 120) beside the squads; returns its id.
func _fast(x: int = 9500, y: int = 9500) -> int:
	return AiRig.add_unit_of(_world, 1, "light_tank", x, y)


## Launches a wave of the squads, a heavy tank (for the strength) and a light tank.
func _launch_uneven() -> void:
	_target_at()
	_tank()
	_fast()
	_settle()
	_until(LAUNCH)
	assert_int(_memory.wave_count).is_equal(1)


func _point_of(command: Command) -> Vector2i:
	return Vector2i(command.target_x, command.target_y)


func test_an_uneven_wave_goes_to_the_gather_point_first() -> void:
	_launch_uneven()
	var sent: Array[Command] = _of(Command.Type.ATTACK_MOVE)
	assert_int(sent.size()).is_equal(1)
	assert_array([_point_of(sent[0])]).is_equal([_centre(POINT)])
	assert_array([_memory.squad_goal_x[AiArmy.WAVE], _memory.squad_goal_y[AiArmy.WAVE]]).is_equal(
		[POINT.x, POINT.y]
	)
	assert_array([_memory.wave_gather_x, _memory.wave_gather_y]).is_equal([POINT.x, POINT.y])
	# The pace unit is the slowest member, the lower id of the two rifle squads.
	assert_int(_memory.wave_pace_id).is_equal(_squads()[0])
	assert_int(_army.pace.paced).is_equal(1)


func test_the_wave_waits_at_the_point_until_the_slowest_is_within_reach() -> void:
	_launch_uneven()
	var slowest: int = _memory.wave_pace_id
	# The slowest 8 tiles out each way from the point: no new order.
	_put(slowest, _centre(Vector2i(20, 20)).x, _centre(Vector2i(20, 20)).y)
	_think(LAUNCH + 15)
	assert_array(_of(Command.Type.ATTACK_MOVE)).is_empty()
	assert_int(_memory.wave_pace_id).is_equal(slowest)
	# Within `GATHER` tiles of the point (4, 4 away: 32 <= 36): the whole wave goes on to the goal.
	_put(slowest, _centre(Vector2i(24, 24)).x, _centre(Vector2i(24, 24)).y)
	_think(LAUNCH + 30)
	var sent: Array[Command] = _of(Command.Type.ATTACK_MOVE)
	assert_int(sent.size()).is_equal(1)
	assert_array([_point_of(sent[0])]).is_equal([_centre(TARGET)])
	assert_array(sent[0].unit_ids).is_equal(_members(AiArmy.WAVE))
	assert_int(_memory.wave_pace_id).is_equal(AiMemory.NONE)
	assert_array([_memory.squad_goal_x[AiArmy.WAVE], _memory.squad_goal_y[AiArmy.WAVE]]).is_equal(
		[TARGET.x, TARGET.y]
	)
	assert_int(_army.pace.released).is_equal(1)
	# And it marches on as before: nothing again.
	_think(LAUNCH + 45)
	assert_array(_of(Command.Type.ATTACK_MOVE)).is_empty()


func test_the_wave_goes_on_when_its_slowest_member_dies() -> void:
	_launch_uneven()
	AiRig.kill(_world, _loop, _row_in_world(_memory.wave_pace_id))
	_think(LAUNCH + 15)
	var sent: Array[Command] = _of(Command.Type.ATTACK_MOVE)
	assert_int(sent.size()).is_equal(1)
	assert_array([_point_of(sent[0])]).is_equal([_centre(TARGET)])
	assert_int(_memory.wave_pace_id).is_equal(AiMemory.NONE)


func test_an_even_wave_goes_straight_to_the_goal() -> void:
	# Rifles (67) and a heavy tank (73): 9 % apart, under the percent.
	_target_at()
	_tank()
	_settle()
	_until(LAUNCH)
	var sent: Array[Command] = _of(Command.Type.ATTACK_MOVE)
	assert_array([_point_of(sent[0])]).is_equal([_centre(TARGET)])
	assert_int(_memory.wave_pace_id).is_equal(AiMemory.NONE)
	assert_int(_army.pace.paced).is_equal(0)


func test_no_pace_when_off_or_near_or_climbing() -> void:
	# Off: the percent or the tiles 0 (the frozen files, Easy).
	for level: AiDifficultyDef in [_paced(0, GATHER), _paced(PACE, 0)]:
		before_test()
		_arm_waves(level)
		_free_the_light_tank()
		_launch_uneven()
		assert_array([_point_of(_of(Command.Type.ATTACK_MOVE)[0])]).is_equal([_centre(TARGET)])
	# A goal within twice the gather reach of the staging point: straight there.
	before_test()
	var near: Vector2i = STAGING + Vector2i(8, 8)
	_target_at(near)
	_tank()
	_fast()
	_settle()
	_until(LAUNCH)
	assert_array([_point_of(_of(Command.Type.ATTACK_MOVE)[0])]).is_equal([_centre(near)])
	# A plateau climb's stage gathers the wave already: no pace on top of it.
	_memory.staging_x = STAGING.x
	_memory.staging_y = STAGING.y
	var ids: PackedInt32Array = _squads()
	ids.append(_fast())
	_settle()
	assert_array([_army.pace.first_leg(_view(), _memory, ids, TARGET)]).is_equal([POINT])
	_memory.wave_stage = 0
	assert_array([_army.pace.first_leg(_view(), _memory, ids, TARGET)]).is_equal([TARGET])


func test_the_all_in_goes_straight_to_the_goal_and_ends_a_pace() -> void:
	_launch_uneven()
	assert_int(_memory.wave_pace_id).is_not_equal(AiMemory.NONE)
	# The slowest is still far from the point when the all-in comes: the wave rushes on anyway.
	_put(_memory.wave_pace_id, _centre(STAGING).x, _centre(STAGING).y)
	_think(ALL_IN + 5)
	var sent: Array[Command] = _of(Command.Type.ATTACK_MOVE)
	assert_int(sent.size()).is_greater_equal(1)
	assert_array([_point_of(sent[0])]).is_equal([_centre(TARGET)])
	assert_int(_memory.wave_pace_id).is_equal(AiMemory.NONE)
	# An all-in launch is never paced (the first leg is the goal itself): a strength no wave reaches
	# before the all-in.
	before_test()
	var level: AiDifficultyDef = _paced()
	level.wave_first_strength = 1000000
	_arm_waves(level)
	_free_the_light_tank()
	_target_at()
	_tank()
	_fast()
	_settle()
	_until(ALL_IN + 5)
	assert_int(_memory.wave_count).is_equal(1)
	assert_int(_army.pace.paced).is_equal(0)


func test_a_wave_that_ends_forgets_its_pace() -> void:
	_launch_uneven()
	for id: int in _members(AiArmy.WAVE):
		AiRig.kill(_world, _loop, _row_in_world(id))
	_think(LAUNCH + 15)
	assert_array([_memory.wave_gather_x, _memory.wave_gather_y, _memory.wave_pace_id]).is_equal(
		[AiMemory.NONE, AiMemory.NONE, AiMemory.NONE]
	)


func test_mirrored_seats_gather_at_mirrored_points() -> void:
	# Player 2 with the point-mirrored staging point and goal on the same 40 x 40 map.
	var fast: int = AiRig.add_unit_of(_world, 2, "light_tank", 30500, 30500)
	var slow: int = AiRig.add_unit_of(_world, 2, "rifle_squad", 30500, 29500)
	_settle()
	var memory2: AiMemory = AiMemory.create(_def())
	memory2.staging_x = 39 - STAGING.x
	memory2.staging_y = 39 - STAGING.y
	var ids: PackedInt32Array = PackedInt32Array([mini(fast, slow), maxi(fast, slow)])
	var mirror_goal: Vector2i = Vector2i(39, 39) - TARGET
	var second: Vector2i = _army.pace.first_leg(PlayerView.of(_world, 2), memory2, ids, mirror_goal)
	assert_array([second]).is_equal([Vector2i(39, 39) - POINT])


func test_the_levels_and_the_frozen_copies() -> void:
	(
		assert_array(
			[Rig.level_of("easy").wave_pace_percent, Rig.level_of("easy").wave_gather_tiles]
		)
		. is_equal([0, 0])
	)
	for level: String in ["normal", "hard"]:
		(
			assert_array(
				[Rig.level_of(level).wave_pace_percent, Rig.level_of(level).wave_gather_tiles]
			)
			. is_equal([PACE, GATHER])
		)
	for frozen: String in ["easy", "normal", "hard"]:
		var path: String = "res://data/dev/arena/ai_4b/difficulty/%s.tres" % frozen
		var copy: AiDifficultyDef = load(path) as AiDifficultyDef
		assert_array([copy.wave_pace_percent, copy.wave_gather_tiles]).is_equal([0, 0])


func test_the_pace_makes_no_array_and_sends_no_command_of_its_own() -> void:
	var code: String = FileAccess.get_file_as_string("res://game/ai/AiPace.gd")
	for made: String in ["PackedInt32Array(", "PackedByteArray(", "Array[", ".duplicate("]:
		assert_bool(code.contains(made)).override_failure_message(made).is_false()
	for sent: String in ["Command.", "out.append", "rng", "randi", "randf"]:
		assert_bool(code.contains(sent)).override_failure_message(sent).is_false()
