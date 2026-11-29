class_name ReliefFacts
extends RefCounted
## The static relief facts one player's AI reads (ADR 0055 section 11 and amendment R7, plan row
## P683): the height layer, the plateaus, the ramps as mouths, and the ground distance from the
## player's Headquarters. Built once per match from the map (`PlayerView.relief_facts`) and kept by
## the AI's memory, so a think pays nothing for it. Every array is a plain copy; nothing refers to
## the World. Integers only.
##
## - **Plateau**: a 4-connected group of `HIGH` and `CLIFF` cells, numbered 0.. in row-major order
##   of its first cell (`plateau`, -1 on low ground and ramps).
## - **Mouth**: a foot cell on the low ground and a top cell on a plateau, the two ends of a way up.
##   A straight ramp has one, at the middle of its long sides (the lower index on even widths; the
##   top is the walkable `HIGH` cell nearest the middle). A corner ramp has three: the middle of
##   each arm's own cells (the cells outside the corner square) and the nose (foot: the low cell
##   diagonally beyond the outer corner; top: T, the notch cell diagonally next to the inner
##   corner). A ramp with no direction, an invalid corner or no walkable top has none.
## - **Ground distance**: a Dijkstra over the static map for the tracked class (terrain cost above
##   0, no `CLIFF`, buildings ignored), 10 per straight step and 14 per diagonal one that cuts no
##   blocked corner, -1 where the Headquarters cannot walk.
## A flat map (no `HIGH` cell) gives `active` false and empty lists, so a reader that tests it first
## behaves as it did before relief.

const NONE: int = -1
const _STEP: int = 10
const _DIAGONAL: int = 14
## The corner direction `MapRelief.CORNER_NW + c` climbs towards (`_SX[c]`, `_SY[c]`).
const _SX: Array[int] = [-1, 1, 1, -1]
const _SY: Array[int] = [-1, -1, 1, 1]
const _DX8: Array[int] = [0, 1, 0, -1, 1, 1, -1, -1]
const _DY8: Array[int] = [-1, 0, 1, 0, -1, 1, 1, -1]

var active: bool = false
var cols: int = 0
var rows: int = 0
## The height level per cell (`MapRelief.LOW` to `CLIFF`), a copy.
var height: PackedByteArray = PackedByteArray()
## The plateau id per cell, -1 off the plateaus.
var plateau: PackedInt32Array = PackedInt32Array()
var plateau_count: int = 0
## The Headquarters' cell the ground distance was made from (NONE: none), the ground distance per
## cell (empty without one) and the plateau the Headquarters stands on (-1: low ground).
var home_cell: int = NONE
var ground: PackedInt32Array = PackedInt32Array()
var home_plateau: int = NONE
## The mouths, one entry each: the ramp's number, the foot cell, the top cell and the top's plateau.
var mouth_ramp: PackedInt32Array = PackedInt32Array()
var mouth_foot: PackedInt32Array = PackedInt32Array()
var mouth_top: PackedInt32Array = PackedInt32Array()
var mouth_plateau: PackedInt32Array = PackedInt32Array()
## The ramps with at least one mouth, numbered 0.. in the order of `MapRelief.ramps`: the top the
## scout visits (a straight ramp's mouth top, a corner's T).
var ramp_top: PackedInt32Array = PackedInt32Array()


## The facts of a map `cols` x `rows` from its derived heights (`World.height`), its terrain indexes
## and the terrain cost table (`World.terrain_cost`: entry `terrain * GROUND_CLASSES + class`), with
## the ground distance from `home` (a cell, NONE for none).
static func build(
	heights: PackedByteArray,
	terrain: PackedByteArray,
	terrain_cost: PackedByteArray,
	cols_in: int,
	rows_in: int,
	home: int
) -> ReliefFacts:
	var facts: ReliefFacts = ReliefFacts.new()
	facts.cols = cols_in
	facts.rows = rows_in
	facts.home_cell = home
	if cols_in < 1 or rows_in < 1 or heights.size() != cols_in * rows_in:
		return facts
	if heights.find(MapRelief.HIGH) < 0:
		return facts
	facts.active = true
	facts.height = heights.duplicate()
	var walk: PackedByteArray = _walkable(heights, terrain, terrain_cost)
	facts._number_plateaus()
	if home >= 0 and home < heights.size() and walk[home] == 1:
		facts._measure(walk, home)
		facts.home_plateau = facts.plateau[home]
	facts._find_mouths(walk)
	return facts


## Whether the player may stand on the cell: its terrain costs the tracked class something and it
## is no cliff. Buildings are not looked at.
static func _walkable(
	heights: PackedByteArray, terrain: PackedByteArray, terrain_cost: PackedByteArray
) -> PackedByteArray:
	var walk: PackedByteArray = PackedByteArray()
	walk.resize(heights.size())
	var classes: int = World.GROUND_CLASSES
	var tracked: int = World.MoveClass.TRACKED
	for cell: int in heights.size():
		if heights[cell] == MapRelief.CLIFF:
			continue
		var cost: int = 1
		if terrain.size() == heights.size() and not terrain_cost.is_empty():
			var at: int = terrain[cell] * classes + tracked
			cost = terrain_cost[at] if at < terrain_cost.size() else 0
		walk[cell] = 1 if cost > 0 else 0
	return walk


@warning_ignore("integer_division")
func _number_plateaus() -> void:
	plateau.resize(height.size())
	plateau.fill(NONE)
	var stack: PackedInt32Array = PackedInt32Array()
	for start: int in height.size():
		if plateau[start] != NONE or not _raised(height[start]):
			continue
		plateau[start] = plateau_count
		stack.append(start)
		while not stack.is_empty():
			var cell: int = stack[stack.size() - 1]
			stack.remove_at(stack.size() - 1)
			var x: int = cell % cols
			var y: int = cell / cols
			for dir: int in 4:
				var nx: int = x + _DX8[dir]
				var ny: int = y + _DY8[dir]
				if nx < 0 or ny < 0 or nx >= cols or ny >= rows:
					continue
				var next: int = ny * cols + nx
				if plateau[next] == NONE and _raised(height[next]):
					plateau[next] = plateau_count
					stack.append(next)
		plateau_count += 1


static func _raised(level: int) -> bool:
	return level == MapRelief.HIGH or level == MapRelief.CLIFF


## Dijkstra from `home` over `walk`, by a queue that re-relaxes (the costs are two small ints).
@warning_ignore("integer_division")
func _measure(walk: PackedByteArray, home: int) -> void:
	ground.resize(height.size())
	ground.fill(NONE)
	ground[home] = 0
	var queue: PackedInt32Array = PackedInt32Array([home])
	var queued: PackedByteArray = PackedByteArray()
	queued.resize(height.size())
	queued[home] = 1
	var head: int = 0
	while head < queue.size():
		var cell: int = queue[head]
		head += 1
		queued[cell] = 0
		var x: int = cell % cols
		var y: int = cell / cols
		for dir: int in 8:
			var nx: int = x + _DX8[dir]
			var ny: int = y + _DY8[dir]
			if nx < 0 or ny < 0 or nx >= cols or ny >= rows:
				continue
			var next: int = ny * cols + nx
			if walk[next] == 0:
				continue
			var cost: int = _STEP
			if dir >= 4:
				if walk[y * cols + nx] == 0 or walk[ny * cols + x] == 0:
					continue
				cost = _DIAGONAL
			var through: int = ground[cell] + cost
			if ground[next] == NONE or through < ground[next]:
				ground[next] = through
				if queued[next] == 0:
					queued[next] = 1
					queue.append(next)


## The mouths of every ramp of the map, in `MapRelief.ramps` order.
@warning_ignore("integer_division")
func _find_mouths(walk: PackedByteArray) -> void:
	var list: PackedInt32Array = _ramps_of(height, cols, rows)
	var count: int = list.size() / MapRelief.RAMP_STRIDE
	for at: int in count:
		var base: int = at * MapRelief.RAMP_STRIDE
		var ramp: int = ramp_top.size()
		var before: int = mouth_foot.size()
		var x0: int = list[base]
		var y0: int = list[base + 1]
		var w: int = list[base + 2]
		var h: int = list[base + 3]
		var dir: int = list[base + 4]
		var shape: int = list[base + 5]
		var depth: int = list[base + 6]
		var nose: int = NONE
		if shape == MapRelief.SHAPE_STRAIGHT and dir != MapRelief.DIR_NONE:
			_straight(walk, ramp, x0, y0, w, h, dir)
		elif shape == MapRelief.SHAPE_CORNER and dir != MapRelief.DIR_NONE and depth > 0:
			nose = _corner(walk, ramp, x0, y0, w, h, dir, depth)
		if mouth_foot.size() == before:
			continue
		ramp_top.append(nose if nose != NONE else mouth_top[before])


## `MapRelief.ramps` of the heights with the cliffs read as high cells (the authored levels).
static func _ramps_of(heights: PackedByteArray, cols_in: int, rows_in: int) -> PackedInt32Array:
	var levels: PackedByteArray = heights.duplicate()
	for cell: int in levels.size():
		if levels[cell] == MapRelief.CLIFF:
			levels[cell] = MapRelief.HIGH
	return MapRelief.ramps(levels, cols_in, rows_in)


## The one mouth of a straight ramp, at the middle of its long sides.
@warning_ignore("integer_division")
func _straight(
	walk: PackedByteArray, ramp: int, x0: int, y0: int, w: int, h: int, dir: int
) -> void:
	var across_x: bool = dir % 2 == 0
	var count: int = w if across_x else h
	var mid: int = (count - 1) / 2
	var low_at: int = 0
	var high_at: int = 0
	match dir:
		MapRelief.DIR_N:
			high_at = y0 - 1
			low_at = y0 + h
		MapRelief.DIR_S:
			high_at = y0 + h
			low_at = y0 - 1
		MapRelief.DIR_E:
			high_at = x0 + w
			low_at = x0 - 1
		_:
			high_at = x0 - 1
			low_at = x0 + w
	var start: int = x0 if across_x else y0
	var foot: int = _cell(start + mid, low_at) if across_x else _cell(low_at, start + mid)
	var top: int = _top(walk, start, count, mid, high_at, across_x)
	_add(walk, ramp, foot, top)


## The three mouths of a corner ramp; returns its nose top, T (NONE for a corner with no walkable
## T, which then has no nose mouth).
@warning_ignore("integer_division")
func _corner(
	walk: PackedByteArray, ramp: int, x0: int, y0: int, w: int, h: int, dir: int, depth: int
) -> int:
	var c: int = dir - MapRelief.CORNER_NW
	var sx: int = _SX[c]
	var sy: int = _SY[c]
	var ox: int = x0 + w - 1 if sx < 0 else x0
	var oy: int = y0 + h - 1 if sy < 0 else y0
	var inner_x: int = ox + sx * (depth - 1)
	var inner_y: int = oy + sy * (depth - 1)
	# The arm along the row direction (it climbs towards the notch's rows): own cells beyond the
	# corner square in x.
	var own_x: int = w - depth
	var x_low: int = mini(ox + sx * depth, ox + sx * (w - 1))
	var mid_x: int = (own_x - 1) / 2
	var row_foot: int = _cell(x_low + mid_x, oy - sy)
	var row_top: int = _top(walk, x_low, own_x, mid_x, oy + sy * depth, true)
	_add(walk, ramp, row_foot, row_top)
	var own_y: int = h - depth
	var y_low: int = mini(oy + sy * depth, oy + sy * (h - 1))
	var mid_y: int = (own_y - 1) / 2
	var col_foot: int = _cell(ox - sx, y_low + mid_y)
	var col_top: int = _top(walk, y_low, own_y, mid_y, ox + sx * depth, false)
	_add(walk, ramp, col_foot, col_top)
	var nose_top: int = _cell(inner_x + sx, inner_y + sy)
	if nose_top != NONE and (height[nose_top] != MapRelief.HIGH or walk[nose_top] == 0):
		nose_top = NONE
	if nose_top == NONE:
		return NONE
	_add(walk, ramp, _cell(ox - sx, oy - sy), nose_top)
	return nose_top


## The walkable `HIGH` cell on the line `fixed` (a row when `along_x`, else a column) nearest the
## offset `mid` of the `count` cells that start at `start`: offset 0, then one lower, one higher,
## two lower... NONE for none.
func _top(
	walk: PackedByteArray, start: int, count: int, mid: int, fixed: int, along_x: bool
) -> int:
	for d: int in count:
		for side: int in 2:
			var at: int = mid - d if side == 0 else mid + d
			if (side == 1 and d == 0) or at < 0 or at >= count:
				continue
			var cell: int = _cell(start + at, fixed) if along_x else _cell(fixed, start + at)
			if cell != NONE and height[cell] == MapRelief.HIGH and walk[cell] == 1:
				return cell
	return NONE


## The cell (`x`, `y`), NONE outside the map.
func _cell(x: int, y: int) -> int:
	if x < 0 or y < 0 or x >= cols or y >= rows:
		return NONE
	return y * cols + x


## Records the mouth when its foot walks (and, with a ground distance, is reachable) and its top
## exists.
func _add(walk: PackedByteArray, ramp: int, foot: int, top: int) -> void:
	if foot == NONE or top == NONE or walk[foot] == 0 or plateau[top] == NONE:
		return
	if not ground.is_empty() and ground[foot] == NONE:
		return
	mouth_ramp.append(ramp)
	mouth_foot.append(foot)
	mouth_top.append(top)
	mouth_plateau.append(plateau[top])


func mouth_count() -> int:
	return mouth_foot.size()


func ramp_count() -> int:
	return ramp_top.size()


## The plateau id of `cell`, -1 for low ground, a ramp, a cell outside the map or a flat map.
func plateau_at(cell: int) -> int:
	if cell < 0 or cell >= plateau.size():
		return NONE
	return plateau[cell]


## The height level of `cell` (`LOW` for a cell outside the map or a flat map).
func level_at(cell: int) -> int:
	if cell < 0 or cell >= height.size():
		return MapRelief.LOW
	return height[cell]


## The ground distance of `cell` from the Headquarters, -1 for none or unreachable.
func ground_at(cell: int) -> int:
	if cell < 0 or cell >= ground.size():
		return NONE
	return ground[cell]


## The mouth of `plateau_id` to use: the least ground distance of its foot, then the least straight
## distance of the foot from the Headquarters (so a tie does not depend on which seat is asking:
## mirrored seats have mirrored distances), then the lower foot cell. NONE for a plateau no mouth
## leads up to.
@warning_ignore("integer_division")
func best_mouth(plateau_id: int) -> int:
	var found: int = NONE
	var best_ground: int = 0
	var best_gap: int = 0
	var home_x: int = home_cell % cols if home_cell >= 0 else 0
	var home_y: int = home_cell / cols if home_cell >= 0 else 0
	for at: int in mouth_foot.size():
		if mouth_plateau[at] != plateau_id:
			continue
		var foot: int = mouth_foot[at]
		var dist: int = ground_at(foot)
		var gx: int = foot % cols - home_x
		var gy: int = foot / cols - home_y
		var gap: int = gx * gx + gy * gy
		if (
			found == NONE
			or dist < best_ground
			or (
				dist == best_ground
				and (gap < best_gap or (gap == best_gap and foot < mouth_foot[found]))
			)
		):
			found = at
			best_ground = dist
			best_gap = gap
	return found


## The plateau whose raised cell lies nearest `cell` within `reach` tiles (the lower cell on a tie),
## NONE for none: where a unit hit by an unseen shooter should look.
@warning_ignore("integer_division")
func plateau_near(cell: int, reach: int) -> int:
	if not active or cell < 0 or cell >= height.size():
		return NONE
	var x: int = cell % cols
	var y: int = cell / cols
	var found: int = NONE
	var least: int = reach * reach + 1
	for ny: int in range(maxi(y - reach, 0), mini(y + reach + 1, rows)):
		for nx: int in range(maxi(x - reach, 0), mini(x + reach + 1, cols)):
			var at: int = ny * cols + nx
			if plateau[at] == NONE:
				continue
			var gap: int = (nx - x) * (nx - x) + (ny - y) * (ny - y)
			if gap < least:
				least = gap
				found = plateau[at]
	return found
