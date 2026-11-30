extends GdUnitTestSuite
## Plan row P795 (ADR 0060 section 5): Placement answers OCCUPIED for a footprint over any
## building's turned exit or dock tile, whoever owns either building, on all four facings; only
## that tile of the ring is kept clear; PlayerView.placement and the snapshot's input agree. This
## also ends the old livelock where a building on a refinery's dock left its tanker unable to
## unload. The map is 24 x 24 open grass, where each side of the centre gives one facing
## (Buildings.facing).

const Worlds: GDScript = preload("res://tests/sim/support/building_worlds.gd")
const HarvestWorlds: GDScript = preload("res://tests/sim/support/harvest_worlds.gd")
const OK: int = Placement.Reason.OK
const GROUND: int = Placement.Reason.GROUND
const OUTSIDE: int = Placement.Reason.OUTSIDE
const OCCUPIED: int = Placement.Reason.OCCUPIED
const GATE_SIZE: int = 24
const GATE_ROSTER: Array[String] = [
	"headquarters", "power_plant", "defence_turret", "vehicle_factory", "refinery", "harvester"
]
## A 3x3 building's origin on the 24 x 24 map for each facing: north of the centre faces SOUTH, and
## so on (Buildings.facing).
const GATE_ORIGINS: Dictionary[int, Vector2i] = {
	Buildings.Facing.SOUTH: Vector2i(10, 2),
	Buildings.Facing.WEST: Vector2i(19, 10),
	Buildings.Facing.NORTH: Vector2i(10, 19),
	Buildings.Facing.EAST: Vector2i(2, 10),
}


## The 24 x 24 open map with `building` of `owner` at the origin for `facing`, and player 1's
## Headquarters beside it (on the far side from the exit), so player 1 is always near enough.
func _gate_world(building: String, owner: int, facing: int) -> Array:
	var world: World = Worlds.open(GATE_SIZE, GATE_SIZE, GATE_ROSTER)
	world.build_reach_tiles = 4
	world.building_cap = 40
	var origin: Vector2i = GATE_ORIGINS[facing]
	world.add_building(owner, Worlds.type_of(world, building), origin.x, origin.y)
	var row: int = world.unit_count() - 1
	assert_int(Buildings.facing(GATE_SIZE, GATE_SIZE, world.pos_x[row], world.pos_y[row])).is_equal(
		facing
	)
	if owner != 1:
		var hq: Vector2i = _hq_beside(origin, facing)
		world.add_building(1, Worlds.type_of(world, "headquarters"), hq.x, hq.y)
	return [world, row]


## A 3x3 origin for player 1's Headquarters next to a building at `origin` on the side away from its
## exit, one tile apart.
func _hq_beside(origin: Vector2i, facing: int) -> Vector2i:
	var away: Dictionary[int, Vector2i] = {
		Buildings.Facing.SOUTH: Vector2i(0, -4),
		Buildings.Facing.WEST: Vector2i(4, 0),
		Buildings.Facing.NORTH: Vector2i(0, 4),
		Buildings.Facing.EAST: Vector2i(-4, 0),
	}
	var at: Vector2i = origin + away[facing]
	return Vector2i(clampi(at.x, 0, GATE_SIZE - 3), clampi(at.y, 0, GATE_SIZE - 3))


## The map tile of `row`'s exit (`dock` false) or dock, turned to its facing, as the sim turns it.
func _gate_tile(world: World, row: int, dock: bool) -> Vector2i:
	var type: int = world.type_index[row]
	var offset: Vector2i = Vector2i(world.type_exit_x[type], world.type_exit_y[type])
	if dock:
		offset = Vector2i(world.type_dock_x[type], world.type_dock_y[type])
	return world.footprint_origin(row) + Buildings.turned_at(world, row, offset)


func test_a_footprint_over_an_exit_tile_is_occupied_on_every_facing_for_any_owner() -> void:
	for facing: int in GATE_ORIGINS:
		for owner: int in [1, 2]:
			var made: Array = _gate_world("vehicle_factory", owner, facing)
			var world: World = made[0]
			var exit: Vector2i = _gate_tile(world, made[1], false)
			var turret: int = Worlds.type_of(world, "defence_turret")
			assert_int(world.type_foot_w[turret]).is_equal(1)
			var where: String = "facing %d owner %d exit %s" % [facing, owner, exit]
			var input: PlacementInput = PlacementInput.of_world(world)
			(
				assert_int(Placement.reason(input, 1, turret, exit.x, exit.y))
				. override_failure_message(where)
				. is_equal(OCCUPIED)
			)
			# Every other tile of the ring stays open: only the exit tile is kept clear.
			var origin: Vector2i = world.footprint_origin(made[1])
			for at: int in ProductionSpawn.ring_length(Vector2i(3, 3)):
				var tile: Vector2i = ProductionSpawn.ring_tile(origin, Vector2i(3, 3), at)
				if tile == exit:
					continue
				var want: int = Placement.reason(input, 1, turret, tile.x, tile.y)
				assert_int(want).override_failure_message(where + " ring %s" % tile).is_not_equal(
					OCCUPIED
				)


func test_a_footprint_over_a_dock_tile_is_occupied_for_any_owner() -> void:
	for facing: int in GATE_ORIGINS:
		for owner: int in [1, 2]:
			var made: Array = _gate_world("refinery", owner, facing)
			var world: World = made[0]
			var dock: Vector2i = _gate_tile(world, made[1], true)
			var input: PlacementInput = PlacementInput.of_world(world)
			var plant: int = Worlds.type_of(world, "power_plant")
			var where: String = "facing %d owner %d dock %s" % [facing, owner, dock]
			# A 2x2 plant with the dock under any of its four tiles, where the plant clears the refinery.
			var covering: int = 0
			for dy: int in 2:
				for dx: int in 2:
					var reason: int = Placement.reason(input, 1, plant, dock.x - dx, dock.y - dy)
					if reason != GROUND and reason != OUTSIDE:
						covering += 1
						assert_int(reason).override_failure_message(where).is_equal(OCCUPIED)
			assert_int(covering).override_failure_message(where).is_greater(0)


func test_a_footprint_that_stops_one_tile_short_of_the_exit_is_not_occupied() -> void:
	var made: Array = _gate_world("vehicle_factory", 1, Buildings.Facing.SOUTH)
	var world: World = made[0]
	var exit: Vector2i = _gate_tile(world, made[1], false)
	var plant: int = Worlds.type_of(world, "power_plant")
	var input: PlacementInput = PlacementInput.of_world(world)
	# The exit of the SOUTH factory is below its footprint; plants just left, right and below it.
	assert_int(Placement.reason(input, 1, plant, exit.x - 2, exit.y)).is_equal(OK)
	assert_int(Placement.reason(input, 1, plant, exit.x + 1, exit.y)).is_equal(OK)
	assert_int(Placement.reason(input, 1, plant, exit.x, exit.y + 1)).is_equal(OK)
	assert_int(Placement.reason(input, 1, plant, exit.x - 1, exit.y)).is_equal(OCCUPIED)
	assert_int(Placement.reason(input, 1, plant, exit.x, exit.y)).is_equal(OCCUPIED)


func test_the_player_view_and_the_snapshot_agree_on_exit_and_dock_tiles() -> void:
	var made: Array = _gate_world("vehicle_factory", 2, Buildings.Facing.WEST)
	var world: World = made[0]
	world.add_building(1, Worlds.type_of(world, "refinery"), 4, 4)
	var refinery: int = world.unit_count() - 1
	var turret: int = Worlds.type_of(world, "defence_turret")
	var view: PlayerView = PlayerView.of(world, 1)
	var snapshot: MatchSnapshot = MatchSnapshot.new()
	snapshot.capture(world, null)
	var from_snapshot: PlacementInput = snapshot.placement_input()
	var live: PlacementInput = PlacementInput.of_world(world)
	for tile: Vector2i in [_gate_tile(world, made[1], false), _gate_tile(world, refinery, true)]:
		assert_int(Placement.reason(live, 1, turret, tile.x, tile.y)).is_equal(OCCUPIED)
		assert_int(view.placement(turret, tile.x, tile.y)).is_equal(OCCUPIED)
		assert_int(Placement.reason(from_snapshot, 1, turret, tile.x, tile.y)).is_equal(OCCUPIED)
	for line: int in GATE_SIZE:
		for col: int in GATE_SIZE:
			var want: int = Placement.reason(live, 1, turret, col, line)
			assert_int(view.placement(turret, col, line)).is_equal(want)
			assert_int(Placement.reason(from_snapshot, 1, turret, col, line)).is_equal(want)


## The facing reads the map's symmetry: on the anti-diagonal tie (-, +) a half turn map faces WEST
## and a transpose map SOUTH (Buildings.facing). A factory there on a transpose map keeps its SOUTH
## exit clear and not the WEST one, in the live input, the PlayerView and the snapshot alike.
func test_the_exit_follows_the_map_symmetry_in_every_input() -> void:
	var world: World = Worlds.open(GATE_SIZE, GATE_SIZE, GATE_ROSTER)
	world.build_reach_tiles = 4
	world.building_cap = 40
	world.map_symmetry = MapRelief.SYM_TRANSPOSE
	world.add_building(1, Worlds.type_of(world, "vehicle_factory"), 15, 6)  # Centre (16 500, 7 500).
	var row: int = world.unit_count() - 1
	var x: int = world.pos_x[row]
	var y: int = world.pos_y[row]
	assert_int(Buildings.facing(GATE_SIZE, GATE_SIZE, x, y, MapRelief.SYM_HALF_TURN)).is_equal(
		Buildings.Facing.WEST
	)
	assert_int(Buildings.facing(GATE_SIZE, GATE_SIZE, x, y, MapRelief.SYM_TRANSPOSE)).is_equal(
		Buildings.Facing.SOUTH
	)
	var type: int = world.type_index[row]
	var offset: Vector2i = Vector2i(world.type_exit_x[type], world.type_exit_y[type])
	var origin: Vector2i = world.footprint_origin(row)
	var south: Vector2i = origin + Buildings.turned(offset, 3, Buildings.Facing.SOUTH)
	var west: Vector2i = origin + Buildings.turned(offset, 3, Buildings.Facing.WEST)
	var turret: int = Worlds.type_of(world, "defence_turret")
	var view: PlayerView = PlayerView.of(world, 1)
	var snapshot: MatchSnapshot = MatchSnapshot.new()
	snapshot.capture(world, null)
	assert_int(snapshot.map_symmetry).is_equal(MapRelief.SYM_TRANSPOSE)
	var inputs: Array[PlacementInput] = [
		PlacementInput.of_world(world),
		PlacementInput.copy_of_world(world),
		snapshot.placement_input()
	]
	for input: PlacementInput in inputs:
		assert_int(Placement.reason(input, 1, turret, south.x, south.y)).is_equal(OCCUPIED)
		assert_int(Placement.reason(input, 1, turret, west.x, west.y)).is_equal(OK)
	assert_int(view.placement(turret, south.x, south.y)).is_equal(OCCUPIED)
	assert_int(view.placement(turret, west.x, west.y)).is_equal(OK)


## The livelock of the Phase 4 notes: a building on a refinery's dock left its harvester unable to
## unload. Now the dock tile is OCCUPIED for both players, so it stays open and a full harvester
## sent home docks there and unloads.
func test_the_dock_stays_open_and_a_full_harvester_unloads_there() -> void:
	var world: World = HarvestWorlds.world(HarvestWorlds.grass(20, 22))
	world.build_reach_tiles = 4
	world.building_cap = 40
	var refinery: int = HarvestWorlds.add_refinery(world, 1, 2, 2)
	var row: int = world.index_of(refinery)
	var type: int = world.type_index[row]
	var offset: Vector2i = Vector2i(world.type_dock_x[type], world.type_dock_y[type])
	var dock: Vector2i = world.footprint_origin(row) + Buildings.turned_at(world, row, offset)
	var plant: int = HarvestWorlds.type_of(world, "power_plant")
	var input: PlacementInput = PlacementInput.of_world(world)
	for player: int in [1, 2]:
		for dy: int in 2:
			for dx: int in 2:
				var reason: int = Placement.reason(input, player, plant, dock.x - dx, dock.y - dy)
				assert_int(reason).override_failure_message("p%d %d,%d" % [player, dx, dy]).is_in(
					[OCCUPIED, GROUND]
				)
	var credits: int = world.credits[1]
	var full: int = world.type_harvest[HarvestWorlds.type_of(world, "harvester")]
	var id: int = HarvestWorlds.add_harvester(
		world,
		1,
		dock.x * 1000 + 500,
		dock.y * 1000 + 2500,
		World.HarvestMode.RETURN,
		0,
		refinery,
		full
	)
	HarvestWorlds.step(world, 120)
	assert_int(world.credits[1]).override_failure_message("harvester %d" % id).is_equal(
		credits + full
	)
