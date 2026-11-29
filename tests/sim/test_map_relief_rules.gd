extends GdUnitTestSuite
## MapRelief.problems through MapDef.validate (plan row P681, ADR 0055 section 2): one crafted map
## for each refusal, each with its exact message, and the near misses that must stay valid. Every
## map is the 12 x 12 plateau of relief_maps.gd with one change.

const Maps: GDScript = preload("res://tests/sim/support/relief_maps.gd")
const COLS: int = 12


func _problems(rows: Array[String], heights: Array[String]) -> Array:
	return Maps.problems(rows, heights)


func test_the_plateau_is_valid_and_a_flat_map_needs_no_layer() -> void:
	assert_array(_problems(Maps.grass(), Maps.plateau())).is_empty()
	assert_array(_problems(Maps.grass(), [])).is_empty()


func test_the_layer_must_have_the_rows_the_size_and_known_characters() -> void:
	var short: Array[String] = Maps.plateau().slice(0, 11)
	assert_array(_problems(Maps.grass(), short)).is_equal(["heights has 11 rows, expected 12"])
	var narrow: Array[String] = Maps.plateau()
	narrow[3] = "11111111111"
	assert_array(_problems(Maps.grass(), narrow)).is_equal(
		["heights row 3 has 11 tiles, expected 12"]
	)
	assert_array(_problems(Maps.grass(), Maps.put(Maps.plateau(), 2, 4, "x"))).is_equal(
		["heights row 4 column 2: unknown character 'x'"]
	)
	assert_array(_problems(Maps.grass(), Maps.put(Maps.plateau(), 9, 9, "R"))).is_equal(
		["heights row 9 column 9: unknown character 'R'"]
	)


func test_an_unknown_symmetry_is_refused() -> void:
	assert_array(Maps.map(Maps.grass(), Maps.NONE, false, 2).validate()).is_equal(
		["symmetry 2 is unknown"]
	)
	assert_array(Maps.map(Maps.grass(), Maps.NONE, false, -1).validate()).is_equal(
		["symmetry -1 is unknown"]
	)
	assert_array(Maps.map(Maps.grass(), Maps.plateau(), false, 1).validate()).is_empty()


func test_the_old_row_checks_come_first() -> void:
	var rows: Array[String] = Maps.grass()
	rows[3] = "..."
	assert_array(_problems(rows, Maps.plateau())).is_equal(["row 3 has 3 tiles, expected 12"])


func test_rock_water_and_bridge_may_stand_only_on_low_cells() -> void:
	for case: Array in [["#", "rock"], ["~", "water"], ["=", "bridge"]]:
		var rows: Array[String] = Maps.put(Maps.grass(), 2, 2, case[0])
		assert_array(_problems(rows, Maps.plateau())).override_failure_message(case[1]).is_equal(
			["%s at column 2 row 2 is on a raised cell" % case[1]]
		)
	# Not on a ramp cell either.
	assert_array(_problems(Maps.put(Maps.grass(), 6, 6, "="), Maps.plateau())).is_equal(
		["bridge at column 6 row 6 is on a raised cell"]
	)


func test_ore_on_a_raised_cell_is_refused_and_it_sits_in_ring_one_too() -> void:
	assert_array(_problems(Maps.put(Maps.grass(), 2, 2, "o"), Maps.plateau())).is_equal(
		[
			"ore at column 2 row 2 is on a raised cell",
			"column 2 row 2 is in ring 1 behind a raised cell"
		]
	)


func test_those_terrains_are_fine_on_low_cells_and_woods_and_houses_on_high_ground() -> void:
	var low: Array[String] = Maps.put(Maps.put(Maps.grass(), 9, 10, "#"), 1, 10, "~")
	assert_array(_problems(Maps.put(low, 6, 11, "="), Maps.plateau())).is_empty()
	assert_array(_problems(Maps.put(Maps.grass(), 2, 2, "H"), Maps.plateau())).is_empty()
	assert_array(_problems(Maps.put(Maps.grass(), 2, 2, "^"), Maps.plateau())).is_empty()


func test_a_ramp_must_be_two_to_eight_across() -> void:
	var narrow: Array[String] = Maps.plateau()
	narrow[6] = "11111r111111"
	narrow[7] = "11111r111111"
	assert_array(_problems(Maps.grass(), narrow)).is_equal(
		["ramp at column 5 row 6 is 1 across, expected 2 to 8"]
	)
	var wide: Array[String] = _wide(9)
	assert_array(_problems(Maps.grass(14, 12), wide)).is_equal(
		["ramp at column 2 row 6 is 9 across, expected 2 to 8"]
	)
	for across: int in [2, 4, 5, 6, 7, 8]:
		var fine: Array[String] = _wide(across)
		(
			assert_array(_problems(Maps.grass(14, 12), fine))
			. override_failure_message(str(across))
			. is_empty()
		)


## The plateau of 14 columns with a ramp `across` wide in its south edge, from column 2.
func _wide(across: int) -> Array[String]:
	var out: Array[String] = []
	var line: String = "11" + "r".repeat(across) + "1".repeat(12 - across)
	for _y: int in 6:
		out.append("1".repeat(14))
	out.append(line)
	out.append(line)
	for _y: int in 4:
		out.append("0".repeat(14))
	return out


func test_a_ramp_must_be_one_or_two_long() -> void:
	var long: Array[String] = Maps.plateau()
	long[5] = "11111rrr1111"
	assert_array(_problems(Maps.grass(), long)).is_equal(
		["ramp at column 5 row 5 is 3 long, expected at most 2"]
	)
	var one: Array[String] = Maps.plateau()
	one[6] = "1".repeat(COLS)
	assert_array(_problems(Maps.grass(), one)).is_empty()


func test_a_ramp_along_the_x_axis_is_judged_by_its_rows_across_and_columns_long() -> void:
	# The plateau on its side: the ramp is 3 across (rows) and 2 long (columns).
	assert_array(_problems(Maps.grass(), Maps.transpose(Maps.plateau()))).is_empty()
	var wide: Array[String] = Maps.plateau()
	wide[6] = "1111rrrrr111"
	wide[7] = "1111rrrrr111"
	var rules: RulesDef = RulesDef.new()
	rules.ramp_width_max = 4
	var sideways: MapDef = Maps.map(Maps.grass(), Maps.transpose(wide))
	assert_array(sideways.validate(rules)).is_equal(
		["ramp at column 6 row 4 is 5 across, expected 2 to 4"]
	)
	var long: Array[String] = Maps.plateau()
	long[5] = "11111rrr1111"
	assert_array(_problems(Maps.grass(), Maps.flip_horizontal(Maps.transpose(long)))).is_equal(
		["ramp at column 4 row 5 is 3 long, expected at most 2"]
	)


func test_the_ramp_numbers_come_from_the_rules() -> void:
	var map: MapDef = Maps.map(Maps.grass(), Maps.plateau())
	var rules: RulesDef = RulesDef.new()
	rules.ramp_width_max = 2
	assert_array(map.validate(rules)).is_equal(
		["ramp at column 5 row 6 is 3 across, expected 2 to 2"]
	)
	rules = RulesDef.new()
	rules.ramp_width_min = 4
	assert_array(map.validate(rules)).is_equal(
		["ramp at column 5 row 6 is 3 across, expected 4 to 8"]
	)
	rules = RulesDef.new()
	rules.ramp_length_max = 1
	assert_array(map.validate(rules)).is_equal(
		["ramp at column 5 row 6 is 2 long, expected at most 1"]
	)
	assert_array(map.validate(null)).is_empty()


func test_a_ramp_must_fill_its_rectangle() -> void:
	var bent: Array[String] = Maps.plateau()
	bent[7] = "111111r11111"
	assert_array(_problems(Maps.grass(), bent)).is_equal(
		["ramp at column 5 row 6 is not a filled rectangle"]
	)


func test_a_ramp_needs_a_high_side_opposite_a_low_side() -> void:
	var walled: Array[String] = Maps.plateau()
	walled[8] = "1".repeat(COLS)
	var message: String = "ramp at column 5 row 6 has no single high side opposite a low side"
	assert_array(_problems(Maps.grass(), walled)).is_equal([message])
	var lowland: Array[String] = Maps.plateau()
	for y: int in 6:
		lowland[y] = "0".repeat(COLS)
	assert_array(_problems(Maps.grass(), lowland)).is_equal([message])
	# At the edge of the map there is no far side.
	var edge: Array[String] = ["11111", "1rr11", "1rr11"]
	var short: String = "ramp at column 1 row 1 has no single high side opposite a low side"
	assert_array(_problems(Maps.grass(5, 3), edge)).is_equal([short])


func test_a_ramp_must_lie_on_ground_every_class_can_cross() -> void:
	var message: String = "ramp at column 5 row 6 is on blocked ground"
	assert_array(_problems(Maps.put(Maps.grass(), 6, 6, "^"), Maps.plateau())).is_equal([message])
	assert_array(_problems(Maps.put(Maps.grass(), 7, 7, "H"), Maps.plateau())).is_equal([message])


func test_a_ramp_needs_walkable_high_ground_at_its_top() -> void:
	var rows: Array[String] = Maps.grass()
	for x: int in range(5, 8):
		rows = Maps.put(rows, x, 5, "H")
	assert_array(_problems(rows, Maps.plateau())).is_equal(
		["ramp at column 5 row 6 has no walkable high ground at its top"]
	)
	# One walkable cell at the top is enough.
	var one: Array[String] = Maps.put(Maps.put(Maps.grass(), 5, 5, "H"), 6, 5, "H")
	assert_array(_problems(one, Maps.plateau())).is_empty()


func test_a_walkable_high_group_must_touch_a_ramp() -> void:
	var sealed: Array[String] = Maps.plateau()
	sealed[6] = "1".repeat(COLS)
	sealed[7] = "1".repeat(COLS)
	assert_array(_problems(Maps.grass(), sealed)).is_equal(
		["high ground at column 0 row 0 has no ramp"]
	)
	# A second mesa with no ramp of its own, in the south-west corner.
	var mesa: Array[String] = Maps.plateau()
	for y: int in range(9, 12):
		mesa[y] = "111000000000"
	assert_array(_problems(Maps.grass(), mesa)).is_equal(
		["high ground at column 0 row 10 has no ramp"]
	)


func test_high_ground_that_is_all_cliff_needs_no_ramp() -> void:
	var ridge: Array[String] = Maps.plateau()
	for y: int in range(9, 12):
		ridge[y] = "000010000000"
	assert_array(_problems(Maps.grass(), ridge)).is_empty()
