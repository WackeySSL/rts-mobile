extends RefCounted
## Measures the outline rules O1-O6 of a class grid (1 = in the class) the way ADR 0055's amendment
## defines them, independent of `MapOutline`'s own search: runs, staircases, turns per blob and
## the cells outside the 37 patterns. `fixed` (1 = exempt) is the kept frames and their
## 4-neighbours. Not a suite.

const EDGES: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
const DIAGS: Array[Vector2i] = [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1)]
const PAIRS: Array[Vector2i] = [Vector2i(3, 0), Vector2i(0, 1), Vector2i(1, 2), Vector2i(2, 3)]


static func class_grid(kind: String, r: MapGen.Result) -> PackedByteArray:
	var out: PackedByteArray = PackedByteArray()
	out.resize(r.cols * r.cols)
	for cell: int in out.size():
		match kind:
			"water":
				out[cell] = r.water[cell]
			"raised":
				out[cell] = 0 if r.levels[cell] == MapRelief.LOW else 1
			_:
				out[cell] = 1 if r.ground[cell] == MapFeatures.ROCK else 0
	return out


## The kept cells and their 4-neighbours.
static func exempt(r: MapGen.Result) -> PackedByteArray:
	var size: int = r.cols
	var out: PackedByteArray = PackedByteArray()
	out.resize(size * size)
	for cell: int in size * size:
		if r.kept.size() > cell and r.kept[cell] == 1:
			out[cell] = 1
			for step: Vector2i in EDGES:
				var x: int = cell % size + step.x
				var y: int = cell / size + step.y
				if x >= 0 and y >= 0 and x < size and y < size:
					out[y * size + x] = 1
	return out


static func at(g: PackedByteArray, size: int, x: int, y: int) -> int:
	if x < 0 or y < 0 or x >= size or y >= size:
		return -1
	return g[y * size + x]


## K cells outside the 37 exact patterns, not exempt.
static func outside(g: PackedByteArray, fixed: PackedByteArray, size: int) -> int:
	var total: int = 0
	for cell: int in size * size:
		if g[cell] == 1 and fixed[cell] == 0:
			if MapOutline.edge_class(g, size, cell % size, cell / size) == &"":
				total += 1
	return total


static func _facing(
	g: PackedByteArray, fixed: PackedByteArray, size: int, x: int, y: int, e: int
) -> bool:
	if at(g, size, x, y) != 1 or fixed[y * size + x] == 1:
		return false
	return at(g, size, x + EDGES[e].x, y + EDGES[e].y) == 0


## O1: the longest run of collinear edges facing the same way.
static func longest_run(g: PackedByteArray, fixed: PackedByteArray, size: int) -> int:
	var best: int = 0
	for e: int in 4:
		var along: Vector2i = EDGES[(e + 1) % 4]
		for cell: int in size * size:
			var x: int = cell % size
			var y: int = cell / size
			if (
				not _facing(g, fixed, size, x, y, e)
				or _facing(g, fixed, size, x - along.x, y - along.y, e)
			):
				continue
			var length: int = 0
			while _facing(g, fixed, size, x + length * along.x, y + length * along.y, e):
				length += 1
			best = maxi(best, length)
	return best


static func _edge_mask(g: PackedByteArray, size: int, x: int, y: int) -> int:
	var mask: int = 0
	for e: int in 4:
		if at(g, size, x + EDGES[e].x, y + EDGES[e].y) == 0:
			mask |= 1 << e
	return mask


## O2: the longest chain of cells along a diagonal with the same two adjacent open edges.
static func longest_stair(g: PackedByteArray, fixed: PackedByteArray, size: int) -> int:
	var best: int = 0
	for k: int in 4:
		var mask: int = (1 << PAIRS[k].x) | (1 << PAIRS[k].y)
		var along: Vector2i = Vector2i(-DIAGS[k].y, DIAGS[k].x)
		for cell: int in size * size:
			var x: int = cell % size
			var y: int = cell / size
			if not _is_stair(g, fixed, size, x, y, mask):
				continue
			if _is_stair(g, fixed, size, x - along.x, y - along.y, mask):
				continue
			var length: int = 0
			while _is_stair(g, fixed, size, x + length * along.x, y + length * along.y, mask):
				length += 1
			best = maxi(best, length)
	return best


static func _is_stair(
	g: PackedByteArray, fixed: PackedByteArray, size: int, x: int, y: int, mask: int
) -> bool:
	if at(g, size, x, y) != 1 or fixed[y * size + x] == 1:
		return false
	return _edge_mask(g, size, x, y) == mask


## The leg of an outline turn: cells from (x, y) along `along` that are `own` with the cell `side`
## away of the other class, up to `cap`.
static func leg(
	g: PackedByteArray,
	size: int,
	x: int,
	y: int,
	along: Vector2i,
	side: Vector2i,
	own: int,
	cap: int
) -> int:
	var length: int = 0
	while length < cap:
		var px: int = x + length * along.x
		var py: int = y + length * along.y
		if at(g, size, px, py) != own or at(g, size, px + side.x, py + side.y) != 1 - own:
			break
		length += 1
	return length


## The blobs (4-connected groups of K) of a class grid: for each, `cells`, `edges` (outline
## edges), `turns` and `square` (turns with both legs at least `square_leg`), exempt turns left
## out.
static func blobs(
	g: PackedByteArray, fixed: PackedByteArray, size: int, square_leg: int
) -> Array[Dictionary]:
	var label: PackedInt32Array = PackedInt32Array()
	label.resize(size * size)
	label.fill(-1)
	var out: Array[Dictionary] = []
	for first: int in size * size:
		if g[first] != 1 or label[first] >= 0:
			continue
		var found: Dictionary = {"cells": 0, "edges": 0, "turns": 0, "square": 0, "marks": []}
		var stack: PackedInt32Array = PackedInt32Array([first])
		label[first] = out.size()
		while not stack.is_empty():
			var cell: int = stack[stack.size() - 1]
			stack.remove_at(stack.size() - 1)
			found["cells"] += 1
			for step: Vector2i in EDGES:
				var nx: int = cell % size + step.x
				var ny: int = cell / size + step.y
				var other: int = at(g, size, nx, ny)
				found["edges"] += 1 if other == 0 and fixed[cell] == 0 else 0
				if other == 1 and label[ny * size + nx] < 0:
					label[ny * size + nx] = out.size()
					stack.append(ny * size + nx)
		out.append(found)
	for cell: int in size * size:
		var x: int = cell % size
		var y: int = cell / size
		for k: int in 4:
			var s1: Vector2i = EDGES[PAIRS[k].x]
			var s2: Vector2i = EDGES[PAIRS[k].y]
			var owner: int = -1
			var square: bool = false
			if g[cell] == 1:
				var open: bool = (
					at(g, size, x + s1.x, y + s1.y) == 0 and at(g, size, x + s2.x, y + s2.y) == 0
				)
				if not open or fixed[cell] == 1 or at(g, size, x + DIAGS[k].x, y + DIAGS[k].y) != 0:
					continue
				owner = label[cell]
				var one: int = leg(g, size, x, y, -s2, s1, 1, square_leg)
				square = (
					one >= square_leg and leg(g, size, x, y, -s1, s2, 1, square_leg) >= square_leg
				)
			else:
				var inside: bool = (
					at(g, size, x + s1.x, y + s1.y) == 1 and at(g, size, x + s2.x, y + s2.y) == 1
				)
				if not inside or at(g, size, x + s1.x + s2.x, y + s1.y + s2.y) != 1:
					continue
				if (
					fixed[(y + s1.y) * size + x + s1.x] == 1
					or fixed[(y + s2.y) * size + x + s2.x] == 1
				):
					continue
				owner = label[(y + s1.y) * size + x + s1.x]
				var one: int = leg(g, size, x, y, -s2, s1, 0, square_leg)
				square = (
					one >= square_leg and leg(g, size, x, y, -s1, s2, 0, square_leg) >= square_leg
				)
			out[owner]["turns"] += 1
			out[owner]["square"] += 1 if square else 0
			if square:
				out[owner]["marks"].append(y * size + x)
	return out
