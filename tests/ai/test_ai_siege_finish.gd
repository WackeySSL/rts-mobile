extends "res://tests/ai/support/control_suite.gd"
## The siege's close-out finish (the lead's row after the generated sweep, M1; `AiSiege._finish`):
## while the siege keeps its target and no seen enemy unit is near the front, the wave's members
## with no target (M1c: a shooter is never pulled) out of their weapon's range of it get the
## siege's `ATTACK_MOVE` to its cell again, at most once each `siege_finish_ticks`; and an armed
## building whose ring the Headquarters' ground does not reach is no target. The wave stands on the
## control suite's field spot (tile 20, 20).

const SIEGE_TILES: int = 9
const UNITS: int = 50
const FINISH: int = 150
## A barracks 7 tiles east of the wave: inside the siege radius, outside every member's range.
const SHED_AT: Vector2i = Vector2i(27, 20)


func before_test() -> void:
	super()
	_arm_waves(_finishing(), _no_stall())


## The suite's def with the stall answer off (P555b): the World is not stepped here, so the wave
## stands still and would read as stalled.
func _no_stall() -> OpponentDef:
	var def: OpponentDef = _def()
	def.unseen_hit_shift_tiles = 0
	def.stall_window_ticks = 0
	return def


func _finishing(ticks: int = FINISH) -> AiDifficultyDef:
	var level: AiDifficultyDef = _level()
	level.siege_radius_tiles = SIEGE_TILES
	level.siege_units_percent = UNITS
	level.siege_finish_ticks = ticks
	return level


## The wave on the field spot with the barracks seen, sieged at `LAUNCH + 15`; the barracks' id.
func _sieged() -> int:
	_two_tanks()
	_to_field()
	var shed: int = AiRig.give(_world, 2, "barracks", SHED_AT.x, SHED_AT.y)
	_see_all()
	_think(LAUNCH + 15)
	assert_int(_memory.siege_target).is_equal(shed)
	assert_int(_of(Command.Type.ATTACK_MOVE).size()).is_equal(1)
	return shed


func _cell_of(id: int) -> Vector2i:
	return _view().row_pos(_view().row_of(id)) / PlayerView.MILLI_PER_TILE


func test_the_levels_and_the_frozen_copies() -> void:
	for level: String in ["normal", "hard"]:
		assert_int(Rig.level_of(level).siege_finish_ticks).is_equal(FINISH)
	assert_int(Rig.level_of("easy").siege_finish_ticks).is_equal(0)
	assert_int(AiDifficultyDef.new().siege_finish_ticks).is_equal(0)


## The members out of range get the siege's attack-move again once `FINISH` ticks have passed
## since the siege's own send, not before; every member is out of range here, so all are sent.
func test_the_members_out_of_range_are_sent_again_after_the_finish_ticks() -> void:
	var shed: int = _sieged()
	_think(LAUNCH + 15 + FINISH - 15)
	assert_array(_out).is_empty()
	_think(LAUNCH + 15 + FINISH)
	var sent: Array[Command] = _of(Command.Type.ATTACK_MOVE)
	assert_int(sent.size()).is_equal(1)
	assert_array([sent[0].target_x / 1000, sent[0].target_y / 1000]).is_equal(
		[_cell_of(shed).x, _cell_of(shed).y]
	)
	assert_array(sent[0].unit_ids).is_equal(_members(AiArmy.WAVE))
	assert_int(_army.siege.finishes).is_equal(1)
	assert_array(_of(Command.Type.ATTACK)).is_empty()


## No flood: over 40 thinks (600 ticks) the kept target gets the first send and then at most one
## finish each 150 ticks.
func test_the_finish_never_floods_the_command_queue() -> void:
	_sieged()
	var sent: int = 0
	for step: int in range(1, 41):
		_think(LAUNCH + 15 + 15 * step)
		sent += _out.size()
	assert_int(sent).is_equal(4)  # At +150, +300, +450 and +600.
	assert_int(_army.siege.finishes).is_equal(4)


## A member in range of the target is left alone: only the late ones are sent.
func test_a_member_in_range_is_not_sent_again() -> void:
	var shed: int = _sieged()
	var wave: PackedInt32Array = _members(AiArmy.WAVE)
	var near: Vector2i = _view().row_pos(_view().row_of(shed)) - Vector2i(1500, 0)
	_put(wave[0], near.x, near.y)
	_think(LAUNCH + 15 + FINISH)
	var sent: Array[Command] = _of(Command.Type.ATTACK_MOVE)
	assert_int(sent.size()).is_equal(1)
	assert_bool(sent[0].unit_ids.has(wave[0])).is_false()
	assert_int(sent[0].unit_ids.size()).is_equal(wave.size() - 1)


## M1c: a shooter (a target, here a building outside the siege radius) is never pulled away; a
## member stuck on its attack-move with no target is sent like an idle one.
func test_a_shooter_stays_and_a_stuck_attack_mover_is_sent() -> void:
	_sieged()
	var wave: PackedInt32Array = _members(AiArmy.WAVE)
	var hut: int = AiRig.give(_world, 2, "barracks", 20, 32)  # Outside the siege radius.
	_world.target[_row_in_world(wave[0])] = hut
	_world.order[_row_in_world(wave[1])] = World.Order.ATTACK_MOVE
	_think(LAUNCH + 15 + FINISH)
	assert_int(_army.siege.finishes).is_equal(1)  # The kept target's finish, not a new siege.
	var sent: Array[Command] = _of(Command.Type.ATTACK_MOVE)
	assert_int(sent.size()).is_equal(1)
	assert_bool(sent[0].unit_ids.has(wave[0])).is_false()
	assert_bool(sent[0].unit_ids.has(wave[1])).is_true()
	assert_int(sent[0].unit_ids.size()).is_equal(wave.size() - 1)


## With every member shooting nothing is sent, and the finish does not count.
func test_an_all_shooting_wave_gets_no_finish() -> void:
	var shed: int = _sieged()
	for id: int in _members(AiArmy.WAVE):
		_world.target[_row_in_world(id)] = shed
	_think(LAUNCH + 15 + FINISH)
	assert_array(_out).is_empty()
	assert_int(_army.siege.finishes).is_equal(0)


func test_seen_enemy_units_near_the_front_hold_the_finish() -> void:
	_sieged()
	_enemy("rifle_squad", 21500, 20500)
	_see_all()
	_think(LAUNCH + 15 + FINISH)
	assert_array(_out).is_empty()
	assert_int(_army.siege.finishes).is_equal(0)


func test_with_the_finish_off_a_kept_target_sends_nothing_more() -> void:
	_arm_waves(_finishing(0), _no_stall())
	_sieged()
	for step: int in range(1, 41):
		_think(LAUNCH + 15 + 15 * step)
		assert_array(_out).is_empty()


## An armed building whose ring the Headquarters' ground does not reach is passed over (a gun on a
## walled plateau would hold the siege forever): the producer is the target instead.
func test_a_gun_the_ground_does_not_reach_is_no_target() -> void:
	_two_tanks()
	_to_field()
	var turret: int = AiRig.give(_world, 2, "defence_turret", 24, 20)
	var shed: int = AiRig.give(_world, 2, "barracks", 22, 25)
	_see_all()
	var relief: ReliefFacts = ReliefFacts.new()
	relief.active = true
	relief.ground.resize(_world.map_cols * _world.map_rows)
	relief.ground.fill(10)
	for line: int in range(17, 24):
		for col: int in range(21, 28):
			relief.ground[line * _world.map_cols + col] = ReliefFacts.NONE
	_memory.relief = relief
	_think(LAUNCH + 15)
	assert_int(_memory.siege_target).is_equal(shed)
	assert_int(turret).is_not_equal(shed)


## One flow key for the whole finish: the late members are one attack-move group, so after the sim
## applies it they share one group cell (the key of their flow field), whatever their number.
func test_the_finished_members_share_one_flow_key() -> void:
	var shed: int = _sieged()
	_think(LAUNCH + 15 + FINISH)
	var sent: Array[Command] = _of(Command.Type.ATTACK_MOVE)
	assert_int(sent.size()).is_equal(1)
	AiRig.step(_world, _loop, sent)
	var cells: Dictionary[int, bool] = {}
	for id: int in sent[0].unit_ids:
		var row: int = _row_in_world(id)
		if row >= 0:
			cells[_world.group_cell[row]] = true
	assert_int(cells.size()).is_equal(1)
	assert_bool(cells.keys()[0] >= 0).is_true()
	assert_int(shed).is_greater(0)
