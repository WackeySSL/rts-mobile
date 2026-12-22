extends GdUnitTestSuite
## Picker.pick_building (plan P115b, ADR 0023 section 3) on hand-built snapshots: the silhouette
## (the footprint's diamond plus the rectangle between its side corners up to the picture's top),
## the box a shape under 48 dp grows to, the building drawn in front wins an overlap, and with own
## units selected an enemy building wins over an own one, if the sim would take an attack on it
## (`PickSnapshot.is_targetable`); and an armed one over an unarmed one in front whose picture is
## not there, and over a ground unit further from the tap (row 269). The shapes are those of the
## real layer in test_building_picking.gd. A 3x3 Headquarters at zoom 1 is half 96 x 48 and 140 px
## tall above the corners, so its box is 192 wide and 188 high; MIN is a tenth of that, which grows
## nothing.

const MIN: float = 10.0
const HQ_HALF: Vector2 = Vector2(96, 48)
const HQ_RISE: float = 140.0
const AT: Vector2 = Vector2(500, 400)


func test_a_point_is_in_the_diamond_or_in_the_rectangle_above_its_side_corners() -> void:
	var snap: PickSnapshot = _snap([_hq(1, 1, AT, 400.0)])
	var hits: Array[Vector2] = [
		AT,
		AT + Vector2(0, 47),  # Just above the bottom corner.
		AT + Vector2(95, 0),  # Just inside a side corner.
		AT + Vector2(60, 15),  # Under the corners' line, inside the diamond's lower edge.
		AT + Vector2(-95, -139),  # The top corner of the rectangle: not a footprint cell.
		AT + Vector2(90, -100),
		AT + Vector2(0, -139),
	]
	var misses: Array[Vector2] = [
		AT + Vector2(0, 49),  # Under the bottom corner.
		AT + Vector2(97, 0),  # Beside a side corner.
		AT + Vector2(60, 25),  # Under the corners' line, outside the diamond's lower edge.
		AT + Vector2(-60, 25),
		AT + Vector2(0, -141),  # Over the picture's top.
		AT + Vector2(97, -100),  # Beside the rectangle.
		Vector2(0, 0),
	]
	for point: Vector2 in hits:
		(
			assert_int(Picker.pick_building(snap, point, 1, false, MIN))
			. override_failure_message(str(point - AT))
			. is_equal(0)
		)
	for point: Vector2 in misses:
		(
			assert_int(Picker.pick_building(snap, point, 1, false, MIN))
			. override_failure_message(str(point - AT))
			. is_equal(-1)
		)


func test_the_silhouette_is_not_the_footprint_box() -> void:
	# A tap on the overhang, in the rectangle and outside the footprint's cells, picks the building;
	# a tap in the corner of the footprint's bounding box, outside the diamond, does not.
	var snap: PickSnapshot = _snap([_hq(1, 1, AT, 400.0)])
	assert_int(Picker.pick_building(snap, AT + Vector2(0, -120), 1, false, MIN)).is_equal(0)
	assert_int(Picker.pick_building(snap, AT + Vector2(80, 30), 1, false, MIN)).is_equal(-1)
	assert_int(Picker.pick_building(snap, AT + Vector2(-80, 30), 1, false, MIN)).is_equal(-1)


func test_a_snapshot_with_no_building_picks_none() -> void:
	assert_int(Picker.pick_building(PickSnapshot.new(), AT, 1, true, MIN)).is_equal(-1)
	assert_int(PickSnapshot.new().building_count()).is_equal(0)


func test_a_shape_under_48_dp_grows_to_the_box_of_that_size_about_its_middle() -> void:
	# A 1x1 defence at zoom 0.75 on a 1.75 px per dp phone: half 24 x 12, 30 px of picture above
	# the corners. Its box is 48 wide and 42 high, under the 84 px that 48 dp make.
	var small: PickSnapshot = _snap([_row(1, 1, AT, Vector2(24, 12), 30.0, 100.0)])
	var m: float = 42.0
	# Middle of the shape's own box: (12 - 30) / 2 = 9 px above the centre; the box is 84 x 84.
	assert_int(Picker.pick_building(small, AT + Vector2(41, -9 + 41), 1, false, m)).is_equal(0)
	assert_int(Picker.pick_building(small, AT + Vector2(-41, -9 - 41), 1, false, m)).is_equal(0)
	assert_int(Picker.pick_building(small, AT + Vector2(43, -9), 1, false, m)).is_equal(-1)
	assert_int(Picker.pick_building(small, AT + Vector2(0, -9 + 43), 1, false, m)).is_equal(-1)
	assert_int(Picker.pick_building(small, AT + Vector2(0, -9 - 43), 1, false, m)).is_equal(-1)
	# One side short is enough: a building 200 wide and 30 high grows in height only.
	var flat: PickSnapshot = _snap([_row(1, 1, AT, Vector2(100, 15), 15.0, 100.0)])
	assert_int(Picker.pick_building(flat, AT + Vector2(99, 41), 1, false, m)).is_equal(0)
	assert_int(Picker.pick_building(flat, AT + Vector2(99, 43), 1, false, m)).is_equal(-1)
	assert_int(Picker.pick_building(flat, AT + Vector2(101, 0), 1, false, m)).is_equal(-1)


func test_a_building_drawn_in_front_wins_where_two_overlap_whatever_the_order_listed() -> void:
	var back: Array = _hq(4, 1, AT, 380.0)
	var front: Array = _hq(9, 1, AT + Vector2(60, 40), 420.0)
	for order: Array in [[back, front], [front, back]]:
		var snap: PickSnapshot = _snap(order)
		var both: Vector2 = AT + Vector2(50, 20)  # Inside both silhouettes.
		assert_int(snap.building_ids[Picker.pick_building(snap, both, 1, false, MIN)]).is_equal(9)
		var back_only: Vector2 = AT + Vector2(-80, -100)
		(
			assert_int(snap.building_ids[Picker.pick_building(snap, back_only, 1, false, MIN)])
			. is_equal(4)
		)
	# The same sort key: the later one in the tree, the higher id, is in front.
	for order: Array in [
		[_hq(4, 1, AT, 400.0), _hq(9, 1, AT, 400.0)], [_hq(9, 1, AT, 400.0), _hq(4, 1, AT, 400.0)]
	]:
		var snap: PickSnapshot = _snap(order)
		assert_int(snap.building_ids[Picker.pick_building(snap, AT, 1, false, MIN)]).is_equal(9)


func test_the_front_building_wins_even_when_it_is_an_enemy_unless_own_units_are_selected() -> void:
	var back_enemy: Array = _hq(4, 2, AT, 380.0)
	var front_own: Array = _hq(9, 1, AT + Vector2(60, 40), 420.0)
	var snap: PickSnapshot = _snap([back_enemy, front_own])
	var both: Vector2 = AT + Vector2(50, 20)
	# Nothing selected: what is drawn in front is what the finger gets (the enemy one for its info).
	assert_int(snap.building_ids[Picker.pick_building(snap, both, 1, false, MIN)]).is_equal(9)
	# Own units selected: an enemy building wins over an own one, to be attacked.
	assert_int(snap.building_ids[Picker.pick_building(snap, both, 1, true, MIN)]).is_equal(4)
	# Two enemy buildings with units selected: the front one again.
	var two: PickSnapshot = _snap([_hq(4, 2, AT, 380.0), _hq(9, 2, AT + Vector2(60, 40), 420.0)])
	assert_int(two.building_ids[Picker.pick_building(two, both, 1, true, MIN)]).is_equal(9)
	# An enemy building alone is a hit with nothing selected: the caller decides it is for info.
	var lone: PickSnapshot = _snap([back_enemy])
	assert_int(Picker.pick_building(lone, AT, 1, false, MIN)).is_equal(0)
	assert_int(Picker.pick_building(lone, AT, 2, false, MIN)).is_equal(0)  # Player 2's own.


func test_an_enemy_building_the_sim_would_not_attack_does_not_win_over_an_own_one() -> void:
	# The view draws it (a corner cell is seen), but a tap on it cannot be an attack: with units
	# selected it is no better than any other building, and the front one wins.
	var back_enemy: Array = _untargetable(_hq(4, 2, AT, 380.0))
	var front_own: Array = _hq(9, 1, AT + Vector2(60, 40), 420.0)
	var both: Vector2 = AT + Vector2(50, 20)
	for order: Array in [[back_enemy, front_own], [front_own, back_enemy]]:
		var snap: PickSnapshot = _snap(order)
		assert_int(snap.building_ids[Picker.pick_building(snap, both, 1, true, MIN)]).is_equal(9)
	# In front, it is what the finger touched: the caller turns that into a ground tap.
	var front_enemy: Array = _untargetable(_hq(9, 2, AT + Vector2(60, 40), 420.0))
	var back_own: Array = _hq(4, 1, AT, 380.0)
	var snap: PickSnapshot = _snap([back_own, front_enemy])
	assert_int(snap.building_ids[Picker.pick_building(snap, both, 1, true, MIN)]).is_equal(9)
	# A targetable enemy building still wins, behind an enemy one that is not.
	var snap_two: PickSnapshot = _snap([_hq(4, 2, AT, 380.0), front_enemy])
	assert_int(snap_two.building_ids[Picker.pick_building(snap_two, both, 1, true, MIN)]).is_equal(
		4
	)


func test_a_building_with_no_targetable_entry_is_targetable() -> void:
	var snap: PickSnapshot = PickSnapshot.new()
	assert_bool(snap.is_targetable(0)).is_true()  # A snapshot built by hand has no entries.
	snap.building_targetable = PackedByteArray([1, 0])
	assert_bool(snap.is_targetable(0)).is_true()
	assert_bool(snap.is_targetable(1)).is_false()
	assert_bool(snap.is_targetable(2)).is_true()


func test_with_units_selected_a_gun_is_hit_where_the_picture_in_front_is_not() -> void:
	# A 1x1 gun (id 4) behind a Headquarters (id 9) whose silhouette holds all of it (row 269), and
	# whose picture is the lower half of it: under the line 30 px above its centre.
	var gun_at: Vector2 = AT + Vector2(64, -32)
	var gun: Array = _row(4, 2, gun_at, Vector2(32, 16), 36.0, 368.0)
	var hq: Array = _hq(9, 2, AT, 400.0)
	var seen: Vector2 = AT + Vector2(70, -40)
	var hidden: Vector2 = AT + Vector2(70, -25)
	for order: Array in [[gun, hq], [hq, gun]]:
		var snap: PickSnapshot = _with_picture(_armed(_snap(order), 4), 9)
		assert_int(_id_at(snap, seen, true, MIN)).is_equal(4)
		assert_int(_id_at(snap, hidden, true, MIN)).is_equal(9)  # The picture in front.
		assert_int(_id_at(snap, seen, false, MIN)).is_equal(9)  # Nothing selected: the front one.
		# The box 48 dp make (84 px) is the gun's too, but never the picture in front.
		assert_int(_id_at(snap, gun_at + Vector2(-41, -10), true, 42.0)).is_equal(4)
		assert_int(_id_at(snap, gun_at + Vector2(-41, 10), true, 42.0)).is_equal(9)
		assert_int(_id_at(snap, gun_at + Vector2(-43, -10), true, 42.0)).is_equal(9)
	# Unarmed, it is any other building; and one the sim would not attack does not win.
	assert_int(_id_at(_with_picture(_snap([gun, hq]), 9), seen, true, MIN)).is_equal(9)
	var fogged: PickSnapshot = _with_picture(_armed(_snap([_untargetable(gun), hq]), 4), 9)
	assert_int(_id_at(fogged, seen, true, MIN)).is_equal(9)
	# A snapshot that knows no picture: the whole silhouette in front counts as picture.
	assert_int(_id_at(_armed(_snap([gun, hq]), 4), seen, true, MIN)).is_equal(9)
	# An own gun behind an own building is no target: the front one is selected, as ever.
	gun[1] = 1
	var own: PickSnapshot = _with_picture(_armed(_snap([gun, _hq(9, 1, AT, 400.0)]), 4), 9)
	assert_int(_id_at(own, seen, true, MIN)).is_equal(9)


func test_a_gun_behind_a_covered_gun_or_an_own_building_keeps_the_rules() -> void:
	# Two buildings in front of the gun: the one whose picture is there keeps the tap, whichever of
	# them is the front-most; an own one in front never hides an enemy.
	var gun: Array = _row(4, 2, AT, Vector2(32, 16), 36.0, 380.0)
	var solid: Array = _hq(7, 2, AT, 390.0)
	var airy: Array = _hq(9, 2, AT, 400.0)
	var at: Vector2 = AT + Vector2(0, -35)  # Above the line of `airy`'s picture.
	for order: Array in [[gun, solid, airy], [airy, solid, gun]]:
		var snap: PickSnapshot = _with_picture(_armed(_snap(order), 4), 9)
		assert_int(_id_at(snap, at, true, MIN)).is_equal(9)  # `solid` hides the gun: the front one.
	var own: PickSnapshot = _armed(_snap([gun, _hq(9, 1, AT, 400.0)]), 4)
	assert_int(_id_at(own, at, true, MIN)).is_equal(4)


func test_of_two_armed_enemy_buildings_the_one_in_front_wins() -> void:
	var back: Array = _row(4, 2, AT, Vector2(32, 16), 36.0, 400.0)
	var front: Array = _row(9, 2, AT + Vector2(32, 16), Vector2(32, 16), 36.0, 416.0)
	for order: Array in [[back, front], [front, back]]:
		var snap: PickSnapshot = _armed(_armed(_snap(order), 4), 9)
		assert_int(_id_at(snap, AT + Vector2(10, 0), true, MIN)).is_equal(9)


func test_an_armed_enemy_building_takes_the_tap_from_a_unit_whose_centre_is_further() -> void:
	# The gun's middle is 10 px above its centre; the enemy unit's centre is 30 px to its right.
	var gun: Array = _row(4, 2, AT, Vector2(32, 16), 36.0, 400.0)
	var middle: Vector2 = AT + Vector2(0, -10)
	var snap: PickSnapshot = _armed(_snap([gun, _hq(9, 2, AT, 390.0)]), 4)
	assert_vector(snap.building_middle(0)).is_equal(middle)
	snap.screen_pos = PackedVector2Array([middle + Vector2(30, 0)])
	assert_bool(Picker.building_over_unit(snap, 0, 0, middle + Vector2(14, 0), 1)).is_true()
	assert_bool(Picker.building_over_unit(snap, 0, 0, middle + Vector2(16, 0), 1)).is_false()
	assert_bool(Picker.building_over_unit(snap, 0, 0, middle + Vector2(15, 0), 1)).is_false()
	snap.flyer = PackedByteArray([1])  # An aircraft over the gun keeps the tap.
	assert_bool(Picker.building_over_unit(snap, 0, 0, middle, 1)).is_false()
	snap.flyer = PackedByteArray([0])
	assert_bool(Picker.building_over_unit(snap, 0, 0, middle, 1)).is_true()
	# No building hit, an unarmed one, an own one and one the sim would not attack: the unit's.
	assert_bool(Picker.building_over_unit(snap, -1, 0, middle, 1)).is_false()
	assert_bool(Picker.building_over_unit(snap, 1, 0, snap.building_middle(1), 1)).is_false()
	assert_bool(Picker.building_over_unit(snap, 0, 0, middle, 2)).is_false()
	snap.building_targetable[0] = 0
	assert_bool(Picker.building_over_unit(snap, 0, 0, middle, 1)).is_false()


## A 3x3 Headquarters row: id, owner, centre and sort key.
func _hq(id: int, owner_id: int, centre: Vector2, key: float) -> Array:
	return _row(id, owner_id, centre, HQ_HALF, HQ_RISE, key)


func _row(id: int, owner_id: int, centre: Vector2, half: Vector2, rise: float, key: float) -> Array:
	return [id, owner_id, centre, half, rise, key]


## `row` as a building the sim would drop an attack on.
func _untargetable(row: Array) -> Array:
	return row + [false]


## A snapshot of `rows`; a row is targetable unless a seventh entry says false.
func _snap(rows: Array) -> PickSnapshot:
	var snap: PickSnapshot = PickSnapshot.new()
	for row: Array in rows:
		snap.building_targetable.append(1 if row.size() < 7 or row[6] else 0)
		snap.building_ids.append(row[0])
		snap.building_owners.append(row[1])
		snap.building_centres.append(row[2])
		snap.building_half.append(row[3])
		snap.building_rise.append(row[4])
		snap.building_keys.append(row[5])
	return snap


## `snap` with building `id` armed, the others as they were.
func _armed(snap: PickSnapshot, id: int) -> PickSnapshot:
	snap.building_armed.resize(snap.building_count())
	snap.building_armed[snap.building_ids.find(id)] = 1
	return snap


## The id of the building player 1 hits at `at`.
func _id_at(snap: PickSnapshot, at: Vector2, has_units: bool, min_half: float) -> int:
	return snap.building_ids[Picker.pick_building(snap, at, 1, has_units, min_half)]


## `snap` where the picture of building `id` is under the line 30 px above its centre (0.625 of a
## Headquarters' half height), and that of every other building is its silhouette.
func _with_picture(snap: PickSnapshot, id: int) -> PickSnapshot:
	snap.building_picture = func(shape_id: int, at: Vector2) -> bool:
		return shape_id != id or at.y > -0.625
	return snap
