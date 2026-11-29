extends GdUnitTestSuite
## `Relief` and the relief half of `WallCover` (ADR 0055 section 9, plan P685): the lift of a point
## on low, high and cliff cells and along a ramp in all four directions, the sort pad, the exact
## ground point under a finger on a top or a ramp, the raised mask.

const COLS: int = 10
const ROWS: int = 10
const MILLI: int = 1000
## A 2 x 2 ramp at columns 4-5, rows 4-5, with the plateau beyond its high side.
const N: int = MapRelief.DIR_N
const E: int = MapRelief.DIR_E
const S: int = MapRelief.DIR_S
const W: int = MapRelief.DIR_W


## The height layer for a ramp that climbs `dir`: high ground on its high side, low on the other.
func _height(dir: int) -> PackedByteArray:
	var levels: PackedByteArray = PackedByteArray()
	levels.resize(COLS * ROWS)
	for row: int in ROWS:
		for col: int in COLS:
			var level: int = MapRelief.LOW
			if col in [4, 5] and row in [4, 5]:
				level = MapRelief.RAMP
			elif (
				(dir == N and row < 4)
				or (dir == S and row > 5)
				or (dir == E and col > 5)
				or (dir == W and col < 4)
			):
				level = MapRelief.HIGH
			levels[row * COLS + col] = level
	return MapRelief.derive(levels, COLS, ROWS)


## The ground point `t` milli-tiles up the ramp from its low edge, `across` milli-tiles along it.
func _on_ramp(dir: int, t: int, across: int) -> Vector2i:
	match dir:
		N:
			return Vector2i(across, 6 * MILLI - t)
		S:
			return Vector2i(across, 4 * MILLI + t)
		E:
			return Vector2i(4 * MILLI + t, across)
	return Vector2i(6 * MILLI - t, across)


func test_lift_is_0_on_low_and_32_on_high_and_cliff_and_0_off_the_map() -> void:
	var height: PackedByteArray = _height(N)
	var ramps: PackedInt32Array = Relief.ramp_list(height, COLS, ROWS)
	assert_int(Relief.lift_px(height, COLS, ramps, 5000, 8500)).is_equal(0)
	assert_int(height[0 * COLS + 5]).is_equal(MapRelief.HIGH)
	assert_int(Relief.lift_px(height, COLS, ramps, 5500, 500)).is_equal(32)
	assert_int(height[3 * COLS + 5]).is_equal(MapRelief.CLIFF)
	assert_int(Relief.lift_px(height, COLS, ramps, 5500, 3500)).is_equal(32)
	assert_int(Relief.lift_px(height, COLS, ramps, -1, 500)).is_equal(0)
	assert_int(Relief.lift_px(height, COLS, ramps, 5500, 10000)).is_equal(0)
	assert_int(Relief.lift_px(PackedByteArray(), 0, PackedInt32Array(), 500, 500)).is_equal(0)


func test_a_ramp_rises_0_16_32_along_its_axis_in_all_four_directions() -> void:
	for dir: int in [N, E, S, W]:
		var height: PackedByteArray = _height(dir)
		var ramps: PackedInt32Array = Relief.ramp_list(height, COLS, ROWS)
		assert_int(ramps[4]).is_equal(dir)
		var lifts: Array[int] = []
		for t: int in [0, 500, 1000, 1999, 2000]:
			var at: Vector2i = _on_ramp(dir, t, 4500)
			lifts.append(Relief.lift_px(height, COLS, ramps, at.x, at.y))
		assert_array(lifts).override_failure_message("dir %d" % dir).is_equal([0, 8, 16, 31, 32])
		# Beside the ramp, across its width, the lift is the same.
		var beside: Vector2i = _on_ramp(dir, 1000, 5900)
		assert_int(Relief.lift_px(height, COLS, ramps, beside.x, beside.y)).is_equal(16)


func test_the_axis_is_the_step_up_the_ramp() -> void:
	var steps: Array[Vector2i] = []
	for dir: int in [N, E, S, W]:
		steps.append(Relief.axis(Relief.ramp_list(_height(dir), COLS, ROWS), 0))
	assert_array(steps).is_equal([Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)])
	assert_that(Relief.axis(PackedInt32Array(), 0)).is_equal(Vector2i.ZERO)


func test_the_sort_pad_is_16_on_a_plateau_scales_on_a_ramp_and_is_48_in_all() -> void:
	assert_int(Relief.SORT_PAD_PX).is_equal(16)  # P687c: half a cell of key, ADR 0055 notes.
	assert_int(Relief.pad_px(0)).is_equal(0)
	assert_int(Relief.pad_px(16)).is_equal(8)
	assert_int(Relief.pad_px(32)).is_equal(Relief.SORT_PAD_PX)
	assert_int(Relief.sort_px(32)).is_equal(48)
	assert_int(Relief.sort_px(0)).is_equal(0)


func test_a_tap_on_a_ramp_lands_under_the_finger_in_all_four_directions() -> void:
	for dir: int in [N, E, S, W]:
		var height: PackedByteArray = _height(dir)
		var ramps: PackedInt32Array = Relief.ramp_list(height, COLS, ROWS)
		for t: int in [50, 500, 1000, 1500, 1950]:
			for across: int in [4100, 5000, 5900]:
				var g: Vector2i = _on_ramp(dir, t, across)
				var lift: float = 32.0 * t / 2000.0
				var p: Vector2 = IsoProjection.ground_to_px(g.x, g.y) - Vector2(0.0, lift)
				var got: Vector2i = WallCover.ground_at(PackedByteArray(), COLS, p, height, ramps)
				var label: String = (
					"dir %d t %d across %d got %s want %s" % [dir, t, across, got, g]
				)
				(
					assert_bool(absi(got.x - g.x) <= 2 and absi(got.y - g.y) <= 2)
					. override_failure_message(label)
					. is_true()
				)


func test_a_tap_on_a_plateau_top_lands_under_the_finger_and_a_cliff_gives_its_cell_centre() -> void:
	var height: PackedByteArray = _height(N)
	var ramps: PackedInt32Array = Relief.ramp_list(height, COLS, ROWS)
	var terrain: PackedByteArray = PackedByteArray()
	terrain.resize(COLS * ROWS)
	var covers: PackedByteArray = WallCover.cover_bytes(terrain, -1, height)
	# HIGH cell (5, 1): the point 1200, 1700 of it, lifted 32 px.
	var top: Vector2i = Vector2i(5200, 1700)
	assert_int(height[1 * COLS + 5]).is_equal(MapRelief.HIGH)
	var p: Vector2 = IsoProjection.ground_to_px(top.x, top.y) - Vector2(0.0, 32.0)
	var got: Vector2i = WallCover.ground_at(covers, COLS, p, height, ramps)
	(
		assert_bool(absi(got.x - top.x) <= 2 and absi(got.y - top.y) <= 2)
		. override_failure_message(str(got))
		. is_true()
	)
	# A cliff cell (5, 3): its centre, as a rock cell gives it.
	assert_int(height[3 * COLS + 5]).is_equal(MapRelief.CLIFF)
	var rim: Vector2 = IsoProjection.ground_to_px(5400, 3300) - Vector2(0.0, 32.0)
	assert_that(WallCover.ground_at(covers, COLS, rim, height, ramps)).is_equal(
		Vector2i(5500, 3500)
	)


func test_a_flat_map_taps_as_before() -> void:
	var height: PackedByteArray = PackedByteArray()
	height.resize(COLS * ROWS)
	var covers: PackedByteArray = WallCover.cover_bytes(height, -1, height)
	assert_bool(covers.is_empty()).is_true()
	var ramps: PackedInt32Array = Relief.ramp_list(height, COLS, ROWS)
	assert_bool(ramps.is_empty()).is_true()
	for p: Vector2 in [Vector2(10.0, 90.0), Vector2(-120.0, 200.0), Vector2(0.0, 5.0)]:
		assert_that(WallCover.ground_at(covers, COLS, p, height, ramps)).is_equal(
			IsoProjection.px_to_ground(p)
		)


func test_the_raised_mask_is_rock_high_and_cliff_and_not_the_ramp() -> void:
	var height: PackedByteArray = _height(N)
	var terrain: PackedByteArray = PackedByteArray()
	terrain.resize(COLS * ROWS)
	terrain[8 * COLS + 8] = 3  # Rock.
	var mask: PackedByteArray = WallCover.cover_bytes(terrain, 3, height)
	assert_int(mask.size()).is_equal(COLS * ROWS)
	assert_int(mask[8 * COLS + 8]).is_equal(1)  # Rock.
	assert_int(mask[1 * COLS + 5]).is_equal(1)  # High.
	assert_int(mask[3 * COLS + 5]).is_equal(1)  # Cliff.
	assert_int(mask[4 * COLS + 4]).is_equal(0)  # Ramp.
	assert_int(mask[8 * COLS + 1]).is_equal(0)  # Low.
	# A look with no wall pieces keeps the plateaus but not the rock.
	assert_int(WallCover.cover_bytes(terrain, -1, height)[8 * COLS + 8]).is_equal(0)
	assert_int(WallCover.cover_bytes(terrain, -1, height)[1 * COLS + 5]).is_equal(1)


func test_a_plateau_hides_a_low_unit_behind_it_and_a_ramp_hides_nothing() -> void:
	var height: PackedByteArray = _height(S)
	var terrain: PackedByteArray = PackedByteArray()
	terrain.resize(COLS * ROWS)
	var mask: PackedByteArray = WallCover.cover_bytes(terrain, -1, height)
	# The unit stands in the low cell (2, 5); the plateau's top row begins at row 6, whose cell
	# (3, 6) is drawn 32 px up over exactly that spot and sorts after the unit.
	var feet: Vector2 = IsoProjection.cell_centre_px(2, 5)
	assert_int(height[5 * COLS + 2]).is_equal(MapRelief.LOW)
	assert_bool(WallCover.covered(mask, COLS, feet, feet.y)).is_true()
	# Nothing in front of the unit: the same point for a unit at the plateau's front row is clear.
	var front: Vector2 = IsoProjection.cell_centre_px(2, 9)
	assert_bool(WallCover.covered(mask, COLS, front, front.y)).is_false()
	# A ramp is not in the mask, so a unit beside the ramp is hidden by nothing of it.
	assert_int(mask[5 * COLS + 4]).is_equal(0)
