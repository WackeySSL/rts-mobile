extends GdUnitTestSuite
## The deploy aim does not keep a published snapshot (row 211 PR 4, #1238): it remembers the tick
## and match of the snapshot its known input is from, so a retired snapshot is freed where PR 2
## put its free (the sim worker), and it still builds the input again for a new tick or match.

const Worlds: GDScript = preload("res://tests/sim/support/building_worlds.gd")
const Memory: GDScript = preload("res://tests/sim/support/memory_worlds.gd")


func _world() -> World:
	var world: World = Memory.world()
	world.build_reach_tiles = 4
	world.building_cap = 40
	var rifle: int = Worlds.type_of(world, "rifle_squad")
	world.type_deploys_to[rifle] = Worlds.type_of(world, "headquarters")
	return world


func _capture(world: World) -> MatchSnapshot:
	var snap: MatchSnapshot = MatchSnapshot.new()
	snap.capture(world, null)
	return snap


func test_a_retired_snapshot_is_freed_after_judge() -> void:
	var world: World = _world()
	var rifle: int = Worlds.type_of(world, "rifle_squad")
	var id: int = world.add_unit(1, rifle, 2500, 6500)
	var aim: DeployAim = DeployAim.new()
	aim.id = id
	var snap: MatchSnapshot = _capture(world)
	var weak: WeakRef = weakref(snap)
	var row: int = snap.index_of(id)
	aim.judge(snap, 1, row, Vector2i(3, 3))
	snap = null
	assert_bool(weak.get_ref() == null).is_true()


func test_a_new_tick_or_match_builds_the_input_again() -> void:
	var world: World = _world()
	var rifle: int = Worlds.type_of(world, "rifle_squad")
	var id: int = world.add_unit(1, rifle, 2500, 6500)
	var aim: DeployAim = DeployAim.new()
	aim.id = id
	var snap: MatchSnapshot = _capture(world)
	var row: int = snap.index_of(id)
	aim.judge(snap, 1, row, Vector2i(3, 3))
	var first: PlacementInput = aim._input
	aim.judge(snap, 1, row, Vector2i(3, 3))
	assert_bool(aim._input == first).is_true()  # The same tick and match: kept.
	var later: MatchSnapshot = _capture(world)
	later.tick = snap.tick + 1
	aim.judge(later, 1, later.index_of(id), Vector2i(3, 3))
	assert_bool(aim._input == first).is_false()
	var second: PlacementInput = aim._input
	var other: MatchSnapshot = _capture(world)
	other.tick = later.tick
	other.match_serial = later.match_serial + 1
	aim.judge(other, 1, other.index_of(id), Vector2i(3, 3))
	assert_bool(aim._input == second).is_false()
	aim.clear()
	assert_object(aim._input).is_null()
