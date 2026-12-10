class_name MapPockets
extends RefCounted
## What becomes of an unreachable pocket and what the outline count sees (plan row 154, ADR 0055
## amendment natural outlines). `MapCheck` used to fill every pocket cell with rock, whatever the
## shape, which left 1-cell dots, tips and bars outside the 37 exact edge patterns. Now each pocket
## (a connected group of walkable cells no start reaches, 8-connected, with its mirror) takes the
## first of these that fits, decided once for the group and its mirror:
## 1. HIGH, when it touches a plateau (the plateau grows by those cells);
## 2. woods, when it touches woods and the class is tracked (woods shut tracked units only), going
##    over the woods quota is fine;
## 3. water, when it touches water and the shore stays in the 37 patterns;
## 4. rock, the last resort.
## 1 to 3 never cover a start, an ore cell or a keep-clear cell (`MapOutline.keep_clear`: the
## ramp frames, the buildable squares, the ore fields). Filling a pocket never changes what
## anything else reaches, so no walk is repeated. A pocket that holds a start or ore fails the map.
## `count_misses` counts the ground edge defects the way `tests/sim/mapgen/support/kit_fallbacks.gd`
## does (both halves; a rock cell that only meets water is exempt; an exact pattern whose rock
## piece the kit lacks counts: rock edges exist toward grass, sand and woods, never toward water).

@warning_ignore_start("integer_division")

const _DX8: Array[int] = [0, 1, 0, -1, 1, 1, -1, -1]
const _DY8: Array[int] = [-1, 0, 1, 0, -1, 1, 1, -1]


## Fills the pockets of one movement class (`open` and `reached` are its walk and distance from
## start 0). `keep` marks the cells 1 to 3 may not cover. Returns true when it wrote anything.
## The reason goes to `out` when a pocket holds ore or a start.
static func fill(
	r: MapGen.Result,
	preset: MapGenPresetDef,
	open: PackedByteArray,
	reached: PackedInt32Array,
	move: int,
	top: PackedByteArray,
	keep: PackedByteArray,
	budget: MapBudget,
	out: PackedStringArray
) -> bool:
	var n: int = r.cols
	var seen: PackedByteArray = PackedByteArray()  # alloc-ok
	seen.resize(n * n)
	var wrote: bool = false
	var raised: bool = false
	var plateau: PackedByteArray = PackedByteArray()  # alloc-ok
	plateau.resize(n * n)
	for c: int in n * n:
		plateau[c] = 0 if r.levels[c] == MapRelief.LOW else 1
	for cell: int in n * n:
		if open[cell] == 0 or reached[cell] >= 0 or seen[cell] == 1:
			continue
		var group: PackedInt32Array = _group(r, preset, open, reached, seen, cell)
		if not budget.charge(group.size() * 4):
			break
		var low: PackedInt32Array = PackedInt32Array()  # alloc-ok
		var held: bool = false
		for c: int in group:
			held = held or r.ground[c] == MapFeatures.ORE or r.starts.has(c)
			if r.levels[c] == MapRelief.LOW:
				low.append(c)  # alloc-ok
		if held:
			var text: String = "cell %d is an unreachable pocket that holds ore or a start"  # alloc-ok
			text = text % cell  # alloc-ok
			if not out.has(text):
				out.append(text)  # alloc-ok
			continue
		if low.is_empty():
			continue  # The inside of a plateau its cliffs cut off holds nothing: it stays.
		raised = _put(r, preset, low, move, keep, plateau, reached) or raised
		wrote = true
	if raised:
		var derived: PackedByteArray = MapRelief.derive(r.levels, n, n)  # alloc-ok
		for c: int in n * n:
			top[c] = derived[c]
		budget.charge(n * n)
	return wrote


## The cells of the pocket of `cell` and of its mirror, every level, marked in `seen`.
static func _group(
	r: MapGen.Result,
	preset: MapGenPresetDef,
	open: PackedByteArray,
	reached: PackedInt32Array,
	seen: PackedByteArray,
	cell: int
) -> PackedInt32Array:
	var n: int = r.cols
	var group: PackedInt32Array = PackedInt32Array()  # alloc-ok
	for seed_cell: int in [cell, MapSym.partner(cell, n, n, preset.symmetry)]:  # alloc-ok
		if seen[seed_cell] == 1 or open[seed_cell] == 0 or reached[seed_cell] >= 0:
			continue
		seen[seed_cell] = 1
		var from: int = group.size()
		group.append(seed_cell)  # alloc-ok
		while from < group.size():
			var at: int = group[from]
			from += 1
			for dir: int in 8:
				var x: int = at % n + _DX8[dir]
				var y: int = at / n + _DY8[dir]
				if x < 0 or y < 0 or x >= n or y >= n:
					continue
				var next: int = y * n + x
				if seen[next] == 0 and open[next] == 1 and reached[next] < 0:
					seen[next] = 1
					group.append(next)  # alloc-ok
	return group


## Writes the pocket `low` (low cells, mirror included) as the first fitting option. True when the
## plateau grew (the caller derives the cliffs again).
static func _put(
	r: MapGen.Result,
	preset: MapGenPresetDef,
	low: PackedInt32Array,
	move: int,
	keep: PackedByteArray,
	plateau_grid: PackedByteArray,
	reached: PackedInt32Array
) -> bool:
	var n: int = r.cols
	var def: MapOutlineDef = preset.outline
	var free: bool = def != null and low.size() <= def.pocket_cells_max
	var plateau: bool = false
	var scrub: bool = false
	var wet: bool = false
	var inside: Dictionary[int, bool] = {}  # alloc-ok
	for c: int in low:
		inside[c] = true
	for c: int in low:
		free = free and keep[c] == 0 and r.ground[c] != MapFeatures.BRIDGE
		for dir: int in 4:
			var x: int = c % n + _DX8[dir]
			var y: int = c / n + _DY8[dir]
			if x < 0 or y < 0 or x >= n or y >= n or inside.has(y * n + x):
				continue
			var next: int = y * n + x
			plateau = plateau or r.levels[next] == MapRelief.HIGH
			scrub = scrub or r.ground[next] == MapFeatures.WOODS
			wet = wet or (r.ground[next] == MapFeatures.WATER and r.water[next] == 1)
	if free and plateau and _raise(r, low, plateau_grid, def):
		return true
	if free and scrub and move == World.MoveClass.TRACKED:
		for c: int in low:
			r.ground[c] = MapFeatures.WOODS
		return false
	if free and wet and _flood(r, preset, low):
		return false
	for c: int in low:
		r.ground[c] = MapFeatures.ROCK
	_absorb(r, low, reached)
	return false


## A house or a tree that stands in a rock fill, with no reachable cell beside it, becomes rock too
## (a hole in the rock is a pattern the kit has no piece for, and nobody sees it).
static func _absorb(r: MapGen.Result, low: PackedInt32Array, reached: PackedInt32Array) -> void:
	var n: int = r.cols
	var todo: PackedInt32Array = low.duplicate()  # alloc-ok
	var at: int = 0
	while at < todo.size():
		var c: int = todo[at]
		at += 1
		for dir: int in 8:
			var x: int = c % n + _DX8[dir]
			var y: int = c / n + _DY8[dir]
			if x < 0 or y < 0 or x >= n or y >= n:
				continue
			var h: int = y * n + x
			if (
				(r.ground[h] != MapFeatures.HOUSE and r.ground[h] != MapFeatures.WOODS)
				or (r.levels[h] != MapRelief.LOW)
			):
				continue
			var shut: bool = true
			for d2: int in 8:
				var nx: int = x + _DX8[d2]
				var ny: int = y + _DY8[d2]
				shut = shut and (nx < 0 or ny < 0 or nx >= n or ny >= n or reached[ny * n + nx] < 0)
			if shut:
				r.ground[h] = MapFeatures.ROCK
				todo.append(h)  # alloc-ok


## Raises the cells to plateau when that makes no plateau top (every raised cell, and every
## plateau cell beside them, keeps a low neighbour: a cliff), no corner touch and keeps the raised
## outline in the 37 patterns and its runs short (`grid`: 1 on raised ground); else nothing.
static func _raise(
	r: MapGen.Result, low: PackedInt32Array, grid: PackedByteArray, def: MapOutlineDef
) -> bool:
	var n: int = r.cols
	for c: int in low:
		r.levels[c] = MapRelief.HIGH
	var ok: bool = true
	for c: int in low:
		for dir: int in 8:
			var x: int = c % n + _DX8[dir]
			var y: int = c / n + _DY8[dir]
			if x >= 0 and y >= 0 and x < n and y < n:
				ok = ok and _cliff(r, y * n + x) and not _pinched(r, x, y)
		ok = ok and _cliff(r, c) and not _pinched(r, c % n, c / n)
	for c: int in low:
		grid[c] = 1
	for c: int in low:
		ok = ok and MapOutline._clean(grid, n, c, def)  # The outline stays in the patterns.
	if not ok:
		for c: int in low:
			r.levels[c] = MapRelief.LOW
			grid[c] = 0
	return ok


## Whether the cell is not plateau, or a plateau cell with a low 8-neighbour.
static func _cliff(r: MapGen.Result, cell: int) -> bool:
	var n: int = r.cols
	if r.levels[cell] != MapRelief.HIGH:
		return true
	for dir: int in 8:
		var x: int = cell % n + _DX8[dir]
		var y: int = cell / n + _DY8[dir]
		if x >= 0 and y >= 0 and x < n and y < n and r.levels[y * n + x] == MapRelief.LOW:
			return true
	return false


## Whether two plateau cells meet only at a corner in one of the 2 x 2 blocks of (x, y).
static func _pinched(r: MapGen.Result, x: int, y: int) -> bool:
	var n: int = r.cols
	for bx: int in range(x - 1, x + 1):
		for by: int in range(y - 1, y + 1):
			if bx < 0 or by < 0 or bx + 1 >= n or by + 1 >= n:
				continue
			var a: int = r.levels[by * n + bx]
			var b: int = r.levels[by * n + bx + 1]
			var c: int = r.levels[(by + 1) * n + bx]
			var d: int = r.levels[(by + 1) * n + bx + 1]
			var high: int = MapRelief.HIGH
			if (
				(a == high and d == high and b == 0 and c == 0)
				or (b == high and c == high and a == 0 and d == 0)
			):
				return true
	return false


## Turns the cells into water when the shore round them keeps the 37 patterns; else nothing.
static func _flood(r: MapGen.Result, preset: MapGenPresetDef, low: PackedInt32Array) -> bool:
	var n: int = r.cols
	for c: int in low:
		r.water[c] = 1
	var clean: bool = true
	for c: int in low:
		clean = clean and MapOutline._clean(r.water, n, c, preset.outline)
	for c: int in low:
		if clean:
			r.ground[c] = MapFeatures.WATER
		else:
			r.water[c] = 0
	return clean


## The ground as the view draws it: a bridge spans water, a house stands on grass.
static func drawn(r: MapGen.Result) -> PackedByteArray:
	var out: PackedByteArray = r.ground.duplicate()  # alloc-ok
	for c: int in out.size():
		if out[c] == MapFeatures.BRIDGE:
			out[c] = MapFeatures.WATER
		elif out[c] == MapFeatures.HOUSE:
			out[c] = MapFeatures.GRASS
	return out


## Whether the kit has a rock edge piece for the neighbourhood `bits` of a rock cell at (x, y):
## the piece is named by the neighbour its mask meets (the corner's first edge, the side's edge, an
## inner corner's diagonal), and rock edges exist toward grass, sand and woods only.
static func rock_piece(grid: PackedByteArray, n: int, x: int, y: int, bits: int) -> bool:
	var edges: int = bits & 15
	var step: Vector2i = Vector2i.ZERO
	if edges == 0:
		for k: int in 4:
			if bits >> 4 & (1 << k) != 0:
				step = MapOutline._DIAG[k]
				break
	else:
		var side: int = 0
		while edges & (1 << side) == 0:
			side += 1
		step = MapOutline._EDGE[side]
		for k: int in 4:
			var pair: int = (1 << MapOutline._CORNER[k].x) | (1 << MapOutline._CORNER[k].y)
			if edges & pair == pair and bin_count(edges) > 1:
				step = MapOutline._EDGE[MapOutline._CORNER[k].x]
				break
	var next: int = grid[(y + step.y) * n + x + step.x]
	return next == MapFeatures.GRASS or next == MapFeatures.SAND or next == MapFeatures.WOODS


static func bin_count(bits: int) -> int:
	return (bits & 1) + ((bits >> 1) & 1) + ((bits >> 2) & 1) + ((bits >> 3) & 1)


## Whether the rock cell at (x, y) of `grid` (the drawn ground) has a neighbour that is land.
static func _land(grid: PackedByteArray, n: int, x: int, y: int) -> bool:
	for dir: int in 8:
		var nx: int = x + _DX8[dir]
		var ny: int = y + _DY8[dir]
		if nx >= 0 and ny >= 0 and nx < n and ny < n:
			var g: int = grid[ny * n + nx]
			if g != MapFeatures.ROCK and g != MapFeatures.WATER:
				return true
	return false


## Whether a rock cell has no kit piece though it has land beside it and its pattern is exact
## (the view then draws nothing along its land side): a rock cell between water and land.
static func rock_missing(grid: PackedByteArray, n: int, x: int, y: int) -> bool:
	var bits: int = MapOutline.around(grid, n, x, y)
	return bits != 0 and _land(grid, n, x, y) and not rock_piece(grid, n, x, y, bits)


## The ground edge defects of the map, as `kit_fallbacks.gd` counts them: water and rock cells
## (both halves) outside the 37 patterns or without a kit piece, except the ramp frames and the
## cells beside them, and rock that only meets water. Charges one pass.
static func count_misses(r: MapGen.Result, budget: MapBudget) -> int:
	var n: int = r.cols
	if not budget.charge(n * n):
		return 0
	var grid: PackedByteArray = drawn(r)  # alloc-ok
	var total: int = 0
	for cell: int in n * n:
		var own: int = grid[cell]
		if (own != MapFeatures.WATER and own != MapFeatures.ROCK) or _framed(r, cell):
			continue
		var x: int = cell % n
		var y: int = cell / n
		var bits: int = MapOutline.around(grid, n, x, y)
		if bits == 0:
			continue
		var bad: bool = MapOutline.exact_key(bits) == &""
		if own == MapFeatures.ROCK:
			bad = (bad or not rock_piece(grid, n, x, y, bits)) and _land(grid, n, x, y)
		total += int(bad)
	return total


static func _framed(r: MapGen.Result, cell: int) -> bool:
	var n: int = r.cols
	if r.kept.size() != n * n:
		return false
	if r.kept[cell] == 1:
		return true
	for dir: int in 4:
		var x: int = cell % n + _DX8[dir]
		var y: int = cell / n + _DY8[dir]
		if x >= 0 and y >= 0 and x < n and y < n and r.kept[y * n + x] == 1:
			return true
	return false
