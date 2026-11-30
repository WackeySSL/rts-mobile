class_name MapCheck
extends RefCounted
## The checks a generated map must pass before use (ADR 0055 section 12): the grids are exact
## images, the starts reach each other for foot and for tracked units, a pocket no start reaches is
## filled with rock (or fails when it holds ore, a start or raised ground), the ore is equal by
## ground distance for both seats, each start has its buildable square clear of ramps, and the map
## validates as a `MapDef` (the relief rules and ring 1). Pure; the fill is the only write.

const _DX8: Array[int] = [0, 1, 0, -1, 1, 1, -1, -1]
const _DY8: Array[int] = [-1, 0, 1, 0, -1, 1, 1, -1]
const _STEP: int = 10
const _DIAGONAL: int = 14
const _KINDS: Array[String] = ["", "oil", "gas"]
## The move classes the pocket fill walks for.
const _CLASSES: Array[int] = [World.MoveClass.FOOT, World.MoveClass.TRACKED]

## Every problem found, empty when the map may be used.
@warning_ignore("integer_division")
static func run(
	r: MapGen.Result,
	preset: MapGenPresetDef,
	terrain: TerrainSetDef,
	rules: RulesDef,
	budget: MapBudget
) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var size: int = r.cols
	if r.ground.is_empty() or not budget.charge(size * size * 16):
		out.append("the cell budget ran out")
		return out
	for grid: PackedByteArray in [r.levels, r.water, r.ground, r.ore_kind]:
		if not MapSym.is_symmetric(grid, size, size, preset.symmetry):
			out.append("a grid is not symmetric")  # alloc-ok
	if r.starts[1] != MapSym.partner(r.starts[0], size, size, preset.symmetry):
		out.append("the starts are not partners")
	var top: PackedByteArray = MapRelief.derive(r.levels, size, size)
	if not _fill_pockets(r, preset, top, terrain, budget, out, false):
		return out
	var tracked: PackedByteArray = walk(r, top, terrain, World.MoveClass.TRACKED)
	var foot: PackedByteArray = walk(r, top, terrain, World.MoveClass.FOOT)
	if not r.repaired:
		MapOutline.repair_pockets(r, preset, budget, foot, tracked)
		r.repaired = true
	# Growth shuts cells, and a shut diagonal can leave a walkable cell no start reaches (B13): fill
	# again, which also proves the starts still reach each other.
	if not _fill_pockets(r, preset, top, terrain, budget, out, true):
		return out
	tracked = walk(r, top, terrain, World.MoveClass.TRACKED)
	var reached: PackedInt32Array = distance(tracked, size, r.starts[0])
	out.append_array(
		_ore_problems(
			r,
			preset,
			reached,
			distance(tracked, size, r.starts[1]),
			rules.ore_square_cells if rules != null else RulesDef.new().ore_square_cells
		)
	)
	out.append_array(_build_problems(r, preset, terrain, rules))
	if out.is_empty():
		out.append_array(map_of(r, preset, terrain).validate(rules, r.starts))
	return out


## Fills every pocket (a walkable cell start 0 does not reach) for foot and tracked, round after
## round until a round fills nothing (B13): rock filled for one class can close a diagonal step of
## the other and leave a new pocket. Each round fills a cell or ends it. The first round of the
## first call is inside `run`'s up-front charge; every other round is charged before it
## (`charge_first`). False, with the reason in `out`, when the starts cannot reach each other or the
## budget runs out.
static func _fill_pockets(
	r: MapGen.Result,
	preset: MapGenPresetDef,
	top: PackedByteArray,
	terrain: TerrainSetDef,
	budget: MapBudget,
	out: PackedStringArray,
	charge_first: bool
) -> bool:
	var size: int = r.cols
	var filled: bool = true
	var charged: bool = charge_first
	while filled:
		filled = false
		if charged and not budget.charge(size * size * 4):
			out.append("the cell budget ran out")
			return false
		charged = true
		for move: int in _CLASSES:
			var open: PackedByteArray = walk(r, top, terrain, move)
			var reached: PackedInt32Array = distance(open, size, r.starts[0])
			if reached[r.starts[1]] < 0:
				out.append("the starts cannot reach each other (class %d)" % move)  # alloc-ok
				return false
			for cell: int in size * size:
				if open[cell] == 1 and reached[cell] < 0:
					filled = _fill(r, preset, cell, out) or filled
	return true


## A pocket cell becomes rock (with its mirror) when it is low ground; the map fails when it holds
## ore or a start. A raised pocket (the inside of a plateau its cliffs cut off) holds nothing the
## generator places, so it stays. True when it wrote rock.
static func _fill(
	r: MapGen.Result, preset: MapGenPresetDef, cell: int, out: PackedStringArray
) -> bool:
	if r.ground[cell] == MapFeatures.ORE or r.starts.has(cell):
		var text: String = "cell %d is an unreachable pocket that holds ore or a start" % cell  # alloc-ok
		if not out.has(text):  # Once, though each fill round finds it again.
			out.append(text)
		return false
	if r.levels[cell] != MapRelief.LOW:
		return false
	r.ground[cell] = MapFeatures.ROCK
	r.ground[MapSym.partner(cell, r.cols, r.cols, preset.symmetry)] = MapFeatures.ROCK
	return true


## Ore: every field reachable and with balanced kinds (`kinds_balanced`), the nearest-tile ground
## distances of the seats equal as lists, and at least `ore_safe` fields within `ore_safe_dist` of
## each start.
static func _ore_problems(
	r: MapGen.Result,
	preset: MapGenPresetDef,
	from_a: PackedInt32Array,
	from_b: PackedInt32Array,
	square: int
) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var list_a: PackedInt32Array = PackedInt32Array()
	var list_b: PackedInt32Array = PackedInt32Array()
	var safe_a: int = 0
	var safe_b: int = 0
	for cells: PackedInt32Array in fields(r.ground, r.cols):
		var near_a: int = _least(from_a, cells)
		var near_b: int = _least(from_b, cells)
		if near_a < 0 or near_b < 0:
			out.append("an ore field cannot be reached")
			continue
		list_a.append(near_a)
		list_b.append(near_b)
		if not kinds_balanced(cells, r.cols, square):
			out.append("an ore field does not split its two kinds evenly")  # alloc-ok
		safe_a += 1 if near_a <= preset.ore_safe_dist else 0
		safe_b += 1 if near_b <= preset.ore_safe_dist else 0
	list_a.sort()
	list_b.sort()
	if list_a != list_b:
		out.append("the seats' ore fields are not equal by ground distance")
	if safe_a < preset.ore_safe or safe_b < preset.ore_safe:
		out.append("a seat has too few safe ore fields")
	return out


## Whether the field `cells` (tile indices on a map `cols` wide) holds both kinds in equal number
## under the block chequer of `square` cells (`WorldLoad.cell_kind`, ADR 0061 section 2).
@warning_ignore("integer_division")
static func kinds_balanced(cells: PackedInt32Array, cols: int, square: int) -> bool:
	var lithium: int = 0
	for cell: int in cells:
		lithium += WorldLoad.cell_kind(cell % cols, cell / cols, square)
	return 2 * lithium == len(cells)


## The buildable square round each start: buildable ground, low, and no ramp within the rules'
## ramp clearance of it.
@warning_ignore("integer_division")
static func _build_problems(
	r: MapGen.Result, preset: MapGenPresetDef, terrain: TerrainSetDef, rules: RulesDef
) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var size: int = r.cols
	var rule: RulesDef = rules if rules != null else RulesDef.new()
	var reach: int = preset.build_reach
	var span: int = reach + rule.ramp_clearance_tiles
	var buildable: PackedByteArray = PackedByteArray()
	buildable.resize(256)
	for def: TerrainDef in terrain.terrains:
		buildable[def.symbol.unicode_at(0)] = 1 if def.buildable else 0
	for start: int in r.starts:
		for y: int in range(start / size - span, start / size + span + 1):
			for x: int in range(start % size - span, start % size + span + 1):
				if x < 0 or y < 0 or x >= size or y >= size:
					out.append("the buildable square of a start leaves the map")
					continue
				var inside: bool = (
					absi(x - start % size) <= reach and absi(y - start / size) <= reach
				)
				var cell: int = y * size + x
				if (
					r.levels[cell] == MapRelief.RAMP
					or (
						inside
						and (r.levels[cell] != MapRelief.LOW or buildable[r.ground[cell]] == 0)
					)
				):
					out.append("the buildable square of a start is not clear")  # alloc-ok
	return out


## The one-cell-per-tile walkability of a movement class: terrain cost above 0 and no cliff.
static func walk(
	r: MapGen.Result, top: PackedByteArray, terrain: TerrainSetDef, move: int
) -> PackedByteArray:
	var open: PackedByteArray = PackedByteArray()
	open.resize(256)
	for def: TerrainDef in terrain.terrains:
		open[def.symbol.unicode_at(0)] = 1 if def.cost[move] > 0 else 0
	var out: PackedByteArray = PackedByteArray()
	out.resize(r.ground.size())
	for cell: int in out.size():
		out[cell] = open[r.ground[cell]] if top[cell] != MapRelief.CLIFF else 0
	return out


## The ground distance from `home` over `open` (10 per straight step, 14 per diagonal that cuts no
## blocked corner), -1 where it cannot be reached. The same measure as `ReliefFacts`.
@warning_ignore("integer_division")
static func distance(open: PackedByteArray, size: int, home: int) -> PackedInt32Array:
	var dist: PackedInt32Array = PackedInt32Array()
	dist.resize(open.size())
	dist.fill(-1)
	if open[home] == 0:
		return dist
	dist[home] = 0
	var queue: PackedInt32Array = PackedInt32Array([home])
	var queued: PackedByteArray = PackedByteArray()
	queued.resize(open.size())
	var head: int = 0
	while head < queue.size():
		var cell: int = queue[head]
		head += 1
		queued[cell] = 0
		for dir: int in 8:
			var nx: int = cell % size + _DX8[dir]
			var ny: int = cell / size + _DY8[dir]
			if nx < 0 or ny < 0 or nx >= size or ny >= size or open[ny * size + nx] == 0:
				continue
			var cost: int = _STEP
			if dir >= 4:
				if open[cell / size * size + nx] == 0 or open[ny * size + cell % size] == 0:
					continue
				cost = _DIAGONAL
			var next: int = ny * size + nx
			if dist[next] < 0 or dist[cell] + cost < dist[next]:
				dist[next] = dist[cell] + cost
				if queued[next] == 0:
					queued[next] = 1
					queue.append(next)  # alloc-ok
	return dist


## The least reachable distance over a `w` by `h` block at (x, y), -1 when none is reachable.
static func nearest(dist: PackedInt32Array, size: int, x: int, y: int, w: int, h: int) -> int:
	var cells: PackedInt32Array = PackedInt32Array()
	for by: int in range(y, y + h):
		for bx: int in range(x, x + w):
			cells.append(by * size + bx)  # alloc-ok
	return _least(dist, cells)


static func _least(dist: PackedInt32Array, cells: PackedInt32Array) -> int:
	var best: int = -1
	for cell: int in cells:
		if dist[cell] >= 0 and (best < 0 or dist[cell] < best):
			best = dist[cell]
	return best


## The ore fields of `ground`: 8-connected groups of ore tiles, each numbered by its lowest index,
## in that order (the order of `MapDef.field_kinds`).
@warning_ignore("integer_division")
static func fields(ground: PackedByteArray, size: int) -> Array[PackedInt32Array]:
	var out: Array[PackedInt32Array] = []
	var seen: PackedByteArray = PackedByteArray()
	seen.resize(ground.size())
	for first: int in ground.size():
		if ground[first] != MapFeatures.ORE or seen[first] == 1:
			continue
		var group: PackedInt32Array = PackedInt32Array([first])  # alloc-ok
		seen[first] = 1
		var at: int = 0
		while at < group.size():
			var cell: int = group[at]
			at += 1
			for dir: int in 8:
				var nx: int = cell % size + _DX8[dir]
				var ny: int = cell / size + _DY8[dir]
				if nx < 0 or ny < 0 or nx >= size or ny >= size:
					continue
				if ground[ny * size + nx] == MapFeatures.ORE and seen[ny * size + nx] == 0:
					seen[ny * size + nx] = 1
					group.append(ny * size + nx)  # alloc-ok
		out.append(group)  # alloc-ok
	return out


## The map as a `MapDef`: the ground rows, the authored heights, the field kinds, relief on.
static func map_of(r: MapGen.Result, preset: MapGenPresetDef, terrain: TerrainSetDef) -> MapDef:
	var made: MapDef = MapDef.new()
	made.terrain = terrain
	made.symmetry = preset.symmetry
	made.relief = true
	for y: int in r.rows:
		var row: PackedByteArray = r.ground.slice(y * r.cols, (y + 1) * r.cols)  # alloc-ok
		made.rows.append(row.get_string_from_ascii())
		var line: String = ""
		for x: int in r.cols:
			line += "0r1"[r.levels[y * r.cols + x]]
		made.heights.append(line)
	for cells: PackedInt32Array in fields(r.ground, r.cols):
		made.field_kinds.append(_KINDS[r.ore_kind[cells[0]]])
	return made
