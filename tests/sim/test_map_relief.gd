extends GdUnitTestSuite
## MapRelief's reading of the height layer (plan row P681, ADR 0055 section 1): the layer as text,
## the cliff derivation (a ridge, the map edge, a ramp is not low) and the ramp directions. Maps are
## built in code (relief_maps.gd); the plateau is 12 x 12 with a ramp cut into its south edge.

const Maps: GDScript = preload("res://tests/sim/support/relief_maps.gd")
const COLS: int = 12
const LOW: int = MapRelief.LOW
const RAMP: int = MapRelief.RAMP
const HIGH: int = MapRelief.HIGH
const CLIFF: int = MapRelief.CLIFF


func test_the_four_levels_and_two_symmetries_are_the_adr_numbers() -> void:
	assert_array([LOW, RAMP, HIGH, CLIFF]).is_equal([0, 1, 2, 3])
	assert_array([MapRelief.SYM_HALF_TURN, MapRelief.SYM_TRANSPOSE]).is_equal([0, 1])


func test_levels_read_zero_one_and_r_and_a_missing_layer_is_all_low() -> void:
	var levels: PackedByteArray = MapRelief.levels(Maps.map(Maps.grass(), Maps.plateau()))
	assert_int(levels.size()).is_equal(144)
	var counts: Array[int] = [Maps.count(levels, LOW), Maps.count(levels, RAMP)]
	assert_array(counts + [Maps.count(levels, HIGH)]).is_equal([48, 6, 90])
	assert_array([levels[0], levels[6 * COLS + 5], levels[8 * COLS]]).is_equal([HIGH, RAMP, LOW])
	var flat: PackedByteArray = MapRelief.levels(Maps.map(Maps.grass()))
	assert_array([flat.size(), Maps.count(flat, LOW)]).is_equal([144, 144])


func test_a_high_cell_with_a_low_cell_among_its_eight_neighbours_is_a_cliff() -> void:
	var derived: PackedByteArray = Maps.derived(Maps.plateau())
	# Row 7 but for the ramp is the front edge: nine cliff cells. The map edge is not low.
	assert_int(Maps.count(derived, CLIFF)).is_equal(9)
	for x: int in COLS:
		var expected: int = RAMP if x >= 5 and x <= 7 else CLIFF
		assert_int(derived[7 * COLS + x]).override_failure_message("x %d" % x).is_equal(expected)
	var counts: Array[int] = [Maps.count(derived, HIGH), Maps.count(derived, RAMP)]
	assert_array(counts + [Maps.count(derived, LOW)]).is_equal([81, 6, 48])
	# The corners and edges of the map are high, not cliffs: a neighbour outside is not low.
	assert_array([derived[0], derived[COLS - 1], derived[5 * COLS]]).is_equal([HIGH, HIGH, HIGH])


func test_a_ramp_is_not_low_so_the_cells_beside_it_stay_high() -> void:
	var derived: PackedByteArray = Maps.derived(Maps.plateau())
	# (4, 6) and (8, 6) flank the ramp; their neighbours are high or ramp, never low.
	assert_array([derived[6 * COLS + 4], derived[6 * COLS + 8]]).is_equal([HIGH, HIGH])
	# (4, 7) and (8, 7) touch low cells diagonally below the ramp's foot row: cliffs.
	assert_array([derived[7 * COLS + 4], derived[7 * COLS + 8]]).is_equal([CLIFF, CLIFF])
	for x: int in range(5, 8):
		assert_int(derived[5 * COLS + x]).is_equal(HIGH)


func test_a_ridge_one_or_two_wide_is_all_cliff_and_three_wide_keeps_a_spine() -> void:
	# The strips run the full height of the map, so only their sides touch low cells.
	for case: Array in [["0000100000", 0, 5], ["0000110000", 0, 10], ["0001110000", 5, 10]]:
		var lines: Array[String] = []
		for _y: int in 5:
			lines.append(case[0])
		var derived: PackedByteArray = Maps.derived(lines)
		assert_int(Maps.count(derived, HIGH)).override_failure_message(case[0]).is_equal(case[1])
		assert_int(Maps.count(derived, CLIFF)).override_failure_message(case[0]).is_equal(case[2])


func test_a_low_cell_on_a_diagonal_alone_makes_a_cliff() -> void:
	# (1, 1) has a low cell only at (2, 2); its four side neighbours are high.
	var corner: Array[String] = ["111", "111", "110"]
	var derived: PackedByteArray = Maps.derived(corner)
	assert_array(Array(derived)).is_equal([HIGH, HIGH, HIGH, HIGH, CLIFF, CLIFF, HIGH, CLIFF, LOW])


func test_a_single_high_cell_is_a_cliff_and_a_flat_layer_has_none() -> void:
	var lines: Array[String] = []
	for _y: int in 6:
		lines.append("0".repeat(8))
	var lone: PackedByteArray = Maps.derived(Maps.put(lines, 3, 3, "1"))
	assert_array([lone[3 * 8 + 3], Maps.count(lone, CLIFF), Maps.count(lone, HIGH)]).is_equal(
		[CLIFF, 1, 0]
	)
	assert_int(Maps.count(Maps.derived(lines), LOW)).is_equal(48)


## The ramps of `heights`: `RAMP_STRIDE` ints each.
func _ramps_of(heights: Array[String]) -> PackedInt32Array:
	var cols: int = heights[0].length()
	var levels: PackedByteArray = MapRelief.levels(
		Maps.map(Maps.grass(cols, heights.size()), heights)
	)
	return MapRelief.ramps(levels, cols, heights.size())


func test_a_ramp_climbs_towards_its_high_side_in_all_four_directions() -> void:
	var north: Array[String] = Maps.plateau()
	var west: Array[String] = Maps.transpose(north)
	var cases: Array[Array] = [
		[north, MapRelief.DIR_N, [5, 6, 3, 2]],
		[Maps.flip_vertical(north), MapRelief.DIR_S, [5, 4, 3, 2]],
		[west, MapRelief.DIR_W, [6, 5, 2, 3]],
		[Maps.flip_horizontal(west), MapRelief.DIR_E, [4, 5, 2, 3]],
	]
	for case: Array in cases:
		var list: PackedInt32Array = _ramps_of(case[0])
		assert_int(list.size()).override_failure_message(str(case[1])).is_equal(
			MapRelief.RAMP_STRIDE
		)
		var box: Array[int] = [list[0], list[1], list[2], list[3]]
		assert_array(box).override_failure_message(str(case[1])).is_equal(case[2])
		assert_array([list[4], list[5], list[6]]).override_failure_message(str(case[1])).is_equal(
			[case[1], MapRelief.SHAPE_STRAIGHT, 2]
		)


func test_a_ramp_with_two_readings_has_no_direction_and_ramps_come_in_row_order() -> void:
	# A 2 x 2 ramp with a high north side over a low south side, and a high east side over a low
	# west side: both readings fit, so the direction is none.
	var list: PackedInt32Array = _ramps_of(["0110", "0rr1", "0rr1", "0000"])
	assert_array([list[2], list[3], list[4], list[5], list[6]]).is_equal(
		[2, 2, MapRelief.DIR_NONE, MapRelief.SHAPE_STRAIGHT, 0]
	)
	var pair: PackedInt32Array = _ramps_of(["11111111", "1r11111r", "1r11111r", "00000000"])
	assert_int(pair.size()).is_equal(2 * MapRelief.RAMP_STRIDE)
	assert_array([pair[0], pair[1], pair[7], pair[8]]).is_equal([1, 1, 7, 1])


func test_a_ramp_that_is_not_a_filled_rectangle_has_no_direction() -> void:
	var list: PackedInt32Array = _ramps_of(["11111", "1rr11", "11rr1", "00000"])
	assert_array([list[2], list[3], list[4], list[5], list[6]]).is_equal(
		[3, 2, MapRelief.DIR_NONE, MapRelief.SHAPE_NONE, 0]
	)
	# A box minus one corner is a corner, even where its notch is not cut into a plateau.
	var bent: PackedInt32Array = _ramps_of(["11111", "1rr11", "1r111", "00000"])
	assert_array([bent[2], bent[3], bent[4], bent[5], bent[6]]).is_equal(
		[2, 2, MapRelief.DIR_NONE, MapRelief.SHAPE_CORNER, 1]
	)
