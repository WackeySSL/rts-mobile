extends "res://tests/ai/support/wave_suite.gd"
## The regroup of a strung-out front (plan row P895b, `AiRegroup`): only after the wave reached the
## base, the hold point out of the reach of the seen armed buildings, the two releases (the share
## gathered, the timeout), the cooldown, and 0 changing nothing.

const PERCENT: int = 50
const TILES: int = 6
const TICKS: int = 450
const COOLDOWN: int = 900

var _regroup: AiRegroup = null
## The wave's members after the launch: the two squads and the tank.
var _wave: PackedInt32Array = PackedInt32Array()


func before_test() -> void:
	super()
	_regroup = AiRegroup.create(_regroup_level(PERCENT))
	var tank: int = _launched()
	_wave = _all_ids(tank)
	assert_array(_members(AiArmy.WAVE)).is_equal(_wave)


func test_the_levels_data() -> void:
	var fields: Array[String] = [
		"regroup_percent", "regroup_tiles", "regroup_ticks", "regroup_cooldown_ticks"
	]
	var want: Dictionary[String, Array] = {
		"easy": [0, 0, 0, 0], "normal": [50, 6, 450, 900], "hard": [50, 6, 450, 900]
	}
	for level: String in want:
		var got: Array = []
		for field: String in fields:
			got.append(Rig.level_of(level).get(field))
		assert_array(got).override_failure_message(level).is_equal(want[level])


func test_no_hold_before_the_wave_reaches_the_base() -> void:
	_place_all(TARGET - Vector2i(15, 15))  # On the road: nobody near the goal.
	assert_bool(_hold(1000)).is_false()
	assert_int(_regroup.holds).is_equal(0)


func test_no_hold_while_the_front_holds_the_share() -> void:
	_strung(1)
	_place(_wave.slice(2), TARGET + Vector2i(1, 0))  # The tank too: 1200 of 1300 near.
	assert_bool(_hold(1000)).is_false()


func test_a_unit_just_outside_the_regroup_tiles_is_not_in_the_front() -> void:
	_strung(1)
	_place(_wave.slice(2), TARGET + Vector2i(TILES + 1, 0))  # The tank, 7 tiles off: not front.
	assert_bool(_hold(1000)).is_true()


func test_a_strung_out_front_holds_on_the_line_back_from_the_goal() -> void:
	_strung(1)  # One squad (100) near the goal, the rest (1200) far back.
	assert_bool(_hold(1000)).is_true()
	assert_int(_regroup.holds).is_equal(1)
	var point: Vector2i = _regroup.leg(TARGET)
	assert_that(point).is_equal(_back_from_goal(TILES))
	assert_that(_regroup.leg(Vector2i(1, 2))).is_equal(point)  # Every leg goes to the point.


func test_the_hold_point_stands_out_of_the_reach_of_a_seen_armed_building() -> void:
	var turret: int = AiRig.give(_world, 2, "defence_turret", TARGET.x - 3, TARGET.y - 3)
	_world.fog.visible.fill(1)
	_intel.refresh(_view(), _memory)
	assert_bool(_memory.seen_site_id.has(turret)).is_true()
	_strung(1)
	assert_bool(_hold(1000)).is_true()
	var point: Vector2i = _regroup.leg(TARGET)
	var row: int = _world.index_of(turret)
	var reach: int = _view().type_range[_world.type_index[row]]
	var gap: Vector2i = (
		point * 1000 + Vector2i(500, 500) - Vector2i(_world.pos_x[row], _world.pos_y[row])
	)
	assert_int(gap.x * gap.x + gap.y * gap.y).is_greater(reach * reach)
	# Farther back than without the turret.
	var plain: Vector2i = _back_from_goal(TILES)
	assert_int(AiIntel.distance2(point, TARGET)).is_greater(AiIntel.distance2(plain, TARGET))


func test_the_hold_ends_once_the_share_has_gathered_at_the_point() -> void:
	_strung(1)
	assert_bool(_hold(1000)).is_true()
	var point: Vector2i = _regroup.leg(TARGET)
	_place(_wave.slice(1), point)  # The tank and one squad: 1200 of 1300 at the point.
	assert_bool(_hold(1015)).is_false()
	assert_int(_regroup.released).is_equal(1)
	assert_that(_regroup.leg(TARGET)).is_equal(TARGET)


func test_the_hold_ends_after_the_timeout_and_the_next_waits_the_cooldown() -> void:
	_strung(1)
	assert_bool(_hold(1000)).is_true()
	assert_bool(_hold(1000 + TICKS - 1)).is_true()
	assert_bool(_hold(1000 + TICKS)).is_false()  # Not gathered, but the time is up.
	assert_int(_regroup.released).is_equal(1)
	var free_at: int = 1000 + TICKS + COOLDOWN
	assert_bool(_hold(free_at - 1)).is_false()  # Still strung out, but cooling down.
	assert_int(_regroup.holds).is_equal(1)
	assert_bool(_hold(free_at)).is_true()
	assert_int(_regroup.holds).is_equal(2)


func test_zero_never_holds() -> void:
	var off: AiRegroup = AiRegroup.create(_regroup_level(0))
	_strung(1)
	_world.tick = 1000
	assert_bool(off.hold(_army, _view(), _memory)).is_false()
	assert_that(off.leg(TARGET)).is_equal(TARGET)
	var none: AiRegroup = AiRegroup.create(null)
	assert_bool(none.hold(_army, _view(), _memory)).is_false()


func test_the_army_sends_the_wave_to_the_hold_point_and_holds_no_siege() -> void:
	var level: AiDifficultyDef = _regroup_level(PERCENT)
	_arm_waves(level)
	_launched()
	_wave = _members(AiArmy.WAVE)
	_strung(1)
	_think(LAUNCH + 900)
	var sent: Array[Command] = _of(Command.Type.ATTACK_MOVE)
	assert_int(sent.size()).is_equal(1)
	assert_array(sent[0].unit_ids).is_equal(_wave)
	var point: Vector2i = _back_from_goal(TILES)
	assert_array([sent[0].target_x, sent[0].target_y]).is_equal(
		[point.x * 1000 + 500, point.y * 1000 + 500]
	)
	assert_int(_army.regroup.holds).is_equal(1)


## The suite's wave level with the regroup at `percent` (0: off) and the row's other numbers.
func _regroup_level(percent: int) -> AiDifficultyDef:
	var level: AiDifficultyDef = _level()
	level.regroup_percent = percent
	level.regroup_tiles = TILES
	level.regroup_ticks = TICKS
	level.regroup_cooldown_ticks = COOLDOWN
	return level


## One hold of the suite's regroup at `tick`.
func _hold(tick: int) -> bool:
	_world.tick = tick
	return _regroup.hold(_army, _view(), _memory)


## The first `near` wave members (ascending: the squads, then the tank) beside the goal, the rest
## far back on the road.
func _strung(near: int) -> void:
	_place(_wave.slice(0, near), TARGET + Vector2i(1, 0))
	_place(_wave.slice(near), TARGET - Vector2i(15, 15))


func _place_all(tile: Vector2i) -> void:
	_place(_wave, tile)


func _place(ids: PackedInt32Array, tile: Vector2i) -> void:
	for id: int in ids:
		var row: int = _row_in_world(id)
		_world.pos_x[row] = tile.x * 1000 + 500
		_world.pos_y[row] = tile.y * 1000 + 500


## The point `back` tiles from the goal toward the staging point, as the regroup rounds it.
@warning_ignore("integer_division")
func _back_from_goal(back: int) -> Vector2i:
	var along: Vector2i = TARGET - Vector2i(_memory.staging_x, _memory.staging_y)
	var length: int = FixedMath.isqrt(along.x * along.x + along.y * along.y)
	return TARGET - along * back / length
