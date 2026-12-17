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

## Visits charged per cell whose 3 x 3 window `MapOutline._clean` reads: the nine cells of the
## window, the unit the pass's own tries are charged in (`_grow` charges a try per cell).
const WINDOW_COST: int = 9

## The reach of a ramp frame's keep-clear ring: the frame's own ring and nothing wider. Structural
## (the shape of a frame), not a balance number, so it is not data (rule 5 is for balance).
const FRAME_REACH: int = 1


## What stays true across the rounds and both calls of one `MapCheck.run`, made when first needed:
## the cells options 1 to 3 may not cover (starts, ore and ramp frames do not change while pockets
## are filled) and the raised grid (1 off low ground; `_raise` keeps it current).
class Cache:
	extends RefCounted
	var keep: PackedByteArray = PackedByteArray()
	var plateau: PackedByteArray = PackedByteArray()


## One fill call's shared state. `other` is the
## foot reach when filling the tracked class (empty for foot: whatever tracked units reach, foot
## units reach).
class _Fill:
	extends RefCounted
	var r: MapGen.Result
	var preset: MapGenPresetDef
	var move: int = 0
	var cache: Cache
	var reached: PackedInt32Array
	var top: PackedByteArray
	var budget: MapBudget
	var other: PackedInt32Array = PackedInt32Array()


## Fills the pockets of one movement class (`open` and `reached` are its walk and distance from
## start 0). Returns true when it wrote anything; call it only when a pocket exists.
## The reason goes to `out` when a pocket holds ore or a start. Charges the scan, each pocket, the
## windows it checks and whatever it builds.
static func fill(
	r: MapGen.Result,
	preset: MapGenPresetDef,
	open: PackedByteArray,
	reached: PackedInt32Array,
	move: int,
	top: PackedByteArray,
	cache: Cache,
	other: PackedInt32Array,
	budget: MapBudget,
	out: PackedStringArray
) -> bool:
	var n: int = r.cols
	if not budget.charge(n * n) or not _keep_clear(r, preset, cache, budget):
		return false
	var seen: PackedByteArray = PackedByteArray()  # alloc-ok
	seen.resize(n * n)
	var wrote: bool = false
	var ctx: _Fill = _Fill.new()  # alloc-ok
	ctx.r = r
	ctx.preset = preset
	ctx.move = move
	ctx.cache = cache
	ctx.reached = reached
	ctx.other = other
	ctx.top = top
	ctx.budget = budget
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
		_put(ctx, low)
		wrote = true
	return wrote


## The keep-clear cells, made once per cache (none without an outline). False when out of budget.
static func _keep_clear(
	r: MapGen.Result, preset: MapGenPresetDef, cache: Cache, budget: MapBudget
) -> bool:
	if not cache.keep.is_empty():
		return true
	var n: int = r.cols
	if not budget.charge(n * n * 2):
		return false
	if preset.outline == null:
		cache.keep.resize(n * n)
	else:
		cache.keep = MapOutline.keep_clear(r, preset, FRAME_REACH)  # A ramp frame needs its ring only.
	return true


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


## Writes the pocket `low` (low cells, mirror included) as the first fitting option. When the
## plateau grew, the cliffs of the cells it touches are derived again.
static func _put(ctx: _Fill, low: PackedInt32Array) -> void:
	var r: MapGen.Result = ctx.r
	var n: int = r.cols
	var def: MapOutlineDef = ctx.preset.outline
	var free: bool = def != null and low.size() <= def.pocket_cells_max
	var plateau: bool = false
	var scrub: bool = false
	var wet: bool = false
	var span: bool = false  # Holds a crossing (bridge or ford): only water may cover it.
	var inside: Dictionary[int, bool] = {}  # alloc-ok
	for c: int in low:
		inside[c] = true
	for c: int in low:
		free = free and ctx.cache.keep[c] == 0
		span = span or MapFeatures.is_crossing(r, c)
		for dir: int in 4:
			var x: int = c % n + _DX8[dir]
			var y: int = c / n + _DY8[dir]
			if x < 0 or y < 0 or x >= n or y >= n or inside.has(y * n + x):
				continue
			var next: int = y * n + x
			plateau = plateau or r.levels[next] == MapRelief.HIGH
			scrub = scrub or r.ground[next] == MapFeatures.WOODS
			wet = wet or (r.ground[next] == MapFeatures.WATER and r.water[next] == 1)
	if free and plateau and not span and _plateau_grid(ctx):
		var whole: bool = low.size() <= def.raise_cells_max  # A bigger pocket only raises its rim.
		if (
			whole
			and ctx.budget.charge(low.size() * WINDOW_COST)
			and _raise(r, low, ctx.cache.plateau, def, ctx.budget)
		):
			_bare(r, low)
			_cliffs(ctx, low)
			return
		# Refused whole, or over `raise_cells_max`: only the cells beside the plateau rise, the
		# inside stays rock.
		var rim: PackedInt32Array = (
			_rim(r, low) if ctx.budget.charge(low.size() * 8) else PackedInt32Array()
		)  # alloc-ok
		var more: bool = not rim.is_empty() and rim.size() < low.size()
		if more and ctx.budget.charge(rim.size() * WINDOW_COST):
			if _raise(r, rim, ctx.cache.plateau, def, ctx.budget):
				_bare(r, rim)
				_cliffs(ctx, rim)
				var rocked: PackedInt32Array = PackedInt32Array()  # alloc-ok
				for c: int in low:
					if r.levels[c] == MapRelief.LOW:
						r.ground[c] = MapFeatures.ROCK
						rocked.append(c)  # alloc-ok
				_absorb(ctx, rocked)
				return
	if free and scrub and not span and ctx.move == World.MoveClass.TRACKED:
		for c: int in low:
			r.ground[c] = MapFeatures.WOODS
		return
	if free and wet and ctx.budget.charge(low.size() * WINDOW_COST) and _flood(r, ctx.preset, low):
		return
	# Never rock in a crossing (row 247): a shut-in bridge or ford goes back to its river.
	var rocked: PackedInt32Array = PackedInt32Array()  # alloc-ok
	for c: int in low:
		if MapFeatures.is_crossing(r, c):
			r.ground[c] = MapFeatures.WATER
			r.water[c] = 1  # A crossing lies on water already; this keeps the grids in step.
		else:
			r.ground[c] = MapFeatures.ROCK
			rocked.append(c)  # alloc-ok
	_absorb(ctx, rocked)


## Woods are made on low ground only: a tree on a cell that rose goes.
static func _bare(r: MapGen.Result, raised: PackedInt32Array) -> void:
	for c: int in raised:
		if r.ground[c] == MapFeatures.WOODS:
			r.ground[c] = MapFeatures.GRASS


## Derives `ctx.top` again for the cells raised (`low`) and the cells round them: a plateau cell
## with a low neighbour is a cliff, every other cell is its level (what `MapRelief.derive` does).
static func _cliffs(ctx: _Fill, low: PackedInt32Array) -> void:
	var r: MapGen.Result = ctx.r
	var n: int = r.cols
	for c: int in low:
		for d1: int in 9:
			var x: int = c % n + (_DX8[d1] if d1 < 8 else 0)
			var y: int = c / n + (_DY8[d1] if d1 < 8 else 0)
			if x < 0 or y < 0 or x >= n or y >= n:
				continue
			var cell: int = y * n + x
			ctx.top[cell] = r.levels[cell]
			if r.levels[cell] != MapRelief.HIGH:
				continue
			for d2: int in 8:
				var nx: int = x + _DX8[d2]
				var ny: int = y + _DY8[d2]
				if (
					nx >= 0
					and ny >= 0
					and nx < n
					and ny < n
					and r.levels[ny * n + nx] == MapRelief.LOW
				):
					ctx.top[cell] = MapRelief.CLIFF
	ctx.budget.charge(low.size() * 81)


## The cells of `low` with a plateau cell among their 8 neighbours.
static func _rim(r: MapGen.Result, low: PackedInt32Array) -> PackedInt32Array:
	var n: int = r.cols
	var out: PackedInt32Array = PackedInt32Array()  # alloc-ok
	for c: int in low:
		for dir: int in 8:
			var x: int = c % n + _DX8[dir]
			var y: int = c / n + _DY8[dir]
			if x >= 0 and y >= 0 and x < n and y < n and r.levels[y * n + x] == MapRelief.HIGH:
				out.append(c)  # alloc-ok
				break
	return out


## The raised grid (1 off low ground), made once per cache. False when the budget ran out.
static func _plateau_grid(ctx: _Fill) -> bool:
	var n: int = ctx.r.cols
	if not ctx.cache.plateau.is_empty():
		return true
	if not ctx.budget.charge(n * n):
		return false
	ctx.cache.plateau.resize(n * n)
	for c: int in n * n:
		ctx.cache.plateau[c] = 0 if ctx.r.levels[c] == MapRelief.LOW else 1
	return true


## A house or a tree that stands in a rock fill, and that no class reaches, nor any cell beside it,
## becomes rock too (a hole in the rock is a pattern the kit has no piece for, and nobody sees it).
## Never a keep-clear cell. Reach is judged for both classes, so foot units keep every cell they
## could walk. Each cell looked at is charged.
static func _absorb(ctx: _Fill, low: PackedInt32Array) -> void:
	var r: MapGen.Result = ctx.r
	var n: int = r.cols
	var todo: PackedInt32Array = low.duplicate()  # alloc-ok
	var at: int = 0
	while at < todo.size():
		if not ctx.budget.charge(9):
			return
		var c: int = todo[at]
		at += 1
		for dir: int in 8:
			var x: int = c % n + _DX8[dir]
			var y: int = c / n + _DY8[dir]
			if x < 0 or y < 0 or x >= n or y >= n:
				continue
			var h: int = y * n + x
			var prop: bool = r.ground[h] == MapFeatures.HOUSE or r.ground[h] == MapFeatures.WOODS
			if not prop or r.levels[h] != MapRelief.LOW or ctx.cache.keep[h] == 1:
				continue
			var shut: bool = true
			for d2: int in 9:
				var nx: int = x + (_DX8[d2] if d2 < 8 else 0)
				var ny: int = y + (_DY8[d2] if d2 < 8 else 0)
				if nx < 0 or ny < 0 or nx >= n or ny >= n:
					continue
				shut = shut and ctx.reached[ny * n + nx] < 0
				shut = shut and (ctx.other.is_empty() or ctx.other[ny * n + nx] < 0)
			if shut:
				r.ground[h] = MapFeatures.ROCK
				todo.append(h)  # alloc-ok


## Raises the cells to plateau when that leaves no plateau top without a ramp, no corner touch, and
## the raised outline in the 37 patterns with short runs (`grid`: 1 on raised ground); else nothing.
## A plateau top (a plateau cell with no low neighbour) the raise makes is fine when it joins a top
## that was there (`MapRelief` asks each group of tops for a ramp, and that one has it).
static func _raise(
	r: MapGen.Result,
	low: PackedInt32Array,
	grid: PackedByteArray,
	def: MapOutlineDef,
	budget: MapBudget
) -> bool:
	var n: int = r.cols
	var was: Dictionary[int, bool] = {}  # alloc-ok
	for c: int in low:
		for d: int in 9:
			var x: int = c % n + (_DX8[d] if d < 8 else 0)
			var y: int = c / n + (_DY8[d] if d < 8 else 0)
			if x >= 0 and y >= 0 and x < n and y < n and not was.has(y * n + x):
				was[y * n + x] = _top(r, y * n + x)
	for c: int in low:
		r.levels[c] = MapRelief.HIGH
	var ok: bool = true
	for cell: int in was:
		ok = ok and not _pinched(r, cell % n, cell / n)
	for c: int in low:
		grid[c] = 1
	for c: int in low:
		ok = ok and MapOutline._clean(grid, n, c, def)  # The outline stays in the patterns.
	ok = ok and _tops_joined(r, was, budget)  # The dearest check last: only a raise that passed.
	if not ok:
		for c: int in low:
			r.levels[c] = MapRelief.LOW
			grid[c] = 0
	return ok


## Whether every plateau top the raise made (`was`: the window cells, true where one was a top
## before) is 4-joined, through new tops, to a top that was there and whose group has a ramp (a
## cell of it beside a RAMP cell, as `MapRelief` asks of every group of tops). One scan finds the
## new tops beside a ramped old top, one flood spreads from them over the new tops. Charged per
## cell looked at: the neighbour reads of each scanned and each popped cell, and `_top_of` reads.
static func _tops_joined(r: MapGen.Result, was: Dictionary[int, bool], budget: MapBudget) -> bool:
	var n: int = r.cols
	var tops: Dictionary[int, bool] = {}  # alloc-ok: `_top` of the cells read, levels are fixed here
	var fresh: Dictionary[int, bool] = {}  # alloc-ok
	var order: PackedInt32Array = PackedInt32Array()  # alloc-ok
	for cell: int in was:
		if not was[cell] and _top_of(r, tops, cell, budget):
			fresh[cell] = true
			order.append(cell)  # alloc-ok
	var ramped: Dictionary[int, bool] = {}  # alloc-ok: the old tops looked at, true with a ramp
	var joined: Dictionary[int, bool] = {}  # alloc-ok
	var queue: PackedInt32Array = PackedInt32Array()  # alloc-ok
	for t: int in order:
		if not budget.charge(4):
			return false
		for dir: int in 4:
			var x: int = t % n + _DX8[dir]
			var y: int = t / n + _DY8[dir]
			if x < 0 or y < 0 or x >= n or y >= n:
				continue
			var next: int = y * n + x
			var old: bool = was[next] if was.has(next) else _top_of(r, tops, next, budget)
			if (
				old
				and _top_of(r, tops, next, budget)
				and _ramped(r, was, tops, next, ramped, budget)
			):
				if not joined.has(t):
					joined[t] = true
					queue.append(t)  # alloc-ok
				break
	var at: int = 0
	while at < queue.size():
		if not budget.charge(4):
			return false
		var t: int = queue[at]
		at += 1
		for dir: int in 4:
			var x: int = t % n + _DX8[dir]
			var y: int = t / n + _DY8[dir]
			if x < 0 or y < 0 or x >= n or y >= n:
				continue
			var next: int = y * n + x
			if fresh.has(next) and not joined.has(next):
				joined[next] = true
				queue.append(next)  # alloc-ok
	return not budget.exceeded and joined.size() == fresh.size()


## Whether the group of old tops (4-joined, not made by this raise) of `cell` has a RAMP cell
## beside one of its cells; `seen` remembers every cell looked at and the answer for its group. The
## walk ends at the first ramp: the cells it did not reach are asked again, with the same answer.
static func _ramped(
	r: MapGen.Result,
	was: Dictionary[int, bool],
	tops: Dictionary[int, bool],
	cell: int,
	seen: Dictionary[int, bool],
	budget: MapBudget
) -> bool:
	if seen.has(cell):
		return seen[cell]
	var n: int = r.cols
	var group: PackedInt32Array = PackedInt32Array([cell])  # alloc-ok
	var found: bool = false
	var at: int = 0
	seen[cell] = false
	while at < group.size() and not found:  # One ramp answers for the whole group.
		if not budget.charge(4):  # The 4 neighbour levels; `_top_of` charges its own reads.
			found = false
			break
		var c: int = group[at]
		at += 1
		for dir: int in 4:
			var x: int = c % n + _DX8[dir]
			var y: int = c / n + _DY8[dir]
			if x < 0 or y < 0 or x >= n or y >= n:
				continue
			var next: int = y * n + x
			found = found or r.levels[next] == MapRelief.RAMP
			var old: bool = was[next] if was.has(next) else _top_of(r, tops, next, budget)
			if old and _top_of(r, tops, next, budget) and not seen.has(next):
				seen[next] = false
				group.append(next)  # alloc-ok
	for c: int in group:
		seen[c] = found
	return found


## `_top` of the cell, read once per `tops` (the memo of one `_tops_joined` call: the levels do not
## change while it runs). The first read is charged the cells it read (its own level, then each
## neighbour up to the first low one), a repeat 1.
static func _top_of(
	r: MapGen.Result, tops: Dictionary[int, bool], cell: int, budget: MapBudget
) -> bool:
	if tops.has(cell):
		budget.charge(1)
		return tops[cell]
	var n: int = r.cols
	var top: bool = r.levels[cell] == MapRelief.HIGH
	var reads: int = 1
	if top:
		for dir: int in 8:
			reads += 1
			var x: int = cell % n + _DX8[dir]
			var y: int = cell / n + _DY8[dir]
			if x >= 0 and y >= 0 and x < n and y < n and r.levels[y * n + x] == MapRelief.LOW:
				top = false
				break
	budget.charge(reads)
	tops[cell] = top
	return top


## Whether the cell is a plateau top: plateau with no low neighbour (what `derive` leaves HIGH).
static func _top(r: MapGen.Result, cell: int) -> bool:
	var n: int = r.cols
	if r.levels[cell] != MapRelief.HIGH:
		return false
	for dir: int in 8:
		var x: int = cell % n + _DX8[dir]
		var y: int = cell / n + _DY8[dir]
		if x >= 0 and y >= 0 and x < n and y < n and r.levels[y * n + x] == MapRelief.LOW:
			return false
	return true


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
			var low: int = MapRelief.LOW
			if (
				(a == high and d == high and b == low and c == low)
				or (b == high and c == high and a == low and d == low)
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


## Rock cells in the 3 x 3 windows of `cells` (each counted once) that the kit counter would count:
## outside the 37 patterns or without a rock piece, with land beside them.
static func bad_rock_around(grid: PackedByteArray, n: int, cells: PackedInt32Array) -> int:
	var seen: Dictionary[int, bool] = {}  # alloc-ok
	var total: int = 0
	for c: int in cells:
		for d: int in 9:
			var x: int = c % n + (_DX8[d] if d < 8 else 0)
			var y: int = c / n + (_DY8[d] if d < 8 else 0)
			if x < 0 or y < 0 or x >= n or y >= n or seen.has(y * n + x):
				continue
			seen[y * n + x] = true
			if grid[y * n + x] != MapFeatures.ROCK:
				continue
			var bits: int = MapOutline.around(grid, n, x, y)
			var bad: bool = MapOutline.exact_key(bits) == &"" or not rock_piece(grid, n, x, y, bits)
			total += int(bits != 0 and bad and _land(grid, n, x, y))
	return total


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
