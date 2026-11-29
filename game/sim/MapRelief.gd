class_name MapRelief
extends RefCounted
## The height layer of a map (ADR 0055 sections 1 and 2): reading `MapDef.heights`, the validation
## rules, the cliff derivation and the ramp directions. Pure static functions over a MapDef or over
## the byte grids they return, so `WorldLoad`, the generator, the view and the tests share one rule.
## Integers only; runs at load time (the messages are reviewed allocations, `# alloc-ok`).

## The height levels `World.height` holds, one byte per cell. CLIFF is derived, never authored.
const LOW: int = 0
const RAMP: int = 1
const HIGH: int = 2
const CLIFF: int = 3

## `MapDef.symmetry`.
const SYM_HALF_TURN: int = 0
const SYM_TRANSPOSE: int = 1

## The characters of `MapDef.heights`.
const _CHAR_LOW: int = 48  # "0"
const _CHAR_HIGH: int = 49  # "1"
const _CHAR_RAMP: int = 114  # "r"

## A ramp's direction is the way it climbs: towards its high side. -1 = none.
const DIR_NONE: int = -1
const DIR_N: int = 0
const DIR_E: int = 1
const DIR_S: int = 2
const DIR_W: int = 3
const _DX: Array[int] = [0, 1, 0, -1]
const _DY: Array[int] = [-1, 0, 1, 0]
## A corner ramp's direction (ADR 0055 amendment R2): the way its corner square climbs, towards the
## notch, as the diagonal step (-1, -1), (+1, -1), (+1, +1) and (-1, +1). `dir` 4 to 7.
const CORNER_NW: int = 4
const CORNER_NE: int = 5
const CORNER_SE: int = 6
const CORNER_SW: int = 7
const _CORNER_DX: Array[int] = [-1, 1, 1, -1]
const _CORNER_DY: Array[int] = [-1, -1, 1, 1]
## The two arms of each corner, as (the arm that climbs N or S, the arm that climbs E or W).
const _CORNER_NS: Array[int] = [DIR_N, DIR_N, DIR_S, DIR_S]
const _CORNER_EW: Array[int] = [DIR_W, DIR_E, DIR_E, DIR_W]

## What a ramp component is: not a ramp shape at all, a rectangle (straight), or an L (corner).
const SHAPE_NONE: int = 0
const SHAPE_STRAIGHT: int = 1
const SHAPE_CORNER: int = 2

## The ints per ramp in `ramps()`: column and row of the top-left cell, width and height of the
## bounding box, the direction, the shape and the depth (the cells climbed: a straight ramp's
## length, a corner's equal band thickness D; 0 when there is none).
const RAMP_STRIDE: int = 7

## The terrains that may stand only on a LOW cell (ADR 0055 section 2), by id.
const LOW_ONLY: Array[StringName] = [&"rock", &"water", &"ore", &"bridge"]
## Foot is the class a walker needs on high ground.
const _FOOT: int = 0


## The authored level of each cell of `map` (LOW, RAMP or HIGH), `cols * rows` bytes. Empty
## `heights`, or a cell the layer does not reach, is LOW. An unknown character is read as LOW
## (`problems` reports it).
static func levels(map: MapDef) -> PackedByteArray:
	var size: Vector2i = map.size_tiles()
	var out: PackedByteArray = PackedByteArray()
	out.resize(size.x * size.y)
	for y: int in mini(map.heights.size(), size.y):
		var line: String = map.heights[y]
		for x: int in mini(len(line), size.x):
			var char: int = line.unicode_at(x)
			if char == _CHAR_HIGH:
				out[y * size.x + x] = HIGH
			elif char == _CHAR_RAMP:
				out[y * size.x + x] = RAMP
	return out


## `levels` with the cliffs: a HIGH cell with a LOW cell among its 8 neighbours becomes CLIFF. A
## RAMP is not low, so it does not make a cliff. A neighbour outside the map is not low. A ridge one
## or two cells wide is all CLIFF.
static func derive(levels_in: PackedByteArray, cols: int, rows: int) -> PackedByteArray:
	var out: PackedByteArray = levels_in.duplicate()
	for y: int in rows:
		for x: int in cols:
			if levels_in[y * cols + x] != HIGH:
				continue
			for ny: int in range(maxi(y - 1, 0), mini(y + 2, rows)):
				for nx: int in range(maxi(x - 1, 0), mini(x + 2, cols)):
					if levels_in[ny * cols + nx] == LOW:
						out[y * cols + x] = CLIFF
	return out


## Every 4-connected group of RAMP cells in `levels_in`, in row-major order of its first cell, as
## `RAMP_STRIDE` ints each (see there). A rectangle is SHAPE_STRAIGHT; its direction is the side of
## the box whose neighbours are all HIGH while the opposite side's are all LOW, DIR_NONE when no
## single side fits (a 2 x 2 ramp with two readings, say). A box minus one corner rectangle (the
## notch) is SHAPE_CORNER; its direction is CORNER_NW to CORNER_SW when the notch is all HIGH and
## the cells beyond its two outer sides and the outer corner are LOW, DIR_NONE otherwise; its depth
## is the thickness of its two bands when they are equal, else 0. Any other group is SHAPE_NONE.
@warning_ignore("integer_division")
static func ramps(levels_in: PackedByteArray, cols: int, rows: int) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	var seen: PackedByteArray = PackedByteArray()
	seen.resize(cols * rows)
	var stack: PackedInt32Array = PackedInt32Array()
	for start: int in cols * rows:
		if levels_in[start] != RAMP or seen[start] == 1:
			continue
		var min_x: int = cols
		var min_y: int = rows
		var max_x: int = -1
		var max_y: int = -1
		var count: int = 0
		seen[start] = 1
		stack.append(start)
		while not stack.is_empty():
			var cell: int = stack[stack.size() - 1]
			stack.remove_at(stack.size() - 1)
			var cx: int = cell % cols
			var cy: int = cell / cols
			count += 1
			min_x = mini(min_x, cx)
			max_x = maxi(max_x, cx)
			min_y = mini(min_y, cy)
			max_y = maxi(max_y, cy)
			for dir: int in 4:
				var nx: int = cx + _DX[dir]
				var ny: int = cy + _DY[dir]
				if nx < 0 or ny < 0 or nx >= cols or ny >= rows:
					continue
				var next: int = ny * cols + nx
				if levels_in[next] == RAMP and seen[next] == 0:
					seen[next] = 1
					stack.append(next)
		var width: int = max_x - min_x + 1
		var height: int = max_y - min_y + 1
		var kind: int = SHAPE_NONE
		var dir: int = DIR_NONE
		var depth: int = 0
		if width * height == count:
			kind = SHAPE_STRAIGHT
			dir = _direction(levels_in, cols, rows, min_x, min_y, width, height)
			if dir != DIR_NONE:
				depth = height if dir % 2 == 0 else width
		else:
			var notch: Vector2i = _notch(levels_in, cols, min_x, min_y, width, height, count)
			if notch.x > 0:
				kind = SHAPE_CORNER
				dir = _corner_direction(levels_in, cols, rows, min_x, min_y, width, height, notch)
				if width - notch.x == height - notch.y:
					depth = width - notch.x
		out.append(min_x)
		out.append(min_y)
		out.append(width)
		out.append(height)
		out.append(dir)
		out.append(kind)
		out.append(depth)
	return out


## The two arm directions of a corner ramp direction (`CORNER_NW` to `CORNER_SW`) as a Vector2i:
## x is the arm that climbs N or S, y the arm that climbs E or W (`CORNER_NW` -> N and W). Both are
## DIR_NONE for any other value.
static func corner_arms(corner: int) -> Vector2i:
	if corner < CORNER_NW or corner > CORNER_SW:
		return Vector2i(DIR_NONE, DIR_NONE)
	return Vector2i(_CORNER_NS[corner - CORNER_NW], _CORNER_EW[corner - CORNER_NW])


## The size (columns, rows) of the notch when the component is its box minus exactly one corner
## rectangle, else (0, 0). The box's corners say which: one is not RAMP, the other three are.
static func _notch(
	levels_in: PackedByteArray, cols: int, x0: int, y0: int, w: int, h: int, count: int
) -> Vector2i:
	var found: int = -1
	for corner: int in 4:
		var x: int = x0 if _CORNER_DX[corner] < 0 else x0 + w - 1
		var y: int = y0 if _CORNER_DY[corner] < 0 else y0 + h - 1
		if levels_in[y * cols + x] != RAMP:
			if found != -1:
				return Vector2i.ZERO
			found = corner
	if found == -1:
		return Vector2i.ZERO
	var step_x: int = 1 if _CORNER_DX[found] < 0 else -1
	var step_y: int = 1 if _CORNER_DY[found] < 0 else -1
	var from_x: int = x0 if step_x > 0 else x0 + w - 1
	var from_y: int = y0 if step_y > 0 else y0 + h - 1
	var nw: int = 0
	while nw < w and levels_in[from_y * cols + from_x + nw * step_x] != RAMP:
		nw += 1
	var nh: int = 0
	while nh < h and levels_in[(from_y + nh * step_y) * cols + from_x] != RAMP:
		nh += 1
	if nw >= w or nh >= h or count != w * h - nw * nh:
		return Vector2i.ZERO
	# Every cell of the box is RAMP outside the notch and not inside it.
	for dy: int in h:
		for dx: int in w:
			var inside: bool = absi(x0 + dx - from_x) < nw and absi(y0 + dy - from_y) < nh
			if (levels_in[(y0 + dy) * cols + x0 + dx] == RAMP) == inside:
				return Vector2i.ZERO
	return Vector2i(nw, nh)


## The corner direction of an L component, DIR_NONE unless its notch is all HIGH and the cells just
## beyond the box on its two outer sides and the cell diagonally beyond the outer corner are inside
## the map and LOW (ADR 0055 amendment R3 check 2).
static func _corner_direction(
	levels_in: PackedByteArray,
	cols: int,
	rows: int,
	x0: int,
	y0: int,
	w: int,
	h: int,
	notch: Vector2i
) -> int:
	var found: int = DIR_NONE
	for corner: int in 4:
		var sx: int = _CORNER_DX[corner]
		var sy: int = _CORNER_DY[corner]
		var x: int = x0 if sx < 0 else x0 + w - 1
		var y: int = y0 if sy < 0 else y0 + h - 1
		if levels_in[y * cols + x] == RAMP:
			continue
		found = CORNER_NW + corner
		for dy: int in notch.y:
			for dx: int in notch.x:
				if levels_in[(y - dy * sy) * cols + x - dx * sx] != HIGH:
					return DIR_NONE
		# The outer sides: the column just beyond the box on the notch's opposite side, and the row.
		var out_x: int = x0 + w if sx < 0 else x0 - 1
		var out_y: int = y0 + h if sy < 0 else y0 - 1
		for i: int in h:
			if not _is_level(levels_in, cols, rows, out_x, y0 + i, LOW):
				return DIR_NONE
		for i: int in w:
			if not _is_level(levels_in, cols, rows, x0 + i, out_y, LOW):
				return DIR_NONE
		if not _is_level(levels_in, cols, rows, out_x, out_y, LOW):
			return DIR_NONE
	return found


static func _is_level(
	levels_in: PackedByteArray, cols: int, rows: int, x: int, y: int, level: int
) -> bool:
	return x >= 0 and y >= 0 and x < cols and y < rows and levels_in[y * cols + x] == level


## The one direction whose high side (the cells beyond the box, across its width) is all HIGH and
## whose opposite side is all LOW, or DIR_NONE when no direction or more than one fits.
static func _direction(
	levels_in: PackedByteArray, cols: int, rows: int, x0: int, y0: int, w: int, h: int
) -> int:
	var found: int = DIR_NONE
	for dir: int in 4:
		var opposite: int = (dir + 2) % 4
		if (
			_side_is(levels_in, cols, rows, x0, y0, w, h, dir, HIGH)
			and _side_is(levels_in, cols, rows, x0, y0, w, h, opposite, LOW)
		):
			if found != DIR_NONE:
				return DIR_NONE
			found = dir
	return found


## Whether every cell just beyond the box on side `dir` is inside the map and `level`.
static func _side_is(
	levels_in: PackedByteArray,
	cols: int,
	rows: int,
	x0: int,
	y0: int,
	w: int,
	h: int,
	dir: int,
	level: int
) -> bool:
	var vertical: bool = dir % 2 == 0
	var across: int = w if vertical else h
	for i: int in across:
		var x: int = x0 + (i if vertical else (w if dir == DIR_E else -1))
		var y: int = y0 + ((-1 if dir == DIR_N else h) if vertical else i)
		if x < 0 or y < 0 or x >= cols or y >= rows or levels_in[y * cols + x] != level:
			return false
	return true


## One text per problem, empty when the height layer of `map` is valid (ADR 0055 section 2). The
## caller (`MapDef.validate`) has checked the rows and the terrain set. `rules` gives the ramp
## width and length (null = RulesDef's defaults); `starts` are the cells of building footprints for
## the ring 1 rule. In order: the symmetry; the layer's size and characters (any of these ends the
## list); a LOW-only terrain on a raised cell; each ramp (a rectangle with one high and one low
## side, 2 to 8 across and at most 2 long, or a corner L cut into a plateau, equally deep within the
## rules with arms 3 to 8 long; on open ground, with walkable high ground at its top); a walkable
## high component with no ramp; a diagonal pinch; an ore or start cell in ring 1 behind a raised
## cell.
static func problems(map: MapDef, rules: RulesDef, starts: PackedInt32Array) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if map.symmetry != SYM_HALF_TURN and map.symmetry != SYM_TRANSPOSE:
		out.append("symmetry %d is unknown" % map.symmetry)  # alloc-ok
	var size: Vector2i = map.size_tiles()
	var shape: PackedStringArray = _shape_problems(map, size)
	if not shape.is_empty():
		out.append_array(shape)
		return out
	if map.heights.is_empty() and not map.relief:
		return out
	var rule: RulesDef = rules if rules != null else RulesDef.new()
	var low: PackedByteArray = levels(map)
	var top: PackedByteArray = derive(low, size.x, size.y)
	var at: Array[TerrainDef] = _terrain_at(map, size)
	out.append_array(_low_only_problems(low, at, size.x))
	out.append_array(_ramp_problems(low, top, at, size, rule))
	out.append_array(_plateau_problems(low, top, at, size))
	out.append_array(_pinch_problems(low, size))
	out.append_array(_ring_problems(low, at, size, starts))
	return out


## The layer's size (as many rows as `rows`, each as long) and its characters.
static func _shape_problems(map: MapDef, size: Vector2i) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if map.heights.is_empty():
		return out
	if map.heights.size() != size.y:
		out.append("heights has %d rows, expected %d" % [map.heights.size(), size.y])  # alloc-ok
		return out
	for y: int in size.y:
		var line: String = map.heights[y]
		if len(line) != size.x:
			out.append("heights row %d has %d tiles, expected %d" % [y, len(line), size.x])  # alloc-ok
			continue
		for x: int in size.x:
			var char: int = line.unicode_at(x)
			if char != _CHAR_LOW and char != _CHAR_HIGH and char != _CHAR_RAMP:
				out.append("heights row %d column %d: unknown character '%s'" % [y, x, line[x]])  # alloc-ok
				break
	return out


## The terrain definition of every cell of the rows.
static func _terrain_at(map: MapDef, size: Vector2i) -> Array[TerrainDef]:
	var by_symbol: Dictionary[int, TerrainDef] = {}
	for def: TerrainDef in map.terrain.terrains:
		by_symbol[def.symbol.unicode_at(0)] = def
	var out: Array[TerrainDef] = []
	for y: int in size.y:
		for x: int in size.x:
			out.append(by_symbol[map.rows[y].unicode_at(x)])
	return out


@warning_ignore("integer_division")
static func _low_only_problems(
	low: PackedByteArray, at: Array[TerrainDef], cols: int
) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for cell: int in low.size():
		if low[cell] != LOW and LOW_ONLY.has(at[cell].id):
			var spot: String = "column %d row %d" % [cell % cols, cell / cols]  # alloc-ok
			var where: String = String(at[cell].id) + " at " + spot
			out.append(where + " is on a raised cell")
	return out


@warning_ignore("integer_division")
static func _ramp_problems(
	low: PackedByteArray,
	top: PackedByteArray,
	at: Array[TerrainDef],
	size: Vector2i,
	rule: RulesDef
) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var list: PackedInt32Array = ramps(low, size.x, size.y)
	for i: int in list.size() / RAMP_STRIDE:
		var x0: int = list[i * RAMP_STRIDE]
		var y0: int = list[i * RAMP_STRIDE + 1]
		var w: int = list[i * RAMP_STRIDE + 2]
		var h: int = list[i * RAMP_STRIDE + 3]
		var dir: int = list[i * RAMP_STRIDE + 4]
		var kind: int = list[i * RAMP_STRIDE + 5]
		var depth: int = list[i * RAMP_STRIDE + 6]
		var tag: String = "ramp at column %d row %d" % [x0, y0]  # alloc-ok
		if kind == SHAPE_NONE:
			out.append("%s is not a filled rectangle" % tag)  # alloc-ok
			continue
		if dir == DIR_NONE:
			if kind == SHAPE_CORNER:
				out.append("%s is a corner that is not cut into a plateau" % tag)  # alloc-ok
			else:
				out.append("%s has no single high side opposite a low side" % tag)  # alloc-ok
			continue
		if kind == SHAPE_CORNER:
			var corner: PackedStringArray = _corner_problems(tag, w, h, depth, rule)
			out.append_array(corner)
			if depth == 0:
				continue
		else:
			var across: int = w if dir % 2 == 0 else h
			if across < rule.ramp_width_min or across > rule.ramp_width_max:
				var span: String = "%d to %d" % [rule.ramp_width_min, rule.ramp_width_max]  # alloc-ok
				out.append("%s is %d across, expected %s" % [tag, across, span])  # alloc-ok
			if depth > rule.ramp_length_max:
				var limit: int = rule.ramp_length_max
				out.append("%s is %d long, expected at most %d" % [tag, depth, limit])  # alloc-ok
		if _ramp_blocked(low, at, size, x0, y0, w, h):
			out.append("%s is on blocked ground" % tag)  # alloc-ok
		elif not _top_is_walkable(top, at, size, x0, y0, w, h, dir, depth):
			out.append("%s has no walkable high ground at its top" % tag)  # alloc-ok
	return out


## The depth and arm length problems of a corner (ADR 0055 amendment R3 check 3). `depth` is 0
## when the two bands differ. The arms are the box's width and height, the corner square included.
static func _corner_problems(
	tag: String, w: int, h: int, depth: int, rule: RulesDef
) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if depth == 0:
		out.append("%s is a corner whose two bands differ in depth" % tag)  # alloc-ok
		return out
	if depth < rule.ramp_corner_depth_min or depth > rule.ramp_length_max:
		var span: String = "%d to %d" % [rule.ramp_corner_depth_min, rule.ramp_length_max]  # alloc-ok
		out.append("%s is a corner %d deep, expected %s" % [tag, depth, span])  # alloc-ok
	var shortest: int = maxi(rule.ramp_width_min, depth + 1)
	for arm: int in [w, h]:
		if arm < shortest or arm > rule.ramp_width_max:
			var span: String = "%d to %d" % [shortest, rule.ramp_width_max]  # alloc-ok
			out.append("%s has a corner arm %d long, expected %s" % [tag, arm, span])  # alloc-ok
	return out


## Whether any RAMP cell of the box costs 0 for any ground class (a corner's notch is a plateau).
static func _ramp_blocked(
	low: PackedByteArray, at: Array[TerrainDef], size: Vector2i, x0: int, y0: int, w: int, h: int
) -> bool:
	for y: int in range(y0, y0 + h):
		for x: int in range(x0, x0 + w):
			if low[y * size.x + x] != RAMP:
				continue
			for cost: int in at[y * size.x + x].cost:
				if cost == 0:
					return true
	return false


## Whether a cell just beyond the high side of the box is HIGH (not CLIFF) and walkable on foot.
## A corner's top is the one notch cell diagonally next to its inner corner (ADR 0055 amendment R3).
static func _top_is_walkable(
	top: PackedByteArray,
	at: Array[TerrainDef],
	size: Vector2i,
	x0: int,
	y0: int,
	w: int,
	h: int,
	dir: int,
	depth: int
) -> bool:
	if dir >= CORNER_NW:
		return _corner_top_is_walkable(top, at, size, x0, y0, w, h, dir, depth)
	var vertical: bool = dir % 2 == 0
	for i: int in w if vertical else h:
		var x: int = x0 + (i if vertical else (w if dir == DIR_E else -1))
		var y: int = y0 + ((-1 if dir == DIR_N else h) if vertical else i)
		var cell: int = y * size.x + x
		if top[cell] == HIGH and at[cell].cost[_FOOT] > 0:
			return true
	return false


## The top cell T of a corner of depth `depth`: the notch cell next to the corner square's inner
## cell, HIGH (not CLIFF) after `derive` and walkable on foot (ADR 0055 amendment R3 check 4).
static func _corner_top_is_walkable(
	top: PackedByteArray,
	at: Array[TerrainDef],
	size: Vector2i,
	x0: int,
	y0: int,
	w: int,
	h: int,
	dir: int,
	depth: int
) -> bool:
	var corner: int = dir - CORNER_NW
	var x: int = x0 + w - depth - 1 if _CORNER_DX[corner] < 0 else x0 + depth
	var y: int = y0 + h - depth - 1 if _CORNER_DY[corner] < 0 else y0 + depth
	var cell: int = y * size.x + x
	return top[cell] == HIGH and at[cell].cost[_FOOT] > 0


## Every group of walkable HIGH cells (4-connected, not CLIFF, foot cost above 0) must have a cell
## beside a RAMP cell.
@warning_ignore("integer_division")
static func _plateau_problems(
	low: PackedByteArray, top: PackedByteArray, at: Array[TerrainDef], size: Vector2i
) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var seen: PackedByteArray = PackedByteArray()
	seen.resize(top.size())
	var stack: PackedInt32Array = PackedInt32Array()
	for start: int in top.size():
		if top[start] != HIGH or at[start].cost[_FOOT] == 0 or seen[start] == 1:
			continue
		var reached: bool = false
		seen[start] = 1
		stack.append(start)
		while not stack.is_empty():
			var cell: int = stack[stack.size() - 1]
			stack.remove_at(stack.size() - 1)
			var cx: int = cell % size.x
			var cy: int = cell / size.x
			for dir: int in 4:
				var nx: int = cx + _DX[dir]
				var ny: int = cy + _DY[dir]
				if nx < 0 or ny < 0 or nx >= size.x or ny >= size.y:
					continue
				var next: int = ny * size.x + nx
				reached = reached or low[next] == RAMP
				if top[next] == HIGH and at[next].cost[_FOOT] > 0 and seen[next] == 0:
					seen[next] = 1
					stack.append(next)
		if not reached:
			var first: String = "column %d row %d" % [start % size.x, start / size.x]  # alloc-ok
			out.append("high ground at " + first + " has no ramp")
	return out


## Two HIGH cells that meet only at a corner, the other two cells of that 2 x 2 being LOW.
static func _pinch_problems(low: PackedByteArray, size: Vector2i) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var cols: int = size.x
	for y: int in size.y - 1:
		for x: int in cols - 1:
			var a: int = low[y * cols + x]
			var b: int = low[y * cols + x + 1]
			var c: int = low[(y + 1) * cols + x]
			var d: int = low[(y + 1) * cols + x + 1]
			if (
				(a == HIGH and d == HIGH and b == LOW and c == LOW)
				or (b == HIGH and c == HIGH and a == LOW and d == LOW)
			):
				out.append("high ground touches only at a corner at column %d row %d" % [x, y])  # alloc-ok
	return out


## Ring 1 behind a raised cell (c, r) is (c - 1, r), (c, r - 1) and (c - 1, r - 1) (ADR 0053 A1): no
## ore cell and no cell of `starts` may stand there. Raised = rock or any level above LOW.
@warning_ignore("integer_division")
static func _ring_problems(
	low: PackedByteArray, at: Array[TerrainDef], size: Vector2i, starts: PackedInt32Array
) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var watched: PackedInt32Array = starts.duplicate()
	for cell: int in low.size():
		if at[cell].id == World.ORE_ID:
			watched.append(cell)
	for cell: int in watched:
		var x: int = cell % size.x
		var y: int = cell / size.x
		if (
			_raised(low, at, size, x + 1, y)
			or _raised(low, at, size, x, y + 1)
			or _raised(low, at, size, x + 1, y + 1)
		):
			out.append("column %d row %d is in ring 1 behind a raised cell" % [x, y])  # alloc-ok
	return out


static func _raised(
	low: PackedByteArray, at: Array[TerrainDef], size: Vector2i, x: int, y: int
) -> bool:
	if x >= size.x or y >= size.y:
		return false
	var cell: int = y * size.x + x
	return low[cell] != LOW or at[cell].id == &"rock"
