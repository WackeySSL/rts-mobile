class_name PlacementKnown
extends RefCounted
## The placement input of what one player knows (ADR 0063 section 6), for `Placement.known_reason`:
## a copy of the full input in which a hidden row is inert (type -1, so no rule reads it, and the
## row indexes stay the World's), the last-seen buildings are appended as rows, and the foot move
## cost is rebuilt from the terrain alone, then zeroed under the known footprints only: own
## buildings and the reserved footprints of own and seen vehicles setting up, seen enemy buildings
## and last-seen records. Run once per view and cached there; never in a per-tick loop. Integers
## only.


## `input` is the view's full input (its arrays are shared, never written), `terrain_cost` the
## World's terrain cost table, `known` one byte a row (0 = hidden: own and seen rows are not),
## the `ghost_*` columns the last-seen buildings (type, owner, centre in milli-tiles) and `reserved`
## the footprints own and seen vehicles hold while they set up. A record of the player's own is
## skipped (the rows hold it), as is one of a type without a footprint. `ground`, when given, is
## `bare_ground` of the same map, kept by a caller that builds more than once a match (the deploy
## aim, P861): it is static per match, and the copy taken of it is copy-on-write.
static func build(
	input: PlacementInput,
	terrain_cost: PackedByteArray,
	player: int,
	known: PackedByteArray,
	ghost_type: PackedInt32Array,
	ghost_owner: PackedInt32Array,
	ghost_x: PackedInt32Array,
	ghost_y: PackedInt32Array,
	reserved: Array[Rect2i],
	ground: PackedByteArray = PackedByteArray()
) -> PlacementInput:
	var out: PlacementInput = _shell(input)
	out.owner = input.owner.duplicate()
	out.type_index = input.type_index.duplicate()
	out.pos_x = input.pos_x.duplicate()
	out.pos_y = input.pos_y.duplicate()
	out.deploy_cell = input.deploy_cell.duplicate()
	out.ready_tick = input.ready_tick.duplicate()
	for row: int in out.type_index.size():
		if row >= known.size() or known[row] == 0:
			out.type_index[row] = -1
	for at: int in ghost_type.size():
		var wide: int = Placement._entry(input.type_foot_w, ghost_type[at])
		if ghost_owner[at] == player or wide <= 0:
			continue
		out.owner.append(ghost_owner[at])
		out.type_index.append(ghost_type[at])
		out.pos_x.append(ghost_x[at])
		out.pos_y.append(ghost_y[at])
	out.move_cost = _ground(input, terrain_cost) if ground.is_empty() else ground.duplicate()
	_block_rows(out)
	for rect: Rect2i in reserved:
		_zero(out, rect.position.x, rect.position.y, rect.size.x, rect.size.y)
	return out


## `input` with its map, tables and rule ints shared and no rows.
static func _shell(input: PlacementInput) -> PlacementInput:
	var out: PlacementInput = PlacementInput.new()
	out.map_cols = input.map_cols
	out.map_rows = input.map_rows
	out.terrain = input.terrain
	out.terrain_buildable = input.terrain_buildable
	out.height = input.height
	out.ramp_clearance_tiles = input.ramp_clearance_tiles
	out.explored = input.explored
	out.fog_cells = input.fog_cells
	out.fog_player_count = input.fog_player_count
	out.type_speed = input.type_speed
	out.type_radius = input.type_radius
	out.type_foot_w = input.type_foot_w
	out.type_foot_h = input.type_foot_h
	out.type_exit_x = input.type_exit_x
	out.type_exit_y = input.type_exit_y
	out.type_exit_front = input.type_exit_front
	out.type_dock_x = input.type_dock_x
	out.type_dock_y = input.type_dock_y
	out.map_symmetry = input.map_symmetry
	out.build_reach_tiles = input.build_reach_tiles
	out.building_cap = input.building_cap
	return out


## The move cost array with the foot block of the bare terrain (what `WorldLoad.set_terrain`
## writes: the terrain's foot cost, 0 on a cliff, 0 for a terrain with no cost row); `Placement`
## reads no other class. `bare_ground` is the same for a caller that keeps it.
static func bare_ground(input: PlacementInput, terrain_cost: PackedByteArray) -> PackedByteArray:
	return _ground(input, terrain_cost)


static func _ground(input: PlacementInput, terrain_cost: PackedByteArray) -> PackedByteArray:
	var classes: int = World.GROUND_CLASSES
	var cells: int = input.map_cols * input.map_rows
	var cost: PackedByteArray = PackedByteArray()
	cost.resize((Placement.FOOT + 1) * cells)
	var base: int = Placement.FOOT * cells
	for cell: int in mini(cells, input.terrain.size()):
		var kind: int = input.terrain[cell]
		var cliff: bool = cell < input.height.size() and input.height[cell] == MapRelief.CLIFF
		if not cliff and (kind + 1) * classes <= terrain_cost.size():
			cost[base + cell] = terrain_cost[kind * classes + Placement.FOOT]
	return cost


## Zeroes the footprint of every row with one (a hidden row's type is -1, so it has none).
@warning_ignore("integer_division")
static func _block_rows(out: PlacementInput) -> void:
	for row: int in out.type_index.size():
		var wide: int = Placement._entry(out.type_foot_w, out.type_index[row])
		var tall: int = Placement._entry(out.type_foot_h, out.type_index[row])
		if wide <= 0 or tall <= 0:
			continue
		_zero(
			out,
			(out.pos_x[row] - wide * World.TILE_CENTRE) / World.MILLI_PER_TILE,
			(out.pos_y[row] - tall * World.TILE_CENTRE) / World.MILLI_PER_TILE,
			wide,
			tall
		)


## Zeroes the foot cost of the width x height tiles from (col, line) that lie on the map.
static func _zero(out: PlacementInput, col: int, line: int, width: int, height: int) -> void:
	var base: int = Placement.FOOT * out.map_cols * out.map_rows
	for y: int in range(maxi(line, 0), mini(line + height, out.map_rows)):
		for x: int in range(maxi(col, 0), mini(col + width, out.map_cols)):
			out.move_cost[base + y * out.map_cols + x] = 0
