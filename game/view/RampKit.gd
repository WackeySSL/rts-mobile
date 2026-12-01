class_name RampKit
extends RefCounted
## The piece of a ramp cell (ADR 0055 amendment R6, plan P686b): pure and static, no Node. The ramp
## comes from `Relief.ramp_index` and `MapRelief.ramps` (stride 7), the kit is the relief kit.
## A straight ramp cell takes `rock/ramp/<way>_<span>_<col>` of P688: the way is the screen name of
## the direction it climbs (N ne, E se, S sw, W nw), the span follows the cell's row along the axis
## (low in the lower half, high in the upper, whole for a one-cell ramp), and the cheek stands on
## the end columns that carry a wall, from the heights beside them (B21): the back wall B on the
## min side (north or west) where the cell beside is raised, the front face F on the max side
## (south or east) where it is not. Low takes `back_front` (`ne`, `nw`), `back`, `cheek` (F) or
## `plain`; high `cheek` (B) or `plain`; whole `cheek` on the min column. Without heights a ramp
## is taken to jut out of the plateau.
## A corner ramp (R2): its D x D square at the outer corner takes `rock/ramp_corner/<climb>_<part>`
## (climb n, e, s, w from `CORNER_NW`, `CORNER_NE`, `CORNER_SE`, `CORNER_SW`; part outer, inner and
## the two side cells named by the arm they continue). The other cells are arm cells: the arm's
## straight piece, its span by the row along the arm, a cheek only on the arm's far end (the box's
## end column). A piece the kit lacks (a depth other than 2 on a hand-made map) draws the arm's
## plain straight piece of the cell's band, and `is_fallback` says so. A one-cell ramp towards the
## camera has no plain piece on purpose (edge on): that is no fallback and draws nothing.

const TERRAIN: StringName = &"rock"
const STRAIGHT: StringName = &"ramp"
const CORNER: StringName = &"ramp_corner"
const CORNER_DEPTH: int = 2  ## The only depth the kit has corner pieces for.
const SCREEN: PackedStringArray = ["ne", "se", "sw", "nw"]  ## By `MapRelief.DIR_N` to `DIR_W`.
const CLIMB: PackedStringArray = ["n", "e", "s", "w"]  ## By `corner - MapRelief.CORNER_NW`.
const _COL: int = 0
const _ROW: int = 1
const _WIDTH: int = 2
const _HEIGHT: int = 3
const _DIR: int = 4
const _SHAPE: int = 5
const _DEPTH: int = 6


## The key the cell wants, `&""` for a corner of a depth with no pieces.
static func wanted(
	ramps: PackedInt32Array,
	index: int,
	col: int,
	row: int,
	height: PackedByteArray = PackedByteArray(),
	cols: int = 0
) -> StringName:
	var at: int = index * MapRelief.RAMP_STRIDE
	var dir: int = ramps[at + _DIR]
	if ramps[at + _SHAPE] != MapRelief.SHAPE_CORNER:
		var length: int = ramps[at + (_HEIGHT if dir % 2 == 0 else _WIDTH)]
		return _straight(ramps, at, dir, length, col, row, true, height, cols)
	var arms: Vector2i = MapRelief.corner_arms(dir)
	var depth: int = ramps[at + _DEPTH]
	var u: int = _along(ramps, at, arms.x, col, row)
	var v: int = _along(ramps, at, arms.y, col, row)
	if u >= depth and v >= depth:
		return &""  # Not a ramp cell; the index never sends one.
	if u < depth and v < depth:
		if depth != CORNER_DEPTH:
			return &""
		return TerrainKitDef.key(
			TERRAIN,
			CORNER,
			StringName("%s_%s" % [CLIMB[dir - MapRelief.CORNER_NW], _part(arms, u, v)])
		)
	# An arm cell: the arm that climbs `arms.y` has its depth across the columns (v), the other
	# across the rows (u); the cell is in the arm whose depth it is inside.
	return _straight(
		ramps, at, arms.y if v < depth else arms.x, depth, col, row, true, height, cols
	)


## The key drawn: `wanted` when the kit has it, else the arm's plain straight piece of the cell's
## band when it has that, else `&""` (nothing).
static func piece(
	kit: TerrainKitDef,
	ramps: PackedInt32Array,
	index: int,
	col: int,
	row: int,
	height: PackedByteArray = PackedByteArray(),
	cols: int = 0
) -> StringName:
	var key: StringName = wanted(ramps, index, col, row, height, cols)
	if kit.pieces.has(key):
		return key
	var plain: StringName = _plain(ramps, index, col, row)
	return plain if kit.pieces.has(plain) else &""


## Whether the cell's wanted piece is missing from `kit` (and is not the deliberate edge-on gap).
static func is_fallback(
	kit: TerrainKitDef,
	ramps: PackedInt32Array,
	index: int,
	col: int,
	row: int,
	height: PackedByteArray = PackedByteArray(),
	cols: int = 0
) -> bool:
	var key: StringName = wanted(ramps, index, col, row, height, cols)
	return not kit.pieces.has(key) and not String(key).ends_with("_whole_plain")


## The arm's plain straight piece for the cell's band: the substitute of a corner square cell is
## the arm that climbs N or S.
static func _plain(ramps: PackedInt32Array, index: int, col: int, row: int) -> StringName:
	var at: int = index * MapRelief.RAMP_STRIDE
	var dir: int = ramps[at + _DIR]
	if ramps[at + _SHAPE] != MapRelief.SHAPE_CORNER:
		var length: int = ramps[at + (_HEIGHT if dir % 2 == 0 else _WIDTH)]
		return _straight(ramps, at, dir, length, col, row, false)
	var arms: Vector2i = MapRelief.corner_arms(dir)
	var depth: int = ramps[at + _DEPTH]
	var arm: int = (
		arms.y
		if (
			_along(ramps, at, arms.y, col, row) < depth
			and _along(ramps, at, arms.x, col, row) >= depth
		)
		else arms.x
	)
	return _straight(ramps, at, arm, depth, col, row, false)


## `rock/ramp/<way>_<span>_<col>` of cell (`col`, `row`) of the ramp box at `at`, climbing `dir` for
## `length` cells; `cheeks` false forces the plain piece.
static func _straight(
	ramps: PackedInt32Array,
	at: int,
	dir: int,
	length: int,
	col: int,
	row: int,
	cheeks: bool,
	height: PackedByteArray = PackedByteArray(),
	cols: int = 0
) -> StringName:
	var k: int = _along(ramps, at, dir, col, row)
	var span: String = "whole" if length == 1 else ("low" if k * 2 < length else "high")
	var vertical: bool = dir % 2 == 0
	var lateral: int = col if vertical else row
	var first: int = ramps[at + (_COL if vertical else _ROW)]
	var last: int = first + ramps[at + (_WIDTH if vertical else _HEIGHT)] - 1
	var kind: String = "plain"
	if cheeks:
		var known: bool = not height.is_empty() and cols > 0
		var back: bool = (
			lateral == first
			and (_raised(height, cols, vertical, col, row, -1) if known else span != "low")
		)
		var front: bool = (
			lateral == last
			and not (_raised(height, cols, vertical, col, row, 1) if known else false)
		)
		# The `se` and `sw` ramps have no front stub (P688d): their back wall alone is the piece.
		var stub: bool = dir == MapRelief.DIR_N or dir == MapRelief.DIR_W
		if span == "low":
			kind = (
				"back_front"
				if back and front and stub
				else ("back" if back else ("cheek" if front else "plain"))
			)
		elif span == "high":
			kind = "cheek" if back else "plain"
		elif lateral == first:
			kind = "cheek"  # whole: the wall over the slope, as before
	return TerrainKitDef.key(TERRAIN, STRAIGHT, StringName("%s_%s_%s" % [SCREEN[dir], span, kind]))


## Whether the cell beside (`col`, `row`) across the ramp's lateral axis (`side` -1 the min side, 1
## the max side) is raised ground (HIGH or CLIFF); off the map it is not.
static func _raised(
	height: PackedByteArray, cols: int, vertical: bool, col: int, row: int, side: int
) -> bool:
	var c: int = col + (side if vertical else 0)
	var r: int = row + (0 if vertical else side)
	var at: int = r * cols + c
	if c < 0 or c >= cols or r < 0 or at >= height.size():
		return false
	return height[at] >= MapRelief.HIGH


## The cells climbed from the low edge of climb `dir` of the box at `at` to the cell, 0 for the
## cell on the low edge.
static func _along(ramps: PackedInt32Array, at: int, dir: int, col: int, row: int) -> int:
	match dir:
		MapRelief.DIR_N:
			return ramps[at + _ROW] + ramps[at + _HEIGHT] - 1 - row
		MapRelief.DIR_S:
			return row - ramps[at + _ROW]
		MapRelief.DIR_E:
			return col - ramps[at + _COL]
	return ramps[at + _COL] + ramps[at + _WIDTH] - 1 - col


## The part of a corner square cell at (`u`, `v`) cells from the outer edges of the N/S and the
## E/W arm: outer, inner, or the side cell named by the arm it continues (along the outer row of
## the N/S arm, or the outer column of the E/W arm).
static func _part(arms: Vector2i, u: int, v: int) -> String:
	if u == 0 and v == 0:
		return "outer"
	if u > 0 and v > 0:
		return "inner"
	return "side_%s" % SCREEN[arms.x if u == 0 else arms.y]
