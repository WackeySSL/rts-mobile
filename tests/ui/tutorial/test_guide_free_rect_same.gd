extends GdUnitTestSuite
## `GuideFreeRect.find` after its faster band scan gives the very rect the row 113 scan gave
## (`support/guide_free_rect_oracle.gd`, the pre-refactor oracle): fixed layouts only, both
## mirrors, base px. A rect starting past the region's right end is the one difference: the run
## now stops at the region's end, which the oracle gives for that rect moved to start there.

const Oracle: GDScript = preload("res://tests/ui/tutorial/support/guide_free_rect_oracle.gd")
const GAP: float = 8.0
const REGION: Rect2 = Rect2(0.0, 0.0, 360.0, 640.0)
const CAP: Vector2 = Vector2(280.0, 300.0)
const LEAST: Vector2 = Vector2(48.0, 48.0)
## The pause menu upright, as the coach card sees it: 20 rects (the panel, the title, the buttons
## and their labels, the notes), a column in the middle of a phone.
const PAUSE: Array[Rect2] = [
	Rect2(40.0, 96.0, 280.0, 448.0),
	Rect2(64.0, 112.0, 232.0, 36.0),
	Rect2(72.0, 160.0, 216.0, 56.0),
	Rect2(96.0, 172.0, 168.0, 32.0),
	Rect2(72.0, 224.0, 216.0, 56.0),
	Rect2(96.0, 236.0, 168.0, 32.0),
	Rect2(72.0, 288.0, 216.0, 56.0),
	Rect2(96.0, 300.0, 168.0, 32.0),
	Rect2(72.0, 352.0, 216.0, 56.0),
	Rect2(96.0, 364.0, 168.0, 32.0),
	Rect2(72.0, 416.0, 104.0, 56.0),
	Rect2(84.0, 428.0, 80.0, 32.0),
	Rect2(184.0, 416.0, 104.0, 56.0),
	Rect2(196.0, 428.0, 80.0, 32.0),
	Rect2(64.0, 480.0, 232.0, 20.0),
	Rect2(64.0, 504.0, 232.0, 20.0),
	Rect2(12.0, 20.0, 56.0, 56.0),
	Rect2(292.0, 20.0, 56.0, 56.0),
	Rect2(120.5, 30.25, 119.5, 24.0),
	Rect2(300.0, 552.0, 48.0, 48.0)
]
const AD_BAND: Rect2 = Rect2(12.0, 572.0, 336.0, 66.0)  ## A banner's band, grown 8.


func _same(region: Rect2, taken: Array[Rect2], cap: Vector2 = CAP, least: Vector2 = LEAST) -> void:
	for mirror: bool in [false, true]:
		var want: Rect2 = Oracle.find(region, taken, GAP, cap, least, mirror)
		var got: Rect2 = GuideFreeRect.find(region, taken, GAP, cap, least, mirror)
		(
			assert_that(got)
			. override_failure_message(
				"%s (mirror %s): %s, the oracle %s" % [taken, mirror, got, want]
			)
			. is_equal(want)
		)


func test_the_pause_menu_gives_the_oracles_rect_with_and_without_the_ad_band() -> void:
	_same(REGION, PAUSE)
	var banded: Array[Rect2] = PAUSE.duplicate()
	banded.append(AD_BAND)
	_same(REGION, banded)
	var wide: Rect2 = Rect2(0.0, 0.0, 640.0, 360.0)  # Sideways, the same menu.
	_same(wide, PAUSE, Vector2(280.0, 216.0))
	_same(wide, banded, Vector2(280.0, 216.0))


func test_every_prefix_of_the_pause_menu_gives_the_oracles_rect() -> void:
	var taken: Array[Rect2] = []
	for part: Rect2 in PAUSE:
		taken.append(part)
		_same(REGION, taken)


func test_the_degenerate_layouts_give_the_oracles_rect() -> void:
	_same(REGION, [])
	var same: Array[Rect2] = []
	for at: int in 6:
		same.append(Rect2(100.0, 200.0, 80.0, 40.0))  # Every rect the same.
	_same(REGION, same)
	_same(REGION, [Rect2(0.0, 0.0, 360.0, 640.0)])  # One rect over the whole region.
	_same(REGION, [Rect2(-20.0, -20.0, 400.0, 700.0)])
	var edges: Array[Rect2] = [  # Rects touching the region's edges.
		Rect2(0.0, 0.0, 360.0, 40.0),
		Rect2(0.0, 600.0, 360.0, 40.0),
		Rect2(0.0, 0.0, 30.0, 640.0),
		Rect2(330.0, 0.0, 30.0, 640.0)
	]
	_same(REGION, edges)
	_same(REGION, [Rect2(0.0, 0.0, 360.0, 300.0), Rect2(0.0, 340.0, 360.0, 300.0)])
	_same(REGION, [Rect2(10.0, 10.0, 340.0, 400.0)])
	_same(REGION, [], Vector2(400.0, 700.0), Vector2(0.0, 0.0))  # No cap, no least.
	var left_of: Array[Rect2] = [Rect2(-120.0, 100.0, 60.0, 200.0), Rect2(40.0, 360.0, 200.0, 40.0)]
	_same(REGION, left_of)  # A rect wholly left of the region.


## A rect starting right of the region (a control in the inset beside the safe rect): the run
## stops at the region's end. The result is the oracle's for the same rects with each such one
## moved to start (grown) at the region's end, so it never pokes out; where the oracle's rect poked
## out, there is no room now or a smaller rect inside.
func test_a_rect_right_of_the_region_leaves_no_room_past_it() -> void:
	var small: Rect2 = Rect2(0.0, 0.0, 100.0, 100.0)
	var taken: Array[Rect2] = [Rect2(30.0, 0.0, 40.0, 100.0), Rect2(150.0, 80.0, 10.0, 10.0)]
	_clipped(small, taken, 0.0, Vector2(1000.0, 1000.0), Vector2(50.0, 10.0))
	_clipped(small, taken, 0.0, Vector2(1000.0, 1000.0), Vector2(20.0, 10.0))
	# The coach card sideways: the safe rect of a 640 x 360 view, a button in the right inset. The
	# oracle's card spanned x 478..600 past the safe end 596; 118 is under the least width now.
	var safe: Rect2 = Rect2(44.0, 12.0, 552.0, 336.0)
	var inset: Array[Rect2] = [Rect2(160.0, 0.0, 310.0, 360.0), Rect2(608.0, 250.0, 28.0, 28.0)]
	_clipped(safe, inset, GAP, Vector2(280.0, 216.0), Vector2(120.0, 48.0))
	_clipped(safe, inset, GAP, Vector2(280.0, 216.0), Vector2(100.0, 48.0))
	for mirror: bool in [false, true]:
		var card: Rect2 = GuideFreeRect.find(
			safe, inset, GAP, Vector2(280.0, 216.0), Vector2(100.0, 48.0), mirror
		)
		assert_bool(card.has_area()).is_true()
		assert_float(card.end.x).is_less_equal(596.0)
	var cut: Array[Rect2] = PAUSE.duplicate()  # The pause menu with a control in the inset.
	cut.append(Rect2(370.0, 300.0, 40.0, 40.0))
	_clipped(REGION, cut, GAP, CAP, LEAST)


## Asserts `find` on `taken` gives the oracle's rect for `taken` with every rect that starts past
## `region` moved to start, grown by `gap`, at its right end; and that it lies inside `region`.
func _clipped(region: Rect2, taken: Array[Rect2], gap: float, cap: Vector2, least: Vector2) -> void:
	var moved: Array[Rect2] = []
	for part: Rect2 in taken:
		if part.position.x - gap > region.end.x:
			var left: float = region.end.x + gap
			part = Rect2(left, part.position.y, part.end.x - left, part.size.y)
		moved.append(part)
	for mirror: bool in [false, true]:
		var want: Rect2 = Oracle.find(region, moved, gap, cap, least, mirror)
		var got: Rect2 = GuideFreeRect.find(region, taken, gap, cap, least, mirror)
		(
			assert_that(got)
			. override_failure_message(
				"%s (mirror %s): %s, the oracle on moved rects %s" % [taken, mirror, got, want]
			)
			. is_equal(want)
		)
		if got.has_area():
			assert_bool(region.encloses(got)).is_true()


## Two edges half a pixel apart, the lower one freeing the whole width: each distinct edge counts.
func test_edges_a_fraction_apart_give_the_oracles_rect() -> void:
	var taken: Array[Rect2] = [Rect2(0.0, 0.0, 360.0, 92.0), Rect2(0.0, 40.0, 200.0, 52.5)]
	_same(REGION, taken)
	_same(REGION, [Rect2(0.0, 0.0, 360.0, 92.25), Rect2(0.0, 0.0, 120.0, 92.0)])


## Uncapped: from the top under the long rect, the band down to the small one loses to the band
## above, and the band past it to the region's foot wins. The scan of a top goes on while a lower
## bottom could still win.
func test_a_later_bottom_of_the_same_top_can_win() -> void:
	var taken: Array[Rect2] = [Rect2(300.0, 500.0, 20.0, 30.0), Rect2(0.0, 200.0, 200.0, 30.0)]
	_same(REGION, taken, Vector2(400.0, 700.0))


## A grid of crafted layouts: a column of rows at each spacing and inset, some cut short on one
## side, so bands of every kind win and lose.
func test_a_grid_of_crafted_layouts_gives_the_oracles_rect() -> void:
	for rows: int in [1, 3, 6, 10]:
		for step: float in [24.0, 40.0, 72.0]:
			for inset: float in [0.0, 36.0, 120.0]:
				var taken: Array[Rect2] = []
				for row: int in rows:
					var width: float = 360.0 - 2.0 * inset - (80.0 if row % 3 == 1 else 0.0)
					var left: float = inset + (80.0 if row % 3 == 2 else 0.0)
					taken.append(Rect2(left, 20.0 + row * step, maxf(width, 8.0), step * 0.6))
				_same(REGION, taken)
