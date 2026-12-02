class_name MapDef
extends Resource
## A tile map as text (ADR 0008 section 1): one string per tile row, one character per tile, all
## rows the same length, every character a symbol of `terrain`.

## The entries a TerrainDef.cost must have: one per movement class (foot, wheeled, tracked).
const _COST_ENTRIES: int = 3
## The largest cost (ADR 0008 section 1). World keeps a cost in a byte.
const _COST_MAX: int = 40

@export var rows: PackedStringArray = PackedStringArray()
@export var terrain: TerrainSetDef
## What each ore field is, `oil` or `gas`, for the view only (ADR 0023 section 11; WorldLoad never
## reads it, so no hash or digest depends on it). A field is a group of ore tiles joined side to
## side or corner to corner, numbered by its lowest tile index, in the order `World.ore_cell` lists
## it. Empty = no kinds given.
@export var field_kinds: PackedStringArray = PackedStringArray()
## The map's ground look for the view only (plan row P551): a folder name under
## `assets/art/svg/ground_looks/` whose tiles stand in for the terrain's own `a` and `b` diamonds,
## a terrain at a time (`GroundAtlas`). WorldLoad never reads it, so no hash or digest depends on
## it. Empty = the standard tiles.
@export var ground_look: StringName = &""
## For the view only, like `ground_look` (WorldLoad never reads it; plan row P716w): scenery laid on
## the ground, a look of `MissionObjects` (the `wreck`) per cell of `decal_cells`, drawn once the
## player has explored its cell. The two lists have one entry per decal.
@export var decal_looks: Array[StringName] = []
@export var decal_cells: Array[Vector2i] = []
## The height layer (ADR 0055 section 2): one string per tile row like `rows`, one character per
## tile, `0` low, `1` high, `r` ramp. Empty = every tile is low, so a flat map's file is unchanged.
## `MapRelief` validates it and derives the cliffs at load.
@export var heights: PackedStringArray = PackedStringArray()
## For the view only, like `ground_look` (WorldLoad never reads it): whether the view raises this
## map's rock and draws its relief.
@export var relief: bool = false
## The map's symmetry for two players (ADR 0055 section 8): `MapRelief.SYM_HALF_TURN` (0) or
## `SYM_TRANSPOSE` (1). Static data; WorldLoad copies it to `World.map_symmetry`, unhashed.
@export_enum("half_turn", "transpose") var symmetry: int = 0


## Width (the length of the first row) and height in tiles. Zero without rows.
func size_tiles() -> Vector2i:
	if rows.is_empty():
		return Vector2i.ZERO
	return Vector2i(len(rows[0]), rows.size())


## One text per problem, empty when the map is valid: an empty map, a missing terrain set, a null,
## repeated-symbol or wrong-cost-count terrain, a cost outside 0..40, a row of the wrong length,
## and the first unknown symbol of a row; then, when the rows are sound, `MapRelief.problems` (the
## height layer, ADR 0055 section 2) read with `rules`' ramp numbers (null = RulesDef's defaults)
## and the cells in `starts` (building footprints, for the ring 1 rule). It runs at load time, so
## its messages are reviewed allocations (`# alloc-ok`).
func validate(
	rules: RulesDef = null, starts: PackedInt32Array = PackedInt32Array()
) -> PackedStringArray:
	var problems: PackedStringArray = PackedStringArray()
	var size: Vector2i = size_tiles()
	if size.x == 0 or size.y == 0:
		problems.append("map has no tiles")
	if terrain == null:
		problems.append("map has no terrain set")
	var symbols: Dictionary[String, bool] = {}
	if terrain != null:
		for i: int in terrain.terrains.size():
			var def: TerrainDef = terrain.terrains[i]
			if def == null:
				problems.append("terrain %d is null" % i)
				continue
			if symbols.has(def.symbol):
				problems.append("terrain %d repeats symbol '%s'" % [i, def.symbol])  # alloc-ok
			symbols[def.symbol] = true
			if def.cost.size() != _COST_ENTRIES:
				problems.append(
					"terrain %d has %d costs, expected %d" % [i, def.cost.size(), _COST_ENTRIES]  # alloc-ok
				)
			for entry: int in def.cost.size():
				var cost: int = def.cost[entry]
				if cost < 0 or cost > _COST_MAX:
					problems.append(
						"terrain %d cost %d is %d, expected 0..%d" % [i, entry, cost, _COST_MAX]  # alloc-ok
					)
	for y: int in rows.size():
		var row: String = rows[y]
		if len(row) != size.x:
			problems.append("row %d has %d tiles, expected %d" % [y, len(row), size.x])  # alloc-ok
		if terrain == null:
			continue
		for x: int in len(row):
			if not symbols.has(row[x]):
				problems.append("row %d column %d: unknown symbol '%s'" % [y, x, row[x]])  # alloc-ok
				break
	if problems.is_empty():
		problems.append_array(MapRelief.problems(self, rules, starts))
	return problems
