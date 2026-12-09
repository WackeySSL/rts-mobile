extends GdUnitTestSuite
## T108 (ADR 0055 section 8): the tie-breaks of the sim that a transpose map must settle as mirror
## images, so that two seats on a transpose-symmetric map earn alike. Three rules were fixed in the
## world frame: the ore scan's cross side (Harvest._scan), the ring walk of a blocked dock or exit
## (ProductionSpawn.tile_from) and the split of two units on one point (Separation.run, C++ twin
## too). A half turn map keeps all three exactly (the golden hashes pin that elsewhere).

const GridWorld: GDScript = preload("res://tests/sim/support/grid_world.gd")
const Rig: GDScript = preload("res://tests/sim/support/separation_rig.gd")
const SimImpls: GDScript = preload("res://tests/sim/support/sim_impls.gd")
const Transpose: GDScript = preload("res://tests/sim/support/transpose_world.gd")

const SIDE: int = 64
## The refinery origins whose mirrored pair earns the same (P684 measured them; (15, 44) is the one
## that earned 6000 and 1500 before).
const ORIGINS: Array[Vector2i] = [
	Vector2i(15, 44), Vector2i(16, 44), Vector2i(20, 40), Vector2i(16, 46)
]


func _both() -> Array[Array]:
	return SimImpls.CASES.duplicate(true)


func _fixture() -> World:
	return World.from_scenario(Transpose.scenario(), DetRandom.create(1, DetRandom.STREAM_SIM))


## The tile of milli point (x, y) as a transposed tile index (row * 64 + column).
func _transposed_cell(cell: int) -> int:
	return (cell % SIDE) * SIDE + cell / SIDE


## Harvest._scan from every off-diagonal point of the fixture and from its transpose picks cells
## that are each other's transposes. Before T108 the 22 points of the anti-diagonal (a tie on both
## the distance and the way to the centre) picked the same cross side, which is the other cell.
func test_the_ore_scan_picks_transposed_cells_from_transposed_points() -> void:
	var world: World = _fixture()
	var checked: int = 0
	for row: int in SIDE:
		for column: int in SIDE:
			if column == row:
				continue
			var here: int = Harvest._scan(world, column * 1000 + 500, row * 1000 + 500, -1, -1)
			var there: int = Harvest._scan(world, row * 1000 + 500, column * 1000 + 500, -1, -1)
			assert_int(here).is_greater_equal(0)
			(
				assert_int(_transposed_cell(world.ore_cell[here]))
				. override_failure_message("(%d, %d)" % [column, row])
				. is_equal(world.ore_cell[there])
			)
			checked += 1
	assert_int(checked).is_equal(SIDE * SIDE - SIDE)


## On a half turn map the rule is what it was: the anti-diagonal points that tie keep picking the
## same cross side for both seats (so the transposed pick differs there).
func test_a_half_turn_map_keeps_the_cross_side() -> void:
	var world: World = _fixture()
	world.map_symmetry = MapRelief.SYM_HALF_TURN
	var split: int = 0
	for row: int in SIDE:
		var column: int = SIDE - 1 - row
		var here: int = Harvest._scan(world, column * 1000 + 500, row * 1000 + 500, -1, -1)
		var there: int = Harvest._scan(world, row * 1000 + 500, column * 1000 + 500, -1, -1)
		if _transposed_cell(world.ore_cell[here]) != world.ore_cell[there]:
			split += 1
	assert_int(split).is_greater(0)


## A refinery whose dock tile is shut (a cliff in front of it) hands its tanker to the next ring
## tile; the walk turns the other way for a building facing EAST or NORTH on a transpose map, so
## the two seats' tankers appear on transposed tiles. Before T108 the sweep below had tiles where
## they did not, among them the origin (17, 46) with its dock on the plateau's cliff.
func test_a_blocked_dock_hands_the_tanker_a_transposed_tile() -> void:
	var checked: int = 0
	var shut: int = 0
	for line: int in range(36, 52):
		for column: int in range(12, 26):
			var world: World = _fixture()
			var type: int = PlayerView.of(world, 1).type_index_of(&"refinery")
			var a: int = world.add_building(1, type, column, line)
			var b: int = world.add_building(2, type, line, column)
			if a == 0 or b == 0:
				continue
			assert_bool(ProductionSpawn.spawn_free(world, world.index_of(a))).is_true()
			assert_bool(ProductionSpawn.spawn_free(world, world.index_of(b))).is_true()
			var last: int = world.unit_count() - 1
			var one: Vector2i = Vector2i(world.pos_x[last - 1], world.pos_y[last - 1]) / 1000
			var two: Vector2i = Vector2i(world.pos_x[last], world.pos_y[last]) / 1000
			(
				assert_object(two)
				. override_failure_message("origin (%d, %d)" % [column, line])
				. is_equal(Vector2i(one.y, one.x))
			)
			var dock: Vector2i = Harvest._dock_tile(world, world.index_of(a))
			shut += 1 if dock != one else 0
			checked += 1
	assert_int(checked).is_greater(100)
	assert_int(shut).is_greater(0)


## Two units on one point split along x on a half turn map. On a transpose map a point below the
## main diagonal splits along y, so a pair and its transpose part as mirror images, in both
## implementations. Three tiles in and six down is below the diagonal.
func test_a_stack_splits_as_mirror_images_on_a_transpose_map(
	impl: int, _test_parameters := _both()
) -> void:
	var world: World = GridWorld.from_rows(GridWorld.grass(20, 8))
	assert_array(SimImpls.attach(world, impl, SimProbe.Phase.SEPARATION)).is_empty()
	world.map_symmetry = MapRelief.SYM_TRANSPOSE
	for point: Vector2i in [Vector2i(3000, 6000), Vector2i(6000, 3000)]:
		world.add_unit(1, 0, point.x, point.y)
		world.add_unit(1, 0, point.x, point.y)
	Rig.separate(world)
	var push: int = absi(world.push_y[0])
	assert_int(push).is_greater(0)
	assert_array([world.push_x[0], world.push_y[0]]).is_equal([0, -push])
	assert_array([world.push_x[1], world.push_y[1]]).is_equal([0, push])
	assert_array([world.push_x[2], world.push_y[2]]).is_equal([-push, 0])
	assert_array([world.push_x[3], world.push_y[3]]).is_equal([push, 0])
	# The same units on a half turn map split along x, wherever they stand.
	world.map_symmetry = MapRelief.SYM_HALF_TURN
	Rig.separate(world)
	for row: int in 4:
		assert_int(world.push_y[row]).is_equal(0)
		assert_int(absi(world.push_x[row])).is_equal(push)


## Mirrored refineries with a free tanker twice each earn exactly the same in 3000 ticks on the
## transpose fixture, at every sample of 150 ticks and at the end. The cadences that hang on a
## row's id ((tick + id) % period: the retry, the ore and unload ticks and the line check) would
## shift one seat against the other by the gap of their ids, so the test sets them to 1; the rest
## is geometry, the ties above. Before row 99 FlowCache integrated fields in request order, so
## the second seat's first field completed a field's integration time (9 ticks here) after the
## first seat's and one load could land a sample apart ("within one load"). FlowCache now serves
## every working field an equal share at once, so both seats' fields complete in the same tick.
func test_mirrored_refineries_earn_the_same_on_a_transpose_map() -> void:
	for origin: Vector2i in ORIGINS:
		var run: Dictionary = _harvest(origin)
		var earned: Vector2i = run["earned"]
		assert_int(earned.x).is_greater(3000)
		(
			assert_int(earned.x - earned.y)
			. override_failure_message("%s: %s" % [origin, earned])
			. is_equal(0)
		)
		(
			assert_int(run["worst"])
			. override_failure_message("%s: worst gap at a sample" % origin)
			. is_equal(0)
		)


## After 3000 ticks with the refinery of player 1 at `origin` and player 2's on the transpose, the
## cadences of the id switched off: "earned", the credits harvested by (player 1, player 2);
## "worst", the largest gap between the two at a sample every 150 ticks; "load", a tanker's
## capacity (no longer a tolerance).
func _harvest(origin: Vector2i) -> Dictionary:
	var world: World = _fixture()
	world.harvest_retry_ticks = 1
	world.harvest_resume_ticks = 0
	world.harvest_ticks_per_ore = 1
	world.unload_ticks_per_ore = 1
	world.line_check_period_ticks = 1
	var type: int = PlayerView.of(world, 1).type_index_of(&"refinery")
	var first: int = world.index_of(world.add_building(1, type, origin.x, origin.y))
	var second: int = world.index_of(world.add_building(2, type, origin.y, origin.x))
	for row: int in [first, first, second, second]:
		assert_bool(ProductionSpawn.spawn_free(world, row)).is_true()
	var load: int = 0
	for row: int in world.unit_count():
		load = maxi(load, world.type_harvest[world.type_index[row]])
	var none: Array[Command] = []
	var worst: int = 0
	for tick: int in range(1, 3001):
		Sim.step(world, none)
		if tick % 150 == 0:
			worst = maxi(worst, absi(world.stat_harvested[1] - world.stat_harvested[2]))
	return {
		"earned": Vector2i(world.stat_harvested[1], world.stat_harvested[2]),
		"worst": worst,
		"load": load,
	}
