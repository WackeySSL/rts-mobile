extends GdUnitTestSuite
## The guide's dock reads the command bar's rows (P299, lens 2): a bar with a third order row is
## `BAR_ROW_DP` taller, `GuideDock.shown_for_dock` and `hud_for_dock` carry the rows, and the dock
## ends a gap above the taller bar, so neither the guide nor the mission card reaches into it.

const SETTINGS: Dictionary[StringName, float] = {
	&"card_max_width_dp": 560.0,
	&"card_max_height_pct": 45.0,
}


func _dock_and_bar(rows: int) -> Array[Rect2]:
	var safe: Rect2 = Rect2(0, 0, 360, 420)  # A short upright screen in dp: the bar binds the dock.
	var shown: HudCorners.Shown = GuideDock.shown_for_dock(
		true, false, false, 1, false, false, false, true, true, rows
	)
	shown.bar_width = 9999.0  # The widest bar.
	var parts: Dictionary[StringName, Rect2] = GuideDock.hud_for_dock(safe, true, 1.0, false, shown)
	var dock: Rect2 = GuideDock.place(safe, true, 1.0, false, parts, SETTINGS)
	return [dock, parts[HudCorners.BAR]]


func test_the_rows_reach_the_dock_and_it_ends_above_the_taller_bar() -> void:
	var two: Array[Rect2] = _dock_and_bar(2)
	var three: Array[Rect2] = _dock_and_bar(3)
	assert_float(two[1].size.y).is_equal_approx(HudCorners.BAR_DP.y, 0.01)
	assert_float(three[1].size.y).is_equal_approx(HudCorners.BAR_DP.y + HudCorners.BAR_ROW_DP, 0.01)
	for pair: Array[Rect2] in [two, three]:
		var why: String = "dock %s, bar %s" % [pair[0], pair[1]]
		assert_bool(pair[0].has_area()).override_failure_message(why).is_true()
		assert_bool(pair[0].intersects(pair[1])).override_failure_message(why).is_false()
		(
			assert_float(pair[1].position.y - pair[0].end.y)
			. override_failure_message(why)
			. is_greater_equal(HudCorners.GAP_DP - 0.01)
		)
	assert_float(three[0].end.y).is_less(two[0].end.y)  # The taller bar moved the dock's foot.
