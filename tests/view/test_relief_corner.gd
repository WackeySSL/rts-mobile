extends GdUnitTestSuite
## `Relief` on corner ramps and wide straight ramps (ADR 0055 amendment R4, plan P685b): the ramp
## index, the lift pins at depth 2000, continuity, no fold, and the tap round trip.

const COLS: int = 10
const ROWS: int = 10
const MILLI: int = 1000
const DEPTH: int = 2000
const NW: int = MapRelief.CORNER_NW
const CORNERS: Array[int] = [
	MapRelief.CORNER_NW, MapRelief.CORNER_NE, MapRelief.CORNER_SE, MapRelief.CORNER_SW
]


## Whether `corner` mirrors the canonical NW map in x and in y.
func _flip_x(corner: int) -> bool:
	return corner == MapRelief.CORNER_NE or corner == MapRelief.CORNER_SE


func _flip_y(corner: int) -> bool:
	return corner == MapRelief.CORNER_SE or corner == MapRelief.CORNER_SW


## The ground point of canonical (NW) point `g` in the map of `corner`, and back (a mirror is its
## own inverse).
func _pt(corner: int, g: Vector2i) -> Vector2i:
	return Vector2i(
		COLS * MILLI - g.x if _flip_x(corner) else g.x,
		ROWS * MILLI - g.y if _flip_y(corner) else g.y
	)


## The NW map: a 5 x 5 box at cols 3-7, rows 3-7, two cells deep, its notch (3 x 3) and the plateau
## beyond it high, everything else low. The other corners are its mirrors.
@warning_ignore("integer_division")
func _corner_height(corner: int) -> PackedByteArray:
	var levels: PackedByteArray = PackedByteArray()
	levels.resize(COLS * ROWS)
	for row: int in ROWS:
		for col: int in COLS:
			var at: Vector2i = _pt(corner, Vector2i(col * MILLI + 500, row * MILLI + 500))
			var c: int = at.x / MILLI
			var r: int = at.y / MILLI
			var level: int = MapRelief.LOW
			if c <= 5 and r <= 5:
				level = MapRelief.HIGH
			if c >= 3 and c <= 7 and r >= 3 and r <= 7 and (c >= 6 or r >= 6):
				level = MapRelief.RAMP
			levels[row * COLS + col] = level
	return MapRelief.derive(levels, COLS, ROWS)


func _list(corner: int) -> PackedInt32Array:
	return Relief.ramp_list(_corner_height(corner), COLS, ROWS)


func _lift(corner: int, g: Vector2i, indexed: bool = false) -> int:
	var height: PackedByteArray = _corner_height(corner)
	var ramps: PackedInt32Array = Relief.ramp_list(height, COLS, ROWS)
	var by_cell: PackedInt32Array = (
		Relief.ramp_index(ramps, COLS, ROWS) if indexed else PackedInt32Array()
	)
	return Relief.lift_px(height, COLS, ramps, g.x, g.y, by_cell)


## The exact (real) lift of the NW corner at canonical `g`, the surface a tap must invert.
func _exact(g: Vector2i) -> float:
	var a: float = DEPTH - clampf(8000.0 - g.y, 0.0, DEPTH)
	var b: float = DEPTH - clampf(8000.0 - g.x, 0.0, DEPTH)
	return 32.0 * (DEPTH - minf(sqrt(a * a + b * b), DEPTH)) / DEPTH


func _screen(corner: int, canon: Vector2i) -> Vector2:
	var g: Vector2i = _pt(corner, canon)
	return IsoProjection.ground_to_px(g.x, g.y) - Vector2(0.0, _exact(canon))


func _member(canon: Vector2i) -> bool:
	if canon.x < 3000 or canon.x >= 8000 or canon.y < 3000 or canon.y >= 8000:
		return false
	return canon.x >= 6000 or canon.y >= 6000


func test_the_list_reads_a_corner_with_its_depth_in_every_orientation() -> void:
	for corner: int in CORNERS:
		var ramps: PackedInt32Array = _list(corner)
		assert_int(ramps.size()).is_equal(MapRelief.RAMP_STRIDE)
		assert_int(ramps[4]).is_equal(corner)
		assert_int(ramps[5]).is_equal(MapRelief.SHAPE_CORNER)
		assert_int(ramps[6]).is_equal(2)


func test_the_corner_lift_pins_0_6_20_32_in_all_four_orientations() -> void:
	for corner: int in CORNERS:
		for indexed: bool in [false, true]:
			var got: Array[int] = []
			for g: Vector2i in [
				Vector2i(7500, 7500),  # O, the outer cell.
				Vector2i(6500, 7500),  # A.
				Vector2i(7500, 6500),  # B.
				Vector2i(6500, 6500),  # I, the inner cell.
				Vector2i(6000, 6000),  # The inner corner point (the notch's rim for a mirror).
			]:
				got.append(_lift(corner, _pt(corner, g), indexed))
			assert_array(got).override_failure_message("corner %d" % corner).is_equal(
				[0, 6, 6, 20, 32]
			)


func test_the_arms_rise_linearly_and_the_notch_is_a_plain_plateau() -> void:
	for corner: int in CORNERS:
		# The south arm (rows 6-7 of the NW map) at cols 3-5, and the east arm at rows 3-5.
		var rises: Array[int] = []
		for t: int in [1, 500, 1000, 1999]:
			rises.append(_lift(corner, _pt(corner, Vector2i(4500, 8000 - t))))
			rises.append(_lift(corner, _pt(corner, Vector2i(8000 - t, 4500))))
		assert_array(rises).is_equal([0, 0, 8, 8, 16, 16, 31, 31])
		assert_int(_lift(corner, _pt(corner, Vector2i(4500, 4500)))).is_equal(32)


func test_the_index_marks_the_arms_and_square_but_not_the_notch() -> void:
	for corner: int in CORNERS:
		var ramps: PackedInt32Array = _list(corner)
		var by_cell: PackedInt32Array = Relief.ramp_index(ramps, COLS, ROWS)
		assert_int(by_cell.size()).is_equal(COLS * ROWS)
		var marked: int = 0
		for row: int in ROWS:
			for col: int in COLS:
				var canon: Vector2i = _pt(corner, Vector2i(col * MILLI + 500, row * MILLI + 500))
				var want: int = 0 if _member(canon) else -1
				marked += 1 if want == 0 else 0
				assert_int(by_cell[row * COLS + col]).is_equal(want)
				assert_int(Relief.ramp_at(ramps, col, row)).is_equal(want)
				assert_int(Relief.ramp_at(ramps, col, row, by_cell, COLS)).is_equal(want)
		assert_int(marked).is_equal(16)
	assert_int(Relief.ramp_at(PackedInt32Array(), 5, 5, PackedInt32Array(), 0)).is_equal(-1)


func test_the_lift_matches_on_both_sides_of_every_shared_edge_at_nine_points() -> void:
	for corner: int in CORNERS:
		for edge: int in [6000, 7000]:
			for k: int in 9:
				var along: int = 6000 + k * 225
				# Across a vertical edge (x = edge) and a horizontal one (y = edge).
				var pairs: Array[Array] = [
					[Vector2i(edge - 1, along), Vector2i(edge, along)],
					[Vector2i(along, edge - 1), Vector2i(along, edge)],
				]
				for pair: Array in pairs:
					var low: int = _lift(corner, _pt(corner, pair[0]))
					var high: int = _lift(corner, _pt(corner, pair[1]))
					(
						assert_bool(absi(low - high) <= 1)
						. override_failure_message(
							"corner %d %s: %d %d" % [corner, pair, low, high]
						)
						. is_true()
					)


@warning_ignore("integer_division")
func test_screen_y_strictly_increases_on_lines_of_constant_screen_x() -> void:
	for corner: int in CORNERS:
		for diff: int in range(-6000, 6001, 250):
			var last: float = -INF
			for sum: int in range(0, 20000, 40):
				# The line is walked in the map's own x + y, so for a mirror it runs the other way.
				var canon: Vector2i = _pt(corner, Vector2i((sum + diff) / 2, (sum - diff) / 2))
				if not _member(canon):
					continue
				var y: float = _screen(corner, canon).y
				(
					assert_bool(y > last)
					. override_failure_message("corner %d diff %d sum %d" % [corner, diff, sum])
					. is_true()
				)
				last = y


func test_a_tap_on_a_corner_lands_within_one_milli_tile_on_every_cell() -> void:
	for corner: int in CORNERS:
		var ramps: PackedInt32Array = _list(corner)
		for row: int in range(3, 8):
			for col: int in range(3, 8):
				for dy: int in [125, 375, 625, 875]:
					for dx: int in [125, 375, 625, 875]:
						var canon: Vector2i = Vector2i(col * MILLI + dx, row * MILLI + dy)
						if not _member(canon):
							continue
						var want: Vector2i = _pt(corner, canon)
						var p: Vector2 = IsoProjection.ground_to_px(want.x, want.y)
						p -= Vector2(0.0, _exact(canon))
						var got: Vector2i = Relief.ramp_under(ramps, p)
						(
							assert_bool(absi(got.x - want.x) <= 1 and absi(got.y - want.y) <= 1)
							. override_failure_message(
								"corner %d want %s got %s" % [corner, want, got]
							)
							. is_true()
						)


func test_a_tap_beside_a_corner_or_in_its_notch_finds_no_ramp() -> void:
	var ramps: PackedInt32Array = _list(NW)
	for g: Vector2i in [Vector2i(4500, 4500), Vector2i(1000, 9000), Vector2i(9500, 9500)]:
		var p: Vector2 = IsoProjection.ground_to_px(g.x, g.y)
		assert_that(Relief.ramp_under(ramps, p)).is_equal(Vector2i(-1, -1))


func test_a_corner_without_a_valid_depth_or_direction_is_flat() -> void:
	var height: PackedByteArray = _corner_height(NW)
	var ramps: PackedInt32Array = _list(NW)
	for slot: Array in [[6, 0], [4, MapRelief.DIR_NONE]]:
		var flat: PackedInt32Array = ramps.duplicate()
		flat[slot[0]] = slot[1]
		assert_int(Relief.ramp_at(flat, 7, 7)).is_equal(-1)
		assert_int(Relief.ramp_index(flat, COLS, ROWS)[7 * COLS + 7]).is_equal(-1)
		assert_int(Relief.lift_px(height, COLS, flat, 6500, 6500)).is_equal(0)
		var p: Vector2 = IsoProjection.ground_to_px(6500, 6500)
		assert_that(Relief.ramp_under(flat, p)).is_equal(Vector2i(-1, -1))


## An 8-wide straight ramp: 8 cells across and 2 along its axis, the plateau beyond its high side.
func _wide(dir: int) -> PackedByteArray:
	var levels: PackedByteArray = PackedByteArray()
	levels.resize(COLS * ROWS)
	for row: int in ROWS:
		for col: int in COLS:
			var along: int = col if dir % 2 == 1 else row
			var across: int = row if dir % 2 == 1 else col
			var level: int = MapRelief.LOW
			var beside: bool = across >= 1 and across <= 8
			if along in [4, 5] and beside:
				level = MapRelief.RAMP
			elif (
				beside
				and (
					(dir == MapRelief.DIR_N and row < 4)
					or (dir == MapRelief.DIR_S and row > 5)
					or (dir == MapRelief.DIR_E and col > 5)
					or (dir == MapRelief.DIR_W and col < 4)
				)
			):
				level = MapRelief.HIGH
			levels[row * COLS + col] = level
	return MapRelief.derive(levels, COLS, ROWS)


func _wide_point(dir: int, t: int, across: int) -> Vector2i:
	match dir:
		MapRelief.DIR_N:
			return Vector2i(across, 6 * MILLI - t)
		MapRelief.DIR_S:
			return Vector2i(across, 4 * MILLI + t)
		MapRelief.DIR_E:
			return Vector2i(4 * MILLI + t, across)
	return Vector2i(6 * MILLI - t, across)


func test_an_8_wide_ramp_has_the_same_lift_across_its_whole_width() -> void:
	for dir: int in 4:
		var height: PackedByteArray = _wide(dir)
		var ramps: PackedInt32Array = Relief.ramp_list(height, COLS, ROWS)
		assert_int(ramps[2 if dir % 2 == 0 else 3]).is_equal(8)
		assert_int(ramps[4]).is_equal(dir)
		var by_cell: PackedInt32Array = Relief.ramp_index(ramps, COLS, ROWS)
		for across: int in [1050, 3000, 4500, 7000, 8950]:
			var lifts: Array[int] = []
			for t: int in [0, 500, 1000, 1999]:
				var g: Vector2i = _wide_point(dir, t, across)
				lifts.append(Relief.lift_px(height, COLS, ramps, g.x, g.y, by_cell))
			(
				assert_array(lifts)
				. override_failure_message("dir %d across %d" % [dir, across])
				. is_equal([0, 8, 16, 31])
			)


func test_a_tap_on_an_8_wide_ramp_lands_under_the_finger() -> void:
	for dir: int in 4:
		var ramps: PackedInt32Array = Relief.ramp_list(_wide(dir), COLS, ROWS)
		for t: int in [50, 700, 1500, 1950]:
			for across: int in [1050, 2500, 4500, 6500, 8950]:
				var g: Vector2i = _wide_point(dir, t, across)
				var p: Vector2 = IsoProjection.ground_to_px(g.x, g.y)
				p -= Vector2(0.0, 32.0 * t / 2000.0)
				var got: Vector2i = Relief.ramp_under(ramps, p)
				(
					assert_bool(absi(got.x - g.x) <= 2 and absi(got.y - g.y) <= 2)
					. override_failure_message(
						"dir %d t %d across %d got %s" % [dir, t, across, got]
					)
					. is_true()
				)
