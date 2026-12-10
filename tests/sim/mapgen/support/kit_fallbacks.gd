extends RefCounted
## Counts the kit fallbacks of a generated map without a scene (plan row P696): the pieces the
## view would substitute or leave out, read from `MapGen.Result` the way `GroundLayer` and
## `WallLayer` read the snapshot. Shared by the quality suite (test_mapgen_quality.gd, a pinned
## count over a sample) and the sweep (run_mapgen_quality.gd). Not a suite.
## - ground: a water cell or a rock cell (the terrains whose kit has a `shore` or `edge` kind,
##   P656g) whose 8 neighbours differ from it and either lie outside the 37 exact patterns
##   (`MapOutline.exact_key` is empty: the kit then takes the nearest piece; a rock cell with only
##   water beside it is exempt) or get no piece from
##   `TerrainKit.edge_key` (a rock cell beside water only has none by design, so only a rock cell
##   with a land neighbour counts). The ramp frames and the cells beside them are left out, as in
##   tests/view/test_edge_classes.gd (the outline pass leaves them as they are).
## - ramps: a ramp cell whose wanted piece the kit lacks (`RampKit.is_fallback`), over the ramp
##   list and the height layer `WallLayer` builds.
## - props: woods cells when the kit has no tree piece, house cells with no house piece
##   (`PropKit.house_key`), bridge cells with no deck piece (`PropKit.bridge_pieces`), all on low
##   ground as `WallLayer` draws them. A pier or a stone variant that falls back to the bare mask
##   is not counted: `bridge_pieces` does not say it.

const KIT_PATH: String = "res://assets/art/terrain/kit.tres"
const SHORE_KINDS: Array[StringName] = [&"shore", &"edge"]


static func kit() -> TerrainKitDef:
	return load(KIT_PATH) as TerrainKitDef


## The {ground, ramps, props} counts of `result` on `terrain` with the kit `kit_def`; `symmetry`
## is the preset's (the bridges' variants hash by it).
static func count(
	result: MapGen.Result, terrain: TerrainSetDef, kit_def: TerrainKitDef, symmetry: int
) -> Dictionary[String, int]:
	var out: Dictionary[String, int] = {"ground": 0, "ramps": 0, "props": 0}
	if not result.ok:
		return out
	var size: int = result.cols
	var ids: Array[StringName] = []
	var index_of: Dictionary[int, int] = {}
	for at: int in terrain.terrains.size():
		ids.append(terrain.terrains[at].id)
		index_of[terrain.terrains[at].symbol.unicode_at(0)] = at
	var indexes: PackedByteArray = PackedByteArray()  # The terrain index of each cell.
	var drawn: PackedByteArray = PackedByteArray()  # The index its ground draws (house, bridge).
	for cell: int in size * size:
		var at: int = index_of.get(result.ground[cell], 0)
		indexes.append(at)
		var ground: int = ids.find(PropKit.ground_of(ids[at]))
		drawn.append(ground if ground >= 0 else at)
	var height: PackedByteArray = MapRelief.derive(result.levels, size, size)
	out["ground"] = _ground_edges(result, ids, drawn, kit_def)
	out["ramps"] = _ramps(height, size, kit_def)
	out["props"] = _props(result, ids, indexes, height, kit_def, symmetry)
	return out


@warning_ignore("integer_division")
static func _ground_edges(
	result: MapGen.Result, ids: Array[StringName], drawn: PackedByteArray, kit_def: TerrainKitDef
) -> int:
	var size: int = result.cols
	var found: int = 0
	for cell: int in size * size:
		var own: StringName = ids[drawn[cell]]
		var kinds: PackedStringArray = kit_def.kinds.get(own, PackedStringArray())
		if not (kinds.has(&"shore") or kinds.has(&"edge")) or _beside_a_frame(result, cell):
			continue
		var x: int = cell % size
		var y: int = cell / size
		var bits: int = MapOutline.around(drawn, size, x, y)
		if bits == 0:
			continue
		var edges: Array[StringName] = []
		var diagonals: Array[StringName] = []
		var land: bool = false
		for step: Vector2i in TerrainKit.EDGE_STEPS:
			edges.append(_id_at(ids, drawn, size, x + step.x, y + step.y))
		for step: Vector2i in TerrainKit.DIAGONAL_STEPS:
			diagonals.append(_id_at(ids, drawn, size, x + step.x, y + step.y))
		for id: StringName in edges + diagonals:
			land = land or (id != &"" and id != own and id != PropKit.WATER)
		var key: StringName = TerrainKit.edge_key(kit_def, own, edges, diagonals, Vector2i(x, y))
		# A rock cell beside water only has no edge by design: it counts with a land neighbour.
		var outside: bool = MapOutline.exact_key(bits) == &"" and (own == PropKit.WATER or land)
		var missing: bool = key == &"" and (own == PropKit.WATER or land)
		found += int(outside or missing)
	return found


@warning_ignore("integer_division")
static func _ramps(height: PackedByteArray, size: int, kit_def: TerrainKitDef) -> int:
	var ramps: PackedInt32Array = Relief.ramp_list(height, size, size)
	var by_cell: PackedInt32Array = Relief.ramp_index(ramps, size, size)
	var found: int = 0
	for cell: int in size * size:
		if height[cell] == MapRelief.RAMP and by_cell[cell] >= 0:
			var col: int = cell % size
			var row: int = cell / size
			found += int(RampKit.is_fallback(kit_def, ramps, by_cell[cell], col, row, height, size))
	return found


@warning_ignore("integer_division")
static func _props(
	result: MapGen.Result,
	ids: Array[StringName],
	indexes: PackedByteArray,
	height: PackedByteArray,
	kit_def: TerrainKitDef,
	symmetry: int
) -> int:
	var size: int = result.cols
	var woods: int = ids.find(PropKit.WOODS)
	var house: int = ids.find(PropKit.HOUSE)
	var bridge: int = ids.find(PropKit.BRIDGE)
	var found: int = 0
	var treeless: bool = kit_def.variants_of(PropKit.WOODS, PropKit.TREE).is_empty()
	for cell: int in size * size:
		if height[cell] != MapRelief.LOW:
			continue  # WallLayer draws props on low ground only.
		if indexes[cell] == woods and treeless:
			found += 1
		elif indexes[cell] == house:
			found += int(PropKit.house_key(kit_def, cell % size, cell / size) == &"")
	var decks: Dictionary[int, Array] = PropKit.bridge_pieces(
		kit_def, indexes, size, bridge, ids.find(PropKit.WATER), symmetry
	)
	for cell: int in decks:
		found += int(decks[cell][0] == &"")
	return found


static func _id_at(
	ids: Array[StringName], drawn: PackedByteArray, size: int, x: int, y: int
) -> StringName:
	if x < 0 or y < 0 or x >= size or y >= size:
		return &""
	return ids[drawn[y * size + x]]


@warning_ignore("integer_division")
static func _beside_a_frame(result: MapGen.Result, cell: int) -> bool:
	var size: int = result.cols
	if result.kept.size() != size * size:
		return false  # The fallback recipe has no ramp frames.
	if result.kept[cell] == 1:
		return true
	for step: Vector2i in TerrainKit.EDGE_STEPS:
		var x: int = cell % size + step.x
		var y: int = cell / size + step.y
		if x >= 0 and y >= 0 and x < size and y < size and result.kept[y * size + x] == 1:
			return true
	return false
