extends GdUnitTestSuite
## The pure cores behind the refinery dock and the exit walk (plan row P697g): `ProductionSpawn.
## open_at` is `World.is_passable` over a cost array, `ring_walk` is `tile_from`'s walk and
## `Harvest.dock_point` is `_dock`'s rule, so the AI's site ranking and the sim read one rule.

const Worlds: GDScript = preload("res://tests/sim/support/harvest_worlds.gd")


## `open_at` answers as `World.is_passable` for every cell of the map and one past each end, for
## every class and one past them; a map with no columns is open everywhere.
func test_open_at_is_is_passable_over_a_cost_array() -> void:
	var rows: Array[String] = Worlds.grass(6, 5, [Vector2i(2, 2)])
	rows[1] = "..~#.."
	var world: World = Worlds.world(rows)
	var cells: int = world.map_cols * world.map_rows
	for move_class: int in range(-1, World.MoveClass.size() + 1):
		for cell: int in range(-1, cells + 1):
			(
				assert_bool(
					ProductionSpawn.open_at(
						world.move_cost, move_class, world.map_cols, world.map_rows, cell
					)
				)
				. override_failure_message("class %d cell %d" % [move_class, cell])
				. is_equal(world.is_passable(cell, move_class))
			)
	assert_bool(ProductionSpawn.open_at(PackedByteArray(), 0, 0, 0, 7)).is_true()
	assert_bool(ProductionSpawn.open_at(world.move_cost, 0, 6, 5, cells)).is_false()


## `dock_point` keeps an open dock (no ring tile looked at), takes the first open ring tile of a
## closed one, and keeps the dock when the whole ring is closed.
func test_dock_point_keeps_an_open_dock_walks_a_closed_one_and_keeps_it_when_nothing_is_open(
) -> void:
	var rows: Array[String] = Worlds.grass(7, 7)
	var world: World = Worlds.world(rows)
	var size: Vector2i = Vector2i(3, 3)
	var origin: Vector2i = Vector2i(2, 2)
	var dock: Vector2i = Vector2i(1, 3)  # The tile below the footprint's middle.
	var open: Vector3i = Harvest.dock_point(origin, size, dock, false, world.move_cost, 1, 7, 7)
	assert_array([open.x, open.y, open.z]).is_equal([3, 5, 0])
	var water: int = world.terrain_ids.find(&"water")
	world.set_terrain(5 * 7 + 3, water)
	var walked: Vector3i = Harvest.dock_point(origin, size, dock, false, world.move_cost, 1, 7, 7)
	assert_array([walked.x, walked.y]).is_equal([2, 5])
	assert_int(walked.z).is_greater(1)
	for at: int in ProductionSpawn.ring_length(size):
		var ring: Vector2i = ProductionSpawn.ring_tile(origin, size, at)
		world.set_terrain(ring.y * 7 + ring.x, water)
	var none: Vector3i = Harvest.dock_point(origin, size, dock, false, world.move_cost, 1, 7, 7)
	assert_array([none.x, none.y, none.z]).is_equal([3, 5, ProductionSpawn.ring_length(size)])


## Row 127: a footprint against the map's east or west edge whose dock falls off the map. The dock
## tile is closed, as water is, so the tankers unload on the first open ring tile; before, its cell
## index wrapped to the next line's open grass and they aimed at a tile no one can reach.
func test_a_dock_off_the_map_edge_is_closed_and_walks_the_ring() -> void:
	var world: World = Worlds.world(Worlds.grass(7, 7))
	var size: Vector2i = Vector2i(3, 3)
	var east: Vector3i = Harvest.dock_point(
		Vector2i(4, 2), size, Vector2i(3, 1), false, world.move_cost, 1, 7, 7
	)
	assert_bool(east.x >= 0 and east.x < 7 and east.y >= 0 and east.y < 7).is_true()
	assert_int(east.z).is_greater(0)
	var west: Vector3i = Harvest.dock_point(
		Vector2i(0, 2), size, Vector2i(-1, 1), false, world.move_cost, 1, 7, 7
	)
	assert_bool(west.x >= 0 and west.x < 7 and west.y >= 0 and west.y < 7).is_true()
	assert_int(west.z).is_greater(0)
	var south: Vector3i = Harvest.dock_point(
		Vector2i(2, 4), size, Vector2i(1, 3), false, world.move_cost, 1, 7, 7
	)
	assert_bool(south.y < 7).is_true()  # Off the foot: closed before too (its cell is past the map).
	# The same dock on the map's inside stays where it is, with no ring tile looked at.
	var inside: Vector3i = Harvest.dock_point(
		Vector2i(1, 2), size, Vector2i(3, 1), false, world.move_cost, 1, 7, 7
	)
	assert_array([inside.x, inside.y, inside.z]).is_equal([4, 3, 0])
	# With no map every tile is open, as `open_at` has it.
	var none: Vector3i = Harvest.dock_point(
		Vector2i(4, 2), size, Vector2i(3, 1), false, PackedByteArray(), 1, 0, 0
	)
	assert_array([none.x, none.y, none.z]).is_equal([7, 3, 0])


## Row 133: the refinery of kestrel_flats 56 seed 24 (both seats, mirrored), cut from the map (rows
## 40-47, columns 0-15; the footprint at columns 6-8, rows 43-45, left as grass as the AI's costs
## have it). Its dock tile (9, 44) is rock, and the ring walk's first open tile, (9, 43), is a
## pocket: rock to its north, east and south, the refinery to its west. A full tanker coming from
## the west had no route to it and waited for the rest of the match. The walk passes the pocket
## now, in both directions, and so does a dock tile that is itself the pocket; the point it gives
## can be entered.
func test_a_dock_in_a_pocket_walks_the_ring_and_an_open_dock_stays() -> void:
	var rows: Array[String] = [
		".........###....",
		".........###.##.",
		".........####...",
		"..........###..#",
		".........#..##.#",
		"..........#..###",
		"..............##",
		".........#.#..#.",
	]
	var world: World = Worlds.world(rows)
	var costs: PackedByteArray = world.move_cost
	var origin: Vector2i = Vector2i(6, 3)
	var size: Vector2i = Vector2i(3, 3)
	assert_bool(Harvest.dock_enterable(Vector2i(9, 3), origin, size, costs, 1, 16, 8)).is_false()
	for dock: Vector2i in [Vector2i(3, 1), Vector2i(3, 0)]:
		for back: bool in [false, true]:
			var point: Vector3i = Harvest.dock_point(origin, size, dock, back, costs, 1, 16, 8)
			var tile: Vector2i = Vector2i(point.x, point.y)
			var case: String = "dock %s back %s: %s" % [dock, back, tile]
			assert_bool(tile == Vector2i(9, 3)).override_failure_message(case).is_false()
			assert_int(point.z).is_greater(0)
			assert_bool(ProductionSpawn.open_at(costs, 1, 16, 8, tile.y * 16 + tile.x)).is_true()
			(
				assert_bool(Harvest.dock_enterable(tile, origin, size, costs, 1, 16, 8))
				. override_failure_message(case)
				. is_true()
			)
	# The walk before row 133 took the pocket (the seat's walk goes back, two tiles looked at).
	var old: Vector3i = ProductionSpawn.ring_walk(
		origin, size, Vector2i(3, 1), true, costs, 1, 16, 8
	)
	assert_array([old.x, old.y, old.z]).is_equal([9, 3, 2])
	# The control: the same refinery with its east side open keeps its dock, no ring tile looked at.
	rows[3] = "................"
	var open: World = Worlds.world(rows)
	var kept: Vector3i = Harvest.dock_point(
		origin, size, Vector2i(3, 0), false, open.move_cost, 1, 16, 8
	)
	assert_array([kept.x, kept.y, kept.z]).is_equal([9, 3, 0])


## When every open ring tile is a pocket, the walk keeps the first of them in its own direction, the
## tile the walk before row 133 took.
func test_a_ring_of_pockets_keeps_the_first_open_tile() -> void:
	var rows: Array[String] = [
		"#######",
		"#.....#",
		"#.....#",
		"#.....#",
		"#.....#",
		"#.....#",
		"#######",
	]
	var world: World = Worlds.world(rows)
	var origin: Vector2i = Vector2i(2, 2)
	var size: Vector2i = Vector2i(3, 3)
	var rock: int = world.terrain_ids.find(&"rock")
	# Close every ring tile but the corners (1, 1) and (5, 5): their sides are closed too.
	for at: int in ProductionSpawn.ring_length(size):
		var ring: Vector2i = ProductionSpawn.ring_tile(origin, size, at)
		if ring != Vector2i(1, 1) and ring != Vector2i(5, 5):
			world.set_terrain(ring.y * 7 + ring.x, rock)
	for back: bool in [false, true]:
		var point: Vector3i = Harvest.dock_point(
			origin, size, Vector2i(1, 3), back, world.move_cost, 1, 7, 7
		)
		var old: Vector3i = ProductionSpawn.ring_walk(
			origin, size, Vector2i(1, 3), back, world.move_cost, 1, 7, 7
		)
		assert_array([point.x, point.y]).is_equal([old.x, old.y])
		assert_int(point.z).is_equal(ProductionSpawn.ring_length(size))


## `dock_enterable` reads the 4 neighbours outside the footprint, on the map: one open side is
## enough; the footprint's own cells (open in the AI's costs) and cells past the map's edge (which
## would wrap to the next line) never count; with no map every tile can be entered.
func test_dock_enterable_counts_open_sides_outside_the_footprint_on_the_map() -> void:
	var world: World = Worlds.world(Worlds.grass(7, 7))
	var origin: Vector2i = Vector2i(2, 2)
	var size: Vector2i = Vector2i(3, 3)
	var rock: int = world.terrain_ids.find(&"rock")
	assert_int(rock).is_greater_equal(0)
	(
		assert_bool(Harvest.dock_enterable(Vector2i(5, 3), origin, size, world.move_cost, 1, 7, 7))
		. is_true()
	)
	world.set_terrain(2 * 7 + 5, rock)
	world.set_terrain(4 * 7 + 5, rock)
	# Only the east side is open: still a way in.
	(
		assert_bool(Harvest.dock_enterable(Vector2i(5, 3), origin, size, world.move_cost, 1, 7, 7))
		. is_true()
	)
	world.set_terrain(3 * 7 + 6, rock)
	# Only the footprint's own cell (4, 3) is open in these costs: no way in.
	(
		assert_bool(Harvest.dock_enterable(Vector2i(5, 3), origin, size, world.move_cost, 1, 7, 7))
		. is_false()
	)
	# The map's east edge: (7, 3) is off the map, though its cell index is (0, 4)'s open grass.
	var edge: Vector2i = Vector2i(3, 2)
	world.set_terrain(2 * 7 + 6, rock)
	world.set_terrain(4 * 7 + 6, rock)
	(
		assert_bool(Harvest.dock_enterable(Vector2i(6, 3), edge, size, world.move_cost, 1, 7, 7))
		. is_false()
	)
	# The map's west edge: (-1, 3) is off the map, though its cell index is (6, 2).
	var west: World = Worlds.world(Worlds.grass(7, 7))
	west.set_terrain(2 * 7 + 0, rock)
	west.set_terrain(4 * 7 + 0, rock)
	(
		assert_bool(
			Harvest.dock_enterable(Vector2i(0, 3), Vector2i(1, 2), size, west.move_cost, 1, 7, 7)
		)
		. is_false()
	)
	(
		assert_bool(
			Harvest.dock_enterable(Vector2i(5, 3), origin, size, PackedByteArray(), 1, 0, 0)
		)
		. is_true()
	)
