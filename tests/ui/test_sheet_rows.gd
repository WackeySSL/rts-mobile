extends GdUnitTestSuite
## `SheetRows.fit` (the P266 follow-up, ADR 0025 section 5's note of 2026-12-15): the upright build
## sheet goes to the nearest whole number of rows of portrait cards (100 dp and an 8 dp gap), at
## least one, its foot kept, never above the safe rect's top. Pure arithmetic, in base px.

const DP: float = 2.0  ## Base px per dp, as on the 360 x 640 dp phone.
const CHROME: float = 256.0  ## Above the card list: the panel's margin, the handle row, the tabs.
const PITCH: float = 216.0  ## A row of 100 dp cards and its 8 dp gap, at 2 px per dp.


## The 360 x 640 dp phone: the 312 dp sheet (624 px) left 1.78 rows; it grows to two whole rows.
func test_the_small_phone_sheet_grows_to_two_whole_rows() -> void:
	var fit: Rect2 = SheetRows.fit(Rect2(24.0, 632.0, 672.0, 624.0), 24.0, CHROME, DP, 8.0)
	assert_that(fit).is_equal(Rect2(24.0, 584.0, 672.0, 672.0))
	assert_float(fit.size.y - CHROME + 16.0).is_equal(2.0 * PITCH)


## A sheet past half a row over whole rows drops to them; one that already ends on a row stays.
func test_the_nearest_whole_row_wins_and_a_whole_sheet_stays() -> void:
	var whole: float = CHROME + 2.0 * PITCH - 16.0
	for extra: float in [0.0, 40.0, -40.0]:
		var sheet: Rect2 = Rect2(0.0, 1000.0 - whole - extra, 500.0, whole + extra)
		var fit: Rect2 = SheetRows.fit(sheet, 0.0, CHROME, DP, 8.0)
		assert_float(fit.size.y).override_failure_message(str(extra)).is_equal(whole)
		assert_float(fit.end.y).is_equal(1000.0)  # The foot stays on the safe rect's foot.


## At least one row; and the sheet never grows past the safe rect's top: a row less instead.
func test_one_row_at_least_and_never_above_the_safe_top() -> void:
	var tiny: Rect2 = SheetRows.fit(Rect2(0.0, 900.0, 500.0, 300.0), 0.0, CHROME, DP, 8.0)
	assert_float(tiny.size.y).is_equal(CHROME + PITCH - 16.0)
	var sheet: Rect2 = Rect2(0.0, 100.0, 500.0, CHROME + 1.7 * PITCH)
	var fit: Rect2 = SheetRows.fit(sheet, 100.0, CHROME, DP, 8.0)
	assert_float(fit.size.y).is_equal(CHROME + PITCH - 16.0)
	assert_float(fit.position.y).is_greater_equal(100.0)
