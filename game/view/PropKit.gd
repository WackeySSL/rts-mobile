class_name PropKit
extends RefCounted
## The props' piece choice (ADR 0055 sections 7, 9 and 10, plan P689b). Pure: static functions of
## the kit (`TerrainKitDef`), terrain bytes and cell coordinates, no Node and no randomness (rule
## 3): every choice comes from `TerrainKit.cell_hash`, so a cell looks the same in every match.
## - **Trees** (`scrub/tree/<n>`): one to three per woods cell, each at a hashed offset of at most
##   `TREE_SPREAD` milli-tiles per axis from the centre; a tree of an edge cell that already leans
##   toward a neighbour that is not woods leans up to `TREE_SPILL` further, so a wood's edge is
##   uneven. Sorted props of `PAGE_SORTED`, drawn back to front.
## - **Houses** (`house/ruin/<n>`): one per house cell, at its centre.
## - **Bridges** (`bridge/deck/<axis>_<plain | rail_edge>`, `bridge/pier/<axis>_<edge>`): flat
##   ground pieces. A bridge is a 4-connected run of bridge cells; its axis is the one whose sides
##   meet water (`ne_sw` runs along the row index, `nw_se` along the column). A cell on a side
##   takes the rail of that side and, with water beyond it, the pier there. One variant per whole
##   bridge, by the hash of its first cell: 0 the bare mask (wood), 1 the mask with `_1` (stone).

const WOODS: StringName = &"scrub"
const HOUSE: StringName = &"house"
const BRIDGE: StringName = &"bridge"
const WATER: StringName = &"water"
const TREE: StringName = &"tree"
const RUIN: StringName = &"ruin"
const DECK: StringName = &"deck"
const PIER: StringName = &"pier"
const TREE_SPREAD: int = 300  ## Milli-tiles a tree may stand off its cell's centre, per axis.
const TREE_SPILL: int = 250  ## Milli-tiles more toward a neighbour that is not woods.
const TREES_MAX: int = 3
const GROUND_OF: Dictionary[StringName, StringName] = {&"house": &"grass", &"bridge": &"water"}
## What lies under a raised rock cell (row 265): the shipped maps' ridges stand in grass, and the
## grass takes its own blend toward sand or woods beside it.
const RAISED_ROCK_GROUND: StringName = &"grass"
## Each axis, its run step and its two sides (edge name, step).
const AXES: Dictionary[StringName, Array] = {
	&"ne_sw": [Vector2i(0, 1), [&"nw", Vector2i(-1, 0)], [&"se", Vector2i(1, 0)]],
	&"nw_se": [Vector2i(1, 0), [&"ne", Vector2i(0, -1)], [&"sw", Vector2i(0, 1)]],
}


## The terrain whose ground a cell of `id` draws under its props: a house stands on grass, a bridge
## spans water; any other terrain its own. With `rock_lifted` raised rock stands on grass too.
static func ground_of(id: StringName, rock_lifted: bool = false) -> StringName:
	if rock_lifted and id == WallKit.TERRAIN:
		return RAISED_ROCK_GROUND
	return GROUND_OF.get(id, id)


## Every sorted prop key the kit has: its trees and its houses (the band packs them).
static func sorted_keys(kit: TerrainKitDef) -> Array[StringName]:
	var keys: Array[StringName] = []
	for at: int in 2:
		var terrain: StringName = WOODS if at == 0 else HOUSE
		var kind: StringName = TREE if at == 0 else RUIN
		for number: int in kit.variants_of(terrain, kind):
			keys.append(TerrainKitDef.key(terrain, kind, StringName(str(number))))
	return keys


## The trees of woods cell (`col`, `row`) back to front: per tree x the variant, y and z its
## offset from the cell's centre in milli-tiles (column, row). `open` holds the edge steps
## (`TerrainKit.EDGE_STEPS`) whose neighbour is on the map and not woods. Empty without trees.
static func trees(kit: TerrainKitDef, col: int, row: int, open: Array[Vector2i]) -> Array[Vector3i]:
	var variants: PackedInt32Array = kit.variants_of(WOODS, TREE)
	var found: Array[Vector3i] = []
	if variants.is_empty():
		return found
	var count: int = 1 + TerrainKit.cell_hash(col, row) % TREES_MAX
	for at: int in count:
		var h: int = TerrainKit.cell_hash(col + 7919 * (at + 1), row - 104729 * (at + 1))
		var off: Vector2i = Vector2i(
			(h >> 4) % (2 * TREE_SPREAD + 1) - TREE_SPREAD,
			(h >> 14) % (2 * TREE_SPREAD + 1) - TREE_SPREAD
		)
		var spill: int = (h >> 24) % (TREE_SPILL + 1)
		var lean: Vector2i = Vector2i.ZERO
		for step: Vector2i in open:
			if off.x * step.x + off.y * step.y > 0:
				lean += step * spill
		off += lean
		found.append(Vector3i(variants[h % variants.size()], off.x, off.y))
	found.sort_custom(
		func(a: Vector3i, b: Vector3i) -> bool:
			return a.y + a.z < b.y + b.z or (a.y + a.z == b.y + b.z and a.y < b.y)
	)
	return found


## The house of house cell (`col`, `row`), `&""` when the kit has none.
static func house_key(kit: TerrainKitDef, col: int, row: int) -> StringName:
	var variants: PackedInt32Array = kit.variants_of(HOUSE, RUIN)
	if variants.is_empty():
		return &""
	var number: int = variants[(TerrainKit.cell_hash(col, row) >> 6) % variants.size()]
	return TerrainKitDef.key(HOUSE, RUIN, StringName(str(number)))


## The pieces of every bridge cell of `terrain` (`cols` wide): cell -> [deck key, pier key], the
## pier `&""` where none stands. `bridge` and `water` are the terrain indexes. A key the kit lacks
## in the bridge's variant takes the bare mask; one it lacks altogether is `&""`. The variant hashes
## the bridge's canonical cell under the map's `symmetry` (`MapRelief.SYM_*`; -1 none): the least
## of its cells and their partners (`MapSym.partner`), the same for a bridge and its mirror image,
## so the two seats' bridges match (B23).
@warning_ignore("integer_division")
static func bridge_pieces(
	kit: TerrainKitDef,
	terrain: PackedByteArray,
	cols: int,
	bridge: int,
	water: int,
	symmetry: int = -1
) -> Dictionary[int, Array]:
	var pieces: Dictionary[int, Array] = {}
	if bridge < 0 or cols <= 0:
		return pieces
	var rows: int = terrain.size() / cols
	var seen: PackedByteArray = PackedByteArray()
	seen.resize(terrain.size())
	for first: int in terrain.size():
		if terrain[first] != bridge or seen[first] != 0:
			continue
		var run: Array[int] = _component(terrain, cols, rows, first, seen)
		var axis: StringName = _axis(terrain, cols, rows, run, water)
		var key: int = _canonical(run, cols, rows, symmetry)
		var suffix: String = "_1" if (TerrainKit.cell_hash(key % cols, key / cols) >> 5) & 1 else ""
		var sides: Array = AXES[axis]
		for cell: int in run:
			var at: Vector2i = Vector2i(cell % cols, cell / cols)
			var deck: String = "%s_plain" % axis
			var pier: String = ""
			for side: Array in [sides[1], sides[2]]:
				var beyond: Vector2i = at + (side[1] as Vector2i)
				if _index_at(terrain, cols, rows, beyond) == bridge:
					continue
				if deck.ends_with("_plain"):
					deck = "%s_rail_%s" % [axis, side[0]]
				if pier == "" and _index_at(terrain, cols, rows, beyond) == water:
					pier = "%s_%s" % [axis, side[0]]
			pieces[cell] = [_variant(kit, DECK, deck, suffix), _variant(kit, PIER, pier, suffix)]
	return pieces


static func _variant(
	kit: TerrainKitDef, kind: StringName, mask: String, suffix: String
) -> StringName:
	if mask == "":
		return &""
	if kit.has_piece(BRIDGE, kind, StringName(mask + suffix)):
		return TerrainKitDef.key(BRIDGE, kind, StringName(mask + suffix))
	if kit.has_piece(BRIDGE, kind, StringName(mask)):
		return TerrainKitDef.key(BRIDGE, kind, StringName(mask))
	return &""


## The cell a bridge's variant hashes: its least cell, or under a `symmetry` (`MapRelief.SYM_*`)
## the least of its cells and their partners, which a bridge and its mirror image share. A
## transpose needs a square map; on any other the plain least cell.
static func _canonical(run: Array[int], cols: int, rows: int, symmetry: int) -> int:
	var mirrored: bool = (
		symmetry == MapRelief.SYM_HALF_TURN
		or (symmetry == MapRelief.SYM_TRANSPOSE and cols == rows)
	)
	var least: int = run[0]
	for cell: int in run:
		least = mini(least, cell)
		if mirrored:
			least = mini(least, MapSym.partner(cell, cols, rows, symmetry))
	return least


## The 4-connected bridge cells joined to `first`, marked in `seen`.
static func _component(
	terrain: PackedByteArray, cols: int, rows: int, first: int, seen: PackedByteArray
) -> Array[int]:
	var run: Array[int] = [first]
	seen[first] = 1
	var at: int = 0
	while at < run.size():
		var cell: int = run[at]
		at += 1
		for step: Vector2i in TerrainKit.EDGE_STEPS:
			var next: Vector2i = Vector2i(cell % cols, cell / cols) + step
			var index: int = next.y * cols + next.x
			if _index_at(terrain, cols, rows, next) == terrain[first] and seen[index] == 0:
				seen[index] = 1
				run.append(index)
	return run


## The axis whose two sides meet more water outside the run (`ne_sw` on a tie).
static func _axis(
	terrain: PackedByteArray, cols: int, rows: int, run: Array[int], water: int
) -> StringName:
	var wet: Dictionary[StringName, int] = {&"ne_sw": 0, &"nw_se": 0}
	for axis: StringName in AXES:
		for cell: int in run:
			var at: Vector2i = Vector2i(cell % cols, cell / cols)
			for side: int in [1, 2]:
				var step: Vector2i = AXES[axis][side][1]
				wet[axis] += int(_index_at(terrain, cols, rows, at + step) == water)
	return &"nw_se" if wet[&"nw_se"] > wet[&"ne_sw"] else &"ne_sw"


## The terrain index at `at`, -1 off the map.
static func _index_at(terrain: PackedByteArray, cols: int, rows: int, at: Vector2i) -> int:
	if at.x < 0 or at.x >= cols or at.y < 0 or at.y >= rows:
		return -1
	return terrain[at.y * cols + at.x]
