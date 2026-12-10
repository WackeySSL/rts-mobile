class_name MapOutline
extends RefCounted
## Natural outlines (ADR 0055 amendment P694c, rules O1-O6): water and raised ground lose their
## straight runs, long staircases and square corners, and every cell ends in one of the 37 exact
## edge patterns (base, 4 inner, 16 side, 16 outer: the kit's 13 keys). Integers only and no new
## draw: the choices read the symmetric noise field the core already drew. Only the canonical half
## is visited and every change is written with its partner, so both halves stay exact images. A
## change is taken only when its cells may change (not a ramp frame or the cell beside one, water
## only on dry low ground), it keeps low ground and plateau tops whole, and it adds no cell outside
## the 37 patterns to its 3 x 3 windows. What it cannot fix is counted in `misses`, never refused.

@warning_ignore_start("integer_division")

## Neighbour bits as `TerrainKit`: edges ne, se, sw, nw (bits 0-3), diagonals n, e, s, w (4-7).
const EDGE_NAMES: Array[String] = ["ne", "se", "sw", "nw"]
const DIAG_NAMES: Array[String] = ["n", "e", "s", "w"]
const _EDGE: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
const _DIAG: Array[Vector2i] = [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1)]
## The two edges that meet at each diagonal.
const _CORNER: Array[Vector2i] = [Vector2i(3, 0), Vector2i(0, 1), Vector2i(1, 2), Vector2i(2, 3)]
## The 8 cells round a cell, in order, and the 16 cells two steps off it.
const _RING: Array[Vector2i] = [
	Vector2i(0, -1),
	Vector2i(1, -1),
	Vector2i(1, 0),
	Vector2i(1, 1),
	Vector2i(0, 1),
	Vector2i(-1, 1),
	Vector2i(-1, 0),
	Vector2i(-1, -1)
]
const _FAR: Array[Vector2i] = [
	Vector2i(-2, -2),
	Vector2i(-1, -2),
	Vector2i(0, -2),
	Vector2i(1, -2),
	Vector2i(2, -2),
	Vector2i(2, -1),
	Vector2i(2, 0),
	Vector2i(2, 1),
	Vector2i(2, 2),
	Vector2i(1, 2),
	Vector2i(0, 2),
	Vector2i(-1, 2),
	Vector2i(-2, 2),
	Vector2i(-2, 1),
	Vector2i(-2, 0),
	Vector2i(-2, -1)
]

## The shifts from the middle of a staircase that a break tries, the 3 x 3 window and the four 2 x 2
## blocks that hold a cell.
const _SHIFTS: Array[int] = [0, 1, -1, 2, -2]
const _WINDOW: Array[Vector2i] = [
	Vector2i(0, -1),
	Vector2i(1, -1),
	Vector2i(1, 0),
	Vector2i(1, 1),
	Vector2i(0, 1),
	Vector2i(-1, 1),
	Vector2i(-1, 0),
	Vector2i(-1, -1),
	Vector2i.ZERO
]
## The blobs rock growth lays, every cell of each in the 37 patterns: a 4 x 4 square without its
## corners (no square turn), then a 2 x 2 block (the fallback; its corners are square turns).
const _ROUND: Array[Vector2i] = [
	Vector2i(1, 0),
	Vector2i(2, 0),
	Vector2i(0, 1),
	Vector2i(1, 1),
	Vector2i(2, 1),
	Vector2i(3, 1),
	Vector2i(0, 2),
	Vector2i(1, 2),
	Vector2i(2, 2),
	Vector2i(3, 2),
	Vector2i(1, 3),
	Vector2i(2, 3)
]
const _SQUARE: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]
const _BLOCKS: Array[Vector2i] = [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i.ZERO]

var size: int = 0
var levels: PackedByteArray = PackedByteArray()
var water: PackedByteArray = PackedByteArray()
## Defects the pass could not fix: a run or staircase with no legal break, a cell outside the 37
## patterns with no legal cut, and boundary cells past `cells_max`.
var misses: int = 0
var _def: MapOutlineDef
var _preset: MapGenPresetDef
var _budget: MapBudget
var _field: PackedInt32Array = PackedInt32Array()
var _fixed: PackedByteArray = PackedByteArray()
var _grid: PackedByteArray = PackedByteArray()
var _exact: PackedByteArray = PackedByteArray()
var _list: PackedInt32Array = PackedInt32Array()
var _stamp: PackedByteArray = PackedByteArray()
var _lost: PackedByteArray = PackedByteArray()
var _raised: bool = false


## The key of the exact pattern of neighbourhood `n` (see `around`): `base`, `inner_<d>`,
## `side_<e>` or `outer_<d>`, `&""` for the 219 neighbourhoods that have no exact piece.
static func exact_key(n: int) -> StringName:
	var edges: int = n & 15
	var diags: int = n >> 4
	var open: int = _count(edges)
	if open == 0:
		if diags == 0:
			return &"base"
		return StringName("inner_" + DIAG_NAMES[_low(diags)]) if _count(diags) == 1 else &""
	if open == 1:
		var edge: int = _low(edges)
		if diags & ((1 << ((edge + 2) % 4)) | (1 << ((edge + 3) % 4))) != 0:
			return &""
		return StringName("side_" + EDGE_NAMES[edge])
	for k: int in 4:
		var mine: int = (1 << _CORNER[k].x) | (1 << _CORNER[k].y)
		if open == 2 and edges == mine:
			var shut: int = 1 << ((k + 2) % 4)
			if diags & (1 << k) == 0 or diags & shut != 0:
				return &""
			return StringName("outer_" + DIAG_NAMES[k])
	return &""


## The neighbourhood bits of (x, y) in `grid` (1 = in the class): a bit is set where the
## neighbour is in the map and differs from the cell. Off the map counts as the cell's own class.
static func around(grid: PackedByteArray, size_in: int, x: int, y: int) -> int:
	var own: int = grid[y * size_in + x]
	var bits: int = 0
	for i: int in 8:
		var step: Vector2i = _EDGE[i] if i < 4 else _DIAG[i - 4]
		var nx: int = x + step.x
		var ny: int = y + step.y
		if nx >= 0 and ny >= 0 and nx < size_in and ny < size_in:
			if grid[ny * size_in + nx] != own:
				bits |= 1 << i
	return bits


## `exact_key` of the cell at (x, y), the cell's edge class.
static func edge_class(grid: PackedByteArray, size_in: int, x: int, y: int) -> StringName:
	return exact_key(around(grid, size_in, x, y))


static func _count(bits: int) -> int:
	return (bits & 1) + ((bits >> 1) & 1) + ((bits >> 2) & 1) + ((bits >> 3) & 1)


static func _low(bits: int) -> int:
	var at: int = 0
	while bits & (1 << at) == 0:
		at += 1
	return at


## After the pocket fill: a rock cell outside the 37 patterns becomes water when a 4-neighbour is
## water and the water round it stays in the patterns, on no run over `run_max` and on no staircase
## over `stair_max`, sweep after sweep until none changes (at most 8). So does a rock cell in the
## patterns that meets water and land but has no rock piece in the kit (row 154, `rock_missing`).
## One that cannot stays rock (a pocket the cliffs or trees enclose). Charge: the grid once, then
## the canonical rock cells per sweep. Without an outline (`preset.outline` null) nothing is done.
static func repair_pockets(
	r: MapGen.Result,
	preset: MapGenPresetDef,
	budget: MapBudget,
	foot: PackedByteArray = PackedByteArray(),
	tracked: PackedByteArray = PackedByteArray()
) -> void:
	var def: MapOutlineDef = preset.outline
	var n: int = r.cols
	if def == null or not budget.charge(n * n):
		return
	var rock: PackedByteArray = PackedByteArray()
	rock.resize(n * n)
	var list: PackedInt32Array = PackedInt32Array()
	for cell: int in n * n:
		rock[cell] = 1 if r.ground[cell] == MapFeatures.ROCK else 0
		if rock[cell] == 1 and MapSym.partner(cell, n, n, preset.symmetry) >= cell:
			list.append(cell)  # alloc-ok
	if list.is_empty() or not budget.charge(n * n):  # No rock: nothing to repair or grow.
		return
	var grid: PackedByteArray = MapPockets.drawn(r)  # alloc-ok
	var changed: bool = true
	for _sweep: int in 8:
		if not changed or not budget.charge(list.size()):
			break
		changed = false
		for cell: int in list:
			if rock[cell] == 0 or r.levels[cell] != MapRelief.LOW:
				continue
			var shaped: bool = edge_class(rock, n, cell % n, cell / n) != &""
			if shaped and not MapPockets.rock_missing(grid, n, cell % n, cell / n):
				continue  # In the patterns, with a kit piece: it stays.
			var wet: bool = false
			for e: int in 4:
				var x: int = cell % n + _EDGE[e].x
				var y: int = cell / n + _EDGE[e].y
				wet = wet or (x >= 0 and y >= 0 and x < n and y < n and r.water[y * n + x] == 1)
			if not wet:
				continue
			var tries: Array[PackedInt32Array] = [PackedInt32Array([cell])]  # alloc-ok
			# The cell alone, else with a rock neighbour (a 2-cell bump is exact).
			for e: int in 4:
				var x: int = cell % n + _EDGE[e].x
				var y: int = cell / n + _EDGE[e].y
				var near: int = y * n + x
				var in_map: bool = x >= 0 and y >= 0 and x < n and y < n
				if in_map and rock[near] == 1:
					if r.levels[near] == MapRelief.LOW:
						tries.append(PackedInt32Array([cell, near]))  # alloc-ok
			for group: PackedInt32Array in tries:
				if _flood(r, preset, rock, grid, group, budget):
					changed = true
					break
	if not foot.is_empty():
		var rock_before: int = rock.count(1)
		var woods_before: int = r.ground.count(MapFeatures.WOODS)
		_grow(r, preset, rock, list, [foot.duplicate(), tracked.duplicate()], budget)
		r.grown += rock.count(1) - rock_before
		r.grown_woods = woods_before - r.ground.count(MapFeatures.WOODS)


## Turns the rock cells `group` (and their mirrors) into water when the water round them stays in
## the patterns and on short runs, and the rock left behind is no worse: no more rock cells in the
## windows of the touched cells outside the patterns or without a kit piece than before (a cut
## that leaves a bar or a tip is refused); else nothing changes. Charged: the water windows, then
## the rock windows before and after.
static func _flood(
	r: MapGen.Result,
	preset: MapGenPresetDef,
	rock: PackedByteArray,
	grid: PackedByteArray,
	group: PackedInt32Array,
	budget: MapBudget
) -> bool:
	var n: int = r.cols
	if not budget.charge(group.size() * 2 * MapPockets.WINDOW_COST * 3):
		return false
	var all: PackedInt32Array = PackedInt32Array()  # alloc-ok
	for c: int in group:
		all.append(c)  # alloc-ok
		all.append(MapSym.partner(c, n, n, preset.symmetry))  # alloc-ok
	for c: int in all:
		r.water[c] = 1
	var clean: bool = true
	for c: int in all:
		clean = clean and _clean(r.water, n, c, preset.outline)
	var before: int = MapPockets.bad_rock_around(grid, n, all) if clean else 0
	if clean:
		for c: int in all:
			grid[c] = MapFeatures.WATER
		clean = MapPockets.bad_rock_around(grid, n, all) <= before
	for c: int in all:
		if clean:
			r.repairs += 1
			r.ground[c] = MapFeatures.WATER
			rock[c] = 0
		else:
			r.water[c] = 0
			grid[c] = MapFeatures.ROCK
	return clean


## Grows each rock cell still outside the 37 patterns into a blob of rock, every cell of it exact
## (`_ROUND`, else `_SQUARE`), each anchor of the shape tried in order, the first legal blob that
## leaves fewer rock cells outside the patterns near it taken. `walks` are the foot and tracked
## walk grids, kept up to date. Stops after `grow_sweeps` sweeps, at `grow_cells_max` cells added,
## or when a sweep changes nothing; at most `grow_woods_permille_max` of the map's woods are
## covered. Charge: one try per anchor of both shapes per listed cell and sweep, before it.
static func _grow(
	r: MapGen.Result,
	preset: MapGenPresetDef,
	rock: PackedByteArray,
	list: PackedInt32Array,
	walks: Array,
	budget: MapBudget
) -> void:
	var n: int = r.cols
	if preset.outline.grow_sweeps == 0:
		return
	var keep: PackedByteArray = keep_clear(r, preset)
	var tries: int = _ROUND.size() + _SQUARE.size()
	var added: int = 0
	var woods: int = r.ground.count(MapFeatures.WOODS)
	var room: PackedInt32Array = PackedInt32Array(
		[woods * preset.outline.grow_woods_permille_max / 1000]
	)  # alloc-ok
	for _sweep: int in preset.outline.grow_sweeps:
		if not budget.charge(tries * list.size()):
			return
		var changed: bool = false
		for index: int in list.size():
			var cell: int = list[index]
			if rock[cell] == 0 or edge_class(rock, n, cell % n, cell / n) != &"":
				continue
			var got: int = 0
			for shape: Array[Vector2i] in [_ROUND, _SQUARE]:  # alloc-ok
				for anchor: Vector2i in shape:
					if got == 0:
						got = _grow_block(
							r, preset, rock, keep, walks, list, room, cell, shape, anchor, added
						)
			added += got
			changed = changed or got > 0
			if added >= preset.outline.grow_cells_max:
				return
		if not changed:
			return


## The cells rock may not cover: within `grow_clear` of a start or an ore cell (the build squares
## too), and within `frame_reach` of a ramp frame cell (`Result.kept`; negative: the same reach).
static func keep_clear(
	r: MapGen.Result, preset: MapGenPresetDef, frame_reach: int = -1
) -> PackedByteArray:
	var n: int = r.cols
	var out: PackedByteArray = PackedByteArray()
	out.resize(n * n)
	var reach: int = maxi(preset.outline.grow_clear, preset.build_reach)  # Build squares too.
	for cell: int in n * n:
		var held: bool = r.starts.has(cell) or r.ground[cell] == MapFeatures.ORE
		var around: int = reach if held else -1
		if not r.kept.is_empty() and r.kept[cell] == 1:
			around = maxi(around, reach if frame_reach < 0 else frame_reach)
		if around < 0:
			continue
		for dy: int in range(-around, around + 1):
			for dx: int in range(-around, around + 1):
				var x: int = cell % n + dx
				var y: int = cell / n + dy
				if x >= 0 and y >= 0 and x < n and y < n:
					out[y * n + x] = 1
	return out


## Tries the blob `shape` placed so that its `anchor` cell is `cell`: its cells (and their
## partners) must each be rock already or low, dry, plain grass or woods outside `keep`, and
## covering each keeps its walkable 4-neighbours one piece in the ring on both walk grids. Taken
## only when it leaves fewer rock cells outside the 37 patterns near its cells. Returns the cells
## added (0: nothing changed); `added` cells came before, and the blob must not pass
## `grow_cells_max` with them.
static func _grow_block(
	r: MapGen.Result,
	preset: MapGenPresetDef,
	rock: PackedByteArray,
	keep: PackedByteArray,
	walks: Array,
	list: PackedInt32Array,
	room: PackedInt32Array,
	cell: int,
	shape: Array[Vector2i],
	anchor: Vector2i,
	added: int
) -> int:
	var n: int = r.cols
	var todo: PackedInt32Array = PackedInt32Array()  # alloc-ok
	for step: Vector2i in shape:
		var x: int = cell % n + step.x - anchor.x
		var y: int = cell / n + step.y - anchor.y
		if x < 0 or y < 0 or x >= n or y >= n:
			return 0
		var c: int = y * n + x
		for each: int in [c, MapSym.partner(c, n, n, preset.symmetry)]:  # alloc-ok
			var plain: bool = r.ground[each] == MapFeatures.GRASS
			plain = plain or r.ground[each] == MapFeatures.WOODS
			if rock[each] == 0 and not todo.has(each):
				if keep[each] == 1 or r.levels[each] != MapRelief.LOW or r.water[each] == 1:
					return 0
				if not plain:
					return 0
				todo.append(each)  # alloc-ok
	if todo.is_empty():
		return 0
	var lost: int = 0
	for c: int in todo:
		lost += 1 if r.ground[c] == MapFeatures.WOODS else 0
	if lost > room[0] or added + todo.size() > preset.outline.grow_cells_max:
		return 0
	var near: PackedInt32Array = todo.duplicate()  # alloc-ok
	near.append(cell)  # alloc-ok
	var before: int = _bad_rock(rock, n, near)
	var was: PackedByteArray = PackedByteArray()  # alloc-ok
	var done: int = 0
	for c: int in todo:
		var ok: bool = true
		for grid: PackedByteArray in walks:
			ok = ok and (grid[c] == 0 or _simple(grid, n, c % n, c / n))
		if not ok:
			break
		was.append(r.ground[c])  # alloc-ok
		r.ground[c] = MapFeatures.ROCK
		rock[c] = 1
		var saved: int = 0
		for k: int in walks.size():
			saved |= walks[k][c] << k
			walks[k][c] = 0
		was.append(saved)  # alloc-ok
		done += 1
	if done == todo.size() and _bad_rock(rock, n, near) < before:
		for c: int in todo:
			if c <= MapSym.partner(c, n, n, preset.symmetry):
				list.append(c)  # alloc-ok
		room[0] -= lost
		r.repairs += 1
		return todo.size()
	for i: int in done:
		var back: int = todo[i]
		r.ground[back] = was[2 * i]
		rock[back] = 0
		for k: int in walks.size():
			walks[k][back] = (was[2 * i + 1] >> k) & 1
	return 0


## Rock cells in the 3 x 3 windows of `cells` that are outside the 37 patterns.
static func _bad_rock(rock: PackedByteArray, n: int, cells: PackedInt32Array) -> int:
	var total: int = 0
	for cell: int in cells:
		for step: Vector2i in _WINDOW:
			var x: int = cell % n + step.x
			var y: int = cell / n + step.y
			if x >= 0 and y >= 0 and x < n and y < n and rock[y * n + x] == 1:
				total += 1 if edge_class(rock, n, x, y) == &"" else 0
	return total


## Whether the walkable 4-neighbours of (x, y) stay one piece in its ring without it.
static func _simple(grid: PackedByteArray, n: int, x: int, y: int) -> bool:
	var evens: int = 0
	var links: int = 0
	for i: int in range(0, 8, 2):
		var here: bool = _walks(grid, n, x + _RING[i].x, y + _RING[i].y)
		var next: Vector2i = _RING[(i + 2) % 8]
		var between: Vector2i = _RING[i + 1]
		evens += 1 if here else 0
		if here and _walks(grid, n, x + between.x, y + between.y):
			links += 1 if _walks(grid, n, x + next.x, y + next.y) else 0
	return evens - links <= 1 or evens == 4 and links == 4


static func _walks(grid: PackedByteArray, n: int, x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < n and y < n and grid[y * n + x] == 1


## Whether every class cell in the 3 x 3 window of `cell` is in the 37 patterns and on no run
## longer than `run_max`.
static func _clean(grid: PackedByteArray, n: int, cell: int, def: MapOutlineDef) -> bool:
	for step: Vector2i in _WINDOW:
		var x: int = cell % n + step.x
		var y: int = cell / n + step.y
		if x < 0 or y < 0 or x >= n or y >= n or grid[y * n + x] == 0:
			continue
		var bits: int = around(grid, n, x, y)
		if exact_key(bits) == &"":
			return false
		for e: int in 4:
			if bits & (1 << e) == 0:
				continue
			var run: PackedInt32Array = _line(
				grid, n, x, y, _EDGE[(e + 1) % 4], false, 1 << e, PackedByteArray()  # alloc-ok
			)
			if run.size() > def.run_max:
				return false
		var k: int = _corner_of(bits)
		if k >= 0:
			var along: Vector2i = Vector2i(-_DIAG[k].y, _DIAG[k].x)
			var stair: PackedInt32Array = _line(
				grid, n, x, y, along, true, bits & 15, PackedByteArray()  # alloc-ok
			)
			if stair.size() > def.stair_max:
				return false
	return true


## The cells of one straight run or staircase through (x, y), from one end to the other: cells in
## the class whose open edges include `want` (a run facing that edge) or equal it (`stair`: the
## same two adjacent open edges), stepping along `step`; `fixed` cells (1) end it. The one
## measure of both the pass and the pocket repair's checks.
static func _line(
	grid: PackedByteArray,
	n: int,
	x: int,
	y: int,
	step: Vector2i,
	stair: bool,
	want: int,
	fixed: PackedByteArray
) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array([y * n + x])  # alloc-ok
	for sign: int in [-1, 1]:
		var cx: int = x + sign * step.x
		var cy: int = y + sign * step.y
		while _on_line(grid, n, cx, cy, stair, want, fixed):
			if sign < 0:
				out.insert(0, cy * n + cx)  # alloc-ok
			else:
				out.append(cy * n + cx)  # alloc-ok
			cx += sign * step.x
			cy += sign * step.y
	return out


static func _on_line(
	grid: PackedByteArray, n: int, x: int, y: int, stair: bool, want: int, fixed: PackedByteArray
) -> bool:
	if x < 0 or y < 0 or x >= n or y >= n or grid[y * n + x] == 0:
		return false
	if not fixed.is_empty() and fixed[y * n + x] == 1:
		return false
	var edges: int = around(grid, n, x, y) & 15
	return edges == want if stair else edges & want != 0


## A pass over `levels_in` and `water_in` (a `size_in` square map; `kept` marks the ramp frames the
## pass leaves as they are, `field` is the symmetric noise). `run()` then fills `levels` and `water`
## and `misses`; the budget is charged as it goes.
static func make(
	preset: MapGenPresetDef,
	field: PackedInt32Array,
	levels_in: PackedByteArray,
	water_in: PackedByteArray,
	kept: PackedByteArray,
	size_in: int,
	budget: MapBudget
) -> MapOutline:
	var out: MapOutline = MapOutline.new()
	out.size = size_in
	out._def = preset.outline
	out._preset = preset
	out._budget = budget
	out._field = field
	out.levels = levels_in
	out.water = water_in
	out._fixed.resize(size_in * size_in)
	for cell: int in size_in * size_in:
		if kept[cell] == 1:
			out._fixed[cell] = 1
			for e: int in 4:
				var x: int = cell % size_in + _EDGE[e].x
				var y: int = cell / size_in + _EDGE[e].y
				if x >= 0 and y >= 0 and x < size_in and y < size_in:
					out._fixed[y * size_in + x] = 1
	out._exact.resize(256)
	for n: int in 256:
		out._exact[n] = 1 if exact_key(n) != &"" else 0
	return out


## The water pass, then the raised pass. Stops when the budget runs out (the attempt then fails).
func run() -> void:
	for raised: bool in [false, true]:
		if not _pass(raised):
			return


func _pass(raised: bool) -> bool:
	_raised = raised
	_grid = water.duplicate()
	if raised:
		for cell: int in size * size:
			_grid[cell] = 0 if levels[cell] == MapRelief.LOW else 1
	if not _budget.charge(size * size):
		return false
	_list = PackedInt32Array()
	_stamp = PackedByteArray()
	_stamp.resize(size * size)
	_lost = _stamp.duplicate()
	for cell: int in size * size:
		var x: int = cell % size
		var y: int = cell / size
		if MapSym.partner(cell, size, size, _preset.symmetry) < cell:
			continue
		for e: int in 4:
			var other: int = _cell(x + _EDGE[e].x, y + _EDGE[e].y)
			if other >= 0 and _grid[other] != _grid[cell]:
				_add(cell)
				break
	for _sweep: int in _def.passes:
		if not _budget.charge(_list.size()):
			return false
		for index: int in _list.size():
			_shape(_list[index])
	var queued: int = 0
	while queued < _list.size():
		if not _budget.charge(1):
			return false
		_fix(_list[queued])
		queued += 1
	if not _budget.charge(_list.size()):
		return false
	for cell: int in _list:
		_audit(cell)
	return true


## The index of (x, y), -1 off the map.
func _cell(x: int, y: int) -> int:
	return y * size + x if x >= 0 and y >= 0 and x < size and y < size else -1


func _add(cell: int) -> void:
	cell = mini(cell, MapSym.partner(cell, size, size, _preset.symmetry))
	if _stamp[cell] != 0:
		return
	if _list.size() < _def.cells_max:
		_stamp[cell] = 1
		_list.append(cell)  # alloc-ok
	else:
		_stamp[cell] = 2
		misses += 1


func _note(key: int) -> void:
	if _lost[key] == 0:
		_lost[key] = 1
		misses += 1


## Whether the cell is outside the 37 patterns and not exempt (a kept frame or its neighbour).
func _bad(cell: int) -> bool:
	return (
		_grid[cell] == 1
		and _fixed[cell] == 0
		and _exact[around(_grid, size, cell % size, cell / size)] == 0
	)


func _bad_around(cells: PackedInt32Array) -> int:
	var total: int = 0
	for cell: int in cells:
		for step: Vector2i in _RING:
			var near: int = _cell(cell % size + step.x, cell / size + step.y)
			total += 1 if near >= 0 and _bad(near) else 0
		total += 1 if _bad(cell) else 0
	return total


## The repair sweep: a window cell still outside the 37 patterns is cut when that is legal and
## leaves fewer cells outside them.
func _fix(cell: int) -> void:
	for step: Vector2i in _RING:
		var near: int = _cell(cell % size + step.x, cell / size + step.y)
		if near >= 0 and _bad(near):
			_try(PackedInt32Array([near]), 0, true)  # alloc-ok
	if _bad(cell):
		_try(PackedInt32Array([cell]), 0, true)  # alloc-ok


func _shape(cell: int) -> void:
	var x: int = cell % size
	var y: int = cell / size
	if _fixed[cell] == 1:
		return
	if _grid[cell] == 0:
		_concave(x, y)
		return
	var n: int = around(_grid, size, x, y)
	var k: int = _corner_of(n)
	if k >= 0:
		_convex(x, y, n & 15, k)
		return
	for e: int in 4:
		if n & (1 << e) != 0:
			var chain: PackedInt32Array = _chain(x, y, _EDGE[(e + 1) % 4], false, 1 << e)
			if chain.size() > _def.run_max:
				_break_run(chain, e)
				return


## The diagonal of the outer corner neighbourhood `n` makes (two adjacent edges and the diagonal
## between them open), -1 when it is none.
static func _corner_of(n: int) -> int:
	for i: int in 4:
		var mine: int = (1 << _CORNER[i].x) | (1 << _CORNER[i].y)
		if n & 15 == mine and n & (1 << (4 + i)) != 0:
			return i
	return -1


## Notes what is still outside the rules at `cell`: a cell of its window outside the 37 patterns,
## a straight run or a staircase through it that is too long.
func _audit(cell: int) -> void:
	for step: Vector2i in _RING:
		var near: int = _cell(cell % size + step.x, cell / size + step.y)
		if near >= 0 and _bad(near):
			_note(near)
	if _fixed[cell] == 1 or _grid[cell] == 0:
		return
	var x: int = cell % size
	var y: int = cell / size
	var n: int = around(_grid, size, x, y)
	for e: int in 4:
		var run: PackedInt32Array = PackedInt32Array()  # alloc-ok
		if n & (1 << e) != 0:
			run = _chain(x, y, _EDGE[(e + 1) % 4], false, 1 << e)
		if run.size() > _def.run_max:
			_note(run[0])
	var k: int = _corner_of(n)
	if k >= 0:
		var along: Vector2i = Vector2i(-_DIAG[k].y, _DIAG[k].x)
		var stair: PackedInt32Array = _chain(x, y, along, true, n & 15)
		if stair.size() > _def.stair_max:
			_note(stair[0])


## A convex corner: rounded when both legs are long, else the staircase it is on may be broken.
func _convex(x: int, y: int, edges: int, k: int) -> void:
	var s1: Vector2i = _EDGE[_CORNER[k].x]
	var s2: Vector2i = _EDGE[_CORNER[k].y]
	if _leg(x, y, -s2, s1, 1) >= _def.square_leg and _leg(x, y, -s1, s2, 1) >= _def.square_leg:
		_round_corner(x, y, s1, s2, 0)
		return
	var along: Vector2i = Vector2i(-_DIAG[k].y, _DIAG[k].x)
	var chain: PackedInt32Array = _chain(x, y, along, true, edges)
	if chain.size() > _def.stair_max:
		_break_stair(chain, s1, s2)


## A concave corner at the non-class cell (x, y): filled the same way when both legs are long.
func _concave(x: int, y: int) -> void:
	for k: int in 4:
		var s1: Vector2i = _EDGE[_CORNER[k].x]
		var s2: Vector2i = _EDGE[_CORNER[k].y]
		var inside: bool = _at(x + s1.x, y + s1.y) == 1 and _at(x + s2.x, y + s2.y) == 1
		if not inside or _at(x + s1.x + s2.x, y + s1.y + s2.y) != 1:
			continue
		var long1: bool = _leg(x, y, -s2, s1, 0) >= _def.square_leg
		if long1 and _leg(x, y, -s1, s2, 0) >= _def.square_leg:
			if _round_corner(x, y, s1, s2, 1):
				return


## Cuts (value 0) or fills (value 1) the corner at (x, y) `round` deep, shallower where that does
## not fit (a blob three cells wide cannot lose two cells at both ends of a side).
func _round_corner(x: int, y: int, s1: Vector2i, s2: Vector2i, value: int) -> bool:
	for depth: int in range(_def.round, 0, -1):
		var cells: PackedInt32Array = PackedInt32Array()  # alloc-ok
		for i: int in depth:
			for j: int in depth - i:
				cells.append(_cell(x - i * s2.x - j * s1.x, y - i * s2.y - j * s1.y))  # alloc-ok
		if _try(cells, value, false):
			return true
	return false


func _at(x: int, y: int) -> int:
	return _grid[_cell(x, y)] if _cell(x, y) >= 0 else -1


## How many cells from (x, y) along `along` (at most `square_leg`) are `own` with the cell
## `side` away of the other class: the length of an outline leg.
func _leg(x: int, y: int, along: Vector2i, side: Vector2i, own: int) -> int:
	var length: int = 0
	while length < _def.square_leg:
		var px: int = x + length * along.x
		var py: int = y + length * along.y
		if _at(px, py) != own or _at(px + side.x, py + side.y) != 1 - own:
			break
		length += 1
	return length


## `_line` through (x, y) of the pass's grid, the ramp frames ending it.
func _chain(x: int, y: int, step: Vector2i, stair: bool, want: int) -> PackedInt32Array:
	return _line(_grid, size, x, y, step, stair, want, _fixed)


## Breaks a straight run longer than `run_max` with 2-cell notches or bumps one cell deep, at the
## cell of least noise (ties: the lower index) where both parts stay short, the rest again.
func _break_run(chain: PackedInt32Array, edge: int) -> void:
	var out: int = _EDGE[edge].y * size + _EDGE[edge].x
	var from: int = 0
	while chain.size() - from > _def.run_max:
		var left: int = chain.size() - from
		# The notch takes cells `at` and `at + 1`, so `at` is at most run_max (the part before it stays
		# short) and at most left - 3 (a cell remains after it); not at 0 (that only moves the end).
		var last: int = mini(_def.run_max, left - 3)
		var first: int = maxi(1, mini(left - 2 - _def.run_max, last))
		var tried: int = 0
		var done: bool = false
		for _round: int in last - first + 1:
			var at: int = -1
			for q: int in range(first, last + 1):
				var less: bool = at < 0 or _field[chain[from + q]] < _field[chain[from + at]]
				if tried & (1 << q) == 0 and less:
					at = q
			tried |= 1 << at
			var a: int = chain[from + at]
			var bump: bool = _field[a] % 1000 < _def.bump_permille
			for flip: int in 2:
				var up: bool = bump != (flip == 1)
				var pair: PackedInt32Array = PackedInt32Array([a, chain[from + at + 1]])  # alloc-ok
				if up:
					pair = PackedInt32Array([a + out, pair[1] + out])  # alloc-ok
				if _try(pair, 1 if up else 0, false):
					done = true
					break
			if done:
				from += at + 2
				break
		if not done:
			_note(chain[0])
			return


## Breaks a staircase longer than `stair_max` at its middle, and each part again: a bump adds the
## two cells the middle cell's open edges face (the diagonal between them stays a dent), a notch
## removes it and the next staircase cell. Both leave every cell in the 37 patterns.
func _break_stair(chain: PackedInt32Array, s1: Vector2i, s2: Vector2i) -> void:
	var parts: PackedInt32Array = PackedInt32Array([0, chain.size()])
	while not parts.is_empty():
		var to: int = parts[parts.size() - 1]
		var from: int = parts[parts.size() - 2]
		parts.resize(parts.size() - 2)
		if to - from <= _def.stair_max:
			continue
		var done: bool = false
		for shift: int in _SHIFTS:
			var at: int = from + (to - from) / 2 + shift
			if at <= from or at + 1 >= to or done:
				continue
			var mid: int = chain[at]
			var bump: bool = _field[mid] % 1000 < _def.bump_permille
			for flip: int in 2:
				var up: bool = bump != (flip == 1)
				var cells: PackedInt32Array = PackedInt32Array([mid, chain[at + 1]])  # alloc-ok
				if up:
					var x: int = mid % size
					var y: int = mid / size
					cells = PackedInt32Array([_cell(x + s1.x, y + s1.y), _cell(x + s2.x, y + s2.y)])  # alloc-ok
				if _try(cells, 1 if up else 0, false):
					done = true
					parts.append_array(PackedInt32Array([from, at, at + 2, to]))  # alloc-ok
					break
		if not done:
			_note(chain[from])


## Tries to set every cell (and its partner) to `value`. Taken only when each may change, the
## connectivity guard holds and the windows round the cells hold no more cells outside the 37
## patterns than before (`strict`: fewer). Otherwise nothing is changed.
func _try(cells: PackedInt32Array, value: int, strict: bool) -> bool:
	var todo: PackedInt32Array = PackedInt32Array()  # alloc-ok
	for cell: int in cells:
		if cell < 0:
			return false
		todo.append(cell)  # alloc-ok
		var other: int = MapSym.partner(cell, size, size, _preset.symmetry)
		if other != cell:
			todo.append(other)  # alloc-ok
	var before: int = _bad_around(todo)
	var tops: int = _tops_around(todo)
	var done: PackedInt32Array = PackedInt32Array()  # alloc-ok
	var ok: bool = true
	for cell: int in todo:
		if _grid[cell] == value:
			ok = ok and done.has(cell)
		elif _can(cell, value):
			_put(cell, value)
			done.append(cell)  # alloc-ok
		else:
			ok = false
		if not ok:
			break
	if ok:
		var after: int = _bad_around(todo)
		ok = after < before if strict else after <= before
		# Raised ground gets no new plateau top (it would have no ramp) and no corner touch.
		if _raised:
			var no_new_top: bool = value == 0 or _tops_around(todo) <= tops
			ok = ok and no_new_top and not _pinched(todo)  # A cut can pinch too.
	if not ok:
		for cell: int in done:
			_put(cell, 1 - value)
		return false
	for cell: int in todo:
		for step: Vector2i in _RING:
			var near: int = _cell(cell % size + step.x, cell / size + step.y)
			if near >= 0:
				_add(near)
		_add(cell)
	return true


func _put(cell: int, value: int) -> void:
	_grid[cell] = value
	if _raised:
		levels[cell] = MapRelief.HIGH if value == 1 else MapRelief.LOW
	else:
		water[cell] = value


## Whether `cell` may become `value`: not exempt, the class's ground rules, and the guard.
func _can(cell: int, value: int) -> bool:
	if _fixed[cell] == 1:
		return false
	var x: int = cell % size
	var y: int = cell / size
	if value == 1:
		var open: bool = levels[cell] == MapRelief.LOW and water[cell] == 0
		return open and not MapLandforms.in_clear(_preset, x, y, size) and _low_joined(x, y)
	# A cut joins low ground: the new low cell must touch some already.
	var joins: bool = false
	for step: Vector2i in _EDGE:
		joins = joins or _low_dry(x + step.x, y + step.y)
	if _raised:
		return joins and levels[cell] == MapRelief.HIGH and _tops_joined(x, y)
	return joins


func _low_dry(x: int, y: int) -> bool:
	var cell: int = _cell(x, y)
	return cell >= 0 and levels[cell] == MapRelief.LOW and water[cell] == 0


## A fill never disconnects low ground: the cell's low 4-neighbours stay one piece in its ring.
func _low_joined(x: int, y: int) -> bool:
	var evens: int = 0
	var links: int = 0
	for i: int in range(0, 8, 2):
		var here: bool = _low_dry(x + _RING[i].x, y + _RING[i].y)
		var next: Vector2i = _RING[(i + 2) % 8]
		var between: Vector2i = _RING[i + 1]
		evens += 1 if here else 0
		if here and _low_dry(x + between.x, y + between.y) and _low_dry(x + next.x, y + next.y):
			links += 1
	return evens - links <= 1 or evens == 4 and links == 4


func _top(x: int, y: int) -> bool:
	if _at_level(x, y) != MapRelief.HIGH:
		return false
	for step: Vector2i in _RING:
		if _at_level(x + step.x, y + step.y) == MapRelief.LOW:
			return false
	return true


func _at_level(x: int, y: int) -> int:
	var cell: int = _cell(x, y)
	return levels[cell] if cell >= 0 else -1


## A cut never splits a plateau top: cutting the cell takes the tops in its 3 x 3 block, and the
## tops left on the ring two steps off must form one arc of it.
func _tops_joined(x: int, y: int) -> bool:
	var arcs: int = 0
	var all: bool = true
	var before: bool = _top(x + _FAR[15].x, y + _FAR[15].y)
	for step: Vector2i in _FAR:
		var here: bool = _top(x + step.x, y + step.y)
		arcs += 1 if here and not before else 0
		all = all and here
		before = here
	return arcs <= 1 or all


## The plateau top cells (HIGH with no LOW round it) in the 3 x 3 windows of `cells`.
func _tops_around(cells: PackedInt32Array) -> int:
	var total: int = 0
	for cell: int in cells:
		for step: Vector2i in _WINDOW:
			total += 1 if _top(cell % size + step.x, cell / size + step.y) else 0
	return total


## Whether two HIGH cells meet only at a corner (the other two of their 2 x 2 LOW) near `cells`.
func _pinched(cells: PackedInt32Array) -> bool:
	for cell: int in cells:
		for corner: Vector2i in _BLOCKS:
			var x: int = cell % size + corner.x
			var y: int = cell / size + corner.y
			var a: int = _at_level(x, y)
			var b: int = _at_level(x + 1, y)
			var c: int = _at_level(x, y + 1)
			var d: int = _at_level(x + 1, y + 1)
			var high: int = MapRelief.HIGH
			if (
				(a == high and d == high and b == 0 and c == 0)
				or (b == high and c == high and a == 0 and d == 0)
			):
				return true
	return false
