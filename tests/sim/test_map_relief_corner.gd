extends GdUnitTestSuite
## Corner ramps in MapRelief (plan row P681b, ADR 0055 amendment R2 and R3): the L-shaped RAMP
## component with its notch, each check on its own crafted map (accepted or refused with its exact
## message), the four orientations, the smallest and the largest corner, the cliff bytes round a
## corner, and a tank climbing one under both implementations. Heights are text, row by row.

const Maps: GDScript = preload("res://tests/sim/support/relief_maps.gd")
const SimImpls: GDScript = preload("res://tests/sim/support/sim_impls.gd")
const TANK_PATH: String = "res://data/units/light_tank.tres"
const NW: int = MapRelief.CORNER_NW
const NE: int = MapRelief.CORNER_NE
const SE: int = MapRelief.CORNER_SE
const SW: int = MapRelief.CORNER_SW
const NOT_CUT: String = "ramp at column 2 row 2 is a corner that is not cut into a plateau"
const NO_TOP: String = "ramp at column 2 row 2 has no walkable high ground at its top"

## ADR 0055 amendment R2 worked example: the corner at a plateau front, depth 2, arms 4 + 4.
const WORKED: Array[String] = [
	"1111110",
	"1111110",
	"1111rr0",
	"1111rr0",
	"11rrrr0",
	"11rrrr0",
	"0000000",
]
## The same example as derive gives it: c cliff, h high, r ramp, . low.
const WORKED_DERIVED: Array[String] = [
	"hhhhhc.",
	"hhhhhc.",
	"hhhhrr.",
	"hhhhrr.",
	"hhrrrr.",
	"ccrrrr.",
	".......",
]


func _both() -> Array[Array]:
	return SimImpls.CASES.duplicate(true)


func _worked() -> Array[String]:
	return WORKED.duplicate()


## A map of `cols` x `rows` with a north-west corner ramp: the box (`x0`, `y0`, `w`, `h`) minus the
## notch (`nw` x `nh`, at its top-left) is RAMP, the notch and everything north and west of the
## box's far sides is HIGH, and everything east of the box and south of it is LOW.
func _corner(
	cols: int, rows: int, x0: int, y0: int, w: int, h: int, nw: int, nh: int
) -> Array[String]:
	var out: Array[String] = []
	for y: int in rows:
		var line: String = ""
		for x: int in cols:
			var char: String = "0"
			if x < x0 + w and y < y0 + h:
				char = "1"
				var in_box: bool = x >= x0 and y >= y0
				if in_box and (x - x0 >= nw or y - y0 >= nh):
					char = "r"
			line += char
		out.append(line)
	return out


func _problems(heights: Array[String]) -> Array:
	return Maps.problems(Maps.grass(heights[0].length(), heights.size()), heights)


func _ramps_of(heights: Array[String]) -> PackedInt32Array:
	var cols: int = heights[0].length()
	var map: MapDef = Maps.map(Maps.grass(cols, heights.size()), heights)
	return MapRelief.ramps(MapRelief.levels(map), cols, heights.size())


func _count_ramp(heights: Array[String]) -> int:
	var map: MapDef = Maps.map(Maps.grass(heights[0].length(), heights.size()), heights)
	return Maps.count(MapRelief.levels(map), MapRelief.RAMP)


func test_the_worked_example_is_valid_and_classified_as_a_corner_nw_of_depth_2() -> void:
	assert_array(_problems(_worked())).is_empty()
	var list: PackedInt32Array = _ramps_of(_worked())
	assert_int(list.size()).is_equal(MapRelief.RAMP_STRIDE)
	assert_array(Array(list)).is_equal([2, 2, 4, 4, NW, MapRelief.SHAPE_CORNER, 2])


func test_the_cliffs_fall_round_a_corner_as_beside_a_straight_ramp_and_t_stays_high() -> void:
	var levels: PackedByteArray = Maps.derived(_worked())
	var glyph: Dictionary[int, String] = {0: ".", 1: "r", 2: "h", 3: "c"}
	var lines: Array[String] = []
	for y: int in 7:
		var line: String = ""
		for x: int in 7:
			line += glyph[levels[y * 7 + x]]
		lines.append(line)
	assert_array(lines).is_equal(WORKED_DERIVED)
	assert_int(levels[3 * 7 + 3]).is_equal(MapRelief.HIGH)  # T.


func test_all_four_orientations_are_accepted_and_named_by_the_way_the_corner_climbs() -> void:
	var north_west: Array[String] = _worked()
	var cases: Array[Array] = [
		[north_west, NW, [2, 2, 4, 4]],
		[Maps.flip_horizontal(north_west), NE, [1, 2, 4, 4]],
		[Maps.flip_vertical(Maps.flip_horizontal(north_west)), SE, [1, 1, 4, 4]],
		[Maps.flip_vertical(north_west), SW, [2, 1, 4, 4]],
	]
	for case: Array in cases:
		var heights: Array[String] = case[0]
		assert_array(_problems(heights)).override_failure_message(str(case[1])).is_empty()
		var list: PackedInt32Array = _ramps_of(heights)
		var got: Array = Array(list)
		var want: Array = case[2] + [case[1], MapRelief.SHAPE_CORNER, 2]
		assert_array(got).override_failure_message(str(case[1])).is_equal(want)


func test_a_transposed_corner_is_the_same_corner_mirrored() -> void:
	# The transpose maps NW to NW (n to n) and NE to SW (e to w), ADR 0055 amendment R2.
	var east: Array[String] = Maps.flip_horizontal(_worked())
	assert_int(_ramps_of(Maps.transpose(_worked()))[4]).is_equal(NW)
	assert_int(_ramps_of(Maps.transpose(east))[4]).is_equal(SW)


func test_the_smallest_corner_3_plus_3_and_the_largest_8_plus_8_are_accepted() -> void:
	var small: Array[String] = _corner(6, 6, 2, 2, 3, 3, 1, 1)
	assert_array(_problems(small)).is_empty()
	assert_int(_count_ramp(small)).is_equal(8)
	var large: Array[String] = _corner(13, 13, 2, 2, 8, 8, 6, 6)
	assert_array(_problems(large)).is_empty()
	var big: PackedInt32Array = _ramps_of(large)
	assert_array([big[2], big[3], big[4], big[6]]).is_equal([8, 8, NW, 2])
	assert_int(_count_ramp(large)).is_equal(28)


func test_arms_may_differ_in_length() -> void:
	assert_array(_problems(_corner(10, 8, 2, 2, 7, 3, 5, 1))).is_empty()
	assert_array(_problems(_corner(8, 11, 2, 2, 3, 8, 1, 6))).is_empty()


func test_a_bare_2_by_2_square_is_refused_as_before() -> void:
	var square: Array[String] = ["11111", "11111", "11rr0", "11rr0", "00000"]
	assert_array(_problems(square)).is_equal(
		["ramp at column 2 row 2 has no single high side opposite a low side"]
	)


func test_a_concave_notch_of_low_cells_is_refused() -> void:
	var concave: Array[String] = _worked()
	for cell: Vector2i in [Vector2i(2, 2), Vector2i(3, 2), Vector2i(2, 3), Vector2i(3, 3)]:
		concave = Maps.put(concave, cell.x, cell.y, "0")
	# The plateau no longer touches the ramp, which is a second problem.
	assert_array(_problems(concave)).contains([NOT_CUT])
	# One low cell in the notch is enough, T included.
	assert_array(_problems(Maps.put(_worked(), 3, 3, "0"))).is_equal([NOT_CUT])
	assert_array(_problems(Maps.put(_worked(), 2, 2, "0"))).is_equal([NOT_CUT])


func test_unequal_depth_is_refused() -> void:
	# East band 3 thick, south band 2 thick.
	var uneven: Array[String] = _corner(9, 8, 2, 2, 5, 4, 2, 2)
	assert_array(_problems(uneven)).is_equal(
		["ramp at column 2 row 2 is a corner whose two bands differ in depth"]
	)
	assert_int(_ramps_of(uneven)[6]).is_equal(0)


func test_a_depth_outside_the_rules_is_refused() -> void:
	var one: Array[String] = _corner(8, 8, 2, 2, 4, 4, 3, 3)
	assert_array(_problems(one)).is_equal(
		["ramp at column 2 row 2 is a corner 1 deep, expected 2 to 2"]
	)
	var three: Array[String] = _corner(10, 10, 2, 2, 5, 5, 2, 2)
	assert_array(_problems(three)).is_equal(
		["ramp at column 2 row 2 is a corner 3 deep, expected 2 to 2"]
	)
	# The bounds are rules: depth 3 passes when the rules say so, and 1 then fails the new minimum.
	var rules: RulesDef = RulesDef.new()
	rules.ramp_length_max = 3
	assert_array(Maps.map(Maps.grass(10, 10), three).validate(rules)).is_empty()
	rules.ramp_corner_depth_min = 3
	assert_array(Maps.map(Maps.grass(8, 8), one).validate(rules)).is_equal(
		["ramp at column 2 row 2 is a corner 1 deep, expected 3 to 3"]
	)


func test_an_arm_that_is_too_long_is_refused() -> void:
	var nine: Array[String] = _corner(12, 12, 2, 2, 9, 9, 7, 7)
	var message: String = "ramp at column 2 row 2 has a corner arm 9 long, expected 3 to 8"
	assert_array(_problems(nine)).is_equal([message, message])
	var lopsided: Array[String] = _corner(12, 9, 2, 2, 9, 4, 7, 2)
	assert_array(_problems(lopsided)).is_equal([message])


func test_an_arm_that_is_too_short_is_refused() -> void:
	# With D = 2 the shortest arm is 3, the smallest box; the rule's width minimum can raise it.
	var rules: RulesDef = RulesDef.new()
	rules.ramp_width_min = 4
	var message: String = "ramp at column 2 row 2 has a corner arm 3 long, expected 4 to 8"
	var small: MapDef = Maps.map(Maps.grass(6, 6), _corner(6, 6, 2, 2, 3, 3, 1, 1))
	assert_array(small.validate(rules)).is_equal([message, message])
	# Each arm must reach past its corner square: with depth 3 a box of 4 is long enough.
	rules = RulesDef.new()
	rules.ramp_length_max = 3
	rules.ramp_corner_depth_min = 3
	var three: Array[String] = _corner(8, 8, 2, 2, 4, 4, 1, 1)
	assert_array(Maps.map(Maps.grass(8, 8), three).validate(rules)).is_empty()


func test_a_notch_that_is_not_all_high_is_refused() -> void:
	for cell: Vector2i in [Vector2i(2, 3), Vector2i(3, 2)]:
		var heights: Array[String] = Maps.put(_worked(), cell.x, cell.y, "0")
		assert_array(_problems(heights)).override_failure_message(str(cell)).is_equal([NOT_CUT])
	# A RAMP cell in the notch changes the component's shape: a hook, not an L.
	var in_notch: Array[String] = Maps.put(_worked(), 2, 2, "r")
	assert_array(_problems(in_notch)).contains(["ramp at column 2 row 2 is not a filled rectangle"])


func test_the_outer_sides_and_the_outer_corner_must_be_low() -> void:
	for cell: Vector2i in [Vector2i(6, 3), Vector2i(6, 5), Vector2i(3, 6), Vector2i(5, 6)]:
		var heights: Array[String] = Maps.put(_worked(), cell.x, cell.y, "1")
		assert_array(_problems(heights)).override_failure_message(str(cell)).contains([NOT_CUT])
	# The cell diagonally beyond the outer corner.
	var diagonal: Array[String] = Maps.put(_corner(8, 8, 2, 2, 4, 4, 2, 2), 6, 6, "1")
	assert_array(_problems(diagonal)).is_equal([NOT_CUT])
	# An outer side at the map's edge has no far side.
	assert_array(_problems(_corner(6, 7, 2, 2, 4, 4, 2, 2))).is_equal([NOT_CUT])
	assert_array(_problems(_corner(7, 6, 2, 2, 4, 4, 2, 2))).is_equal([NOT_CUT])


func test_the_top_cell_is_the_notch_cell_by_the_inner_corner_in_every_orientation() -> void:
	var north_west: Array[String] = _worked()
	var cases: Array[Array] = [
		north_west,
		Maps.flip_horizontal(north_west),
		Maps.flip_vertical(Maps.flip_horizontal(north_west)),
		Maps.flip_vertical(north_west),
	]
	for heights: Array[String] in cases:
		# T is (3, 3) in all four, the middle of the 7 x 7. A house there leaves no walkable top,
		# a house on any other notch cell does not.
		var at_t: Array[String] = Maps.put(Maps.grass(7, 7), 3, 3, "H")
		var message: String = "ramp at column %d row %d has no walkable high ground at its top"
		var list: PackedInt32Array = _ramps_of(heights)
		message = message % [list[0], list[1]]
		assert_array(Array(Maps.map(at_t, heights).validate())).is_equal([message])
		for spot: Vector2i in [Vector2i(2, 2), Vector2i(4, 2), Vector2i(2, 4), Vector2i(4, 4)]:
			var other: Array[String] = Maps.put(Maps.grass(7, 7), spot.x, spot.y, "H")
			var found: Array = Array(Maps.map(other, heights).validate())
			assert_array(found).override_failure_message(str(spot)).not_contains([message])


func test_the_top_cell_must_be_high_after_derive_and_walkable_on_foot() -> void:
	# A 3 x 3 box with a 1 x 1 notch: T is the notch itself, so a low cell beside it cliffs it.
	var base: Array[String] = _corner(6, 6, 2, 2, 3, 3, 1, 1)
	assert_array(_problems(base)).is_empty()
	assert_array(_problems(Maps.put(base, 1, 1, "0"))).is_equal([NO_TOP])
	# A house on T is high ground, but not walkable on foot; woods are.
	var house: Array[String] = Maps.put(Maps.grass(6, 6), 2, 2, "H")
	assert_array(Array(Maps.map(house, base).validate())).is_equal([NO_TOP])
	var woods: Array[String] = Maps.put(Maps.grass(6, 6), 2, 2, "^")
	assert_array(Array(Maps.map(woods, base).validate())).is_empty()


func test_corner_cells_on_blocked_ground_are_refused() -> void:
	var woods: Array[String] = Maps.put(Maps.grass(7, 7), 5, 5, "^")
	var blocked: String = "ramp at column 2 row 2 is on blocked ground"
	assert_array(Array(Maps.map(woods, _worked()).validate())).is_equal([blocked])


func test_other_shapes_are_still_refused() -> void:
	var not_filled: String = "ramp at column 2 row 1 is not a filled rectangle"
	var tee: Array[String] = ["111111", "11rrr1", "111r11", "000r00", "000000"]
	assert_array(_problems(tee)).contains([not_filled.replace("column 2", "column 2")])
	var two_notches: Array[String] = Maps.put(_corner(8, 8, 2, 2, 5, 5, 3, 3), 6, 2, "1")
	assert_array(_problems(two_notches)).contains(
		["ramp at column 2 row 2 is not a filled rectangle"]
	)
	var zed: Array[String] = ["111111", "1rr111", "11rr11", "11r111", "000000", "000000"]
	assert_array(_problems(zed)).contains(["ramp at column 1 row 1 is not a filled rectangle"])


func test_a_corner_loads_and_keeps_the_derived_heights_in_the_world() -> void:
	var scenario: ScenarioDef = ScenarioDef.new()
	scenario.map = Maps.map(Maps.grass(7, 7), _worked())
	var world: World = World.from_scenario(scenario, DetRandom.create(1, DetRandom.STREAM_SIM))
	assert_array(Array(world.height)).is_equal(Array(Maps.derived(_worked())))
	assert_int(Maps.count(world.height, MapRelief.RAMP)).is_equal(12)
	assert_int(world.ramp_corner_depth_min).is_equal(2)
	assert_int(world.ramp_width_max).is_equal(8)


## A tank on the low ground climbs the corner ramp to the plateau and never enters a cliff.
func test_a_tank_climbs_a_corner_ramp_under_both_implementations(
	impl: int, _test_parameters := _both()
) -> void:
	var scenario: ScenarioDef = ScenarioDef.new()
	scenario.map = Maps.map(Maps.grass(), _corner(12, 12, 4, 4, 4, 4, 2, 2))
	scenario.player_count = 1
	var spawn: SpawnDef = SpawnDef.new()
	spawn.owner = 1
	spawn.unit = load(TANK_PATH) as UnitDef
	spawn.count = 1
	spawn.origin_tile = Vector2i(10, 10)
	scenario.spawns = [spawn]
	var world: World = World.from_scenario(scenario, DetRandom.create(1, DetRandom.STREAM_SIM))
	assert_array(SimImpls.use(world, impl)).is_empty()
	var goal: Vector2i = Vector2i(2500, 2500)
	var order: Command = Command.move(1, PackedInt32Array([world.unit_id[0]]), goal.x, goal.y)
	order.tick = 0
	var on_ramp: bool = false
	var on_cliff: bool = false
	for tick: int in 900:
		var commands: Array[Command] = []
		if tick == 0:
			commands.append(order)
		Sim.step(world, commands)
		var level: int = world.height[world.cell_of(world.pos_x[0], world.pos_y[0])]
		on_ramp = on_ramp or level == MapRelief.RAMP
		on_cliff = on_cliff or level == MapRelief.CLIFF
	assert_bool(on_cliff).is_false()
	assert_bool(on_ramp).is_true()
	var distance: int = absi(world.pos_x[0] - goal.x) + absi(world.pos_y[0] - goal.y)
	assert_int(distance).is_less(1500)
	assert_int(world.height[world.cell_of(world.pos_x[0], world.pos_y[0])]).is_equal(MapRelief.HIGH)
