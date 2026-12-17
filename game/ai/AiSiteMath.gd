class_name AiSiteMath
extends RefCounted
## The economy's building-site geometry (plan row 142: split out of `AiEconomy`, which had reached
## gdlint's 1000-line cap, as a pure move with no behaviour change): the quarter turns of a base's
## frame, the explored ore cell nearest a point in that frame, and the walk round a footprint's ring
## to its dock point. Static functions only; they read the match through the `PlayerView` and
## `AiMemory` they are given and keep nothing.


## `off` turned by `turns` quarter turns clockwise on the screen (y grows downwards).
static func turned(off: Vector2i, turns: int) -> Vector2i:
	match turns % 4:
		1:
			return Vector2i(-off.y, off.x)
		2:
			return -off
		3:
			return Vector2i(off.y, -off.x)
	return off


## The explored ore cell of `kind` (-1: any kind) nearest the half-tile `centre`, a tie going to the
## one that comes first (row, then column) in the base's own frame (`turns`, `reflect`), turned
## back: two mirrored bases then pick mirrored cells. `skip_dry` passes over the cells the player
## sees DRY. (-1, -1) when no cell is ranked.
static func nearest_ore(
	view: PlayerView,
	memory: AiMemory,
	centre: Vector2i,
	kind: int,
	turns: int,
	reflect: bool,
	skip_dry: bool = false
) -> Vector2i:
	var least: int = 1 << 40
	var first: Vector2i = Vector2i.ZERO
	var found: Vector2i = Vector2i(-1, -1)
	var by_ground: bool = memory.relief_on() and not memory.relief.ground.is_empty()
	for index: int in view.ore_cells.size():
		var cell: int = view.ore_cells[index]
		if not view.is_explored(cell):
			continue  # Ore the player has not seen is not known to it (GDD pillar 4).
		if kind >= 0 and index < view.ore_kind.size() and view.ore_kind[index] != kind:
			continue  # The other faction's kind: its tankers would never take it.
		if skip_dry and view.ore_stage(index) == OreStage.DRY:
			continue  # Mined out as the player sees it (plan row 104).
		var off: Vector2i = Vector2i(
			cell % view.map_cols * 2 + 1 - centre.x, cell / view.map_cols * 2 + 1 - centre.y
		)
		var gap: int = off.x * off.x + off.y * off.y
		if by_ground:
			# On relief the ore is ranked by the way a unit walks (ADR 0055 section 11): a field
			# across a cliff is far, one no ramp leads to is not an option.
			gap = memory.relief.ground_at(cell)
			if gap < 0:
				continue
		var canon: Vector2i = turned(off, 4 - turns)
		if reflect:
			canon = Vector2i(canon.y, canon.x)
		if (
			gap < least
			or (gap == least and (canon.y < first.y or (canon.y == first.y and canon.x < first.x)))
		):
			least = gap
			first = canon
			found = Vector2i(cell % view.map_cols, cell / view.map_cols)
	return found


## The walk to `point`, a tile on the ring of the footprint at `origin` of `size`, that goes round
## the footprint: the least, over the ring tiles reached along an open arc of the ring from `point`
## (each way, up to the first ring tile the walk does not reach: relief, a building or ground cut
## off), of the walk there plus 10 a ring step from there to `point`. Only an entry counts: a ring
## tile with a reached neighbour off the ring and off the footprint, since `walk` was made without
## the footprint and may run through it (P697j: a dock in a pocket that only the footprint opened
## read as reached). -1 when no entry is on either arc or `point` is not on the ring (a dock with
## no open ring tile keeps its own tile, which `walk` gives then).
static func ring_walk_to(
	walk: PackedInt32Array, origin: Vector2i, size: Vector2i, point: Vector2i, cols: int, lines: int
) -> int:
	var length: int = ProductionSpawn.ring_length(size)
	var at_point: int = -1
	for at: int in length:
		if ProductionSpawn.ring_tile(origin, size, at) == point:
			at_point = at
			break
	if at_point < 0:
		if point.x < 0 or point.y < 0 or point.x >= cols or point.y >= lines:
			return -1
		return walk[point.y * cols + point.x]
	var best: int = -1
	for way: int in [1, -1]:
		for steps: int in length:
			var at: int = posmod(at_point + way * steps, length)
			var tile: Vector2i = ProductionSpawn.ring_tile(origin, size, at)
			var there: int = _walk_at(walk, tile, cols, lines)
			if there < 0:
				break
			if _entry(walk, origin, size, tile, cols, lines):
				var total: int = there + 10 * steps
				best = total if best < 0 else mini(best, total)
	return best


## `walk` at `tile`, -1 off the map.
static func _walk_at(walk: PackedInt32Array, tile: Vector2i, cols: int, lines: int) -> int:
	if tile.x < 0 or tile.y < 0 or tile.x >= cols or tile.y >= lines:
		return -1
	return walk[tile.y * cols + tile.x]


## Whether the ring tile `tile` of the footprint at `origin` of `size` has a neighbour (of its 8)
## that is neither on the ring nor in the footprint and that the walk reaches; a diagonal one only
## when neither tile of the corner it crosses is unreached (the ground walk cuts no blocked corner).
static func _entry(
	walk: PackedInt32Array, origin: Vector2i, size: Vector2i, tile: Vector2i, cols: int, lines: int
) -> bool:
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			var next: Vector2i = tile + Vector2i(dx, dy)
			var gap: Vector2i = next - origin
			if gap.x >= -1 and gap.y >= -1 and gap.x <= size.x and gap.y <= size.y:
				continue  # The footprint or its ring.
			if _walk_at(walk, next, cols, lines) < 0:
				continue
			if dx == 0 or dy == 0:
				return true
			if (
				_walk_at(walk, tile + Vector2i(dx, 0), cols, lines) >= 0
				and _walk_at(walk, tile + Vector2i(0, dy), cols, lines) >= 0
			):
				return true
	return false


## The cell a ground unit of building type `type` leaves by when the footprint's top-left tile is
## `origin` (P1215-2): the type's exit tile (`KnownGround.exit_offset`) turned to the side the
## building faces on this map (`Buildings.facing` of the footprint's centre, `Buildings.turned`), as
## `ProductionSpawn` takes it. -1 for a type that makes no ground unit (no INFANTRY or VEHICLES
## tab) or an exit off the map.
static func exit_cell(view: PlayerView, type: int, origin: Vector2i) -> int:
	if not makes_ground(view, type):
		return -1
	var tile: Vector2i = origin + _turned_exit(view, type, origin)
	if tile.x < 0 or tile.y < 0 or tile.x >= view.map_cols or tile.y >= view.map_rows:
		return -1
	return tile.y * view.map_cols + tile.x


## The cell a ground unit of `move_class` appears on at building type `type` with its footprint at
## `origin`, over `costs` (`KnownGround.costs_of`): `ProductionSpawn.tile_from`'s walk, the exit
## tile when it is open, else the first open ring tile from it, clockwise or (a transpose map's EAST
## or NORTH building, `Buildings.walks_back`) counter-clockwise. -1 for a type that makes no ground
## unit, or when no ring tile is open (P1215-2).
static func spawn_cell(
	view: PlayerView, type: int, origin: Vector2i, costs: PackedByteArray, move_class: int
) -> int:
	if not makes_ground(view, type):
		return -1
	var size: Vector2i = Vector2i(view.type_foot_w[type], view.type_foot_h[type])
	var side: int = _side(view, type, origin)
	var back: bool = (
		view.map_symmetry == MapRelief.SYM_TRANSPOSE
		and (side == Buildings.Facing.EAST or side == Buildings.Facing.NORTH)
	)
	var walked: Vector3i = ProductionSpawn.ring_walk(
		origin,
		size,
		_turned_exit(view, type, origin),
		back,
		costs,
		move_class,
		view.map_cols,
		view.map_rows
	)
	return -1 if walked.x < 0 else walked.y * view.map_cols + walked.x


## True when building type `type` makes ground units (its tab is INFANTRY or VEHICLES).
static func makes_ground(view: PlayerView, type: int) -> bool:
	if type < 0 or type >= view.type_produces.size():
		return false
	var tab: int = view.type_produces[type]
	return tab == PlayerView.Tab.INFANTRY or tab == PlayerView.Tab.VEHICLES


## True when producer type `producer` makes a unit of `move_class`: a moving type of its faction on
## the tab it produces (a barracks fields FOOT, a vehicle factory its vehicles' classes).
static func fields(view: PlayerView, producer: int, move_class: int) -> bool:
	if not makes_ground(view, producer):
		return false
	for type: int in view.type_tab.size():
		if (
			view.type_tab[type] == view.type_produces[producer]
			and view.type_speed[type] > 0
			and view.type_faction[type] == view.type_faction[producer]
			and view.type_move_class[type] == move_class
		):
			return true
	return false


## The facing of building type `type` with its footprint at `origin` on this map.
static func _side(view: PlayerView, type: int, origin: Vector2i) -> int:
	return Buildings.facing(
		view.map_cols,
		view.map_rows,
		origin.x * PlayerView.MILLI_PER_TILE + view.type_foot_w[type] * PlayerView.TILE_CENTRE,
		origin.y * PlayerView.MILLI_PER_TILE + view.type_foot_h[type] * PlayerView.TILE_CENTRE,
		view.map_symmetry
	)


## The exit offset of `type` turned to its exit's side at `origin` (Buildings.exit_facing).
static func _turned_exit(view: PlayerView, type: int, origin: Vector2i) -> Vector2i:
	var side: int = Buildings.exit_facing(
		_side(view, type, origin), KnownGround.exit_front(view, type)
	)
	return Buildings.turned(KnownGround.exit_offset(view, type), view.type_foot_w[type], side)
