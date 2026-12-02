extends "res://tests/ai/support/wave_suite.gd"
## The counter after a won defence (review row AI3, `AiCounter`): a threat at the base whose seen
## value falls under the percent of its peak (killed, or gone) makes the next wave go at once, under
## the strength and before the wave tick; a threat too small does not; on hand-built Worlds read
## through `PlayerView`. The home squads (two rifle squads, 400) are under the suite's strength.

const PERCENT: int = 50
const LEAST: int = 500
## Where the enemy tank stands: within the defence radius of player 1's base.
const NEAR: Vector2i = Vector2i(12500, 12500)
const AFTER: int = 500


func before_test() -> void:
	super()
	var level: AiDifficultyDef = _level()
	level.counter_loss_percent = PERCENT
	level.counter_min_value = LEAST
	_arm_waves(level)
	_target_at()
	_see_all()


## A tank threat stands for a while (noted), then `ended` ends it: true kills it.
func _threat_then(ended: bool) -> int:
	var tank: int = _enemy("heavy_tank", NEAR.x, NEAR.y)
	_settle()
	for tick: int in range(AFTER, AFTER + 60, 15):
		_think(tick)
	if ended:
		AiRig.kill(_world, _loop, _row_in_world(tank))
	else:
		_put(tank, 38000, 38000)
	return tank


func test_a_won_defence_launches_the_next_wave_at_once_under_the_strength() -> void:
	_threat_then(true)
	_think(AFTER + 75)
	var sent: Array[Command] = _of(Command.Type.ATTACK_MOVE)
	assert_int(sent.size()).is_equal(1)
	assert_array(sent[0].unit_ids).is_equal(_squads())
	assert_int(_memory.wave_count).is_equal(1)
	assert_bool(_memory.counter_due).is_false()
	assert_int(_memory.counter_peak).is_equal(0)
	assert_int(_memory.counters).is_equal(1)


func test_a_threat_too_small_sends_no_counter() -> void:
	# A dead rifle squad (worth 200) is under the least value.
	var squad: int = _enemy("rifle_squad", NEAR.x, NEAR.y)
	_settle()
	for tick: int in range(AFTER + 90, AFTER + 150, 15):
		_think(tick)
	AiRig.kill(_world, _loop, _row_in_world(squad))
	_think(AFTER + 165)
	assert_array(_of(Command.Type.ATTACK_MOVE)).is_empty()
	assert_int(_memory.wave_count).is_equal(0)


func test_a_threat_that_falls_under_the_percent_while_it_stands_counters() -> void:
	# Two tanks (2000) stand; one dies: 1000 is not under 50 % of 2000; the second's death is.
	var first: int = _enemy("heavy_tank", NEAR.x, NEAR.y)
	var second: int = _enemy("heavy_tank", NEAR.x + 600, NEAR.y)
	_settle()
	for tick: int in range(AFTER, AFTER + 60, 15):
		_think(tick)
	AiRig.kill(_world, _loop, _row_in_world(first))
	_think(AFTER + 75)
	assert_bool(_memory.counter_due).is_false()
	assert_int(_memory.counter_peak).is_equal(2000)
	_world.hp[_row_in_world(second)] = 300
	_think(AFTER + 90)
	assert_int(_memory.counters).is_equal(1)


func test_off_the_same_won_defence_waits_for_the_strength() -> void:
	_arm_waves(_level())
	_target_at()
	_see_all()
	_threat_then(true)
	_think(AFTER + 75)
	assert_array(_of(Command.Type.ATTACK_MOVE)).is_empty()
	assert_int(_memory.counter_peak).is_equal(0)


func test_only_normal_and_hard_ship_the_counter_and_the_frozen_copies_keep_it_off() -> void:
	var levels: Array[String] = ["easy", "normal", "hard"]
	for at: int in levels.size():
		var level: AiDifficultyDef = Rig.level_of(levels[at])
		var on: bool = at > 0
		assert_bool(level.counter_loss_percent > 0).is_equal(on)
		assert_bool(level.counter_min_value > 0).is_equal(on)
		var path: String = "res://data/dev/arena/ai_4b/difficulty/%s.tres" % levels[at]
		var frozen: AiDifficultyDef = load(path)
		assert_array([frozen.counter_loss_percent, frozen.counter_min_value]).is_equal([0, 0])
