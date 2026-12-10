extends GdUnitTestSuite
## Separation.run, the tie of two units on exactly the same point (row 145, ADR 0008 note
## 2026-12-09): the "lower" one goes to -x (or -y on a transpose map below the diagonal). Which one
## is lower is the per-owner `stagger`, not the row, turned over in the far half of a half-turn map
## so that the two seats' stacks split as half turns of each other; equal staggers fall to the lower
## owner (no flip) and then to the lower row. Each case runs under the GDScript twin and the C++
## kernel. The map is COLS x ROWS tiles (20 x 8: centre (10000, 4000)); tanks have radius 400 and
## the pair push of two on one point is 60, 30 each.

const GridWorld: GDScript = preload("res://tests/sim/support/grid_world.gd")
const Rig: GDScript = preload("res://tests/sim/support/separation_rig.gd")
const SimImpls: GDScript = preload("res://tests/sim/support/sim_impls.gd")
const COLS: int = 20
const ROWS: int = 8
const W: int = COLS * 1000
const H: int = ROWS * 1000
const LEFT: Vector2i = Vector2i(-30, 0)
const RIGHT: Vector2i = Vector2i(30, 0)


## Units of `owners` (one owner per entry) on the point of the same index in `points`, in row order.
func _stack(owners: Array[int], points: Array[Vector2i], impl: int, symmetry: int = 0) -> World:
	var world: World = GridWorld.from_rows(GridWorld.grass(COLS, ROWS))
	world.player_count = 2
	world.map_symmetry = symmetry
	for at: int in owners.size():
		world.add_unit(owners[at], 0, points[at].x, points[at].y)
	assert_array(SimImpls.attach(world, impl, SimProbe.Phase.SEPARATION)).is_empty()
	Rig.separate(world)
	return world


func _pushes(world: World) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for row: int in world.unit_count():
		found.append(Vector2i(world.push_x[row], world.push_y[row]))
	return found


func _both() -> Array[Array]:
	return SimImpls.CASES.duplicate(true)


func _twice(point: Vector2i) -> Array[Vector2i]:
	return [point, point]


## In the near half the lower stagger goes to -x, in the far half to +x.
func test_the_far_half_of_a_half_turn_map_turns_the_split_over(
	impl: int, _test_parameters := _both()
) -> void:
	var near: World = _stack([1, 1], _twice(Vector2i(3000, 2000)), impl)
	assert_array(_pushes(near)).is_equal([LEFT, RIGHT])
	var far: World = _stack([1, 1], _twice(Vector2i(15000, 2000)), impl)
	assert_array(_pushes(far)).is_equal([RIGHT, LEFT])


## The stacks of two seats on half-turn points, the owners' staggers equal row for row, are pushed
## as half turns of each other: what one unit gets, its partner gets negated.
func test_a_stack_and_its_half_turn_are_pushed_as_half_turns_of_each_other(
	impl: int, _test_parameters := _both()
) -> void:
	for point: Vector2i in [
		Vector2i(3000, 2000), Vector2i(3000, 6500), Vector2i(9999, 4000), Vector2i(10000, 3999)
	]:
		var turned: Vector2i = Vector2i(W - point.x, H - point.y)
		var world: World = _stack([1, 1, 2, 2], [point, point, turned, turned], impl)
		var found: Array[Vector2i] = _pushes(world)
		assert_array(found).override_failure_message(str(point)).is_equal(
			[found[0], found[1], -found[0], -found[1]]
		)
		assert_int(found[0].x).override_failure_message(str(point)).is_not_equal(found[1].x)


## The half turn of the row order is the other seat's: the same stacks with the owners' rows
## interleaved (2, 1, 2, 1) still split by stagger, not by row.
func test_the_split_follows_the_stagger_whatever_the_row_order(
	impl: int, _test_parameters := _both()
) -> void:
	var point: Vector2i = Vector2i(3000, 2000)
	var turned: Vector2i = Vector2i(W - point.x, H - point.y)
	var world: World = _stack([1, 2, 2, 1], [point, turned, turned, point], impl)
	var found: Array[Vector2i] = _pushes(world)
	# Rows: 0 is owner 1's first (stagger 0), 3 its second; 1 is owner 2's first, 2 its second.
	assert_array(found).is_equal([LEFT, RIGHT, LEFT, RIGHT])


## Equal staggers (two owners) fall to the lower owner, with no flip: owner 1 goes to -x at a point
## and at its half turn alike, whichever row it has.
func test_equal_staggers_go_to_the_lower_owner_with_no_flip(
	impl: int, _test_parameters := _both()
) -> void:
	for point: Vector2i in [Vector2i(3000, 2000), Vector2i(15000, 2000), Vector2i(17000, 6000)]:
		var first: World = _stack([1, 2], _twice(point), impl)
		assert_array(_pushes(first)).override_failure_message(str(point)).is_equal([LEFT, RIGHT])
		var second: World = _stack([2, 1], _twice(point), impl)
		assert_array(_pushes(second)).override_failure_message(str(point)).is_equal([RIGHT, LEFT])


## The neutral owner 0 has a counter of its own: against owner 1 it ties on stagger and, being the
## lower owner, goes to -x.
func test_the_neutral_owner_is_the_lowest_owner(impl: int, _test_parameters := _both()) -> void:
	var world: World = _stack([1, 0], _twice(Vector2i(15000, 2000)), impl)
	assert_array(_pushes(world)).is_equal([RIGHT, LEFT])


## A point that is its own half turn (the centre) takes no flip: the lower stagger goes to -x. On
## the line x = W / 2 the y tie decides, so that (10000, 3999) and (10000, 4001) split as half
## turns.
func test_the_centre_and_the_line_through_it(impl: int, _test_parameters := _both()) -> void:
	var centre: World = _stack([1, 1], _twice(Vector2i(W / 2, H / 2)), impl)
	assert_array(_pushes(centre)).is_equal([LEFT, RIGHT])
	var above: World = _stack([1, 1], _twice(Vector2i(W / 2, H / 2 - 1)), impl)
	var below: World = _stack([1, 1], _twice(Vector2i(W / 2, H / 2 + 1)), impl)
	assert_array(_pushes(above)).is_equal([LEFT, RIGHT])
	assert_array(_pushes(below)).is_equal([RIGHT, LEFT])


## A transpose map takes the stagger and no flip: the far half splits as the near half, below the
## diagonal along y, and the transpose of a stack is pushed as the transpose of the pushes. The
## diagonal is its own transpose and splits along x.
func test_a_transpose_map_has_no_flip_and_keeps_the_axis_swap(
	impl: int, _test_parameters := _both()
) -> void:
	var far: World = _stack([1, 1], _twice(Vector2i(15000, 2000)), impl, MapRelief.SYM_TRANSPOSE)
	assert_array(_pushes(far)).is_equal([LEFT, RIGHT])
	var below: Vector2i = Vector2i(2000, 6000)
	var swapped: Vector2i = Vector2i(below.y, below.x)
	var world: World = _stack(
		[1, 1, 2, 2], [below, below, swapped, swapped], impl, MapRelief.SYM_TRANSPOSE
	)
	var found: Array[Vector2i] = _pushes(world)
	assert_array(found.slice(0, 2)).is_equal([Vector2i(0, -30), Vector2i(0, 30)])
	assert_array(found.slice(2)).is_equal([LEFT, RIGHT])
	var diagonal: World = _stack(
		[1, 1], _twice(Vector2i(4000, 4000)), impl, MapRelief.SYM_TRANSPOSE
	)
	assert_array(_pushes(diagonal)).is_equal([LEFT, RIGHT])


## Equal staggers across owners on a transpose map: the lower owner goes -x, and -y below the
## diagonal with the owner comparison turned over, so that the transpose of a unit's push is the
## push of its transposed partner (a P1 unit at p and the P1 unit at the transpose of p are the
## two owners' seats of the same stack). Row 0 is P1's at p, row 1 P2's; rows 2 and 3 are the
## transposed stack, P2's first, so the staggers tie (0 and 0, 1 and 1) and the owners decide.
func test_equal_staggers_on_a_transpose_map_turn_the_owner_over_below_the_diagonal(
	impl: int, _test_parameters := _both()
) -> void:
	var above: Vector2i = Vector2i(6000, 2000)
	var below: Vector2i = Vector2i(above.y, above.x)
	var world: World = _stack(
		[1, 2, 2, 1], [above, above, below, below], impl, MapRelief.SYM_TRANSPOSE
	)
	assert_array(_pushes(world)).is_equal([LEFT, RIGHT, Vector2i(0, -30), Vector2i(0, 30)])
	assert_int(world.stagger[0]).is_equal(world.stagger[1])
	assert_int(world.stagger[2]).is_equal(world.stagger[3])
	# On the diagonal (its own transpose) the stack splits along x with the owners as they are.
	var diagonal: Vector2i = Vector2i(4000, 4000)
	var on_it: World = _stack([1, 2], [diagonal, diagonal], impl, MapRelief.SYM_TRANSPOSE)
	assert_array(_pushes(on_it)).is_equal([LEFT, RIGHT])


## With no map extent (map_w 0) there is no centre: no flip, the lower stagger goes to -x
## wherever the pair stands.
func test_a_world_with_no_map_takes_no_flip(impl: int, _test_parameters := _both()) -> void:
	var world: World = GridWorld.from_rows(GridWorld.grass(COLS, ROWS))
	for _unit: int in 2:
		world.add_unit(1, 0, 15000, 2000)
	world.map_w = 0
	world.map_h = 0
	assert_array(SimImpls.attach(world, impl, SimProbe.Phase.SEPARATION)).is_empty()
	Rig.separate(world)
	assert_array(_pushes(world)).is_equal([LEFT, RIGHT])
