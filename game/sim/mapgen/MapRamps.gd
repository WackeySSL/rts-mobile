class_name MapRamps
extends RefCounted
## Ramp placement of the map generator (ADR 0055 section 12, amendment R2 and R8). Holds the
## authored level grid (LOW, RAMP, HIGH) and the water mask, and cuts a straight ramp or a corner
## wrap into each plateau (a 4-connected group of derived HIGH cells) that has none. A site is a
## frame of cells that must be LOW or HIGH before, written as `cell * 4 + code`; a corner's frame
## may first be straightened (`ramp_fix` cells at most). A ramp is placed with its mirror, and a
## plateau no site fits is flattened. The grids are square.

const _LOW_CELL: int = 0
const _HIGH_CELL: int = 1
const _CUT_CELL: int = 2
## N, E, S, W: the way a straight ramp climbs. Class 0 (climbs screen ne or nw) is N and W.
const _DX: Array[int] = [0, 1, 0, -1]
const _DY: Array[int] = [-1, 0, 1, 0]
const _STRAIGHT_CLASS: Array[int] = [0, 1, 1, 0]
## The corners in `MapRelief`'s order (n, e, s, w): the way the corner square climbs, the preset's
## bit and the class (s is class 2).
const _CORNER_DX: Array[int] = [-1, 1, 1, -1]
const _CORNER_DY: Array[int] = [-1, -1, 1, 1]
const _CORNER_BIT: Array[int] = [1, 2, 8, 4]
const _CORNER_CLASS: Array[int] = [0, 1, 2, 1]
## Cell visits charged per plateau cell and scan (the frames tried are about 40 cells each).
const SCAN_COST: int = 40
const PASSES: int = 4
const NONE: int = -1
const LOG_STRIDE: int = 3

var levels: PackedByteArray = PackedByteArray()
var water: PackedByteArray = PackedByteArray()
## Per placed ramp (its canonical half): shape, class, width (the longer arm of a corner).
var ramp_log: PackedInt32Array = PackedInt32Array()
var cols: int = 0
var kind: int = 0
var preset: MapGenPresetDef
var rng: DetRandom
var budget: MapBudget
var _stamp: PackedByteArray = PackedByteArray()
var _keep: PackedByteArray = PackedByteArray()
var _pending: PackedInt32Array = PackedInt32Array([0, 0, 0])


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


## The cells the placed ramps' frames keep, 1 each (and their mirrors).
func kept() -> PackedByteArray:
	return _keep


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
## many were placed (`placed` holds each origin and its mirror's, for the spacing). Per site, in
## this order from the stream: corner or straight (only when both exist in the best class), narrow
## or wide, the width.
@warning_ignore("integer_division")
func _place(core: PackedInt32Array) -> int:
	var target: int = 2 if core.size() >= preset.ramp_two_cells else 1
	var placed: PackedInt32Array = PackedInt32Array()
	while placed.size() < 2 * target:
		if not budget.charge(core.size() * SCAN_COST):
			break
		var site: PackedInt32Array = _scan(core, placed)
		var has_straight: bool = site[0] != NONE
		var has_corner: bool = site[4] != NONE
		if not has_straight and not has_corner:
			break
		var corner: bool = has_corner
		if has_straight and has_corner:
			var best: int = mini(site[3], site[7])
			corner = site[7] == best
			if corner and site[3] == best:
				corner = rng.next_int(100) < preset.ramp_corner_percent
		var frame: PackedInt32Array = _corner_frame(site) if corner else _straight_frame(site)
		var origin: int = site[5] if corner else site[1]
		_straighten(frame)
		for entry: int in frame:
			_keep[entry >> 2] = 1
			_keep[MapSym.partner(entry >> 2, cols, cols, kind)] = 1
		for entry: int in frame:
			if (entry & 3) == _CUT_CELL:
				_write(entry >> 2, MapRelief.RAMP)
		ramp_log.append_array(_pending)
		placed.append(origin)
		placed.append(MapSym.partner(origin, cols, cols, kind))
	return placed.size() / 2


## The best straight site and the best corner site over `core`: eight ints, each kind's key (NONE
## when there is none), origin cell, direction (or corner index) and class. Class first, then the
## route score (the foot's Manhattan distance to the map centre), then the lower cell index.
@warning_ignore("integer_division")
func _scan(core: PackedInt32Array, placed: PackedInt32Array) -> PackedInt32Array:
	var best: PackedInt32Array = PackedInt32Array([NONE, 0, 0, 0, NONE, 0, 0, 0])
	var depth: int = preset.ramp_depth
	for top: int in core:
		var tx: int = top % cols
		var ty: int = top / cols
		for dir: int in 4:
			var ox: int = tx - depth * _DX[dir]
			var oy: int = ty - depth * _DY[dir]
			if _at(ox, oy) != MapRelief.HIGH or _at(ox - _DX[dir], oy - _DY[dir]) != 0:
				continue
			var cell: int = oy * cols + ox
			var key: int = _key(_STRAIGHT_CLASS[dir], ox - _DX[dir], oy - _DY[dir], cell)
			if (best[0] != NONE and key >= best[0]) or _near(placed, cell):
				continue
			if _fixable(_straight(dir, ox, oy, preset.ramp_narrow_min), 0):
				best[0] = key
				best[1] = cell
				best[2] = dir
				best[3] = _STRAIGHT_CLASS[dir]
		if preset.ramp_corner_percent == 0:
			continue
		for idx: int in 4:
			if (preset.ramp_corner_climbs & _CORNER_BIT[idx]) == 0:
				continue
			var cx: int = tx - depth * _CORNER_DX[idx]
			var cy: int = ty - depth * _CORNER_DY[idx]
			var foot_x: int = cx - _CORNER_DX[idx]
			var foot_y: int = cy - _CORNER_DY[idx]
			if _at(cx, cy) != MapRelief.HIGH or _at(foot_x, cy) != 0 or _at(cx, foot_y) != 0:
				continue
			var corner: int = cy * cols + cx
			var ckey: int = _key(_CORNER_CLASS[idx], foot_x, foot_y, corner)
			if (best[4] != NONE and ckey >= best[4]) or _near(placed, corner):
				continue
			var arm: int = preset.ramp_corner_arm_min
			if _fixable(_corner(idx, cx, cy, arm, arm), preset.ramp_fix):
				best[4] = ckey
				best[5] = corner
				best[6] = idx
				best[7] = _CORNER_CLASS[idx]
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


## How many cells of the frame must change to fit it, or -1 when it cannot: a RAMP cell, water
## where low ground is wanted, a cell in a start corner, a cell a placed ramp keeps (a cut onto a
## kept cell would merge two ramps), or a cell off what the frame wants and held.
func _cost(frame: PackedInt32Array) -> int:
	if frame.is_empty():
		return -1
	var cost: int = 0
	for entry: int in frame:
		var cell: int = entry >> 2
		var want: int = MapRelief.LOW if (entry & 3) == _LOW_CELL else MapRelief.HIGH
		if (entry & 3) == _CUT_CELL and _kept(cell):
			return -1
		if levels[cell] == want and (want == MapRelief.HIGH or water[cell] == 0):
			continue
		var wet: bool = want == MapRelief.LOW and water[cell] == 1
		var held: bool = levels[cell] == MapRelief.RAMP or _kept(cell)
		var dry: bool = want == MapRelief.LOW or (water[cell] == 0 and not _in_clear(cell))
		if wet or held or not dry:
			return -1
		cost += 1
	return cost


## Whether the frame fits after at most `fix` changes and stays clear of its mirror image.
func _fixable(frame: PackedInt32Array, fix: int) -> bool:
	var cost: int = _cost(frame)
	return cost >= 0 and cost <= fix and _mirror_free(frame)


## Sets the frame's cells to what it wants: HIGH where it needs plateau, LOW outside.
func _straighten(frame: PackedInt32Array) -> void:
	for entry: int in frame:
		var cell: int = entry >> 2
		var want: int = MapRelief.LOW if (entry & 3) == _LOW_CELL else MapRelief.HIGH
		if levels[cell] != want:
			_write(cell, want)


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


## The frame of the site's straight ramp: the wide or the narrow band, then the width in it, cut
## shorter while it does not fit (`_pending` gets the log row).
@warning_ignore("integer_division")
func _straight_frame(site: PackedInt32Array) -> PackedInt32Array:
	var dir: int = site[2]
	var wide: bool = rng.next_int(100) < preset.ramp_wide_percent
	var lo: int = preset.ramp_wide_min if wide else preset.ramp_narrow_min
	var hi: int = preset.ramp_wide_max if wide else preset.ramp_narrow_max
	var w: int = rng.range_int(lo, hi)
	var ox: int = site[1] % cols
	var oy: int = site[1] / cols
	while w > preset.ramp_narrow_min and not _fixable(_straight(dir, ox, oy, w), preset.ramp_fix):
		w -= 1
	_pending = PackedInt32Array([MapRelief.SHAPE_STRAIGHT, _STRAIGHT_CLASS[dir], w])  # alloc-ok
	return _straight(dir, ox, oy, w)


## The frame of the site's corner: each arm drawn in the preset's band, the longer one cut shorter
## while the frame does not fit.
@warning_ignore("integer_division")
func _corner_frame(site: PackedInt32Array) -> PackedInt32Array:
	var idx: int = site[6]
	var aw: int = rng.range_int(preset.ramp_corner_arm_min, preset.ramp_corner_arm_max)
	var ah: int = rng.range_int(preset.ramp_corner_arm_min, preset.ramp_corner_arm_max)
	var ox: int = site[5] % cols
	var oy: int = site[5] / cols
	while not _fixable(_corner(idx, ox, oy, aw, ah), preset.ramp_fix):
		if aw >= ah and aw > preset.ramp_corner_arm_min:
			aw -= 1
		elif ah > preset.ramp_corner_arm_min:
			ah -= 1
		else:
			break
	_pending = PackedInt32Array([MapRelief.SHAPE_CORNER, _CORNER_CLASS[idx], maxi(aw, ah)])  # alloc-ok
	return _corner(idx, ox, oy, aw, ah)


## A corner's frame (R2): the box of `aw` by `ah` cells from the outer corner cell (ox, oy) towards
## the notch, its two bands `ramp_depth` thick cut, the notch and one more ring behind it high
## (the diagonal cell behind the top cell included), and the cells beyond the two outer sides low.
func _corner(idx: int, ox: int, oy: int, aw: int, ah: int) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	var depth: int = preset.ramp_depth
	for v: int in range(-1, ah + 1):
		for u: int in range(-1, aw + 1):
			if (u == aw and v == -1) or (u == -1 and v == ah):
				continue
			var x: int = ox + _CORNER_DX[idx] * u
			var y: int = oy + _CORNER_DY[idx] * v
			if x < 0 or y < 0 or x >= cols or y >= cols:
				return PackedInt32Array()  # alloc-ok
			var code: int = _HIGH_CELL
			if u == -1 or v == -1:
				code = _LOW_CELL
			elif u < aw and v < ah and (u < depth or v < depth):
				code = _CUT_CELL
			out.append((y * cols + x) * 4 + code)
	return out
