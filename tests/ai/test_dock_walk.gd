extends GdUnitTestSuite
## The report's dock-to-ore walk (plan row P697g-0, tests/ai/support/dock_walk.gd): the ground
## distance from each complete refinery's unload point (the sim's `Harvest._dock`) to the nearest
## ore cell of the player's kind that holds ore, 10 a straight step and 14 a diagonal one.

const Worlds: GDScript = preload("res://tests/sim/support/harvest_worlds.gd")
const DockWalk: GDScript = preload("res://tests/ai/support/dock_walk.gd")


## On open grass the walk is the octile distance from the dock's tile to the ore tile.
func test_on_open_ground_the_walk_is_the_octile_distance_from_the_dock() -> void:
	var world: World = Worlds.world(Worlds.grass(22, 22, [Vector2i(17, 11)]))
	Worlds.add_harvester(world, 1, 3500, 3500, World.HarvestMode.IDLE)
	var refinery: int = world.index_of(Worlds.add_refinery(world, 1, 4, 9))
	var tanker_class: int = world.type_move_class[Worlds.type_of(world, "harvester")]
	var dock: Vector2i = Harvest._dock(world, refinery, tanker_class)
	var tile: Vector2i = Vector2i(dock.x / 1000, dock.y / 1000)
	var dx: int = absi(17 - tile.x)
	var dy: int = absi(11 - tile.y)
	var octile: int = 14 * mini(dx, dy) + 10 * (maxi(dx, dy) - mini(dx, dy))
	assert_array(DockWalk.walks_of(world, 1)).is_equal(PackedInt32Array([octile]))
	assert_int(DockWalk.median_of(world, 1)).is_equal(octile)


## A wall of water between the dock and the ore makes the walk go round it, and an emptied ore
## cell no longer counts; with no refinery, or no harvester, the median is -1.
func test_water_lengthens_the_walk_and_an_empty_cell_or_a_missing_refinery_gives_none() -> void:
	var rows: Array[String] = Worlds.grass(22, 22, [Vector2i(17, 11)])
	var line: String = rows[11]
	for y: int in range(4, 19):
		var row: String = rows[y]
		rows[y] = row.substr(0, 11) + "~" + row.substr(12)
	assert_str(line).is_not_equal(rows[11])
	var world: World = Worlds.world(rows)
	Worlds.add_harvester(world, 1, 3500, 3500, World.HarvestMode.IDLE)
	Worlds.add_refinery(world, 1, 4, 9)
	var open: World = Worlds.world(Worlds.grass(22, 22, [Vector2i(17, 11)]))
	Worlds.add_harvester(open, 1, 3500, 3500, World.HarvestMode.IDLE)
	Worlds.add_refinery(open, 1, 4, 9)
	assert_int(DockWalk.median_of(world, 1)).is_greater(DockWalk.median_of(open, 1))
	open.ore_amount[0] = 0
	assert_int(DockWalk.median_of(open, 1)).is_equal(-1)
	assert_int(DockWalk.median_of(open, 2)).is_equal(-1)
