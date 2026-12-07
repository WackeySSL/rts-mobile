extends GdUnitTestSuite
## The ground one player knows (plan rows P697g and P697i, `KnownGround`): the costs under its own
## buildings are closed, and the walk from several cells is the least of the walks from each.

const Worlds: GDScript = preload("res://tests/sim/support/harvest_worlds.gd")


## An own refinery's footprint is closed in the player's costs; the terrain round it is as the
## World's.
func test_an_own_footprint_is_closed_and_the_terrain_is_the_worlds() -> void:
	var world: World = Worlds.world(Worlds.grass(12, 10))
	Worlds.add_refinery(world, 1, 4, 3)
	var tanker: int = Worlds.add_harvester(world, 1, 1500, 1500, World.HarvestMode.IDLE)
	var move_class: int = world.type_move_class[world.type_index[world.index_of(tanker)]]
	var view: PlayerView = PlayerView.of(world, 1)
	var costs: PackedByteArray = KnownGround.costs_of(view, move_class)
	var cells: int = world.map_cols * world.map_rows
	var base: int = move_class * cells
	for cell: int in cells:
		assert_int(costs[base + cell]).override_failure_message("cell %d" % cell).is_equal(
			world.move_cost[base + cell]
		)
	assert_int(costs[base + 3 * world.map_cols + 4]).is_equal(0)


## `walk_from_cells` from two cells is, cell by cell, the least of `walk_from` from each (-1 where
## neither reaches); a start off the map is skipped, and a wall of water is walked round.
func test_the_walk_from_several_cells_is_the_least_of_their_walks() -> void:
	var rows: Array[String] = Worlds.grass(12, 10)
	for y: int in range(0, 8):
		rows[y] = rows[y].substr(0, 6) + "~" + rows[y].substr(7)
	var world: World = Worlds.world(rows)
	var move_class: int = 1
	var cols: int = world.map_cols
	var lines: int = world.map_rows
	var costs: PackedByteArray = world.move_cost
	var left: PackedInt32Array = KnownGround.walk_from(costs, move_class, cols, lines, 2 * cols + 1)
	var right: PackedInt32Array = KnownGround.walk_from(
		costs, move_class, cols, lines, 4 * cols + 10
	)
	var both: PackedInt32Array = KnownGround.walk_from_cells(
		costs,
		move_class,
		cols,
		lines,
		PackedInt32Array([2 * cols + 1, -5, cols * lines, 4 * cols + 10])
	)
	for cell: int in cols * lines:
		var least: int = left[cell]
		if least < 0 or (right[cell] >= 0 and right[cell] < least):
			least = right[cell]
		assert_int(both[cell]).override_failure_message("cell %d" % cell).is_equal(least)
	assert_int(left[2 * cols + 8]).is_greater(60)


## The first and the last cell of the map are starts like any other.
func test_the_corner_cells_start_a_walk() -> void:
	var world: World = Worlds.world(Worlds.grass(6, 5))
	var cells: int = world.map_cols * world.map_rows
	var walk: PackedInt32Array = KnownGround.walk_from_cells(
		world.move_cost, 1, world.map_cols, world.map_rows, PackedInt32Array([0, cells - 1])
	)
	assert_int(walk[0]).is_equal(0)
	assert_int(walk[cells - 1]).is_equal(0)
	assert_int(walk[1]).is_equal(10)
	assert_int(walk[cells - 2]).is_equal(10)
