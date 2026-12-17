class_name Placement
extends RefCounted
## Whether a building fits (ADR 0017 section 2): one pure function over a PlacementInput, so the
## sim (applying PLACE, plan row P73b) and the view (the ghost's tint, ADR 0019) judge by the same
## code, once per PLACE or per redraw of the ghost and never in a per-tick loop. Integers only.
## Every array is read through a size guard, because a hand-built World need not size all of them
## (prepare() sizes `terrain_buildable` for the one terrain it derives, while a test may paint more
## over it): a tile whose terrain has no flag is not buildable.

## The first rule that fails, in this order: a tile outside the map (or a type with no footprint);
## a tile that is not buildable or costs 0 for foot (rock, water, another building); a mobile row
## whose disc touches the footprint, or a footprint over any building's exit or dock tile (ADR 0060
## section 5: whoever owns either building, so no new building closes a gate or a dock); no own
## building within `build_reach_tiles`; `building_cap`
## buildings already. The explored map is not read (ADR 0033 section 4): ground the player never
## saw may be built on, near their own buildings. Number 4 stays unused so the others keep theirs.
enum Reason {
	OK = 0,
	OUTSIDE = 1,
	GROUND = 2,
	OCCUPIED = 3,
	TOO_FAR = 5,
	CAP = 6,
}

## The foot class's list in `move_cost` starts at FOOT * cells.
const FOOT: int = World.MoveClass.FOOT


## The Reason `player` gets for a building of `type_index` with its top-left tile at (origin_col,
## origin_row). OCCUPIED counts a mobile row of any owner whose disc (centre and `type_radius`)
## touches the footprint rectangle, the edge included. A player who owns no building is TOO_FAR
## from every tile. `lag_ticks` (0 for the sim and the ghost) widens each mobile row's disc by the
## distance its type moves in that many ticks: a Command made from this state is applied
## `lag_ticks` ticks later (ADR 0038 section 1), and a unit that steps onto the footprint in between
## would get it dropped (P580). The margin is the unit's own step, the usual case; a separation
## push, a unit spawned or unloaded in the lag tick and the like stay a rare residual drop.
## `deployer_row` (ADR 0063 section 4) is the row of a vehicle that becomes this building where it
## stands: with a row given the reach is not tested (no TOO_FAR) and that row's own disc does not
## count for OCCUPIED; every other rule, every other mobile row included, is as for a PLACE.
static func reason(
	input: PlacementInput,
	player: int,
	type_index: int,
	origin_col: int,
	origin_row: int,
	lag_ticks: int = 0,
	deployer_row: int = -1
) -> int:
	var width: int = _entry(input.type_foot_w, type_index)
	var height: int = _entry(input.type_foot_h, type_index)
	if (
		width <= 0
		or height <= 0
		or origin_col < 0
		or origin_row < 0
		or origin_col + width > input.map_cols
		or origin_row + height > input.map_rows
	):
		return Reason.OUTSIDE
	if _bad_ground(input, origin_col, origin_row, width, height):
		return Reason.GROUND
	if (
		_occupied(input, origin_col, origin_row, width, height, lag_ticks, deployer_row)
		or _covers_gate(input, origin_col, origin_row, width, height)
	):
		return Reason.OCCUPIED
	return _reach_and_cap(input, player, origin_col, origin_row, width, height, deployer_row >= 0)


## The Reason a deploy gets by what `player` knows (ADR 0063 section 6): `reason` with a
## `deployer_row`, over `known`, an input holding only what the player knows
## (`PlacementKnown.build`: terrain plus the known footprints for the ground, own and seen mobile
## rows for OCCUPIED, the known buildings' exit and dock tiles). It never reads a hidden row, and a
## ghost over unseen ground shows green where the sim's check on arrival is the truth.
static func known_reason(
	known: PlacementInput,
	player: int,
	type_index: int,
	origin_col: int,
	origin_row: int,
	lag_ticks: int,
	deployer_row: int
) -> int:
	return reason(known, player, type_index, origin_col, origin_row, lag_ticks, deployer_row)


## Whether a footprint tile is not buildable, costs 0 for foot (a CLIFF does, so a footprint never
## holds one), or is a ramp tile or within `ramp_clearance_tiles` steps of one (ADR 0055 section 6).
static func _bad_ground(
	input: PlacementInput, col: int, line: int, width: int, height: int
) -> bool:
	var kinds: PackedByteArray = input.terrain
	var flags: PackedByteArray = input.terrain_buildable
	var cost: PackedByteArray = input.move_cost
	var cols: int = input.map_cols
	var foot_base: int = FOOT * cols * input.map_rows
	for y: int in range(line, line + height):
		for x: int in range(col, col + width):
			var cell: int = y * cols + x
			if (
				cell >= kinds.size()
				or foot_base + cell >= cost.size()
				or cost[foot_base + cell] == 0
			):
				return true
			var kind: int = kinds[cell]
			if kind >= flags.size() or flags[kind] == 0 or _near_ramp(input, x, y):
				return true
	return false


## Whether a ramp tile lies within `ramp_clearance_tiles` steps (|dx| + |dy|) of tile (x, y), the
## tile itself included. A map with no height layer has none.
static func _near_ramp(input: PlacementInput, x: int, y: int) -> bool:
	var heights: PackedByteArray = input.height
	if heights.is_empty():
		return false
	var reach: int = maxi(input.ramp_clearance_tiles, 0)
	for ny: int in range(maxi(y - reach, 0), mini(y + reach + 1, input.map_rows)):
		for nx: int in range(maxi(x - reach, 0), mini(x + reach + 1, input.map_cols)):
			var cell: int = ny * input.map_cols + nx
			if (
				absi(nx - x) + absi(ny - y) <= reach
				and cell < heights.size()
				and heights[cell] == MapRelief.RAMP
			):
				return true
	return false


## Whether the disc of a mobile row touches the footprint rectangle: the squared distance from its
## centre to the nearest point of the rectangle is at most the squared radius.
static func _occupied(
	input: PlacementInput,
	col: int,
	line: int,
	width: int,
	height: int,
	lag_ticks: int,
	deployer_row: int
) -> bool:
	var tile: int = World.MILLI_PER_TILE
	var left: int = col * tile
	var right: int = (col + width) * tile
	var top: int = line * tile
	var bottom: int = (line + height) * tile
	var types: PackedInt32Array = input.type_index
	var pos_x: PackedInt32Array = input.pos_x
	var pos_y: PackedInt32Array = input.pos_y
	var speeds: PackedInt32Array = input.type_speed
	var radii: PackedInt32Array = input.type_radius
	for row: int in mini(types.size(), mini(pos_x.size(), pos_y.size())):
		var type: int = types[row]
		var speed: int = _entry(speeds, type)
		if speed <= 0 or row == deployer_row:
			continue
		var dx: int = maxi(maxi(left - pos_x[row], pos_x[row] - right), 0)
		var dy: int = maxi(maxi(top - pos_y[row], pos_y[row] - bottom), 0)
		var radius: int = _entry(radii, type) + speed * lag_ticks
		if dx * dx + dy * dy <= radius * radius:
			return true
	return false


## Whether the footprint covers a building row's exit or dock tile: the building's footprint origin
## plus the type's offset turned to its facing (Buildings.facing on this map, as ProductionSpawn and
## Harvest turn them; an exit to Buildings.exit_facing, row 240). An offset of (0, 0) means none.
## One pass over the rows, two tiles a building.
@warning_ignore("integer_division")
static func _covers_gate(
	input: PlacementInput, col: int, line: int, width: int, height: int
) -> bool:
	var types: PackedInt32Array = input.type_index
	var pos_x: PackedInt32Array = input.pos_x
	var pos_y: PackedInt32Array = input.pos_y
	var rect: Rect2i = Rect2i(col, line, width, height)
	for row: int in mini(types.size(), mini(pos_x.size(), pos_y.size())):
		var type: int = types[row]
		var wide: int = _entry(input.type_foot_w, type)
		var tall: int = _entry(input.type_foot_h, type)
		if wide <= 0 or tall <= 0:
			continue
		var side: int = Buildings.facing(
			input.map_cols, input.map_rows, pos_x[row], pos_y[row], input.map_symmetry
		)
		var origin: Vector2i = Vector2i(
			(pos_x[row] - wide * World.TILE_CENTRE) / World.MILLI_PER_TILE,
			(pos_y[row] - tall * World.TILE_CENTRE) / World.MILLI_PER_TILE
		)
		var exit: Vector2i = Vector2i(
			_entry(input.type_exit_x, type), _entry(input.type_exit_y, type)
		)
		var dock: Vector2i = Vector2i(
			_entry(input.type_dock_x, type), _entry(input.type_dock_y, type)
		)
		var out: int = Buildings.exit_facing(side, _entry(input.type_exit_front, type))
		if _covers(rect, origin, exit, wide, out) or _covers(rect, origin, dock, wide, side):
			return true
	return false


## Whether `rect` holds the tile `origin` plus `offset` turned to `side` on an `n` x `n` footprint;
## an offset of (0, 0) is none.
static func _covers(rect: Rect2i, origin: Vector2i, offset: Vector2i, n: int, side: int) -> bool:
	return offset != Vector2i.ZERO and rect.has_point(origin + Buildings.turned(offset, n, side))


## TOO_FAR when no own building is within `build_reach_tiles` of the footprint (the Chebyshev gap:
## the larger of the empty tiles between the two rectangles on either axis, 0 when they touch; not
## tested with `no_reach`, a deploy), else CAP when the player has `building_cap` buildings or
## more, else OK. An own vehicle setting up (`deploy_cell` and `ready_tick` above 0, ADR 0063
## section 3) counts as a building for CAP, as its Headquarters will, but gives no reach.
@warning_ignore("integer_division")
static func _reach_and_cap(
	input: PlacementInput, player: int, col: int, line: int, width: int, height: int, no_reach: bool
) -> int:
	var owners: PackedInt32Array = input.owner
	var types: PackedInt32Array = input.type_index
	var pos_x: PackedInt32Array = input.pos_x
	var pos_y: PackedInt32Array = input.pos_y
	var foot_w: PackedInt32Array = input.type_foot_w
	var foot_h: PackedInt32Array = input.type_foot_h
	var reach: int = input.build_reach_tiles
	var count: int = _setting_up(input, player)
	var near: bool = false
	for row: int in mini(owners.size(), mini(types.size(), mini(pos_x.size(), pos_y.size()))):
		var wide: int = _entry(foot_w, types[row])
		var tall: int = _entry(foot_h, types[row])
		if owners[row] != player or wide <= 0 or tall <= 0:
			continue
		count += 1
		var origin_x: int = (pos_x[row] - wide * World.TILE_CENTRE) / World.MILLI_PER_TILE
		var origin_y: int = (pos_y[row] - tall * World.TILE_CENTRE) / World.MILLI_PER_TILE
		var gap_x: int = maxi(maxi(origin_x - (col + width), col - (origin_x + wide)), 0)
		var gap_y: int = maxi(maxi(origin_y - (line + height), line - (origin_y + tall)), 0)
		near = near or maxi(gap_x, gap_y) <= reach
	if not near and not no_reach:
		return Reason.TOO_FAR
	return Reason.CAP if count >= input.building_cap else Reason.OK


## How many own rows of `player` set up a deploy (`deploy_cell` and `ready_tick` above 0).
static func _setting_up(input: PlacementInput, player: int) -> int:
	var owners: PackedInt32Array = input.owner
	var cells: PackedInt32Array = input.deploy_cell
	var due: PackedInt32Array = input.ready_tick
	var count: int = 0
	for row: int in mini(owners.size(), mini(cells.size(), due.size())):
		count += int(owners[row] == player and cells[row] > 0 and due[row] > 0)
	return count


## `table[index]`, or 0 past the table.
static func _entry(table: PackedInt32Array, index: int) -> int:
	return table[index] if index >= 0 and index < table.size() else 0
