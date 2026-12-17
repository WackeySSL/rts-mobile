class_name KnownGround
extends RefCounted
## The ground one player knows (plan row P697g), for the AI's refinery sites: the move costs of a
## class as the player knows them, and the walk from a cell over them. It reads the World only
## through a `PlayerView` (ADR 0020 section 1) and keeps nothing; the arrays it returns are its own.
## Pure, integers only, no Node.

## The eight steps of `walk_from`: the four straight ones first, then the diagonals.
const _DX: Array[int] = [0, 1, 0, -1, 1, 1, -1, -1]
const _DY: Array[int] = [-1, 0, 1, 0, -1, 1, 1, -1]
const _STEP: int = 10
const _DIAGONAL: int = 14


## The exit offset of building type `type`, authored for the SOUTH side (`World.type_exit_x/y`,
## static type data from the view's placement input; (0, 0) for none or an unknown type; P1215-2).
static func exit_offset(view: PlayerView, type: int) -> Vector2i:
	var input: PlacementInput = view._input
	if type < 0 or type >= input.type_exit_x.size() or type >= input.type_exit_y.size():
		return Vector2i.ZERO
	return Vector2i(input.type_exit_x[type], input.type_exit_y[type])


## Whether building type `type`'s exit keeps to the SOUTH and EAST walls (`World.type_exit_front`,
## row 240): 1 or 0, 0 for an unknown type.
static func exit_front(view: PlayerView, type: int) -> int:
	var input: PlacementInput = view._input
	if type < 0 or type >= input.type_exit_front.size():
		return 0
	return input.type_exit_front[type]


## The move costs `view`'s player knows for `move_class`, laid out as `World.move_cost` (one plane
## of map cells per class; only `move_class`'s is filled): the terrain's cost (0 on a cliff, as
## `WorldLoad.set_terrain` writes it), and 0 under every footprint the player knows of: its own and
## its seen buildings and the last-seen ones (`PlayerView._known_input`). A building under fog it
## has never seen is not there for it (GDD pillar 4). The dock rule (`Harvest.dock_point`) and
## `walk_from` read the same array.
@warning_ignore("integer_division")
static func costs_of(view: PlayerView, move_class: int) -> PackedByteArray:
	var classes: int = World.GROUND_CLASSES
	var cols: int = view.map_cols
	var lines: int = view.map_rows
	var cells: int = cols * lines
	var costs: PackedByteArray = PackedByteArray()
	costs.resize(World.MoveClass.size() * cells)
	if move_class < 0 or move_class >= classes:
		return costs
	var input: PlacementInput = view._input
	var terrain_cost: PackedByteArray = view._terrain_cost
	var base: int = move_class * cells
	for cell: int in mini(cells, input.terrain.size()):
		var kind: int = input.terrain[cell]
		var cliff: bool = cell < input.height.size() and input.height[cell] == MapRelief.CLIFF
		if not cliff and (kind + 1) * classes <= terrain_cost.size():
			costs[base + cell] = terrain_cost[kind * classes + move_class]
	var known: PlacementInput = view._known_input()
	for row: int in known.type_index.size():
		var wide: int = Placement._entry(known.type_foot_w, known.type_index[row])
		var tall: int = Placement._entry(known.type_foot_h, known.type_index[row])
		if wide <= 0 or tall <= 0:
			continue
		var col: int = (known.pos_x[row] - wide * World.TILE_CENTRE) / World.MILLI_PER_TILE
		var line: int = (known.pos_y[row] - tall * World.TILE_CENTRE) / World.MILLI_PER_TILE
		for y: int in range(maxi(line, 0), mini(line + tall, lines)):
			for x: int in range(maxi(col, 0), mini(col + wide, cols)):
				costs[base + y * cols + x] = 0
	return costs


## The ground distance of every cell of a `cols` x `lines` map from `cell` over `costs` (as
## `costs_of` gives them) for `move_class`; -1 where it cannot walk: `walk_from_cells` from one
## cell.
static func walk_from(
	costs: PackedByteArray, move_class: int, cols: int, lines: int, cell: int
) -> PackedInt32Array:
	return walk_from_cells(costs, move_class, cols, lines, PackedInt32Array([cell]))


## The ground distance of every cell from the nearest of `starts` (cells off the map are skipped),
## over `costs` for `move_class`; -1 where it cannot walk. 10 a straight step and 14 a diagonal one
## that cuts no closed corner, as ReliefFacts' ground distance counts. A start is 0 whatever its own
## cost, or `start_at[i]` (0 or more) for `starts[i]` when given (P1215-2: one walk from many
## sources, each with its own head start). Dial's buckets: the steps are 10 or 14, so the cells are
## settled in order of distance. The buckets allocate inside the loop (`# alloc-ok`): this runs at
## event cadence, once per refinery search, never in a tick.
@warning_ignore("integer_division")
static func walk_from_cells(
	costs: PackedByteArray,
	move_class: int,
	cols: int,
	lines: int,
	starts: PackedInt32Array,
	start_at: PackedInt32Array = PackedInt32Array()
) -> PackedInt32Array:
	var cells: int = cols * lines
	var dist: PackedInt32Array = PackedInt32Array()
	dist.resize(cells)
	dist.fill(-1)
	var base: int = move_class * cells
	if move_class < 0 or base + cells > costs.size():
		return dist
	var buckets: Dictionary = {0: []}
	var level: int = 0
	var top: int = 0
	for index: int in starts.size():
		var cell: int = starts[index]
		var at: int = maxi(start_at[index], 0) if index < start_at.size() else 0
		if cell >= 0 and cell < cells and (dist[cell] < 0 or at < dist[cell]):
			dist[cell] = at
			if not buckets.has(at):
				buckets[at] = []  # alloc-ok
			(buckets[at] as Array).append(cell)
			top = maxi(top, at)
	while level <= top:
		var bucket: Array = buckets.get(level, [])  # alloc-ok
		buckets.erase(level)
		for here: int in bucket:
			if dist[here] != level:
				continue
			var x: int = here % cols
			var y: int = here / cols
			for k: int in 8:
				var nx: int = x + _DX[k]
				var ny: int = y + _DY[k]
				if nx < 0 or ny < 0 or nx >= cols or ny >= lines:
					continue
				var next: int = ny * cols + nx
				if costs[base + next] == 0:
					continue
				var step: int = _STEP
				if k >= 4:
					if costs[base + y * cols + nx] == 0 or costs[base + ny * cols + x] == 0:
						continue
					step = _DIAGONAL
				var through: int = level + step
				if dist[next] < 0 or through < dist[next]:
					dist[next] = through
					if not buckets.has(through):
						buckets[through] = []  # alloc-ok
					(buckets[through] as Array).append(next)
					top = maxi(top, through)
		level += 1
	return dist
