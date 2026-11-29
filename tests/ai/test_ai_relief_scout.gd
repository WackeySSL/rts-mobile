extends "res://tests/ai/support/relief_suite.gd"
## The scout on relief (ADR 0055 amendment R7, plan row P683): on its trip it visits the top of
## each ramp once, nearest first (a corner's T), before it goes on to the unexplored sectors.
## The sector tests of `test_ai_scout_rules.gd` stand: on a flat map nothing here applies.

const TOPS: Array[Vector2i] = [
	ReliefRig.A_TOP,
	ReliefRig.B_TOP,
	ReliefRig.NOSE_TOP,
]


## A scout at (20, 20) on a trip, every cell explored but the three ramp tops.
func _trip() -> int:
	var id: int = _scout(20, 20)
	_settle()
	_world.fog.explored.fill(1)
	for top: Vector2i in TOPS:
		_world.fog.explored[top.y * 40 + top.x] = 0
	_start_trip(id)
	return id


func _target() -> Vector2i:
	return Vector2i(_out[0].target_x / 1000, _out[0].target_y / 1000)


## The scout reaches `top`: it stands there, idle, and the top is explored.
func _reach_top(id: int, top: Vector2i) -> void:
	_put(id, top.x * 1000 + 500, top.y * 1000 + 500)
	_world.fog.explored[top.y * 40 + top.x] = 1


func test_the_scout_visits_each_ramp_top_once_nearest_first() -> void:
	var id: int = _trip()
	var visited: Array[Vector2i] = []
	for step: int in 3:
		_run(1815 + step * 15)
		assert_int(_out.size()).is_equal(1)
		visited.append(_target())
		_reach_top(id, _target())
	# A, then B, then the corner's T: nearest to where the scout stands, each once.
	assert_array(visited).is_equal(TOPS)
	assert_int(_memory.scout_waypoint).is_equal(4)
	# Every top explored: the next leg is not a top (here nothing is left, so the scout goes home).
	_run(1860)
	assert_int(_out.size()).is_equal(1)
	assert_object(_target()).is_equal(Vector2i(7, 7))


func test_a_top_the_scout_was_sent_to_is_not_sent_to_again_on_the_same_trip() -> void:
	_trip()
	_run(1815)
	assert_object(_target()).is_equal(ReliefRig.A_TOP)
	# The scout did not get there (the top is still unexplored) and is idle again: the next leg is
	# the next top, not the same one.
	_run(1830)
	assert_object(_target()).is_not_equal(ReliefRig.A_TOP)
	assert_int(_memory.top_picked.size()).is_equal(3)
	assert_int(_memory.top_picked[0]).is_equal(1815)


func test_a_top_that_is_already_explored_is_left_alone() -> void:
	_trip()
	_world.fog.explored[ReliefRig.A_TOP.y * 40 + ReliefRig.A_TOP.x] = 1
	_run(1815)
	assert_object(_target()).is_equal(ReliefRig.B_TOP)


func test_without_relief_facts_the_scout_only_goes_to_sectors() -> void:
	var id: int = _scout(20, 20)
	_settle()
	_world.fog.explored.fill(1)
	_world.fog.explored[20 * 40 + 12] = 0
	_memory.relief = null
	_start_trip(id)
	_run(1815)
	assert_int(_out.size()).is_equal(1)
	assert_int(_target().x).is_equal(12)
	assert_int(_memory.top_picked.size()).is_equal(0)
