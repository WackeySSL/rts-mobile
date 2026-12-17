class_name AiHomeWalk
extends RefCounted
## Row 251: where a refinery search walks from while no own-kind ore is known (`AiEconomy`'s home
## walk), and which tiles count as open known ground for it. Reads only the costs a `PlayerView`
## gives (`KnownGround.costs_of`) and the view's map and footprint data; keeps nothing. Pure,
## integers only, no Node.


## The open cells (cost above 0 in `costs` for `move_class`) of the ring round the footprint at
## `anchor` of `size` (the base's Headquarters, else the first building the census found, at that
## building's own size); empty with no anchor (x below 0). The walk starts there and never walks
## through the anchor itself, so a pocket only the anchor touches stays out of reach.
static func ring_cells(
	costs: PackedByteArray, move_class: int, view: PlayerView, anchor: Vector2i, size: Vector2i
) -> PackedInt32Array:
	var cells: PackedInt32Array = PackedInt32Array()
	if anchor.x < 0:
		return cells
	var cols: int = view.map_cols
	var base: int = move_class * cols * view.map_rows
	var inner: Rect2i = Rect2i(anchor, size)
	for y: int in range(anchor.y - 1, anchor.y + size.y + 1):
		for x: int in range(anchor.x - 1, anchor.x + size.x + 1):
			if inner.has_point(Vector2i(x, y)) or x < 0 or y < 0:
				continue
			if x >= cols or y >= view.map_rows:
				continue
			if costs[base + y * cols + x] > 0:
				cells.append(y * cols + x)
	return cells


## True when a cell of the footprint of building type `head` on `tile` is off the map or costs 0
## in `costs` for `move_class` (a cliff, ground the class cannot cross, or a known building).
static func covers_closed(
	costs: PackedByteArray, move_class: int, view: PlayerView, head: int, tile: Vector2i
) -> bool:
	var cols: int = view.map_cols
	var base: int = move_class * cols * view.map_rows
	for y: int in range(tile.y, tile.y + view.type_foot_h[head]):
		for x: int in range(tile.x, tile.x + view.type_foot_w[head]):
			if x < 0 or y < 0 or x >= cols or y >= view.map_rows:
				return true
			if costs[base + y * cols + x] == 0:
				return true
	return false
