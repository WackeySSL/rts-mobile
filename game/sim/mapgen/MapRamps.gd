class_name MapRamps
extends RefCounted
## Ramp placement of the map generator (ADR 0055 section 12 and amendment R8). Holds the authored
## level grid (LOW, RAMP, HIGH) and the water mask, and cuts a straight ramp into each plateau (a
## 4-connected group of derived HIGH cells) that has none. A site is a frame of cells that must be
## LOW or HIGH before, written as `cell * 4 + code`; a ramp is placed with its mirror, and a plateau
## no site fits is flattened. The grids are square. The wide band and the corner wraps of R8 come
## with P693c.

const _LOW_CELL: int = 0
const _HIGH_CELL: int = 1
const _CUT_CELL: int = 2
## N, E, S, W: the way a straight ramp climbs. Class 0 (climbs screen ne or nw) is N and W.
const _DX: Array[int] = [0, 1, 0, -1]
const _DY: Array[int] = [-1, 0, 1, 0]
const _STRAIGHT_CLASS: Array[int] = [0, 1, 1, 0]
const PASSES: int = 4
const NONE: int = -1
const LOG_STRIDE: int = 3

var levels: PackedByteArray = PackedByteArray()
var water: PackedByteArray = PackedByteArray()
## Per placed ramp (its canonical half): shape, class, width.
var ramp_log: PackedInt32Array = PackedInt32Array()
var cols: int = 0
var kind: int = 0
var preset: MapGenPresetDef
var rng: DetRandom
var budget: MapBudget
var _stamp: PackedByteArray = PackedByteArray()
var _keep: PackedByteArray = PackedByteArray()


static func make(
	levels_in: PackedByteArray,
	water_in: PackedByteArray,
	size: int,
	preset_in: MapGenPresetDef,
	rng_in: DetRandom,
	budget_in: MapBudget
) -> MapRamps:
	var out: MapRamps = MapRamps.new()
	out.levels = levels_in
	out.water = water_in
	out.cols = size
	out.kind = preset_in.symmetry
	out.preset = preset_in
	out.rng = rng_in
	out.budget = budget_in
	out._stamp.resize(size * size)
	out._keep.resize(size * size)
	return out


## Cuts the ramps. True when every plateau has one.
func run() -> bool:
	unpinch()
	for _pass: int in PASSES:
		if not budget.charge(cols * cols * 2):
			return false
		var lacking: Array[PackedInt32Array] = _open_plateaus()
		if lacking.is_empty():
			return unpinch() == 0
		for core: PackedInt32Array in lacking:
			if _place(core) == 0:
				_flatten(core)
		unpinch()
	return _open_plateaus().is_empty() and unpinch() == 0


## Lowers one HIGH cell of every two that meet only at a corner (and its partner), until none.
## Returns how many pinches are left (a pinch whose two cells a ramp keeps).
func unpinch() -> int:
	var stuck: int = 0
	for _pass: int in 6:
		var found: int = 0
		stuck = 0
		for y: int in cols - 1:
			for x: int in cols - 1:
				var cell: int = y * cols + x
				var a: int = levels[cell]
				var b: int = levels[cell + 1]
				var c: int = levels[cell + cols]
				var d: int = levels[cell + cols + 1]
				if a == MapRelief.HIGH and d == MapRelief.HIGH and b == 0 and c == 0:
					stuck += 1 - _mend(cell, cell + cols + 1, cell + 1, cell + cols)
					found += 1
				elif b == MapRelief.HIGH and c == MapRelief.HIGH and a == 0 and d == 0:
					stuck += 1 - _mend(cell + 1, cell + cols, cell, cell + cols + 1)
					found += 1
		if found == stuck or not budget.charge(cols * cols):
			break
	return stuck


## Whether a placed ramp's frame needs the cell as it is (the frame and its mirror, kept).
func _kept(cell: int) -> bool:
	return _keep[cell] == 1


## Mends a pinch: lowers one of its two HIGH cells, else (a ramp keeps both) raises one of its two
## LOW cells. 1 when one was changed.
func _mend(high_a: int, high_b: int, low_a: int, low_b: int) -> int:
	for cell: int in [high_a, high_b]:
		if not _kept(cell):
			_write(cell, MapRelief.LOW)
			return 1
	for cell: int in [low_a, low_b]:
		if not _kept(cell) and water[cell] == 0 and not _in_clear(cell):
			_write(cell, MapRelief.HIGH)
			return 1
	return 0


func _write(cell: int, level: int) -> void:
	levels[cell] = level
	levels[MapSym.partner(cell, cols, cols, kind)] = level


## The derived-HIGH groups with no ramp beside them, as cell lists, each pair of mirror groups once
## (the one with the lower first cell).
@warning_ignore("integer_division")
func _open_plateaus() -> Array[PackedInt32Array]:
	var out: Array[PackedInt32Array] = []
	var top: PackedByteArray = MapRelief.derive(levels, cols, cols)
	var seen: PackedByteArray = PackedByteArray()
	seen.resize(cols * cols)
	for start: int in cols * cols:
		if top[start] != MapRelief.HIGH or seen[start] == 1:
			continue
		var cells: PackedInt32Array = PackedInt32Array([start])  # alloc-ok
		var reached: bool = false
		var other_first: int = cols * cols
		var at: int = 0
		seen[start] = 1
		while at < cells.size():
			var cell: int = cells[at]
			at += 1
			other_first = mini(other_first, MapSym.partner(cell, cols, cols, kind))
			for dir: int in 4:
				var nx: int = cell % cols + _DX[dir]
				var ny: int = cell / cols + _DY[dir]
				if nx < 0 or ny < 0 or nx >= cols or ny >= cols:
					continue
				var next: int = ny * cols + nx
				reached = reached or levels[next] == MapRelief.RAMP
				if top[next] == MapRelief.HIGH and seen[next] == 0:
					seen[next] = 1
					cells.append(next)
		if not reached and other_first >= start:
			out.append(cells)
	return out


## Lowers a plateau's cells and the HIGH cells around them (with their mirrors).
@warning_ignore("integer_division")
func _flatten(core: PackedInt32Array) -> void:
	for cell: int in core:
		for dy: int in range(-1, 2):
			for dx: int in range(-1, 2):
				var x: int = cell % cols + dx
				var y: int = cell / cols + dy
				if x >= 0 and y >= 0 and x < cols and y < cols:
					if levels[y * cols + x] == MapRelief.HIGH and not _kept(y * cols + x):
						_write(y * cols + x, MapRelief.LOW)


## Cuts one or two ramps into the plateau `core` (its cells as the ramps' top cells). Returns how
## many were placed (`placed` holds each origin and its mirror's, for the spacing). The width is
## drawn from the narrow band, then shortened while it does not fit.
@warning_ignore("integer_division")
func _place(core: PackedInt32Array) -> int:
	var target: int = 2 if core.size() >= preset.ramp_two_cells else 1
	var placed: PackedInt32Array = PackedInt32Array()
	while placed.size() < 2 * target:
		if not budget.charge(core.size() * 8):
			break
		var site: PackedInt32Array = _scan(core, placed)
		if site[0] == NONE:
			break
		var ox: int = site[1] % cols
		var oy: int = site[1] / cols
		var w: int = rng.range_int(preset.ramp_narrow_min, preset.ramp_narrow_max)
		while w > preset.ramp_narrow_min and not _fits(_straight(site[2], ox, oy, w)):
			w -= 1
		var frame: PackedInt32Array = _straight(site[2], ox, oy, w)
		for entry: int in frame:
			_keep[entry >> 2] = 1
			_keep[MapSym.partner(entry >> 2, cols, cols, kind)] = 1
			if (entry & 3) == _CUT_CELL:
				_write(entry >> 2, MapRelief.RAMP)
		ramp_log.append_array(PackedInt32Array([MapRelief.SHAPE_STRAIGHT, site[3], w]))  # alloc-ok
		placed.append(site[1])
		placed.append(MapSym.partner(site[1], cols, cols, kind))
	return placed.size() / 2


## The best straight site over `core`: its key (NONE when there is none), origin cell, direction and
## class. Class first, then the route score (the foot's Manhattan distance to the map centre), then
## the lower cell index.
@warning_ignore("integer_division")
func _scan(core: PackedInt32Array, placed: PackedInt32Array) -> PackedInt32Array:
	var best: PackedInt32Array = PackedInt32Array([NONE, 0, 0, 0])
	var depth: int = preset.ramp_depth
	for top: int in core:
		for dir: int in 4:
			var ox: int = top % cols - depth * _DX[dir]
			var oy: int = top / cols - depth * _DY[dir]
			if _at(ox, oy) != MapRelief.HIGH or _at(ox - _DX[dir], oy - _DY[dir]) != 0:
				continue
			var cell: int = oy * cols + ox
			var key: int = _key(_STRAIGHT_CLASS[dir], ox - _DX[dir], oy - _DY[dir], cell)
			if (best[0] != NONE and key >= best[0]) or _near(placed, cell):
				continue
			var frame: PackedInt32Array = _straight(dir, ox, oy, preset.ramp_narrow_min)
			if _fits(frame):
				best = PackedInt32Array([key, cell, dir, _STRAIGHT_CLASS[dir]])  # alloc-ok
	return best


## The sort key of a site whose foot is (fx, fy); the foot is on the map (its cell was read).
func _key(cls: int, fx: int, fy: int, cell: int) -> int:
	var score: int = absi(2 * fx - (cols - 1)) + absi(2 * fy - (cols - 1))
	return (cls * 4 * cols + score) * cols * cols + cell


@warning_ignore("integer_division")
func _near(placed: PackedInt32Array, cell: int) -> bool:
	for other: int in placed:
		var dx: int = absi(other % cols - cell % cols)
		var dy: int = absi(other / cols - cell / cols)
		if dx + dy < preset.ramp_spacing:
			return true
	return false


func _at(x: int, y: int) -> int:
	if x < 0 or y < 0 or x >= cols or y >= cols:
		return NONE
	return levels[y * cols + x]


## A straight ramp's frame as `cell * 4 + code`: `ramp_depth` rows of `w` cells to cut, two high
## rows behind them and a high cell on each side of all four rows, and the low foot row. Empty
## when a cell is off the map. (ox, oy) is the foot-most cell of the first column.
func _straight(dir: int, ox: int, oy: int, w: int) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	var depth: int = preset.ramp_depth
	for b: int in range(-1, w + 1):
		for a: int in range(-1, depth + 2):
			if a == -1 and (b < 0 or b >= w):
				continue
			var x: int = ox + a * _DX[dir] + b * absi(_DY[dir])
			var y: int = oy + a * _DY[dir] + b * absi(_DX[dir])
			if x < 0 or y < 0 or x >= cols or y >= cols:
				return PackedInt32Array()  # alloc-ok
			var code: int = _HIGH_CELL
			if a == -1:
				code = _LOW_CELL
			elif a < depth and b >= 0 and b < w:
				code = _CUT_CELL
			out.append((y * cols + x) * 4 + code)
	return out


## Whether every cell of the frame is what it wants (HIGH, or LOW and dry for the foot), no cell
## cut is one a placed ramp keeps, and the frame stays clear of its mirror image.
func _fits(frame: PackedInt32Array) -> bool:
	if frame.is_empty() or not _mirror_free(frame):
		return false
	for entry: int in frame:
		var cell: int = entry >> 2
		var ok: bool = levels[cell] == MapRelief.HIGH
		if (entry & 3) == _LOW_CELL:
			ok = levels[cell] == MapRelief.LOW and water[cell] == 0
		if not ok or ((entry & 3) == _CUT_CELL and _kept(cell)):
			return false
	return true


@warning_ignore("integer_division")
func _in_clear(cell: int) -> bool:
	return MapLandforms.in_clear(preset, cell % cols, cell / cols, cols)


## Whether the frame and its mirror image share no cell (a ramp's mirror is another ramp).
func _mirror_free(frame: PackedInt32Array) -> bool:
	for entry: int in frame:
		_stamp[entry >> 2] = 1
	var free: bool = true
	for entry: int in frame:
		free = free and _stamp[MapSym.partner(entry >> 2, cols, cols, kind)] == 0
	for entry: int in frame:
		_stamp[entry >> 2] = 0
	return free
