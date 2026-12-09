extends GdUnitTestSuite
## `GuideFreeRect` (row 113, option B): the largest empty rect of a region, clear of every taken
## rect by a gap, on crafted inputs. Base px, a gap of 8.

const GAP: float = 8.0
const REGION: Rect2 = Rect2(0.0, 0.0, 360.0, 640.0)
const CAP: Vector2 = Vector2(280.0, 300.0)
const LEAST: Vector2 = Vector2(48.0, 48.0)


func _take(taken: Array[Rect2], mirror: bool = false) -> Rect2:
	return GuideFreeRect.find(REGION, taken, GAP, CAP, LEAST, mirror)


func test_an_empty_menu_leaves_the_capped_region_at_its_top_left() -> void:
	assert_that(_take([])).is_equal(Rect2(0.0, 0.0, 280.0, 300.0))
	assert_that(_take([], true)).is_equal(Rect2(80.0, 0.0, 280.0, 300.0))


func test_the_room_under_the_stack_is_found_a_gap_below_it() -> void:
	var taken: Array[Rect2] = [Rect2(10.0, 10.0, 340.0, 400.0)]
	var free: Rect2 = _take(taken)
	assert_that(free.position).is_equal(Vector2(0.0, 418.0))
	assert_float(free.size.y).is_equal(222.0)  # To the region's foot.
	assert_float(free.size.x).is_equal(280.0)  # The width cap.


func test_the_free_rect_keeps_a_gap_from_every_taken_rect() -> void:
	var taken: Array[Rect2] = [
		Rect2(0.0, 0.0, 360.0, 100.0),
		Rect2(0.0, 120.0, 200.0, 300.0),
		Rect2(220.0, 120.0, 140.0, 80.0)
	]
	var free: Rect2 = _take(taken)
	assert_bool(free.has_area()).is_true()
	for part: Rect2 in taken:
		assert_bool(free.grow(GAP - 0.01).intersects(part)).is_false()
	assert_bool(REGION.encloses(free)).is_true()


func test_no_room_gives_an_empty_rect() -> void:
	var taken: Array[Rect2] = [Rect2(0.0, 0.0, 360.0, 640.0)]
	assert_bool(_take(taken).has_area()).is_false()
	var slits: Array[Rect2] = [Rect2(0.0, 0.0, 360.0, 300.0), Rect2(0.0, 340.0, 360.0, 300.0)]
	assert_bool(_take(slits).has_area()).is_false()  # A 40 high gap less 2 x 8 is under LEAST.
