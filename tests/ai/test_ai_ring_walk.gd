extends GdUnitTestSuite
## The walk round a footprint to its dock point (plan row P697b, `AiSiteMath.ring_walk_to`) on small
## hand-made grids: an open ring keeps the old number (the shorter way round), a dock in a one-tile
## pocket that only the footprint opened reads -1 (kestrel_flats 48 seed 3), a dock whose ring is
## blocked on both sides reads -1 though the far side of the ring is reached (the sealed corridor of
## kestrel_flats 48 seed 22, which the lane check must see cut), and one blocked side leaves the
## longer way round. `walk` is the ground from the ore as P697i and row 134 make it: -1 where none
## reaches.

const COLS: int = 12
const LINES: int = 12
const ORIGIN: Vector2i = Vector2i(4, 4)
const SIZE: Vector2i = Vector2i(3, 3)
## The dock point: the ring tile east of the footprint's top row.
const DOCK: Vector2i = Vector2i(7, 4)


func test_an_open_ring_keeps_the_shorter_way_round() -> void:
	var walk: PackedInt32Array = _grid(func(at: Vector2i) -> int: return 10 * (at.x + at.y))
	var got: int = AiSiteMath.ring_walk_to(walk, ORIGIN, SIZE, DOCK, COLS, LINES)
	assert_int(got).is_equal(_old(walk, DOCK))
	assert_int(got).is_equal(110)  # The dock's own walk, 10 * (7 + 4): nothing round is shorter.


func test_a_dock_in_a_pocket_only_the_footprint_opened_reads_minus_one() -> void:
	# Relief round the dock on the ring and outside it; the footprint is open in `walk` (made
	# without it), so the dock and its pocket read reached through it.
	var blocked: Array[Vector2i] = [
		Vector2i(7, 3), Vector2i(8, 3), Vector2i(8, 4), Vector2i(8, 5), Vector2i(7, 5)
	]
	var walk: PackedInt32Array = _grid(
		func(at: Vector2i) -> int: return -1 if blocked.has(at) else 10 * at.y
	)
	assert_int(walk[DOCK.y * COLS + DOCK.x]).is_greater_equal(0)  # Reached through the footprint.
	assert_int(_old(walk, DOCK)).is_greater_equal(0)  # The old rule took it.
	assert_int(AiSiteMath.ring_walk_to(walk, ORIGIN, SIZE, DOCK, COLS, LINES)).is_equal(-1)


func test_a_ring_blocked_on_both_sides_of_the_dock_reads_minus_one() -> void:
	# A building on the ring each side of the dock (the plant that seals the corridor); the rest of
	# the ring and the land round it are reached, the dock only through the footprint.
	var blocked: Array[Vector2i] = [Vector2i(7, 3), Vector2i(7, 5), Vector2i(8, 4)]
	var walk: PackedInt32Array = _grid(
		func(at: Vector2i) -> int: return -1 if blocked.has(at) else 10 * at.x
	)
	assert_int(_old(walk, DOCK)).is_greater_equal(0)
	assert_int(AiSiteMath.ring_walk_to(walk, ORIGIN, SIZE, DOCK, COLS, LINES)).is_equal(-1)


func test_one_blocked_side_leaves_the_longer_way_round() -> void:
	# Blocked just north of the dock on the ring and beyond it: the walk comes round the south.
	var blocked: Array[Vector2i] = [Vector2i(7, 3), Vector2i(8, 3), Vector2i(8, 4)]
	var walk: PackedInt32Array = _grid(
		func(at: Vector2i) -> int: return -1 if blocked.has(at) else 10 * (LINES - at.y)
	)
	var got: int = AiSiteMath.ring_walk_to(walk, ORIGIN, SIZE, DOCK, COLS, LINES)
	# The nearest entry going south: (7, 5) has the reached neighbour (8, 6); walk 70, 1 step.
	assert_int(got).is_equal(70 + 10)


func test_the_other_blocked_side_leaves_the_way_round_the_north() -> void:
	# The mirror: blocked just south of the dock; the walk comes round the north.
	var blocked: Array[Vector2i] = [Vector2i(7, 5), Vector2i(8, 5), Vector2i(8, 4)]
	var walk: PackedInt32Array = _grid(
		func(at: Vector2i) -> int: return -1 if blocked.has(at) else 10 * at.y
	)
	var got: int = AiSiteMath.ring_walk_to(walk, ORIGIN, SIZE, DOCK, COLS, LINES)
	# The nearest entry going north: (7, 3) has the reached neighbour (8, 2); walk 30, 1 step.
	assert_int(got).is_equal(30 + 10)


func test_a_point_off_the_ring_reads_its_own_walk() -> void:
	var walk: PackedInt32Array = _grid(func(at: Vector2i) -> int: return at.x)
	assert_int(AiSiteMath.ring_walk_to(walk, ORIGIN, SIZE, Vector2i(10, 10), COLS, LINES)).is_equal(
		10
	)
	assert_int(AiSiteMath.ring_walk_to(walk, ORIGIN, SIZE, Vector2i(-1, 2), COLS, LINES)).is_equal(
		-1
	)


## The grid of `value(tile)` for every tile.
func _grid(value: Callable) -> PackedInt32Array:
	var walk: PackedInt32Array = PackedInt32Array()
	walk.resize(COLS * LINES)
	for y: int in LINES:
		for x: int in COLS:
			walk[y * COLS + x] = value.call(Vector2i(x, y))
	return walk


## The rule before P697b: every reached ring tile, the shorter way round, no check of the ring.
func _old(walk: PackedInt32Array, point: Vector2i) -> int:
	var length: int = ProductionSpawn.ring_length(SIZE)
	var at_point: int = -1
	for at: int in length:
		if ProductionSpawn.ring_tile(ORIGIN, SIZE, at) == point:
			at_point = at
	var best: int = -1
	for at: int in length:
		var tile: Vector2i = ProductionSpawn.ring_tile(ORIGIN, SIZE, at)
		if tile.x < 0 or tile.y < 0 or tile.x >= COLS or tile.y >= LINES:
			continue
		var there: int = walk[tile.y * COLS + tile.x]
		if there < 0:
			continue
		var round: int = absi(at - at_point)
		var steps: int = there + 10 * mini(round, length - round)
		best = steps if best < 0 else mini(best, steps)
	return best
