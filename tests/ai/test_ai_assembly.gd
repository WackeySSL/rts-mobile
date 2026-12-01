extends "res://tests/ai/support/wave_suite.gd"
## The wave's assembly (review row AI2a, `AiAssembly`): at the launch a wave goes to a point
## `assembly_tiles` plus the seen defences' reach short of its goal, on the line from the staging
## point, and on to the goal with one `ATTACK_MOVE` once `assembly_percent` of its value is within
## `assembly_reach_tiles` of the point, or `assembly_ticks` after the launch. The wave suite's
## World: staging point (11, 11), target (32, 32), two rifle squads (100 each), a heavy tank (1000).

## The suite's assembly numbers (copied, so a tuning row of `data/ai/` cannot move them).
const BACK: int = 6
const REACH: int = 3
const SHARE: int = 75
const TIMEOUT: int = 300
## The window round the goal for the defences, in percent of the suite's defence radius (12 tiles).
const WINDOW: int = 200
## (32, 32) less (21, 21) x 6 / isqrt(882) = 29, in integers: 4 tiles each way.
const POINT: Vector2i = Vector2i(28, 28)


func before_test() -> void:
	super()
	_arm_waves(_assembling())


## The suite's wave level with the assembly numbers (`back` 0: off).
func _assembling(back: int = BACK) -> AiDifficultyDef:
	var level: AiDifficultyDef = _level()
	level.assembly_tiles = back
	level.assembly_reach_tiles = REACH
	level.assembly_percent = SHARE
	level.assembly_ticks = TIMEOUT
	level.assembly_window_percent = WINDOW
	return level


func _point_of(command: Command) -> Vector2i:
	return Vector2i(command.target_x, command.target_y)


## The launch as in the wave suite, with its order applied so the wave's units are on the move (a
## wave whose units have all stopped is released at once).
func _moving() -> int:
	var tank: int = _launched()
	AiRig.step(_world, _loop, _out)
	return tank


## The wave's unit `id` stands on `tile`.
func _stand(id: int, tile: Vector2i) -> void:
	_put(id, _centre(tile).x, _centre(tile).y)


func test_a_wave_goes_to_the_assembly_point_first() -> void:
	_launched()
	var sent: Array[Command] = _of(Command.Type.ATTACK_MOVE)
	assert_int(sent.size()).is_equal(1)
	assert_array([_point_of(sent[0])]).is_equal([_centre(POINT)])
	assert_array([_memory.assembly_x, _memory.assembly_y, _memory.assembly_tick]).is_equal(
		[POINT.x, POINT.y, LAUNCH]
	)
	assert_array([_memory.squad_goal_x[AiArmy.WAVE], _memory.squad_goal_y[AiArmy.WAVE]]).is_equal(
		[POINT.x, POINT.y]
	)
	assert_int(_army.assembly.assembled).is_equal(1)


## Asserts the assembly point (its tile's centre) stands out of reach of a turret at `turret`
## (milli-tiles, range 5500) by more than `BACK` tiles less one (the integer step).
func _assert_out_of_reach(turret: Vector2i) -> void:
	var point: Vector2i = _centre(Vector2i(_memory.assembly_x, _memory.assembly_y))
	var gap: int = (point - turret).length_squared()
	var clear: int = 5500 + (BACK - 1) * 1000
	assert_int(gap).override_failure_message(str(point)).is_greater(clear * clear)


func test_the_point_stands_out_of_the_reach_of_the_seen_defences() -> void:
	# A seen turret (range 5500) beside the target, 2828 from its centre: 9 tiles more back, so
	# 6 + 9 = 15 tiles: 21 x 15 / 29 = 10 each way.
	AiRig.give(_world, 2, "defence_turret", 30, 30)
	_see_all()
	_launched()
	var sent: Array[Command] = _of(Command.Type.ATTACK_MOVE)
	assert_array([_point_of(sent[0])]).is_equal([_centre(Vector2i(22, 22))])
	_assert_out_of_reach(Vector2i(30500, 30500))


func test_a_remembered_turret_in_the_fog_pushes_the_point_back_too() -> void:
	# The turret was seen and is fogged now: only its last-seen record tells of it.
	var id: int = AiRig.give(_world, 2, "defence_turret", 30, 30)
	_write_ghost(id, "defence_turret", 30 * 40 + 30)
	_launched()
	assert_int(_view().row_of(id)).is_less(0)
	assert_array([_memory.assembly_x, _memory.assembly_y]).is_equal([22, 22])
	_assert_out_of_reach(Vector2i(30500, 30500))


func test_a_turret_forward_of_the_goal_keeps_the_point_out_of_its_reach() -> void:
	# A seen turret 8.5 tiles before the target (on the wave's line): its distance from the goal
	# plus its range is 14 tiles, so 20 tiles back: 21 x 20 / 29 = 14 each way.
	AiRig.give(_world, 2, "defence_turret", 26, 26)
	_see_all()
	_launched()
	assert_array([_memory.assembly_x, _memory.assembly_y]).is_equal([18, 18])
	_assert_out_of_reach(Vector2i(26500, 26500))


func test_a_deep_defence_behind_the_goal_still_gets_an_assembly() -> void:
	# A turret 8.5 tiles behind the target, on the far side of it: measured along the line it asks
	# for no clearance (its reach ends 3 tiles short of the goal toward the wave), so the point stays
	# 6 tiles back and out of its reach; a bound by distance alone would have pushed it 20 back.
	AiRig.give(_world, 2, "defence_turret", 38, 38)
	_see_all()
	_launched()
	assert_array([_memory.assembly_x, _memory.assembly_y]).is_equal([POINT.x, POINT.y])
	_assert_out_of_reach(Vector2i(38500, 38500))


func test_a_turret_beside_the_line_asks_only_its_half_chord() -> void:
	# A turret 3 tiles off the line at the goal's place along it: back by its half chord
	# isqrt(5500^2 - d^2), not by its whole range.
	AiRig.give(_world, 2, "defence_turret", 35, 29)
	_see_all()
	_launched()
	assert_bool(_memory.assembly_x > 22 and _memory.assembly_x < POINT.x).is_true()
	_assert_out_of_reach(Vector2i(35500, 29500))


func test_buildings_that_cannot_hit_the_wave_do_not_push_the_point() -> void:
	# An anti-air gun (it cannot hit the ground), a barracks (no weapon) beside the target, and a
	# turret past the window (24 tiles from the goal): the point stays where it is with none.
	AiRig.give(_world, 2, "fossil_aa", 30, 30)
	AiRig.give(_world, 2, "barracks", 29, 31)
	AiRig.give(_world, 2, "defence_turret", 5, 32)
	_see_all()
	_launched()
	assert_array([_memory.assembly_x, _memory.assembly_y]).is_equal([POINT.x, POINT.y])


func test_hard_focus_fire_waits_while_the_wave_assembles() -> void:
	var level: AiDifficultyDef = _assembling()
	level.focus_fire = 1
	before_test()
	_arm_waves(level)
	_moving()
	# A seen enemy squad beside the wave: focus fire would send an ATTACK on it.
	var wave_at: Vector2i = _view().row_pos(_view().row_of(_squads()[0]))
	_enemy("rifle_squad", wave_at.x + 2000, wave_at.y)
	_see_all()
	_think(LAUNCH + 15)
	assert_array(_of(Command.Type.ATTACK)).is_empty()
	assert_int(_memory.assembly_tick).is_equal(LAUNCH)


func test_the_stall_answer_waits_while_the_wave_assembles() -> void:
	var tank: int = _moving()
	# Two of three units stand idle far from the target (past the stall's window), the tank still
	# marches: the stall answer would send an ATTACK or a scout; the assembly holds the wave.
	for id: int in _squads():
		_world.order[_row_in_world(id)] = World.Order.IDLE
	assert_int(_world.order[_row_in_world(tank)]).is_not_equal(World.Order.IDLE)
	for tick: int in range(LAUNCH + 15, LAUNCH + 600, 15):
		_think(tick)
		assert_array(_out).is_empty()
	assert_int(_army.stall_attacks() + _army.stall_scouts() + _army.stall_retries()).is_equal(0)
	assert_int(_memory.assembly_tick).is_equal(LAUNCH)


func test_the_wave_waits_until_its_share_of_value_is_at_the_point() -> void:
	var tank: int = _moving()
	# The two squads (200 of 1200) at the point: not enough.
	for id: int in _squads():
		_stand(id, POINT)
	_stand(tank, Vector2i(20, 20))
	_think(LAUNCH + 15)
	assert_array(_of(Command.Type.ATTACK_MOVE)).is_empty()
	assert_int(_memory.assembly_tick).is_equal(LAUNCH)
	# The tank comes within the reach (3, 3 away is past 3 tiles; 2, 2 is within): 1200 of 1200.
	_stand(tank, POINT - Vector2i(2, 2))
	_think(LAUNCH + 30)
	var sent: Array[Command] = _of(Command.Type.ATTACK_MOVE)
	assert_int(sent.size()).is_equal(1)
	assert_array([_point_of(sent[0])]).is_equal([_centre(TARGET)])
	assert_array(sent[0].unit_ids).is_equal(_members(AiArmy.WAVE))
	assert_int(_memory.assembly_tick).is_equal(AiMemory.NONE)
	assert_int(_army.assembly.released).is_equal(1)
	_think(LAUNCH + 45)
	assert_array(_of(Command.Type.ATTACK_MOVE)).is_empty()


func test_the_share_counts_value_not_heads() -> void:
	var tank: int = _moving()
	# The tank alone (1000 of 1200, 83 %) is past the share; the two squads are not there.
	_stand(tank, POINT)
	for id: int in _squads():
		_stand(id, Vector2i(14, 14))
	_think(LAUNCH + 15)
	assert_array([_point_of(_of(Command.Type.ATTACK_MOVE)[0])]).is_equal([_centre(TARGET)])


func test_the_timeout_counts_from_the_first_arrival() -> void:
	_moving()
	# Nobody at the point: no timeout however long the march takes.
	for tick: int in range(LAUNCH + 15, LAUNCH + 2 * TIMEOUT, 15):
		_think(tick)
		assert_array(_of(Command.Type.ATTACK_MOVE)).is_empty()
	assert_int(_memory.assembly_arrived).is_equal(AiMemory.NONE)
	# A squad (100 of 1200) reaches the point: the timeout starts.
	var first: int = LAUNCH + 2 * TIMEOUT + 5
	_stand(_squads()[0], POINT)
	_think(first)
	assert_int(_memory.assembly_arrived).is_equal(first)
	for tick: int in range(first + 15, first + TIMEOUT, 15):
		_think(tick)
		assert_array(_of(Command.Type.ATTACK_MOVE)).is_empty()
	_think(first + TIMEOUT)
	var sent: Array[Command] = _of(Command.Type.ATTACK_MOVE)
	assert_int(sent.size()).is_equal(1)
	assert_array([_point_of(sent[0])]).is_equal([_centre(TARGET)])
	assert_int(_memory.assembly_arrived).is_equal(AiMemory.NONE)


func test_a_wave_whose_units_all_stopped_goes_on() -> void:
	# Never stepped after the launch, the wave's units have no order yet: all idle, a wave cut off
	# on its way looks the same. It goes on at once (the stall answer takes it from there).
	_launched()
	_think(LAUNCH + 15)
	assert_array([_point_of(_of(Command.Type.ATTACK_MOVE)[0])]).is_equal([_centre(TARGET)])
	assert_int(_memory.assembly_tick).is_equal(AiMemory.NONE)


func test_no_assembly_when_off_near_or_climbing() -> void:
	before_test()
	_arm_waves(_assembling(0))
	_launched()
	assert_array([_point_of(_of(Command.Type.ATTACK_MOVE)[0])]).is_equal([_centre(TARGET)])
	# A goal no farther than the point plus the reach: straight there.
	before_test()
	var near: Vector2i = STAGING + Vector2i(5, 5)
	_target_at(near)
	_tank()
	_settle()
	_until(LAUNCH)
	assert_array([_point_of(_of(Command.Type.ATTACK_MOVE)[0])]).is_equal([_centre(near)])
	# A plateau climb's stage gathers the wave already.
	_memory.staging_x = STAGING.x
	_memory.staging_y = STAGING.y
	assert_array([_army.assembly.first_leg(_view(), _memory, TARGET, 12000)]).is_equal([POINT])
	_memory.wave_stage = 0
	assert_array([_army.assembly.first_leg(_view(), _memory, TARGET, 12000)]).is_equal([TARGET])


func test_the_all_in_skips_and_ends_an_assembly() -> void:
	_launched()
	assert_int(_memory.assembly_tick).is_equal(LAUNCH)
	_think(ALL_IN + 5)
	var sent: Array[Command] = _of(Command.Type.ATTACK_MOVE)
	assert_int(sent.size()).is_greater_equal(1)
	assert_array([_point_of(sent[0])]).is_equal([_centre(TARGET)])
	assert_int(_memory.assembly_tick).is_equal(AiMemory.NONE)


func test_a_wave_that_ends_forgets_its_assembly() -> void:
	_launched()
	for id: int in _members(AiArmy.WAVE):
		AiRig.kill(_world, _loop, _row_in_world(id))
	_think(LAUNCH + 15)
	assert_array([_memory.assembly_x, _memory.assembly_y, _memory.assembly_tick]).is_equal(
		[AiMemory.NONE, AiMemory.NONE, AiMemory.NONE]
	)


func test_mirrored_seats_assemble_at_mirrored_points() -> void:
	var memory2: AiMemory = AiMemory.create(_def())
	memory2.staging_x = 39 - STAGING.x
	memory2.staging_y = 39 - STAGING.y
	var mirror_goal: Vector2i = Vector2i(39, 39) - TARGET
	var second: Vector2i = _army.assembly.first_leg(
		PlayerView.of(_world, 2), memory2, mirror_goal, 12000
	)
	assert_array([second]).is_equal([Vector2i(39, 39) - POINT])


func test_the_levels_and_the_frozen_copies() -> void:
	assert_int(Rig.level_of("easy").assembly_tiles).is_greater(0)
	for level: String in Rig.LEVELS:
		var shipped: AiDifficultyDef = Rig.level_of(level)
		assert_int(shipped.assembly_reach_tiles).is_greater(0)
		assert_int(shipped.assembly_percent).is_between(1, 100)
		assert_int(shipped.assembly_ticks).is_greater(0)
	for frozen: String in Rig.LEVELS:
		var path: String = "res://data/dev/arena/ai_4b/difficulty/%s.tres" % frozen
		var copy: AiDifficultyDef = load(path) as AiDifficultyDef
		assert_int(copy.assembly_tiles).is_equal(0)


func test_the_assembly_makes_no_array_and_sends_no_command() -> void:
	var code: String = FileAccess.get_file_as_string("res://game/ai/AiAssembly.gd")
	for made: String in ["PackedInt32Array(", "PackedByteArray(", "Array[", ".duplicate("]:
		assert_bool(code.contains(made)).override_failure_message(made).is_false()
	for sent: String in ["Command.", "out.append", "rng", "randi", "randf"]:
		assert_bool(code.contains(sent)).override_failure_message(sent).is_false()
