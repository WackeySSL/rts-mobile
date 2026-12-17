extends "res://tests/ai/support/control_suite.gd"
## The press of a wave (review row AI2a, `AiPress`): the kill count from the view (a watched enemy
## row the view no longer shows counts only where a wave unit still sees its last point, less the
## row's possible travel), the trade (kills against value lost since the launch), the retreat only
## on a collapse, and the recall that needs the threat to outweigh the home squad and half the wave.
## The kill count is an approximation (no sim counter): these cases pin that a row that walked out
## of sight, or whose watchers left, is never counted.

## The suite's press numbers (copied, so a tuning row of `data/ai/` cannot move them).
const TRADE: int = 100
const COLLAPSE: int = 15
const COLLAPSE_RATIO: int = 200
## The margin off a watcher's sight (milli-tiles).
const MARGIN: int = 500
## A spot well inside the map for the kill-count cases, its watcher being a heavy tank (sight 7000,
## cannon range 5000) and the enemy a rifle squad (speed 67, range 4000).
const WATCHER: Vector2i = Vector2i(20500, 20500)


func before_test() -> void:
	super()
	_arm_waves(_pressing())


## The suite's wave level with the press numbers (`trade` 0: off) and no assembly.
func _pressing(trade: int = TRADE) -> AiDifficultyDef:
	var level: AiDifficultyDef = _level()
	level.press_trade_percent = trade
	level.collapse_percent = COLLAPSE
	level.collapse_ratio_percent = COLLAPSE_RATIO
	level.press_sight_margin_milli = MARGIN
	level.recall_wave_percent = 50 if trade > 0 else 0
	return level


## A watcher tank of the wave at WATCHER (a member of the WAVE squad, nothing launched) and an
## enemy rifle squad `gap` milli-tiles east of it, both seen; returns [watcher, enemy].
func _watch_pair(gap: int) -> PackedInt32Array:
	var watcher: int = _tank(WATCHER.x, WATCHER.y)
	var enemy: int = _enemy("rifle_squad", WATCHER.x + gap, WATCHER.y)
	_settle()
	_refresh(100)
	_memory.member_id = PackedInt32Array([watcher])
	_memory.member_squad = PackedInt32Array([AiArmy.WAVE])
	_army.tests = 0
	_army.press.track(_army, _view(), _memory, WATCHER)
	assert_array(_memory.watch_id).contains([enemy])
	return PackedInt32Array([watcher, enemy])


## The intel refresh at `tick` (the seen lists the press reads).
func _refresh(tick: int) -> void:
	_world.tick = tick
	_intel.refresh(_view(), _memory)


## The press's watch at `tick` with a fresh test budget, as an ARMY think starts one.
func _track(tick: int) -> void:
	_refresh(tick)
	_army.tests = 0
	_army.press.track(_army, _view(), _memory, WATCHER)


func test_a_watched_row_that_dies_in_sight_counts_as_killed() -> void:
	# 5200 east: inside the tank's sight less the margin and the squad's 15-tick travel
	# (7000 - 500 - 1005 = 5495), outside its cannon's 5000.
	var pair: PackedInt32Array = _watch_pair(5200)
	AiRig.kill(_world, _loop, _row_in_world(pair[1]))
	_settle()
	_track(115)
	assert_int(_memory.wave_killed_value).is_equal(100)
	assert_int(_army.press.kills).is_equal(1)
	# Counted once: it is no longer watched.
	_track(130)
	assert_int(_memory.wave_killed_value).is_equal(100)


func test_the_sight_margin_is_taken_off() -> void:
	# 5700 east: inside the sight less the squad's travel alone (5995), past it less the margin
	# too (5495): not counted.
	var pair: PackedInt32Array = _watch_pair(5700)
	AiRig.kill(_world, _loop, _row_in_world(pair[1]))
	_settle()
	_track(115)
	assert_int(_memory.wave_killed_value).is_equal(0)


func test_the_count_is_one_of_the_army_tests_and_stops_at_the_cap() -> void:
	var pair: PackedInt32Array = _watch_pair(5200)
	AiRig.kill(_world, _loop, _row_in_world(pair[1]))
	_settle()
	_refresh(115)
	_army.tests = _army.tests_max
	_army.press.track(_army, _view(), _memory, WATCHER)
	assert_int(_memory.wave_killed_value).is_equal(0)


func test_a_row_that_walks_out_of_sight_is_not_counted() -> void:
	# 6500 east: in sight, but past 5495: a squad there could have left the sight by now.
	var pair: PackedInt32Array = _watch_pair(6500)
	_put(pair[1], WATCHER.x + 9000, WATCHER.y)
	_settle()
	assert_int(_view().row_of(pair[1])).is_less(0)
	_track(115)
	assert_int(_memory.wave_killed_value).is_equal(0)
	assert_int(_army.press.kills).is_equal(0)


func test_a_row_whose_watchers_left_is_not_counted() -> void:
	var pair: PackedInt32Array = _watch_pair(5200)
	# The watcher drives 10 tiles away; the enemy squad drops out of the view where it stands.
	_put(pair[0], WATCHER.x - 10000, WATCHER.y)
	_settle()
	assert_int(_view().row_of(pair[1])).is_less(0)
	_track(115)
	assert_int(_memory.wave_killed_value).is_equal(0)


func test_an_armed_building_that_falls_in_sight_counts_at_its_value() -> void:
	var watcher: int = _tank(WATCHER.x, WATCHER.y)
	# A turret (range 5500) 6000 west of the tank: out of each other's reach, inside its sight.
	var turret: int = AiRig.give(_world, 2, "defence_turret", 14, 20)
	_settle()
	_refresh(100)
	_memory.member_id = PackedInt32Array([watcher])
	_memory.member_squad = PackedInt32Array([AiArmy.WAVE])
	_army.press.track(_army, _view(), _memory, WATCHER)
	assert_array(_memory.watch_id).contains([turret])
	var value: int = AiIntel.value_of(_view(), _view().row_of(turret))
	AiRig.kill(_world, _loop, _row_in_world(turret))
	_settle()
	_track(115)
	assert_int(_memory.wave_killed_value).is_equal(value)


func test_a_watcher_on_low_ground_does_not_count_a_row_gone_on_high_ground() -> void:
	var pair: PackedInt32Array = _watch_pair(5200)
	# The enemy's cell is high ground (ADR 0055): a tank below cannot see it, so a row gone from
	# there is not counted.
	var relief: ReliefFacts = ReliefFacts.new()
	relief.active = true
	relief.cols = 40
	relief.rows = 40
	relief.height.resize(40 * 40)
	relief.height.fill(MapRelief.LOW)
	relief.height[20 * 40 + 25] = MapRelief.HIGH
	_memory.relief = relief
	AiRig.kill(_world, _loop, _row_in_world(pair[1]))
	_settle()
	_track(115)
	assert_int(_memory.wave_killed_value).is_equal(0)


## The relief of the kill-count cases: low ground with one high cell at tile (column, 20).
func _high_at(column: int) -> void:
	var relief: ReliefFacts = ReliefFacts.new()
	relief.active = true
	relief.cols = 40
	relief.rows = 40
	relief.height.resize(40 * 40)
	relief.height.fill(MapRelief.LOW)
	relief.height[20 * 40 + column] = MapRelief.HIGH
	_memory.relief = relief


## Kills the enemy of a pair `gap` milli-tiles east of the watcher, its cell high ground, with the
## world's `sight_up_tiles` at `up`, and returns the value the press counted.
func _killed_on_high_ground(gap: int, up: int) -> int:
	_world.sight_up_tiles = up
	var pair: PackedInt32Array = _watch_pair(gap)
	_high_at((WATCHER.x + gap) / 1000)
	AiRig.kill(_world, _loop, _row_in_world(pair[1]))
	_settle()
	_track(115)
	return _memory.wave_killed_value


func test_a_low_watcher_within_the_sight_up_reach_counts_a_row_gone_from_high_ground() -> void:
	# ADR 0055 section 4, amended: the fog shows a low unit the plateau cells within
	# `sight_up_tiles` (3) of it, so a kill one tile up the cliff is seen and counted.
	assert_int(_killed_on_high_ground(1000, 3)).is_greater(0)


func test_a_low_watcher_beyond_the_sight_up_reach_or_with_a_short_number_counts_nothing() -> void:
	# Three tiles and a bit away, beyond the reach less the margin and the row's travel (3).
	assert_int(_killed_on_high_ground(3200, 3)).is_equal(0)
	# The same kill one tile up is unseen with 0 (the old rule) and with 1 (the reach less the
	# margin and the travel is gone): the number decides.
	before_test()
	assert_int(_killed_on_high_ground(1000, 0)).is_equal(0)
	before_test()
	assert_int(_killed_on_high_ground(1000, 1)).is_equal(0)


func test_a_row_gone_from_a_ramp_is_not_counted_by_a_low_watcher() -> void:
	# The enemy's cell is a ramp: within one think the squad may have stepped up onto the plateau,
	# out of a low watcher's sight, so a row gone from there is not counted.
	var pair: PackedInt32Array = _watch_pair(5200)
	var relief: ReliefFacts = ReliefFacts.new()
	relief.active = true
	relief.cols = 40
	relief.rows = 40
	relief.height.resize(40 * 40)
	relief.height.fill(MapRelief.LOW)
	relief.height[20 * 40 + 25] = MapRelief.RAMP
	_memory.relief = relief
	AiRig.kill(_world, _loop, _row_in_world(pair[1]))
	_settle()
	_track(115)
	assert_int(_memory.wave_killed_value).is_equal(0)


func test_the_watch_lists_are_reused_and_count_as_tests() -> void:
	_watch_pair(5200)
	var size: int = _memory.watch_id.size()
	assert_int(_memory.watch_count).is_equal(1)
	assert_int(_army.tests).is_greater(0)
	_track(115)
	_track(130)
	assert_int(_memory.watch_id.size()).is_equal(size)
	# A cap of nothing left watches nothing.
	_refresh(145)
	_army.tests = _army.tests_max
	_army.press.track(_army, _view(), _memory, WATCHER)
	assert_int(_memory.watch_count).is_equal(0)


func test_winning_is_kills_against_value_lost() -> void:
	_memory.wave_killed_value = 400
	assert_bool(_army.press.winning(_memory, 400)).is_true()
	assert_bool(_army.press.winning(_memory, 401)).is_false()
	assert_bool(_army.press.winning(_memory, 0)).is_true()


@warning_ignore("integer_division")
func test_with_the_press_on_a_loss_short_of_a_collapse_keeps_the_wave_out() -> void:
	var tanks: PackedInt32Array = _two_tanks()
	_to_field()
	# 2200 at the launch; one tank gone and the other at 30 % leaves 500, under P180's 50 % (a
	# retreat without the press) but over the collapse's 15 % (330).
	_hp(tanks[0], 0)
	_hp(tanks[1], _max_hp() * 30 / 100)
	AiRig.step(_world, _loop)
	_think(LAUNCH + 15)
	assert_array(_of(Command.Type.MOVE)).is_empty()
	assert_int(_army.retreats).is_equal(0)
	assert_int(_army.press.held).is_equal(1)
	# Held once a wave, not once a think.
	_think(LAUNCH + 30)
	assert_int(_army.retreats).is_equal(0)
	assert_int(_army.press.held).is_equal(1)
	# Without the press the same wave goes home.
	before_test()
	_arm_waves(_pressing(0))
	tanks = _two_tanks()
	_to_field()
	_hp(tanks[0], 0)
	_hp(tanks[1], _max_hp() * 30 / 100)
	AiRig.step(_world, _loop)
	_think(LAUNCH + 15)
	assert_int(_army.retreats).is_equal(1)


## A heavy tank's max hp.
func _max_hp() -> int:
	return _view().type_max_hp[AiRig.type_of(_world, "heavy_tank")]


func test_a_collapse_pulls_the_wave_home() -> void:
	var tanks: PackedInt32Array = _two_tanks()
	_to_field()
	# One squad left: 100 of 2200 is under 15 %.
	for id: int in tanks:
		_hp(id, 0)
	_hp(_squads()[0], 0)
	AiRig.step(_world, _loop)
	_think(LAUNCH + 15)
	assert_int(_army.retreats).is_equal(1)
	assert_array(_of(Command.Type.MOVE)).is_not_empty()


func test_outnumbered_and_losing_retreats_but_winning_holds() -> void:
	var tanks: PackedInt32Array = _two_tanks()
	_to_field()
	_hp(tanks[0], 0)
	AiRig.step(_world, _loop)
	# 1200 left against three heavy tanks (3000): past 200 %.
	for step: int in 3:
		_enemy("heavy_tank", FIELD.x + 1000, FIELD.y + step * 500)
	_see_all()
	# Winning the trade (kills over the 1000 lost): it holds.
	_memory.wave_killed_value = 1000
	_think(LAUNCH + 15)
	assert_int(_army.retreats).is_equal(0)
	# Losing it: home.
	_memory.wave_killed_value = 0
	_think(LAUNCH + 30)
	assert_int(_army.retreats).is_equal(1)


func test_a_recall_needs_the_threat_to_outweigh_home_and_half_the_wave() -> void:
	_two_tanks()
	_to_field()
	# No home squad, a wave of 2200: one tank at the base (1000) recalled the wave before; now the
	# threat must pass (0 + 1100) x 200 %.
	_enemy("heavy_tank", NEAR.x, NEAR.y)
	_see_all()
	for tick: int in [LAUNCH + 15, LAUNCH + 30, LAUNCH + 45, LAUNCH + 60]:
		_think(tick)
	assert_int(_army.recalls).is_equal(0)
	# Three tanks (3000) pass 2200.
	_enemy("heavy_tank", NEAR.x, NEAR.y + 500)
	_enemy("heavy_tank", NEAR.x + 500, NEAR.y)
	_see_all()
	_think(LAUNCH + 75)
	assert_int(_army.recalls).is_equal(1)


func test_the_levels_and_the_frozen_copies() -> void:
	assert_int(Rig.level_of("easy").press_trade_percent).is_equal(0)
	for level: String in ["normal", "hard"]:
		var shipped: AiDifficultyDef = Rig.level_of(level)
		assert_int(shipped.press_trade_percent).is_greater(0)
		assert_int(shipped.collapse_percent).is_between(1, 99)
		assert_int(shipped.collapse_ratio_percent).is_greater(100)
	for frozen: String in Rig.LEVELS:
		var path: String = "res://data/dev/arena/ai_4b/difficulty/%s.tres" % frozen
		var copy: AiDifficultyDef = load(path) as AiDifficultyDef
		assert_int(copy.press_trade_percent).is_equal(0)


func test_the_press_reads_only_the_view_and_sends_no_command() -> void:
	var code: String = FileAccess.get_file_as_string("res://game/ai/AiPress.gd")
	for banned: String in ["World", "Command.", "out.append", "rng", "randi", "randf"]:
		assert_bool(code.contains(banned)).override_failure_message(banned).is_false()
