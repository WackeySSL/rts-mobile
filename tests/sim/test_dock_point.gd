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
