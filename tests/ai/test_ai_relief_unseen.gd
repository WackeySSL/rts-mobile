extends "res://tests/ai/support/relief_suite.gd"
## `AiUnseen` on relief (ADR 0055 amendment R7, plan row P683): a home unit on low ground that is
## hit with no seen enemy in its weapon range, beside a plateau it cannot see up, sends its squad up
## the best mouth of that plateau (its top tile) instead of the plain shift toward the base
## estimate. The shifted goal is the same probe as before (held, then returned).

const SHIFT: int = 4
const FIRST: int = 5
## A tile on low ground 3 tiles north of the plateau's rim, in weapon range of its edge.
const BELOW: Vector2i = Vector2i(25, 19)


func _arm_shift() -> void:
	var def: OpponentDef = _def()
	def.defend_radius_tiles = 0
	def.unseen_hit_shift_tiles = SHIFT
	_arm("normal", def)
	_relieve()


func _start() -> void:
	_settle()
	_see_all()
	_think(FIRST)


func _hurt_at(tile: Vector2i) -> void:
	var id: int = _squads()[0]
	_put(id, tile.x * 1000 + 500, tile.y * 1000 + 500)
	_world.hp[_row_in_world(id)] -= 1


func _goal_of_home() -> Vector2i:
	return Vector2i(_memory.squad_goal_x[AiArmy.HOME], _memory.squad_goal_y[AiArmy.HOME])


func test_a_unit_hit_below_a_plateau_sends_its_squad_up_the_nearest_mouth() -> void:
	_arm_shift()
	_start()
	var reach: int = _view().type_range[_view().row_type(_view().row_of(_squads()[0]))]
	assert_int(reach).is_greater_equal(3000)
	_hurt_at(BELOW)
	_think(FIRST + 15)
	var sent: Array[Command] = _of(Command.Type.ATTACK_MOVE)
	assert_int(sent.size()).is_equal(1)
	assert_array(sent[0].unit_ids).is_equal(_squads())
	# The straight ramp A is the mouth with the least ground distance: its top tile.
	assert_array([sent[0].target_x, sent[0].target_y]).is_equal([27500, 22500])
	assert_object(_goal_of_home()).is_equal(ReliefRig.A_TOP)
	assert_array([_army.shifts, _memory.home_shifted]).is_equal([1, 1])


func test_the_mouth_is_the_best_of_the_plateau_not_the_nearest_to_the_unit() -> void:
	_arm_shift()
	# From a Headquarters beside the 8-wide ramp the best mouth is its mouth, whatever the unit's
	# own distance to the ramps.
	_memory.relief = _view().relief_facts(ReliefRig.cell(Vector2i(12, 29)))
	_start()
	_hurt_at(BELOW)
	_think(FIRST + 15)
	assert_object(_goal_of_home()).is_equal(ReliefRig.B_TOP)


func test_a_unit_hit_far_from_any_plateau_takes_the_plain_shift() -> void:
	_arm_shift()
	_start()
	var id: int = _squads()[0]
	_world.hp[_row_in_world(id)] -= 1
	_think(FIRST + 15)
	var sent: Array[Command] = _of(Command.Type.ATTACK_MOVE)
	assert_int(sent.size()).is_equal(1)
	assert_array([sent[0].target_x, sent[0].target_y]).is_equal([14500, 14500])


func test_a_unit_hit_on_the_plateau_takes_the_plain_shift() -> void:
	_arm_shift()
	_start()
	_hurt_at(Vector2i(23, 35))
	_think(FIRST + 15)
	var sent: Array[Command] = _of(Command.Type.ATTACK_MOVE)
	assert_int(sent.size()).is_equal(1)
	assert_array([sent[0].target_x, sent[0].target_y]).is_equal([14500, 14500])


func test_without_relief_facts_a_hit_below_a_plateau_takes_the_plain_shift() -> void:
	_arm_shift()
	_memory.relief = null
	_start()
	_hurt_at(BELOW)
	_think(FIRST + 15)
	var sent: Array[Command] = _of(Command.Type.ATTACK_MOVE)
	assert_int(sent.size()).is_equal(1)
	assert_array([sent[0].target_x, sent[0].target_y]).is_equal([14500, 14500])
