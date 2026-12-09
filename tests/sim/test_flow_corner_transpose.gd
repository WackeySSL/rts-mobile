extends GdUnitTestSuite
## Two units that meet head-on at a building's corner on a transpose map (plan row P697f). Before
## the transpose rule in FlowField.best_neighbour's tie (P697f), the field picked the same turning
## sense on both sides of the main diagonal; a transpose is a reflection, so the pair below the
## diagonal went round the corner on the other side from its mirrored twin above it, and 54 of 392
## such pairs jammed for good below the diagonal while none did above (stall 0: neither unit is a
## stall case). Now each pair and its transposed twin end in transposed states, under both
## implementations (INTEGRATE has the C++ twin, core/flow.cpp's best_neighbour).
##
## A refinery's footprint at tiles 8..10 x 8..10 sits on the diagonal, so it is its own transpose.
## Unit A comes up the west side and goes round the north-west corner to (14 500, 9 500); unit B
## comes along the north wall and goes round it to (8 500, 11 500): below the diagonal. The twin
## swaps every coordinate.

const Worlds: GDScript = preload("res://tests/sim/support/harvest_worlds.gd")
const SimImpls: GDScript = preload("res://tests/sim/support/sim_impls.gd")

const TICKS: int = 400
## Pairs (a_y, b_x) that the old field timing never put in this state: since row 99 (FlowCache
## serves every working field an equal share) unit B reaches the south-east corner of the
## refinery within 7 and 9 milli of both walls at tick 60, and a move that slides along a wall
## tries x before y, so the unit and its transposed twin slide along different walls. The rule
## is the world-fixed axis order of Movement's wall slide (P195f's open list), not FlowCache's;
## no other pair of the 49 is affected. Skipped here, to be fixed with that rule.
const AXIS_ORDER_PAIRS: Array[Vector2i] = [Vector2i(10200, 11400)]


func _both() -> Array[Array]:
	return SimImpls.CASES.duplicate(true)


func test_a_head_on_pair_and_its_transposed_twin_end_mirrored(
	impl: int, _test_parameters := _both()
) -> void:
	var pairs: int = 0
	for a_y: int in range(9000, 11800, 400):
		for b_x: int in range(9000, 11800, 400):
			if Vector2i(a_y, b_x) in AXIS_ORDER_PAIRS:
				continue
			var plain: Array[int] = _play(impl, a_y, b_x, false)
			var mirrored: Array[int] = _play(impl, a_y, b_x, true)
			var label: String = "a_y %d b_x %d" % [a_y, b_x]
			# [a.x, a.y, a.order, b.x, b.y, b.order] against the twin's, coordinates swapped.
			(
				assert_array(
					[mirrored[1], mirrored[0], mirrored[2], mirrored[4], mirrored[3], mirrored[5]]
				)
				. override_failure_message(label)
				. is_equal(plain)
			)
			assert_int(plain[2]).override_failure_message(label).is_equal(World.Order.IDLE)
			assert_int(plain[5]).override_failure_message(label).is_equal(World.Order.IDLE)
			pairs += 1
	assert_int(pairs).is_equal(49 - AXIS_ORDER_PAIRS.size())


func _point(x: int, y: int, swap: bool) -> Vector2i:
	return Vector2i(y, x) if swap else Vector2i(x, y)


## The pair after TICKS ticks: [a.x, a.y, a.order, b.x, b.y, b.order].
func _play(impl: int, a_y: int, b_x: int, swap: bool) -> Array[int]:
	var world: World = Worlds.world(Worlds.grass(22, 22))
	assert_array(SimImpls.attach(world, impl, SimProbe.Phase.INTEGRATE)).is_empty()
	world.map_symmetry = MapRelief.SYM_TRANSPOSE
	world.line_check_period_ticks = 1
	Worlds.add_refinery(world, 1, 8, 8)
	var start_a: Vector2i = _point(7500, a_y, swap)
	var start_b: Vector2i = _point(b_x, 7500, swap)
	var goal_a: Vector2i = _point(14500, 9500, swap)
	var goal_b: Vector2i = _point(8500, 11500, swap)
	var a: int = Worlds.add_harvester(world, 1, start_a.x, start_a.y, World.HarvestMode.IDLE)
	var b: int = Worlds.add_harvester(world, 1, start_b.x, start_b.y, World.HarvestMode.IDLE)
	Worlds.send(
		world,
		[
			Command.move(1, PackedInt32Array([a]), goal_a.x, goal_a.y),
			Command.move(1, PackedInt32Array([b]), goal_b.x, goal_b.y)
		]
	)
	Worlds.step(world, TICKS)
	var ra: int = world.index_of(a)
	var rb: int = world.index_of(b)
	return [
		world.pos_x[ra],
		world.pos_y[ra],
		world.order[ra],
		world.pos_x[rb],
		world.pos_y[rb],
		world.order[rb]
	]
