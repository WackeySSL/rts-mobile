class_name Relief
extends RefCounted
## The view's relief model (ADR 0055 section 9, plan P685): how far a world point is lifted above
## the flat ground by the height layer the snapshot carries (`MatchSnapshot.height`), the sort pad
## of a lifted object, and the exact ground point under a screen point on high ground or a ramp.
## Pure and static; the view never writes the sim. Lift is whole px, from milli-tile positions:
## 0 on a low cell, `LIFT_PX` on a high or cliff cell, and on a ramp a linear rise along its axis
## from its low edge to its high edge (0, 16, 32 over a two-cell ramp).
##
## A `ramps` list is `ramp_list(height, cols, rows)`: `MapRelief.RAMP_STRIDE` ints per ramp. The
## layer that holds a map builds it once per match; nothing here allocates per call.

const LIFT_PX: int = 32  ## The rise of a plateau, one diamond height (`TerrainKitDef.RISE_MAX`).
const SORT_PAD_PX: int = 8  ## The sort pad of an object on a plateau, on top of its lift.
const _MILLI: int = ViewScale.MILLI_PER_TILE
const _COL: int = 0
const _ROW: int = 1
const _WIDTH: int = 2
const _HEIGHT: int = 3
const _DIR: int = 4
const _SHAPE: int = 5


## The ramps of a height layer, `MapRelief.ramps` of it with the cliffs read as high cells.
static func ramp_list(height: PackedByteArray, cols: int, rows: int) -> PackedInt32Array:
	if cols <= 0 or height.size() != cols * rows:
		return PackedInt32Array()
	var levels: PackedByteArray = height.duplicate()
	for cell: int in levels.size():
		if levels[cell] == MapRelief.CLIFF:
			levels[cell] = MapRelief.HIGH
	return MapRelief.ramps(levels, cols, rows)


## The index (in ramps, not ints) of the ramp that holds cell (`col`, `row`), or -1. Only a ramp
## that fills its box and climbs one way counts; any other, a corner ramp included (flat until
## P685b), is flat.
@warning_ignore("integer_division")
static func ramp_at(ramps: PackedInt32Array, col: int, row: int) -> int:
	for i: int in ramps.size() / MapRelief.RAMP_STRIDE:
		var at: int = i * MapRelief.RAMP_STRIDE
		if (
			ramps[at + _SHAPE] == MapRelief.SHAPE_STRAIGHT
			and ramps[at + _DIR] != MapRelief.DIR_NONE
			and col >= ramps[at + _COL]
			and col < ramps[at + _COL] + ramps[at + _WIDTH]
			and row >= ramps[at + _ROW]
			and row < ramps[at + _ROW] + ramps[at + _HEIGHT]
		):
			return i
	return -1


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
	height: PackedByteArray, cols: int, ramps: PackedInt32Array, x: int, y: int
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
	var index: int = ramp_at(ramps, col, row)
	if index < 0:
		return 0
	var length: int = _length(ramps, index)
	return LIFT_PX * clampi(_offset(ramps, index, x, y), 0, length * _MILLI) / (length * _MILLI)


## The extra sort distance of an object lifted by `lift` px: `SORT_PAD_PX` on a plateau, scaled
## with the lift on a ramp, 0 at the foot.
@warning_ignore("integer_division")
static func pad_px(lift: int) -> int:
	return SORT_PAD_PX * clampi(lift, 0, LIFT_PX) / LIFT_PX


## The lift plus its pad: how far a lifted object's sort key moves (40 px on a plateau).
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
		if (
			ramp_at(
				ramps,
				ramps[index * MapRelief.RAMP_STRIDE],
				ramps[index * MapRelief.RAMP_STRIDE + _ROW]
			)
			!= index
		):
			continue  # Not a ramp that fills its box and climbs one way.
		var found: Vector2i = _solve(ramps, index, p)
		if _inside(ramps, index, found) and found.x + found.y > best.x + best.y:
			best = found
	return best


## Solves ground_to_px(g) - (0, lift(g)) = p on ramp `index`. With c the coordinate along the axis
## (x or y), sg the sign it climbs with and U = x + y, d = x - y in milli-tiles: d = 31.25 px.x and
## U = 62.5 px.y + (2 / length) sg (c - c_ref). A one-cell ramp that climbs south or east folds the
## view (a line of ground points is one pixel); it takes the point at half the rise.
@warning_ignore("integer_division")
static func _solve(ramps: PackedInt32Array, index: int, p: Vector2) -> Vector2i:
	var at: int = index * MapRelief.RAMP_STRIDE
	var length: int = _length(ramps, index)
	var dir: int = ramps[at + _DIR]
	var sg: float = 1.0 if dir == MapRelief.DIR_S or dir == MapRelief.DIR_E else -1.0
	var on_x: bool = dir == MapRelief.DIR_E or dir == MapRelief.DIR_W
	var reference: float = float(_reference(ramps, index))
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


## The coordinate (milli-tiles) along the axis where the ramp's lift is 0: its low edge.
static func _reference(ramps: PackedInt32Array, index: int) -> int:
	var at: int = index * MapRelief.RAMP_STRIDE
	match ramps[at + _DIR]:
		MapRelief.DIR_N:
			return (ramps[at + _ROW] + ramps[at + _HEIGHT]) * _MILLI
		MapRelief.DIR_S:
			return ramps[at + _ROW] * _MILLI
		MapRelief.DIR_E:
			return ramps[at + _COL] * _MILLI
	return (ramps[at + _COL] + ramps[at + _WIDTH]) * _MILLI


## How far (x, y) is from the ramp's low edge along its axis, milli-tiles.
static func _offset(ramps: PackedInt32Array, index: int, x: int, y: int) -> int:
	var dir: int = ramps[index * MapRelief.RAMP_STRIDE + _DIR]
	var reference: int = _reference(ramps, index)
	match dir:
		MapRelief.DIR_N:
			return reference - y
		MapRelief.DIR_S:
			return y - reference
		MapRelief.DIR_E:
			return x - reference
	return reference - x


## The cell index of a ground point, or -1 off the map.
@warning_ignore("integer_division")
static func _cell_of(g: Vector2i, cols: int, size: int) -> int:
	if cols <= 0 or g.x < 0 or g.y < 0 or g.x >= cols * _MILLI or g.y >= size / cols * _MILLI:
		return -1
	return (g.y / _MILLI) * cols + g.x / _MILLI
