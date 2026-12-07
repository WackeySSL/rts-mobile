extends RefCounted
## The dock-to-ore walk of one player (plan row P697g-0, report only): for each of the player's
## complete refineries, the ground distance from the point its tankers unload at (the sim's own
## `Harvest._dock`, with P697e's ring fallback) to the nearest ore cell they may take (the player's
## harvest kind in a mixed match, any kind otherwise) that still holds ore. The walk is one Dijkstra
## from all those cells over the harvester class's `move_cost` (buildings block, their footprints
## cost 0), 10 a straight step and 14 a diagonal one that cuts no blocked corner, as ReliefFacts'
## ground distance counts. `median_of` gives the lower median over the refineries, -1 when the
## player has no complete refinery, no harvester (the class and kind) or no reachable dock. It reads
## the World directly: it is a test harness's measure, never the AI's. Not a test suite.

const _STEP: int = 10
const _DIAGONAL: int = 14
const _DX8: Array[int] = [0, 1, 0, -1, 1, 1, -1, -1]
const _DY8: Array[int] = [-1, 0, 1, 0, -1, 1, 1, -1]


## The lower median of `player`'s dock walks, or -1 (see the file's comment).
static func median_of(world: World, player: int) -> int:
	var walks: PackedInt32Array = walks_of(world, player)
	if walks.is_empty():
		return -1
	walks.sort()
	return walks[(walks.size() - 1) / 2]


## The dock walk of each complete refinery of `player` whose dock reaches ore, in row order.
static func walks_of(world: World, player: int) -> PackedInt32Array:
	var walks: PackedInt32Array = PackedInt32Array()
	var tanker: int = -1
	for row: int in world.unit_count():
		if world.owner[row] == player and world.type_harvest[world.type_index[row]] > 0:
			tanker = row
			break
	if tanker < 0 or world.map_cols < 1:
		return walks
	var move_class: int = world.type_move_class[world.type_index[tanker]]
	var kind: int = Harvest._kind_of(world, tanker)
	var ground: PackedInt32Array = _ground(world, move_class, kind)
	for row: int in world.unit_count():
		var type: int = world.type_index[row]
		if world.owner[row] != player or world.build_left[row] != 0:
			continue
		if world.type_dock_x[type] == 0 and world.type_dock_y[type] == 0:
			continue
		var dock: Vector2i = Harvest._dock(world, row, move_class)
		var cell: int = world.cell_of(dock.x, dock.y)
		if cell >= 0 and ground[cell] >= 0:
			walks.append(ground[cell])
	return walks


## The ground distance of every cell from the nearest ore cell of `kind` (-1: any) that holds ore,
## for `move_class`; -1 where none is reached.
static func _ground(world: World, move_class: int, kind: int) -> PackedInt32Array:
	var cols: int = world.map_cols
	var cells: int = cols * world.map_rows
	var base: int = move_class * cells
	var dist: PackedInt32Array = PackedInt32Array()
	dist.resize(cells)
	dist.fill(-1)
	# Dial's algorithm: a bucket of cells per distance (steps are 10 or 14), drained in order of
	# distance; a cell popped at a distance above its best is stale and skipped.
	var buckets: Dictionary = {}
	var first: Array[int] = []
	for index: int in world.ore_cell.size():
		if world.ore_amount[index] <= 0:
			continue
		if kind >= 0 and index < world.ore_kind.size() and world.ore_kind[index] != kind:
			continue
		var cell: int = world.ore_cell[index]
		if dist[cell] != 0:
			dist[cell] = 0
			first.append(cell)
	buckets[0] = first
	var level: int = 0
	var top: int = 0
	while level <= top:
		var bucket: Array = buckets.get(level, [])
		buckets.erase(level)
		for cell: int in bucket:
			if dist[cell] != level:
				continue
			var x: int = cell % cols
			var y: int = cell / cols
			for k: int in 8:
				var nx: int = x + _DX8[k]
				var ny: int = y + _DY8[k]
				if nx < 0 or ny < 0 or nx >= cols or ny >= world.map_rows:
					continue
				var next: int = ny * cols + nx
				if world.move_cost[base + next] == 0:
					continue
				var step: int = _STEP
				if k >= 4:
					if world.move_cost[base + y * cols + nx] == 0:
						continue
					if world.move_cost[base + ny * cols + x] == 0:
						continue
					step = _DIAGONAL
				var through: int = level + step
				if dist[next] < 0 or through < dist[next]:
					dist[next] = through
					if not buckets.has(through):
						buckets[through] = []
					(buckets[through] as Array).append(next)
					top = maxi(top, through)
		level += 1
	return dist
