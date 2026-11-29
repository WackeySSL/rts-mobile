extends GdUnitTestSuite
## `ReliefFacts` and `PlayerView.relief_facts` (ADR 0055 section 11, amendment R7, plan row P683):
## the plateaus, the ramps as mouths (a straight ramp one, an 8-wide ramp one, a corner three), the
## ground distance from the Headquarters and the choice of the best mouth, on a crafted relief map.

const Rig: GDScript = preload("res://tests/sim/support/relief_rig.gd")
const AiRig: GDScript = preload("res://tests/ai/support/ai_rig.gd")

const SIDE: int = 40


func _facts(home: int = Rig.HQ_CELL) -> ReliefFacts:
	var heights: PackedByteArray = Rig.heights_of(Rig.crafted())
	return ReliefFacts.build(heights, PackedByteArray(), PackedByteArray(), SIDE, SIDE, home)


func _tile(cell: int) -> Vector2i:
	return Vector2i(cell % SIDE, cell / SIDE)


func test_a_flat_map_has_inactive_empty_facts() -> void:
	var flat: PackedByteArray = Rig.heights_of(Rig.blank(SIDE))
	var facts: ReliefFacts = ReliefFacts.build(
		flat, PackedByteArray(), PackedByteArray(), SIDE, SIDE, Rig.HQ_CELL
	)
	assert_bool(facts.active).is_false()
	assert_array([facts.mouth_count(), facts.ramp_count(), facts.plateau_count]).is_equal([0, 0, 0])
	assert_bool(facts.ground.is_empty()).is_true()
	assert_int(facts.plateau_at(Rig.cell(Vector2i(25, 25)))).is_equal(-1)


func test_a_world_without_relief_gives_inactive_facts_through_the_view() -> void:
	var world: World = AiRig.start()
	var facts: ReliefFacts = PlayerView.of(world, 1).relief_facts(Rig.HQ_CELL)
	assert_bool(facts.active).is_false()


func test_the_plateau_is_one_group_of_high_and_cliff_cells() -> void:
	var facts: ReliefFacts = _facts()
	assert_bool(facts.active).is_true()
	assert_int(facts.plateau_count).is_equal(1)
	assert_int(facts.plateau_at(Rig.cell(Vector2i(27, 27)))).is_equal(0)
	# The rim is a cliff and belongs to it, ramps and low ground do not.
	assert_int(facts.level_at(Rig.cell(Vector2i(22, 22)))).is_equal(MapRelief.CLIFF)
	assert_int(facts.plateau_at(Rig.cell(Vector2i(22, 22)))).is_equal(0)
	assert_int(facts.plateau_at(Rig.cell(Vector2i(27, 20)))).is_equal(-1)
	assert_int(facts.plateau_at(Rig.cell(Vector2i(7, 7)))).is_equal(-1)
	assert_int(facts.home_plateau).is_equal(-1)


func test_the_ramps_are_three_and_make_five_mouths() -> void:
	var facts: ReliefFacts = _facts()
	assert_int(facts.ramp_count()).is_equal(3)
	assert_int(facts.mouth_count()).is_equal(5)
	assert_array(Array(facts.mouth_ramp)).is_equal([0, 1, 2, 2, 2])
	assert_array(Array(facts.mouth_plateau)).is_equal([0, 0, 0, 0, 0])


func test_a_straight_ramp_has_one_mouth_at_the_middle_of_its_long_sides() -> void:
	var facts: ReliefFacts = _facts()
	assert_object(_tile(facts.mouth_foot[0])).is_equal(Rig.A_FOOT)
	assert_object(_tile(facts.mouth_top[0])).is_equal(Rig.A_TOP)


func test_an_eight_wide_ramp_has_one_mouth_at_the_lower_middle_index() -> void:
	var facts: ReliefFacts = _facts()
	# Rows 26 to 33: the middle of eight is the fourth cell, row 29.
	assert_object(_tile(facts.mouth_foot[1])).is_equal(Rig.B_FOOT)
	assert_object(_tile(facts.mouth_top[1])).is_equal(Rig.B_TOP)


func test_a_corner_has_the_two_arms_and_the_nose() -> void:
	var facts: ReliefFacts = _facts()
	assert_object(_tile(facts.mouth_foot[2])).is_equal(Rig.SOUTH_FOOT)
	assert_object(_tile(facts.mouth_top[2])).is_equal(Rig.SOUTH_TOP)
	assert_object(_tile(facts.mouth_foot[3])).is_equal(Rig.EAST_FOOT)
	assert_object(_tile(facts.mouth_top[3])).is_equal(Rig.EAST_TOP)
	assert_object(_tile(facts.mouth_foot[4])).is_equal(Rig.NOSE_FOOT)
	assert_object(_tile(facts.mouth_top[4])).is_equal(Rig.NOSE_TOP)
	# The scout's tops: the straight ramps' mouth tops and the corner's T.
	assert_array(Array(facts.ramp_top)).is_equal(
		[Rig.cell(Rig.A_TOP), Rig.cell(Rig.B_TOP), Rig.cell(Rig.NOSE_TOP)]
	)


func test_a_corner_without_a_valid_direction_has_no_mouth() -> void:
	# The notch is low (a concave hook): the component has no direction, so the AI leaves it.
	var lines: Array[String] = Rig.crafted()
	Rig.fill(lines, Rect2i(32, 33, 2, 2), "0")
	var facts: ReliefFacts = ReliefFacts.build(
		Rig.heights_of(lines), PackedByteArray(), PackedByteArray(), SIDE, SIDE, Rig.HQ_CELL
	)
	assert_int(facts.ramp_count()).is_equal(2)
	assert_int(facts.mouth_count()).is_equal(2)


func test_the_ground_distance_walks_around_cliffs() -> void:
	var facts: ReliefFacts = _facts()
	assert_int(facts.ground_at(Rig.HQ_CELL)).is_equal(0)
	assert_int(facts.ground_at(Rig.cell(Vector2i(8, 7)))).is_equal(10)
	assert_int(facts.ground_at(Rig.cell(Vector2i(8, 8)))).is_equal(14)
	# 12 diagonal steps and 8 straight: the foot of the ramp A.
	assert_int(facts.ground_at(Rig.cell(Rig.A_FOOT))).is_equal(12 * 14 + 8 * 10)
	# A cliff cell is not walked, and the straight line to the plateau's middle is not the way.
	assert_int(facts.ground_at(Rig.cell(Vector2i(22, 22)))).is_equal(-1)
	var near: int = facts.ground_at(Rig.cell(Vector2i(27, 27)))
	assert_int(near).is_greater(facts.ground_at(Rig.cell(Rig.A_TOP)))
	assert_int(facts.ground_at(Rig.cell(Rig.A_TOP))).is_greater(
		facts.ground_at(Rig.cell(Rig.A_FOOT))
	)


func test_the_best_mouth_is_the_one_with_the_least_ground_distance() -> void:
	var from_home: ReliefFacts = _facts()
	assert_int(from_home.best_mouth(0)).is_equal(0)
	# From beside the 8-wide ramp the same plateau is climbed by it.
	var beside_b: ReliefFacts = _facts(Rig.cell(Vector2i(12, 29)))
	assert_int(beside_b.best_mouth(0)).is_equal(1)
	# From beside the corner its nearest mouth wins.
	var beside_corner: ReliefFacts = _facts(Rig.cell(Vector2i(38, 37)))
	assert_int(beside_corner.best_mouth(0)).is_equal(4)
	assert_int(from_home.best_mouth(5)).is_equal(-1)


func test_ground_distance_ties_break_by_the_straight_distance_then_the_lower_foot() -> void:
	# A plateau with two ramps that are each other's transpose; the Headquarters on the diagonal ties
	# them on the ground and in a straight line, so the lower foot cell wins; off the diagonal the
	# nearer wins, and the transposed home picks the transposed mouth (no seat bias).
	var lines: Array[String] = Rig.blank(20)
	Rig.fill(lines, Rect2i(8, 8, 11, 11), "1")
	Rig.fill(lines, Rect2i(12, 6, 3, 2), "r")
	Rig.fill(lines, Rect2i(6, 12, 2, 3), "r")
	var heights: PackedByteArray = Rig.heights_of(lines)
	var tie: ReliefFacts = ReliefFacts.build(
		heights, PackedByteArray(), PackedByteArray(), 20, 20, 3 * 20 + 3
	)
	assert_int(tie.mouth_count()).is_equal(2)
	assert_int(tie.best_mouth(0)).is_equal(0)
	var north_seat: ReliefFacts = ReliefFacts.build(
		heights, PackedByteArray(), PackedByteArray(), 20, 20, 2 * 20 + 5
	)
	var west_seat: ReliefFacts = ReliefFacts.build(
		heights, PackedByteArray(), PackedByteArray(), 20, 20, 5 * 20 + 2
	)
	var north: int = north_seat.best_mouth(0)
	var west: int = west_seat.best_mouth(0)
	assert_int(north).is_not_equal(west)
	var foot: Vector2i = _tile20(north_seat.mouth_foot[north])
	assert_object(_tile20(west_seat.mouth_foot[west])).is_equal(Vector2i(foot.y, foot.x))


func _tile20(cell: int) -> Vector2i:
	return Vector2i(cell % 20, cell / 20)


func test_plateau_near_finds_the_nearest_raised_cell_within_reach() -> void:
	var facts: ReliefFacts = _facts()
	var below: int = Rig.cell(Vector2i(25, 19))
	assert_int(facts.plateau_near(below, 2)).is_equal(-1)
	assert_int(facts.plateau_near(below, 3)).is_equal(0)
	assert_int(facts.plateau_near(Rig.HQ_CELL, 6)).is_equal(-1)
