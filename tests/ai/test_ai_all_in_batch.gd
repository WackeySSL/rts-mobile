extends "res://tests/ai/support/wave_suite.gd"
## The all-in's batches (plan row P895, `AiAllInBatch`): from `all_in_tick` the home squad joins
## the wave in the field once it is worth `all_in_batch_value` or `all_in_batch_ticks` have passed
## since the last batch, as one `ATTACK_MOVE`; both 0 keep the join of every think.


func test_the_levels_data() -> void:
	var want: Dictionary[String, Array] = {
		"easy": [0, 0], "normal": [3000, 450], "hard": [4000, 300]
	}
	for level: String in want:
		var def: AiDifficultyDef = Rig.level_of(level)
		assert_array([def.all_in_batch_value, def.all_in_batch_ticks]).is_equal(want[level])


func test_zero_keeps_the_join_of_every_think() -> void:
	_target_at()
	_settle()
	_think(ALL_IN)
	var late: int = _tank()
	_settle()
	_think(ALL_IN + 15)
	var sent: Array[Command] = _of(Command.Type.ATTACK_MOVE)
	assert_int(sent.size()).is_equal(1)
	assert_array(sent[0].unit_ids).is_equal(PackedInt32Array([late]))
	assert_int(_army.batch.batches).is_equal(0)  # Off: no batch is counted.


func test_joiners_wait_until_the_home_squad_is_worth_the_batch_value() -> void:
	_arm_batches(2 * _tank_value(), 0)
	_target_at()
	_settle()
	_think(ALL_IN)
	var first: int = _tank()
	_settle()
	for tick: int in [ALL_IN + 15, ALL_IN + 30, ALL_IN + 900]:
		_think(tick)
		assert_int(_with(first).size()).is_equal(0)  # One tank is not enough.
	assert_array(_members(AiArmy.HOME)).is_equal(PackedInt32Array([first]))
	var second: int = _tank(9500, 10500)
	_settle()
	_think(ALL_IN + 915)
	var sent: Array[Command] = _with(first)
	assert_int(sent.size()).is_equal(1)  # The batch goes as one order.
	assert_array(sent[0].unit_ids).is_equal(_sorted([first, second]))
	assert_array([sent[0].target_x, sent[0].target_y]).is_equal([32500, 32500])
	assert_array(_members(AiArmy.HOME)).is_empty()
	assert_int(_army.batch.batches).is_equal(1)


func test_joiners_go_anyway_once_the_batch_ticks_have_passed() -> void:
	_arm_batches(99999, 450)
	_target_at()
	_settle()
	_think(ALL_IN)
	var late: int = _tank()
	_settle()
	_think(ALL_IN + 15)  # The clock starts at the first think with joiners in the field.
	assert_array(_with(late)).is_empty()
	_think(ALL_IN + 450)
	assert_array(_with(late)).is_empty()
	_think(ALL_IN + 465)
	var sent: Array[Command] = _with(late)
	assert_int(sent.size()).is_equal(1)
	assert_array(sent[0].unit_ids).is_equal(PackedInt32Array([late]))
	# The clock starts again at the batch: the next joiner waits its own 450 ticks.
	var next: int = _tank(9500, 10500)
	_settle()
	_think(ALL_IN + 480)
	assert_array(_with(next)).is_empty()
	_think(ALL_IN + 900)
	assert_array(_with(next)).is_empty()
	_think(ALL_IN + 915)
	assert_array(_with(next)[0].unit_ids).is_equal(PackedInt32Array([next]))
	assert_int(_army.batch.batches).is_equal(2)


func test_with_no_batch_value_only_the_ticks_release_a_batch() -> void:
	_arm_batches(0, 450)
	_target_at()
	_settle()
	_think(ALL_IN)
	var late: int = _tank()
	_settle()
	_think(ALL_IN + 15)
	assert_array(_with(late)).is_empty()  # A value of 0 releases nothing on its own.
	_think(ALL_IN + 450)
	assert_array(_with(late)).is_empty()
	_think(ALL_IN + 465)
	assert_array(_with(late)[0].unit_ids).is_equal(PackedInt32Array([late]))


func test_the_value_releases_a_batch_before_the_ticks_do() -> void:
	_arm_batches(_tank_value(), 9000)
	_target_at()
	_settle()
	_think(ALL_IN)
	var late: int = _tank()
	_settle()
	_think(ALL_IN + 15)
	assert_array(_with(late)[0].unit_ids).is_equal(PackedInt32Array([late]))


func test_a_refused_batch_waits_and_changes_nothing() -> void:
	_arm_batches(_tank_value(), 0)
	_target_at()
	_settle()
	_think(ALL_IN)
	var late: int = _tank()
	_settle()
	_think(ALL_IN + 15, 0)  # No Command budget: nothing goes and no batch is counted.
	assert_array(_out).is_empty()
	assert_array(_members(AiArmy.HOME)).is_equal(PackedInt32Array([late]))
	assert_int(_army.batch.batches).is_equal(0)
	_think(ALL_IN + 30)
	assert_array(_with(late)[0].unit_ids).is_equal(PackedInt32Array([late]))


func test_a_null_level_never_batches() -> void:
	var off: AiAllInBatch = AiAllInBatch.create(null)
	assert_array([off.value_min, off.ticks_max]).is_equal([0, 0])
	assert_bool(off.ready(_view(), PackedInt32Array([1]))).is_true()


## The suite's level with the batch numbers.
func _arm_batches(value: int, ticks: int) -> void:
	var level: AiDifficultyDef = _level()
	level.all_in_batch_value = value
	level.all_in_batch_ticks = ticks
	_arm_waves(level)


## The value of a full-hp heavy tank, as the batch counts it.
func _tank_value() -> int:
	var view: PlayerView = _view()
	return AiIntel.value_at(view, view.type_index_of(&"heavy_tank"), 0x3FFFFFFF)


## The ATTACK_MOVEs of the last think that name unit `id` (a joiner, not the wave's own orders).
func _with(id: int) -> Array[Command]:
	var found: Array[Command] = []
	for command: Command in _of(Command.Type.ATTACK_MOVE):
		if command.unit_ids.has(id):
			found.append(command)
	return found


func _sorted(ids: Array) -> PackedInt32Array:
	var sorted: PackedInt32Array = PackedInt32Array(ids)
	sorted.sort()
	return sorted
