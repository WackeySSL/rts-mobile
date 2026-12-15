extends GdUnitTestSuite
## The refinery line of the balance summary (plan row 210 follow-up, `RefinerySummary`): the median
## first-finished refinery tick per player-match and the share still a site at match end, from the
## match records' `refinery_ticks`. Report only.

const RefinerySummary: GDScript = preload("res://tests/smoke/refinery_summary.gd")


func test_the_refinery_line_sums_the_records() -> void:
	var matches: Array = [
		{
			"players":
			[
				{"refinery_ticks": {"placed": [100, 900], "done": [400, -1]}},
				{"refinery_ticks": {"placed": [120], "done": [-2]}},
			]
		},
		{
			"players":
			[
				{"refinery_ticks": {"placed": [80, 90], "done": [600, 300]}},
				{"refinery_ticks": {"placed": [], "done": []}},
			]
		},
		{"players": [{"player": 1}]},  # An older record: no `refinery_ticks`, nothing counted.
	]
	var refineries: Dictionary = RefinerySummary.build(matches)
	assert_array(refineries["first_done"]).is_equal([300, 400])
	assert_int(refineries["none_done"]).is_equal(1)
	assert_int(refineries["placed"]).is_equal(5)
	assert_int(refineries["sites"]).is_equal(1)
	var lines: PackedStringArray = PackedStringArray()
	RefinerySummary.append_lines(refineries, lines)
	assert_str("\n".join(lines)).contains(
		(
			"Refineries: first one done at tick 300 (median of 2 player-matches; 1 finished none);"
			+ " 1 of 5 placed still a site at match end (200 per-mille)."
		)
	)
	assert_dict(RefinerySummary.build([{"players": [{"player": 1}]}])).is_empty()
	var none: PackedStringArray = PackedStringArray()
	RefinerySummary.append_lines({}, none)
	assert_int(none.size()).is_equal(0)
