extends GdUnitTestSuite
## Row 134 probe check (probe branch only): an own building that plugs the one gap in a water wall
## is named as the blocker, the open walk is the short one, and move_cost is left as it was.

const Worlds: GDScript = preload("res://tests/sim/support/harvest_worlds.gd")
const DockWall: GDScript = preload("res://tests/ai/support/dock_wall.gd")


func test_a_building_in_the_only_gap_is_the_blocker() -> void:
	var rows: Array[String] = Worlds.grass(22, 22, [Vector2i(17, 11)])
	for y: int in range(4, 19):
		if y != 11:
			rows[y] = rows[y].substr(0, 11) + "~" + rows[y].substr(12)
	var world: World = Worlds.world(rows, ["power_plant"])
	Worlds.add_harvester(world, 1, 3500, 3500, World.HarvestMode.IDLE)
	Worlds.add_refinery(world, 1, 4, 9)
	var before: PackedByteArray = world.move_cost.duplicate()
	var plant: int = world.add_building(1, Worlds.type_of(world, "power_plant"), 11, 10)
	var placed: Dictionary = {}
	DockWall.note(world, placed)
	var plugged: PackedByteArray = world.move_cost.duplicate()
	assert_bool(plugged == before).is_false()
	var out: Dictionary = DockWall.probe(world, 1, placed)
	assert_bool(world.move_cost == plugged).is_true()
	assert_int(int(out["open_walks"][0])).is_less(int(out["walks"][0]))
	assert_int((out["blockers"] as Array).size()).is_equal(1)
	assert_str(out["blockers"][0]["type"]).is_equal("power_plant")
	assert_int(out["blockers"][0]["placed_tick"]).is_equal(0)
	assert_bool(placed.has(plant)).is_true()
