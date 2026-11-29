class_name Relief
extends RefCounted
## The view's relief model (ADR 0055 section 9, plan P685): how far a world point is lifted above
## the flat ground by the height layer the snapshot carries (`MatchSnapshot.height`), the sort pad
## of a lifted object, and the exact ground point under a screen point on high ground or a ramp.
## Pure and static; the view never writes the sim. Lift is whole px, from milli-tile positions:
## 0 on a low cell, `LIFT_PX` on a high or cliff cell, and on a ramp a linear rise along its axis
## from its low edge to its high edge (0, 16, 32 over a two-cell ramp). A corner ramp (ADR 0055
## amendment R4) rises in quarter circles round its inner corner point, with an integer square root.
##
## A `ramps` list is `ramp_list(height, cols, rows)`: `MapRelief.RAMP_STRIDE` ints per ramp. The
## layer that holds a map builds it once per match; nothing here allocates per call.

const LIFT_PX: int = 32  ## The rise of a plateau, one diamond height (`TerrainKitDef.RISE_MAX`).
const SORT_PAD_PX: int = 16  ## The sort pad of an object on a plateau, on top of its lift (P687c).
const _MILLI: int = ViewScale.MILLI_PER_TILE
const _COL: int = 0
const _ROW: int = 1
const _WIDTH: int = 2
const _HEIGHT: int = 3
const _DIR: int = 4
const _SHAPE: int = 5
const _DEPTH: int = 6
const _FINE: int = 64  ## Sub-milli-tile scale of the tap solver's corner cone.
const _STEPS: int = 12  ## Bisection steps of a corner tap.


## The ramps of a height layer, `MapRelief.ramps` of it with the cliffs read as high cells.
static func ramp_list(height: PackedByteArray, cols: int, rows: int) -> PackedInt32Array:
	if cols <= 0 or height.size() != cols * rows:
		return PackedInt32Array()
	var levels: PackedByteArray = height.duplicate()
	for cell: int in levels.size():
		if levels[cell] == MapRelief.CLIFF:
			levels[cell] = MapRelief.HIGH
	return MapRelief.ramps(levels, cols, rows)


## The ramp number of every cell (-1: none), built once per match beside `ramp_list`. A corner
## ramp's box holds its notch, which is no ramp, so `ramp_at` reads this for membership.
@warning_ignore("integer_division")
static func ramp_index(ramps: PackedInt32Array, cols: int, rows: int) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	out.resize(maxi(cols * rows, 0))
	out.fill(-1)
	for index: int in ramps.size() / MapRelief.RAMP_STRIDE:
		var at: int = index * MapRelief.RAMP_STRIDE
		if not _valid(ramps, at):
			continue
		for row: int in range(
			maxi(ramps[at + _ROW], 0), mini(ramps[at + _ROW] + ramps[at + _HEIGHT], rows)
		):
			for col: int in range(
				maxi(ramps[at + _COL], 0), mini(ramps[at + _COL] + ramps[at + _WIDTH], cols)
			):
				if _member(ramps, at, col, row):
					out[row * cols + col] = index
	return out


## The index (in ramps, not ints) of the ramp that holds cell (`col`, `row`), or -1. Only a ramp
## that climbs one way counts (a straight one that fills its box, or a corner of depth above 0);
## any other is flat. `by_cell` (`ramp_index`, `cols` wide) is the O(1) path; without it the boxes
## are tested, with each corner's notch left out.
@warning_ignore("integer_division")
static func ramp_at(
	ramps: PackedInt32Array,
	col: int,
	row: int,
	by_cell: PackedInt32Array = PackedInt32Array(),
	cols: int = 0
) -> int:
	if cols > 0 and not by_cell.is_empty():
		var cell: int = row * cols + col
		return (
			by_cell[cell] if col >= 0 and col < cols and row >= 0 and cell < by_cell.size() else -1
		)
	for i: int in ramps.size() / MapRelief.RAMP_STRIDE:
		if _member(ramps, i * MapRelief.RAMP_STRIDE, col, row):
			return i
	return -1


## Whether the ramp at int offset `at` is one the view lifts: it climbs one way (straight) or is a
## corner with a direction and a depth. Other shapes, and a corner of depth 0, are flat.
static func _valid(ramps: PackedInt32Array, at: int) -> bool:
	var dir: int = ramps[at + _DIR]
	match ramps[at + _SHAPE]:
		MapRelief.SHAPE_STRAIGHT:
			return dir != MapRelief.DIR_NONE
		MapRelief.SHAPE_CORNER:
			return dir >= MapRelief.CORNER_NW and ramps[at + _DEPTH] > 0
	return false


## Whether cell (`col`, `row`) belongs to the valid ramp at `at`: in its box and, for a corner,
## within its depth of the outer edge on either arm (that is the box minus the notch).
static func _member(ramps: PackedInt32Array, at: int, col: int, row: int) -> bool:
	if (
		not _valid(ramps, at)
		or col < ramps[at + _COL]
		or col >= ramps[at + _COL] + ramps[at + _WIDTH]
		or row < ramps[at + _ROW]
		or row >= ramps[at + _ROW] + ramps[at + _HEIGHT]
	):
		return false
	if ramps[at + _SHAPE] != MapRelief.SHAPE_CORNER:
		return true
	var arms: Vector2i = MapRelief.corner_arms(ramps[at + _DIR])
	var depth: int = ramps[at + _DEPTH] * _MILLI
	var x: int = col * _MILLI + _MILLI / 2
	var y: int = row * _MILLI + _MILLI / 2
	return _offset(ramps, at, arms.x, x, y) < depth or _offset(ramps, at, arms.y, x, y) < depth


## The way ramp `index` climbs, as a step on the grid: (0, -1) north, (1, 0) east, (0, 1) south,
## (-1, 0) west. Vector2i.ZERO for no ramp.
static func axis(ramps: PackedInt32Array, index: int) -> Vector2i:
	if index < 0 or (index + 1) * MapRelief.RAMP_STRIDE > ramps.size():
		return Vector2i.ZERO
	match ramps[index * MapRelief.RAMP_STRIDE + _DIR]:
		MapRelief.DIR_N:
			return Vector2i(0, -1)
		MapRelief.DIR_E:
			return Vector2i(1, 0)
		MapRelief.DIR_S:
			return Vector2i(0, 1)
		MapRelief.DIR_W:
			return Vector2i(-1, 0)
	return Vector2i.ZERO


## The lift, px, of the ground point (`x`, `y`) in milli-tiles. A point off the map is 0.
@warning_ignore("integer_division")
static func lift_px(
	height: PackedByteArray,
	cols: int,
	ramps: PackedInt32Array,
	x: int,
	y: int,
	by_cell: PackedInt32Array = PackedInt32Array()
) -> int:
	if cols <= 0 or x < 0 or y < 0 or x >= cols * _MILLI:
		return 0
	var col: int = x / _MILLI
	var row: int = y / _MILLI
	var cell: int = row * cols + col
	if cell >= height.size():
		return 0
	var level: int = height[cell]
	if level >= MapRelief.HIGH:
		return LIFT_PX
	if level != MapRelief.RAMP:
		return 0
	var index: int = ramp_at(ramps, col, row, by_cell, cols)
	if index < 0:
		return 0
	var at: int = index * MapRelief.RAMP_STRIDE
	if ramps[at + _SHAPE] == MapRelief.SHAPE_CORNER:
		var depth: int = ramps[at + _DEPTH] * _MILLI
		var r: int = FixedMath.isqrt(_corner_square(ramps, at, x, y, 1))
		return LIFT_PX * (depth - mini(r, depth)) / depth
	var length: int = _length(ramps, index)
	var offset: int = _offset(ramps, at, ramps[at + _DIR], x, y)
	return LIFT_PX * clampi(offset, 0, length * _MILLI) / (length * _MILLI)


## The extra sort distance of an object lifted by `lift` px: `SORT_PAD_PX` on a plateau, scaled
## with the lift on a ramp, 0 at the foot.
@warning_ignore("integer_division")
static func pad_px(lift: int) -> int:
	return SORT_PAD_PX * clampi(lift, 0, LIFT_PX) / LIFT_PX


## The lift plus its pad: how far a lifted object's sort key moves (48 px on a plateau).
static func sort_px(lift: int) -> int:
	return lift + pad_px(lift)


## The ground point, in milli-tiles, under the world px `p` on a walkable top: the flat inverse of
## p moved down by `LIFT_PX`, when that lands on a `HIGH` cell. (-1, -1) when it does not.
@warning_ignore("integer_division")
static func top_under(height: PackedByteArray, cols: int, p: Vector2) -> Vector2i:
	var at: Vector2i = IsoProjection.px_to_ground(p + Vector2(0.0, LIFT_PX))
	var cell: int = _cell_of(at, cols, height.size())
	return at if cell >= 0 and height[cell] == MapRelief.HIGH else Vector2i(-1, -1)


## The ground point under the world px `p` on a ramp, solved exactly (see `_solve`) for each ramp
## and kept when it lies in that ramp's box; the front-most of them (the larger x + y) when ramps
## overlap on the screen. (-1, -1) when `p` is on no ramp.
@warning_ignore("integer_division")
static func ramp_under(ramps: PackedInt32Array, p: Vector2) -> Vector2i:
	var best: Vector2i = Vector2i(-1, -1)
	for index: int in ramps.size() / MapRelief.RAMP_STRIDE:
		var at: int = index * MapRelief.RAMP_STRIDE
		if not _valid(ramps, at):
			continue  # Not a ramp that climbs one way.
		var found: Vector2i = (
			_solve_corner(ramps, at, p)
			if ramps[at + _SHAPE] == MapRelief.SHAPE_CORNER
			else _solve_axis(
				ramps[at + _DIR],
				_length(ramps, index),
				float(_reference(ramps, at, ramps[at + _DIR])),
				p
			)
		)
		if _inside(ramps, index, found) and found.x + found.y > best.x + best.y:
			best = found
	return best


## Solves ground_to_px(g) - (0, lift(g)) = p on a straight climb `dir` of `length` cells whose
## lift is 0 at `reference_milli`. With c the coordinate along the axis
## (x or y), sg the sign it climbs with and U = x + y, d = x - y in milli-tiles: d = 31.25 px.x and
## U = 62.5 px.y + (2 / length) sg (c - c_ref). A one-cell ramp that climbs south or east folds the
## view (a line of ground points is one pixel); it takes the point at half the rise.
@warning_ignore("integer_division")
static func _solve_axis(dir: int, length: int, reference_milli: float, p: Vector2) -> Vector2i:
	var sg: float = 1.0 if dir == MapRelief.DIR_S or dir == MapRelief.DIR_E else -1.0
	var on_x: bool = dir == MapRelief.DIR_E or dir == MapRelief.DIR_W
	var reference: float = reference_milli
	var diff: float = p.x * float(_MILLI) / IsoProjection.HALF_W
	var denominator: float = 1.0 - sg / float(length)
	if absf(denominator) < 0.001:
		return IsoProjection.px_to_ground(p + Vector2(0.0, LIFT_PX / 2))
	var across: float = diff / 2.0 if on_x else -diff / 2.0
	var base: float = p.y * float(_MILLI) / IsoProjection.HALF_H
	var sum: float = (base + 2.0 / float(length) * sg * (across - reference)) / denominator
	return Vector2i(roundi((sum + diff) / 2.0), roundi((sum - diff) / 2.0))


static func _inside(ramps: PackedInt32Array, index: int, g: Vector2i) -> bool:
	var at: int = index * MapRelief.RAMP_STRIDE
	return (
		g.x >= ramps[at + _COL] * _MILLI
		and g.x < (ramps[at + _COL] + ramps[at + _WIDTH]) * _MILLI
		and g.y >= ramps[at + _ROW] * _MILLI
		and g.y < (ramps[at + _ROW] + ramps[at + _HEIGHT]) * _MILLI
	)


## The cells a ramp climbs across: its height for north and south, its width for east and west.
static func _length(ramps: PackedInt32Array, index: int) -> int:
	var at: int = index * MapRelief.RAMP_STRIDE
	var vertical: bool = ramps[at + _DIR] % 2 == 0
	return ramps[at + (_HEIGHT if vertical else _WIDTH)]


## The coordinate (milli-tiles) along `dir` where the lift of the ramp at `at` is 0: its low edge.
static func _reference(ramps: PackedInt32Array, at: int, dir: int) -> int:
	match dir:
		MapRelief.DIR_N:
			return (ramps[at + _ROW] + ramps[at + _HEIGHT]) * _MILLI
		MapRelief.DIR_S:
			return ramps[at + _ROW] * _MILLI
		MapRelief.DIR_E:
			return ramps[at + _COL] * _MILLI
	return (ramps[at + _COL] + ramps[at + _WIDTH]) * _MILLI


## How far (x, y), in 1/`fine` milli-tiles, is from the low edge of climb `dir` of the ramp at
## `at`, in the same unit.
static func _offset(
	ramps: PackedInt32Array, at: int, dir: int, x: int, y: int, fine: int = 1
) -> int:
	var reference: int = _reference(ramps, at, dir) * fine
	match dir:
		MapRelief.DIR_N:
			return reference - y
		MapRelief.DIR_S:
			return y - reference
		MapRelief.DIR_E:
			return x - reference
	return reference - x


## a * a + b * b of a corner ramp (R4) at (x, y), in 1/`fine` milli-tiles: a and b are what is
## left of the depth to climb along each arm.
static func _corner_square(ramps: PackedInt32Array, at: int, x: int, y: int, fine: int) -> int:
	var arms: Vector2i = MapRelief.corner_arms(ramps[at + _DIR])
	var depth: int = ramps[at + _DEPTH] * _MILLI * fine
	var a: int = depth - clampi(_offset(ramps, at, arms.x, x, y, fine), 0, depth)
	var b: int = depth - clampi(_offset(ramps, at, arms.y, x, y, fine), 0, depth)
	return a * a + b * b


## The tap on a corner ramp: each arm's own cells by the closed form with that arm's direction,
## the corner square by bisecting the cone on the constant-screen-x line. (-1, -1) for none.
@warning_ignore("integer_division")
static func _solve_corner(ramps: PackedInt32Array, at: int, p: Vector2) -> Vector2i:
	var arms: Vector2i = MapRelief.corner_arms(ramps[at + _DIR])
	var depth_cells: int = ramps[at + _DEPTH]
	var depth: int = depth_cells * _MILLI
	var slack: int = 2  # Rounding of the closed form at a region's edge, milli-tiles.
	for arm: int in 2:
		var dir: int = arms.x if arm == 0 else arms.y
		var found: Vector2i = _solve_axis(dir, depth_cells, float(_reference(ramps, at, dir)), p)
		var along: int = _offset(ramps, at, dir, found.x, found.y)
		var across: int = _offset(ramps, at, arms.y if arm == 0 else arms.x, found.x, found.y)
		if (
			along >= -slack
			and along <= depth + slack
			and across >= depth - slack
			and _inside(ramps, at / MapRelief.RAMP_STRIDE, found)
		):
			return found
	# The square: the ground box of its D x D cells, cut by the line x - y = diff.
	var diff: float = p.x * float(_MILLI) / IsoProjection.HALF_W
	var x0: int = _reference(ramps, at, arms.y)
	var y0: int = _reference(ramps, at, arms.x)
	var x_lo: int = x0 - depth if arms.y == MapRelief.DIR_W else x0
	var y_lo: int = y0 - depth if arms.x == MapRelief.DIR_N else y0
	var lo: float = maxf(float(x_lo + y_lo), maxf(2.0 * x_lo - diff, 2.0 * y_lo + diff))
	var hi: float = minf(
		float(x_lo + y_lo + 2 * depth),
		minf(2.0 * (x_lo + depth) - diff, 2.0 * (y_lo + depth) + diff)
	)
	if lo > hi:
		return Vector2i(-1, -1)
	var eps: float = 0.01
	if _screen_y(ramps, at, lo, diff) > p.y + eps or _screen_y(ramps, at, hi, diff) < p.y - eps:
		return Vector2i(-1, -1)
	for _step: int in _STEPS:
		var mid: float = (lo + hi) / 2.0
		if _screen_y(ramps, at, mid, diff) < p.y:
			lo = mid
		else:
			hi = mid
	var sum: float = (lo + hi) / 2.0
	return Vector2i(roundi((sum + diff) / 2.0), roundi((sum - diff) / 2.0))


## The screen y of the corner's ground point with x + y = `sum` and x - y = `diff`.
static func _screen_y(ramps: PackedInt32Array, at: int, sum: float, diff: float) -> float:
	var x: int = roundi((sum + diff) * _FINE / 2.0)
	var y: int = roundi((sum - diff) * _FINE / 2.0)
	var depth: int = ramps[at + _DEPTH] * _MILLI * _FINE
	var r: int = FixedMath.isqrt(_corner_square(ramps, at, x, y, _FINE))
	var lift: float = float(LIFT_PX) * float(depth - mini(r, depth)) / float(depth)
	return sum * IsoProjection.HALF_H / float(_MILLI) - lift


## The cell index of a ground point, or -1 off the map.
@warning_ignore("integer_division")
static func _cell_of(g: Vector2i, cols: int, size: int) -> int:
	if cols <= 0 or g.x < 0 or g.y < 0 or g.x >= cols * _MILLI or g.y >= size / cols * _MILLI:
		return -1
	return (g.y / _MILLI) * cols + g.x / _MILLI
