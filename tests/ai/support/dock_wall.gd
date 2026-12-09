extends RefCounted
## Row 134 probe (CI diagnostic only, not for merge): does a player's own building wall its
## refinery docks off the ore? At the bar tick it compares the dock walk (`dock_walk.gd`) with the
## walk when every own non-refinery building's footprint is open ("open"), and then with each such
## building alone opened. A building whose opening alone shortens the walk is a blocker. It opens
## footprints by writing their terrain cost into `move_cost` and puts every byte back before it
## returns, so the match plays on unchanged (the state hash shows it).

const DockWalk: GDScript = preload("res://tests/ai/support/dock_walk.gd")


## {walks, open_walks, blockers: [{type, origin, placed_tick, nth, walks}]} for `player`.
## `placed` maps a unit id to the tick it was first seen.
static func probe(world: World, player: int, placed: Dictionary) -> Dictionary:
	var out: Dictionary = {"walks": Array(DockWalk.walks_of(world, player))}
	var rows: Array[int] = []
	var nth_of: Dictionary = {}
	var nth: Dictionary = {}
	for row: int in world.unit_count():
		var type: int = world.type_index[row]
		if world.owner[row] != player or world.type_foot_w[type] <= 0:
			continue
		var key: StringName = world.type_ids[type]
		nth_of[key] = int(nth_of.get(key, 0)) + 1
		nth[row] = nth_of[key]
		if world.type_dock_x[type] != 0 or world.type_dock_y[type] != 0:
			continue  # A refinery: its own footprint stays.
		rows.append(row)
	var saved: Dictionary = _open(world, rows)
	out["open_walks"] = Array(DockWalk.walks_of(world, player))
	_restore(world, saved)
	var blockers: Array = []
	for row: int in rows:
		var one: Dictionary = _open(world, [row])
		var walks: PackedInt32Array = DockWalk.walks_of(world, player)
		_restore(world, one)
		if _shorter(walks, out["walks"]):
			var origin: Vector2i = world.footprint_origin(row)
			(
				blockers
				. append(
					{
						"type": String(world.type_ids[world.type_index[row]]),
						"origin": [origin.x, origin.y],
						"placed_tick": int(placed.get(world.unit_id[row], -1)),
						"nth": int(nth[row]),
						"walks": Array(walks),
					}
				)
			)
	out["blockers"] = blockers
	return out


## Notes the first tick each building of any player is seen.
static func note(world: World, placed: Dictionary) -> void:
	for row: int in world.unit_count():
		if world.type_foot_w[world.type_index[row]] > 0 and not placed.has(world.unit_id[row]):
			placed[world.unit_id[row]] = world.tick


static func _shorter(walks: PackedInt32Array, before: Array) -> bool:
	if walks.size() > before.size():
		return true  # A dock that reached no ore now does.
	var sum_now: int = 0
	var sum_before: int = 0
	for walk: int in walks:
		sum_now += walk
	for walk: int in before:
		sum_before += int(walk)
	return walks.size() == before.size() and sum_now < sum_before


static func _open(world: World, rows: Array) -> Dictionary:
	var saved: Dictionary = {}
	var cells: int = world.map_cols * world.map_rows
	for row: int in rows:
		var type: int = world.type_index[row]
		var origin: Vector2i = world.footprint_origin(row)
		for dy: int in world.type_foot_h[type]:
			for dx: int in world.type_foot_w[type]:
				var x: int = origin.x + dx
				var y: int = origin.y + dy
				if x < 0 or y < 0 or x >= world.map_cols or y >= world.map_rows:
					continue
				var cell: int = y * world.map_cols + x
				for move_class: int in World.GROUND_CLASSES:
					var index: int = move_class * cells + cell
					if not saved.has(index):
						saved[index] = world.move_cost[index]
					world.move_cost[index] = world.terrain_cost[
						world.terrain[cell] * World.GROUND_CLASSES + move_class
					]
	return saved


static func _restore(world: World, saved: Dictionary) -> void:
	for index: int in saved:
		world.move_cost[index] = saved[index]
