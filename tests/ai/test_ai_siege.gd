extends "res://tests/ai/support/control_suite.gd"
## The wave's siege (review row AI2b, `AiSiege`): a wave whose front is within the siege radius of
## a seen enemy building attacks the armed building whose range covers it (fewest hp first), else
## the nearest producer, else goes on with its attack-move; enemy units worth more than the share
## of the wave call the siege off. The wave stands on the control suite's field spot (tile 20, 20),
## its goal the target (32, 32).

## The suite's siege numbers (copied, so a tuning row of `data/ai/` cannot move them).
const SIEGE_TILES: int = 9
const UNITS: int = 50


func before_test() -> void:
	super()
	_arm_waves(_sieging())


## The suite's wave level with the siege numbers (`tiles` 0: off).
func _sieging(tiles: int = SIEGE_TILES) -> AiDifficultyDef:
	var level: AiDifficultyDef = _level()
	level.siege_radius_tiles = tiles
	level.siege_units_percent = UNITS
	return level


## The wave of two tanks and the squads (2200) on the field spot, every tile seen.
func _in_field() -> void:
	_two_tanks()
	_to_field()
	_see_all()


## The buildings the last think's `ATTACK_MOVE` orders went to (by their cell's centre), and no
## `ATTACK` (a lock would leave the units deaf to the defenders).
func _attacked() -> PackedInt32Array:
	assert_array(_of(Command.Type.ATTACK)).is_empty()
	var found: PackedInt32Array = PackedInt32Array()
	for command: Command in _of(Command.Type.ATTACK_MOVE):
		var cell: Vector2i = Vector2i(command.target_x, command.target_y) / 1000
		for id: int in _enemy_sites():
			var at: Vector2i = _view().row_pos(_view().row_of(id)) / 1000
			if at == cell:
				found.append(id)
	return found


## The ids of the enemy's buildings the view shows.
func _enemy_sites() -> PackedInt32Array:
	return _memory.seen_site_id


func test_a_turret_whose_range_covers_the_wave_is_the_first_target() -> void:
	_in_field()
	# 4 tiles east of the wave: inside the turret's 5.5-tile range.
	var turret: int = AiRig.give(_world, 2, "defence_turret", 24, 20)
	var shed: int = AiRig.give(_world, 2, "barracks", 22, 24)
	_see_all()
	_think(LAUNCH + 15)
	assert_array(_attacked()).is_equal(PackedInt32Array([turret]))
	assert_int(_memory.siege_target).is_equal(turret)
	assert_array([_memory.squad_goal_x[AiArmy.WAVE], _memory.squad_goal_y[AiArmy.WAVE]]).is_equal(
		[24, 20]
	)
	assert_int(_army.siege.sieges).is_equal(1)
	assert_int(shed).is_not_equal(turret)


func test_the_weakest_covering_turret_goes_first() -> void:
	_in_field()
	var first: int = AiRig.give(_world, 2, "defence_turret", 24, 20)
	var second: int = AiRig.give(_world, 2, "defence_turret", 20, 24)
	_hp(second, 100)
	_see_all()
	_think(LAUNCH + 15)
	assert_array(_attacked()).is_equal(PackedInt32Array([second]))
	assert_int(first).is_less(second)


func test_a_turret_that_covers_no_unit_yields_to_the_nearest_producer() -> void:
	_in_field()
	# 7 tiles east: inside the siege radius, out of the turret's range.
	AiRig.give(_world, 2, "defence_turret", 27, 20)
	var near: int = AiRig.give(_world, 2, "barracks", 22, 25)
	AiRig.give(_world, 2, "barracks", 25, 26)
	_see_all()
	_think(LAUNCH + 15)
	assert_array(_attacked()).is_equal(PackedInt32Array([near]))


func test_an_anti_air_gun_covering_the_wave_yields_to_a_producer() -> void:
	_in_field()
	# An anti-air gun 2 tiles off (it cannot hit the ground) and a barracks in the radius.
	AiRig.give(_world, 2, "fossil_aa", 22, 20)
	var shed: int = AiRig.give(_world, 2, "barracks", 22, 25)
	_see_all()
	_think(LAUNCH + 15)
	assert_array(_attacked()).is_equal(PackedInt32Array([shed]))


func test_the_cover_check_is_one_of_the_army_tests_and_stops_at_the_cap() -> void:
	_in_field()
	AiRig.give(_world, 2, "defence_turret", 24, 20)
	_see_all()
	_think(LAUNCH + 15)
	_army.tests = _army.tests_max - 1
	_memory.siege_target = AiMemory.NONE
	# One test left: the site scan takes it, so no wave unit is checked and nothing is covered.
	assert_int(_army.siege.pick(_army, _view(), _memory, TARGET, _army.wave_value())).is_equal(-1)
	assert_int(_army.tests).is_equal(_army.tests_max)


func test_a_kept_target_sends_no_new_order_and_a_dead_one_is_re_picked() -> void:
	_in_field()
	var turret: int = AiRig.give(_world, 2, "defence_turret", 24, 20)
	var shed: int = AiRig.give(_world, 2, "barracks", 22, 25)
	_see_all()
	_think(LAUNCH + 15)
	assert_array(_attacked()).is_equal(PackedInt32Array([turret]))
	_think(LAUNCH + 30)
	assert_array(_out).is_empty()
	AiRig.kill(_world, _loop, _row_in_world(turret))
	_see_all()
	_think(LAUNCH + 45)
	assert_array(_attacked()).is_equal(PackedInt32Array([shed]))
	assert_int(_army.siege.sieges).is_equal(2)


func test_with_nothing_to_siege_the_attack_move_goes_on() -> void:
	_in_field()
	var shed: int = AiRig.give(_world, 2, "barracks", 22, 25)
	_see_all()
	_think(LAUNCH + 15)
	assert_array(_attacked()).is_equal(PackedInt32Array([shed]))
	AiRig.kill(_world, _loop, _row_in_world(shed))
	_see_all()
	_think(LAUNCH + 30)
	assert_int(_memory.siege_target).is_equal(AiMemory.NONE)
	var sent: Array[Command] = _of(Command.Type.ATTACK_MOVE)
	assert_int(sent.size()).is_equal(1)
	assert_array([Vector2i(sent[0].target_x, sent[0].target_y)]).is_equal([_centre(TARGET)])


func test_enemy_units_over_the_share_call_the_siege_off() -> void:
	_in_field()
	AiRig.give(_world, 2, "defence_turret", 24, 20)
	# Two heavy tanks (2000) 3 tiles off: over 50 % of the wave's 2200.
	_enemy("heavy_tank", FIELD.x + 3000, FIELD.y)
	_enemy("heavy_tank", FIELD.x, FIELD.y + 3000)
	_see_all()
	_think(LAUNCH + 15)
	assert_array(_attacked()).is_empty()
	assert_int(_memory.siege_target).is_equal(AiMemory.NONE)


func test_an_unseen_building_is_no_target() -> void:
	_in_field()
	AiRig.give(_world, 2, "defence_turret", 24, 20)
	_world.fog.visible.fill(0)
	_think(LAUNCH + 15)
	assert_array(_attacked()).is_empty()


func test_off_and_while_assembling() -> void:
	before_test()
	_arm_waves(_sieging(0))
	_in_field()
	AiRig.give(_world, 2, "defence_turret", 24, 20)
	_see_all()
	_think(LAUNCH + 15)
	assert_array(_attacked()).is_empty()
	# A wave at its assembly point does not siege (it would be pulled in before it gathered).
	before_test()
	_in_field()
	AiRig.give(_world, 2, "defence_turret", 24, 20)
	_see_all()
	_memory.assembly_x = 20
	_memory.assembly_y = 20
	_memory.assembly_tick = LAUNCH
	_army.assembly.timeout_ticks = 0
	_army.assembly.release_percent = 101
	_think(LAUNCH + 15)
	assert_array(_attacked()).is_empty()


func test_the_levels_and_the_frozen_copies() -> void:
	assert_int(Rig.level_of("easy").siege_radius_tiles).is_equal(0)
	for level: String in ["normal", "hard"]:
		var shipped: AiDifficultyDef = Rig.level_of(level)
		assert_int(shipped.siege_radius_tiles).is_greater(0)
		assert_int(shipped.siege_units_percent).is_between(1, 100)
	for frozen: String in Rig.LEVELS:
		var path: String = "res://data/dev/arena/ai_4b/difficulty/%s.tres" % frozen
		var copy: AiDifficultyDef = load(path) as AiDifficultyDef
		assert_int(copy.siege_radius_tiles).is_equal(0)


func test_the_siege_reads_only_the_view_and_sends_no_command() -> void:
	var code: String = FileAccess.get_file_as_string("res://game/ai/AiSiege.gd")
	for banned: String in ["World", "Command.", "out.append", "rng", "randi", "randf"]:
		assert_bool(code.contains(banned)).override_failure_message(banned).is_false()
	for made: String in ["PackedInt32Array(", "PackedByteArray(", ".duplicate("]:
		assert_bool(code.contains(made)).override_failure_message(made).is_false()


# --- The producer attack (P895c) -----------------------------------------------------------------


func test_a_producer_with_no_enemy_unit_near_gets_an_attack() -> void:
	var shed: int = _producer_case()
	_think(LAUNCH + 15)
	var sent: Array[Command] = _of(Command.Type.ATTACK)
	assert_int(sent.size()).is_equal(1)
	assert_int(sent[0].target_id).is_equal(shed)
	assert_array(sent[0].unit_ids).is_equal(_members(AiArmy.WAVE))
	assert_array(_of(Command.Type.ATTACK_MOVE)).is_empty()
	assert_array([_army.siege.sieges, _army.siege.producer_attacks]).is_equal([1, 1])
	# Kept: no new order while the pick and the lock stay.
	_think(LAUNCH + 30)
	assert_array(_out).is_empty()


func test_an_enemy_unit_near_the_front_makes_it_the_attack_move() -> void:
	var shed: int = _producer_case()
	_enemy("rifle_squad", FIELD.x + 3000, FIELD.y)  # 3 tiles off: within half the radius.
	_see_all()
	_think(LAUNCH + 15)
	assert_array(_attacked()).is_equal(PackedInt32Array([shed]))
	assert_int(_army.siege.producer_attacks).is_equal(0)


func test_a_lock_turns_back_to_the_attack_move_when_an_enemy_unit_comes_near() -> void:
	var shed: int = _producer_case()
	_think(LAUNCH + 15)
	assert_int(_of(Command.Type.ATTACK)[0].target_id).is_equal(shed)
	var foe: int = _enemy("rifle_squad", FIELD.x + 3000, FIELD.y)
	_see_all()
	_think(LAUNCH + 30)
	assert_array(_attacked()).is_equal(PackedInt32Array([shed]))  # The same pick, unlocked.
	_world.hp[_row_in_world(foe)] = 0
	AiRig.step(_world, _loop)
	_see_all()
	_think(LAUNCH + 45)
	assert_int(_of(Command.Type.ATTACK)[0].target_id).is_equal(shed)  # Locked again.
	assert_int(_army.siege.producer_attacks).is_equal(2)


func test_an_armed_pick_is_never_locked() -> void:
	_producer_case()
	var turret: int = AiRig.give(_world, 2, "defence_turret", 24, 20)
	_see_all()
	_think(LAUNCH + 15)
	assert_array(_attacked()).is_equal(PackedInt32Array([turret]))


func test_off_the_producer_is_attack_moved() -> void:
	var shed: int = _producer_case(0)
	_think(LAUNCH + 15)
	assert_array(_attacked()).is_equal(PackedInt32Array([shed]))
	assert_int(_army.siege.producer_attacks).is_equal(0)


func test_the_producer_attack_levels_and_frozen_copies() -> void:
	var want: Dictionary[String, int] = {"easy": 0, "normal": 1, "hard": 1}
	for level: String in want:
		assert_int(Rig.level_of(level).siege_producer_attack).is_equal(want[level])
		var path: String = "res://data/dev/arena/ai_4b/difficulty/%s.tres" % level
		assert_int((load(path) as AiDifficultyDef).siege_producer_attack).is_equal(0)


## The siege level with the producer attack at `on`, the wave in the field and a seen barracks in
## the radius, nothing armed and no enemy unit near; the barracks' id.
func _producer_case(on: int = 1) -> int:
	before_test()
	var level: AiDifficultyDef = _sieging()
	level.siege_producer_attack = on
	_arm_waves(level)
	_in_field()
	var shed: int = AiRig.give(_world, 2, "barracks", 22, 25)
	_see_all()
	return shed
