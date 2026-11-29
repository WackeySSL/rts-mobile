extends GdUnitTestSuite
## The pinch and ring 1 rules of MapRelief.problems (plan row P681, ADR 0055 section 2), on the
## plateau of relief_maps.gd with one change each; the rest of the rules are in
## test_map_relief_rules.gd.

const Maps: GDScript = preload("res://tests/sim/support/relief_maps.gd")
const COLS: int = 12


func _problems(rows: Array[String], heights: Array[String]) -> Array:
	return Maps.problems(rows, heights)


func test_two_high_cells_that_meet_only_at_a_corner_are_refused() -> void:
	var down: Array[String] = Maps.plateau()
	down[9] = "000000000100"
	down[10] = "000000000010"
	assert_array(_problems(Maps.grass(), down)).is_equal(
		["high ground touches only at a corner at column 9 row 9"]
	)
	var up: Array[String] = Maps.plateau()
	up[9] = "000001000000"
	up[10] = "000010000000"
	assert_array(_problems(Maps.grass(), up)).is_equal(
		["high ground touches only at a corner at column 4 row 9"]
	)
	# Joined by a third cell it is a bend, not a pinch.
	var bend: Array[String] = Maps.plateau()
	bend[9] = "000000000100"
	bend[10] = "000000000110"
	assert_array(_problems(Maps.grass(), bend)).is_empty()


func test_an_ore_cell_in_ring_one_behind_a_raised_cell_is_refused() -> void:
	# Ring 1 behind (c, r) is (c - 1, r), (c, r - 1) and (c - 1, r - 1): rock at (4, 10) hides
	# (3, 9), (3, 10) and (4, 9).
	var rock: Array[String] = Maps.put(Maps.grass(), 4, 10, "#")
	for hidden: Vector2i in [Vector2i(3, 9), Vector2i(3, 10), Vector2i(4, 9)]:
		var rows: Array[String] = Maps.put(rock, hidden.x, hidden.y, "o")
		var message: String = "column %d row %d is in ring 1 behind a raised cell"
		(
			assert_array(_problems(rows, Maps.plateau()))
			. override_failure_message(str(hidden))
			. is_equal([message % [hidden.x, hidden.y]])
		)
	# In front of the rock, beside it or further behind is fine.
	for clear: Vector2i in [Vector2i(5, 11), Vector2i(5, 10), Vector2i(2, 8), Vector2i(4, 11)]:
		var rows: Array[String] = Maps.put(rock, clear.x, clear.y, "o")
		(
			assert_array(_problems(rows, Maps.plateau()))
			. override_failure_message(str(clear))
			. is_empty()
		)
	# (0, 8) lies in front of the plateau's cliff row 7, not behind it.
	assert_array(_problems(Maps.put(Maps.grass(), 0, 8, "o"), Maps.plateau())).is_empty()


func test_a_high_cell_raises_ring_one_as_rock_does() -> void:
	var mesa: Array[String] = Maps.plateau()
	mesa[9] = "000000000110"
	mesa[10] = "000000000010"
	assert_array(_problems(Maps.put(Maps.grass(), 8, 9, "o"), mesa)).is_equal(
		["column 8 row 9 is in ring 1 behind a raised cell"]
	)


func test_a_start_footprint_cell_in_ring_one_is_refused() -> void:
	var map: MapDef = Maps.map(Maps.put(Maps.grass(), 4, 10, "#"), Maps.plateau())
	assert_array(map.validate(null, PackedInt32Array([9 * COLS + 3]))).is_equal(
		["column 3 row 9 is in ring 1 behind a raised cell"]
	)
	assert_array(map.validate(null, PackedInt32Array([9 * COLS + 2]))).is_empty()


func test_the_ring_rule_applies_to_relief_maps_only() -> void:
	var rows: Array[String] = Maps.put(Maps.put(Maps.grass(), 4, 10, "#"), 3, 9, "o")
	assert_array(Maps.map(rows).validate()).is_empty()
	assert_array(Maps.map(rows, Maps.NONE, true).validate()).is_equal(
		["column 3 row 9 is in ring 1 behind a raised cell"]
	)
