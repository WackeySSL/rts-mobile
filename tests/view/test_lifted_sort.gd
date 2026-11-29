extends GdUnitTestSuite
## The sort of lifted objects (ADR 0055 section 9, plan P687): a brute force on a crafted relief
## that holds a plateau with an 8-wide straight ramp and a plateau with a corner ramp. A rig is
## drawn at its ground point minus its lift and sorts at its ground y plus its pad
## (`Relief.pad_px`); a top piece of a high cell sorts at its row node, `(c + r + 1) * 16`.
## Pure arithmetic over `Relief`: the engine's sort is its y, which is all a test can see.

const COLS: int = 32
const ROWS: int = 12
const STEP: int = 750  ## Milli-tiles between two sample objects.
const HALF_W: float = 20.0  ## A sample's body box: half its width and its height, px.
const BODY_H: float = 40.0
const LOW: int = MapRelief.LOW
const HIGH: int = MapRelief.HIGH
const RAMP: int = MapRelief.RAMP
## The sort distance of one tile of depth in px, and the largest pad: pairs closer than the pad's
## reach (in milli-tiles of x + y) may swap, as the pad moves a key by up to this much.
const PAD_REACH: int = 500


## The crafted level layer: plateau A (cols 2-17, rows 1-6) with a straight ramp 8 wide and 2 long
## (cols 6-13, rows 7-8, climbing north), and the NW corner ramp of P685b's tests shifted 20 cols
## right (a 5 x 5 box, two deep).
func _levels() -> PackedByteArray:
	var levels: PackedByteArray = PackedByteArray()
	levels.resize(COLS * ROWS)
	for row: int in ROWS:
		for col: int in COLS:
			var level: int = LOW
			if col >= 2 and col <= 17 and row >= 1 and row <= 6:
				level = HIGH
			if col >= 6 and col <= 13 and row >= 7 and row <= 8:
				level = RAMP
			var c: int = col - 20
			if c >= 0 and c <= 5 and row <= 5:
				level = HIGH
			if c >= 3 and c <= 7 and row >= 3 and row <= 7 and (c >= 6 or row >= 6):
				level = RAMP
			levels[row * COLS + col] = level
	return MapRelief.derive(levels, COLS, ROWS)


func _field() -> ReliefField:
	return ReliefField.make(_levels(), COLS, ROWS)


## The sample objects: ground points on a grid of `STEP`, as [x, y, lift].
func _samples(field: ReliefField) -> Array[Vector3i]:
	var found: Array[Vector3i] = []
	for y: int in range(250, ROWS * 1000, STEP):
		for x: int in range(250, COLS * 1000, STEP):
			found.append(Vector3i(x, y, field.lift_at(x, y)))
	return found


## The screen y of the key of a rig at ground point (`x`, `y`) lifted by `lift`: its ground y
## plus its pad.
func _key(x: int, y: int, lift: int) -> float:
	return IsoProjection.ground_to_px(x, y).y + Relief.pad_px(lift)


## The feet of a rig as drawn: its ground point minus its lift.
func _feet(x: int, y: int, lift: int) -> Vector2:
	return IsoProjection.ground_to_px(x, y) - Vector2(0.0, lift)


func _box_of(feet: Vector2) -> Rect2:
	return Rect2(feet.x - HALF_W, feet.y - BODY_H, 2.0 * HALF_W, BODY_H)


func test_the_crafted_relief_holds_a_corner_ramp_and_an_8_wide_ramp() -> void:
	var ramps: PackedInt32Array = _field().ramps
	var stride: int = MapRelief.RAMP_STRIDE
	var corners: int = 0
	var wide: int = 0
	for index: int in ramps.size() / stride:
		if ramps[index * stride + 5] == MapRelief.SHAPE_CORNER:
			corners += 1
		if ramps[index * stride + 5] == MapRelief.SHAPE_STRAIGHT and ramps[index * stride + 2] == 8:
			wide += 1
	assert_int(corners).is_equal(1)
	assert_int(wide).is_equal(1)
	var lifts: Dictionary[int, int] = {}
	for sample: Vector3i in _samples(_field()):
		lifts[sample.z] = lifts.get(sample.z, 0) + 1
	assert_bool(lifts.has(0) and lifts.has(Relief.LIFT_PX)).is_true()
	assert_int(lifts.size()).is_greater(8)  # Both ramps give every step between.


## Every two rigs whose bodies overlap on the screen sort in the order of their depth (x + y),
## wherever either stands: on the low ground, on a ramp (either) or on a plateau.
func test_every_overlapping_pair_of_rigs_sorts_by_depth() -> void:
	var field: ReliefField = _field()
	var samples: Array[Vector3i] = _samples(field)
	var checked: int = 0
	for a: Vector3i in samples:
		var box: Rect2 = _box_of(_feet(a.x, a.y, a.z))
		for b: Vector3i in samples:
			var depth: int = (a.x + a.y) - (b.x + b.y)
			if depth < 2 * PAD_REACH or not box.intersects(_box_of(_feet(b.x, b.y, b.z))):
				continue
			checked += 1
			var after: bool = _key(a.x, a.y, a.z) > _key(b.x, b.y, b.z)
			assert_bool(after).override_failure_message("%s is nearer than %s" % [a, b]).is_true()
	assert_int(checked).is_greater(1000)


## A rig on a plateau is drawn after the top of every cell its body overlaps, except in the back
## corner of a cell: there the pad (8 px) is short of the half cell the key differs by, and the
## cell's own top covers the rig's lowest px, never more than the pad (a gap noted in ADR 0055).
## A rig in front of the cliff, two cells nearer, still sorts after the rig on top.
func test_a_rig_on_a_plateau_sorts_after_the_tops_it_overlaps() -> void:
	var field: ReliefField = _field()
	var checked: int = 0
	var covered: int = 0
	for a: Vector3i in _samples(field):
		if a.z != Relief.LIFT_PX:
			continue
		var cell: Vector2i = Vector2i(a.x / 1000, a.y / 1000)
		var feet: Vector2 = _feet(a.x, a.y, a.z)
		var box: Rect2 = _box_of(feet)
		for row: int in range(maxi(cell.y - 3, 0), cell.y + 1):
			for col: int in range(maxi(cell.x - 3, 0), cell.x + 1):
				if field.height[row * COLS + col] < MapRelief.HIGH:
					continue
				var top: Vector2 = IsoProjection.ground_to_px(col * 1000 + 500, row * 1000 + 500)
				top.y -= Relief.LIFT_PX
				if not _overlaps(box, top):
					continue
				checked += 1
				if _key(a.x, a.y, a.z) > float((col + row + 1) * 16):
					continue
				covered += 1
				var edge: float = (
					top.y
					- IsoProjection.HALF_H * (1.0 - absf(feet.x - top.x) / IsoProjection.HALF_W)
				)
				assert_float(feet.y - edge).is_less_equal(float(Relief.SORT_PAD_PX))
	assert_int(checked).is_greater(500)
	assert_int(covered).is_less(checked / 2)


## A rig on a plateau sorts before a rig on the low ground in front of the cliff, one cell or more
## nearer (the pad is under a cell), and after one behind it.
func test_a_rig_in_front_of_the_cliff_is_drawn_after_the_rig_on_top() -> void:
	var field: ReliefField = _field()
	var top: Vector3i = Vector3i(8250, 5250, field.lift_at(8250, 5250))
	assert_int(top.z).is_equal(Relief.LIFT_PX)
	for depth: int in range(1000, 4000, 250):
		var low: Vector3i = Vector3i(8250, 5250 + depth, field.lift_at(8250, 5250 + depth))
		assert_bool(_key(low.x, low.y, low.z) > _key(top.x, top.y, top.z)).is_true()
		var behind: Vector3i = Vector3i(8250, 5250 - depth, field.lift_at(8250, 5250 - depth))
		assert_bool(_key(behind.x, behind.y, behind.z) < _key(top.x, top.y, top.z)).is_true()


## Whether the box `box` and the diamond of a tile centred at `centre` share area.
func _overlaps(box: Rect2, centre: Vector2) -> bool:
	var near: Vector2 = Vector2(
		clampf(centre.x, box.position.x, box.end.x), clampf(centre.y, box.position.y, box.end.y)
	)
	var reach: Vector2 = (near - centre).abs()
	return reach.x / IsoProjection.HALF_W + reach.y / IsoProjection.HALF_H < 1.0
