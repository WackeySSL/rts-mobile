extends GdUnitTestSuite
## The height layer in the World (plan row P681, ADR 0055 sections 1, 2 and 7): `World.height` as
## WorldLoad derives it, the cliff's move cost 0 for every ground class with the air plane open,
## `set_terrain` keeping a cliff blocked, the height in the map digest and the symmetry out of the
## whole hash, the two new terrains, and a unit crossing a plateau through its ramp under both
## implementations (so the kernels need no change, ADR 0055 section 3). Maps are built in code on
## the plateau of relief_maps.gd.

const Maps: GDScript = preload("res://tests/sim/support/relief_maps.gd")
const SimImpls: GDScript = preload("res://tests/sim/support/sim_impls.gd")
const TANK_PATH: String = "res://data/units/light_tank.tres"
const COLS: int = 12
const LOW: int = MapRelief.LOW
const RAMP: int = MapRelief.RAMP
const HIGH: int = MapRelief.HIGH
const CLIFF: int = MapRelief.CLIFF
const FOOT: int = World.MoveClass.FOOT
const AIR: int = World.MoveClass.AIR
## The cell numbers used below: a cliff in the front row, the ramp's middle, the plateau's top.
const CLIFF_CELL: int = 7 * COLS + 0
const RAMP_CELL: int = 6 * COLS + 6
const TOP_CELL: int = 3 * COLS + 3
const LOW_CELL: int = 10 * COLS + 3


func _both() -> Array[Array]:
	return SimImpls.CASES.duplicate(true)


func _world(rows: Array[String], heights: Array[String], symmetry: int = 0) -> World:
	var scenario: ScenarioDef = ScenarioDef.new()
	scenario.map = Maps.map(rows, heights, false, symmetry)
	return World.from_scenario(scenario, DetRandom.create(1, DetRandom.STREAM_SIM))


func _cost(world: World, cell: int, move_class: int) -> int:
	return world.move_cost[move_class * world.map_cols * world.map_rows + cell]


func test_height_holds_the_derived_levels_one_byte_a_cell() -> void:
	var world: World = _world(Maps.grass(), Maps.plateau())
	assert_int(world.height.size()).is_equal(144)
	assert_array([world.height[CLIFF_CELL], world.height[RAMP_CELL]]).is_equal([CLIFF, RAMP])
	assert_array([world.height[TOP_CELL], world.height[LOW_CELL]]).is_equal([HIGH, LOW])
	var counts: Array[int] = [Maps.count(world.height, CLIFF), Maps.count(world.height, RAMP)]
	assert_array(counts).is_equal([9, 6])
	assert_array(Array(world.height)).is_equal(Array(Maps.derived(Maps.plateau())))


func test_a_cliff_costs_0_for_every_ground_class_and_the_air_plane_stays_open() -> void:
	var world: World = _world(Maps.grass(), Maps.plateau())
	for cell: int in 144:
		var expected: int = 0 if world.height[cell] == CLIFF else World.GRASS_COST
		for move_class: int in World.GROUND_CLASSES:
			(
				assert_int(_cost(world, cell, move_class))
				. override_failure_message("cell %d class %d" % [cell, move_class])
				. is_equal(expected)
			)
		assert_int(_cost(world, cell, AIR)).is_equal(World.GRASS_COST)
	assert_bool(world.is_passable(CLIFF_CELL, World.MoveClass.TRACKED)).is_false()
	assert_bool(world.is_passable(CLIFF_CELL, AIR)).is_true()
	# Ramps and the top are ordinary ground.
	assert_array([_cost(world, RAMP_CELL, FOOT), _cost(world, TOP_CELL, FOOT)]).is_equal([10, 10])


func test_a_cliff_is_blocked_whatever_its_terrain_and_its_cost_row_is_not_touched() -> void:
	# Woods (foot only) on a cliff and on a plateau cell: the plateau cell keeps foot 10.
	var rows: Array[String] = Maps.put(Maps.put(Maps.grass(), 0, 7, "^"), 3, 3, "^")
	var world: World = _world(rows, Maps.plateau())
	assert_int(_cost(world, CLIFF_CELL, FOOT)).is_equal(0)
	assert_int(_cost(world, TOP_CELL, FOOT)).is_equal(10)
	assert_int(_cost(world, TOP_CELL, World.MoveClass.WHEELED)).is_equal(0)
	# The terrain itself is as authored; only the cost is cut.
	assert_int(world.terrain[CLIFF_CELL]).is_equal(2)
	assert_array(Array(world.terrain_cost.slice(6, 9))).is_equal([10, 0, 0])


func test_set_terrain_keeps_a_cliff_at_cost_0_and_still_takes_the_terrain() -> void:
	var world: World = _world(Maps.grass(), Maps.plateau())
	var before: PackedByteArray = world.height.duplicate()
	var version: int = world.map_version
	world.set_terrain(CLIFF_CELL, 1)  # Sand: passable everywhere.
	assert_int(world.terrain[CLIFF_CELL]).is_equal(1)
	for move_class: int in World.GROUND_CLASSES:
		assert_int(_cost(world, CLIFF_CELL, move_class)).is_equal(0)
	assert_int(_cost(world, CLIFF_CELL, AIR)).is_equal(World.GRASS_COST)
	assert_int(world.map_version).is_equal(version + 1)
	world.set_terrain(CLIFF_CELL, 0)
	assert_int(_cost(world, CLIFF_CELL, FOOT)).is_equal(0)
	# A plateau cell and a ramp cell take the new cost as on any ground, and the way back.
	world.set_terrain(TOP_CELL, 3)  # Rock.
	assert_int(_cost(world, TOP_CELL, FOOT)).is_equal(0)
	world.set_terrain(TOP_CELL, 0)
	assert_int(_cost(world, TOP_CELL, FOOT)).is_equal(10)
	world.set_terrain(RAMP_CELL, 2)  # Woods: foot only.
	assert_array([_cost(world, RAMP_CELL, FOOT), _cost(world, RAMP_CELL, 1)]).is_equal([10, 0])
	assert_array(Array(world.height)).is_equal(Array(before))


func test_flat_maps_and_open_grass_have_an_all_low_height_the_size_of_the_grid() -> void:
	var flat: World = _world(Maps.grass(), [])
	assert_array([flat.height.size(), Maps.count(flat.height, LOW)]).is_equal([144, 144])
	var open: World = World.new()
	open.map_w = 5000
	open.map_h = 4000
	open.prepare()
	assert_array([open.height.size(), Maps.count(open.height, LOW)]).is_equal([20, 20])
	var none: World = World.new()
	none.prepare()
	assert_int(none.height.size()).is_equal(0)


func test_a_map_that_fails_validation_loads_as_open_grass() -> void:
	# A plateau with no ramp is refused (MapRelief), so the scenario falls back to its size.
	var sealed: Array[String] = Maps.plateau()
	sealed[6] = "1".repeat(COLS)
	sealed[7] = "1".repeat(COLS)
	var scenario: ScenarioDef = ScenarioDef.new()
	scenario.map = Maps.map(Maps.grass(), sealed)
	scenario.map_size_tiles = Vector2i(4, 3)
	var world: World = World.from_scenario(scenario)
	assert_array([world.map_cols, world.map_rows]).is_equal([4, 3])
	assert_int(Maps.count(world.height, LOW)).is_equal(12)


func test_height_is_in_the_map_digest_and_so_in_the_state_hash() -> void:
	var flat: World = _world(Maps.grass(), [])
	var raised: World = _world(Maps.grass(), Maps.plateau())
	var other: Array[String] = Maps.plateau()
	other[0] = "011111111111"
	var changed: World = _world(Maps.grass(), other)
	var again: World = _world(Maps.grass(), Maps.plateau())
	assert_int(raised.state_hash()).is_equal(again.state_hash())
	for rival: World in [flat, changed]:
		assert_int(rival.state_hash()).is_not_equal(raised.state_hash())
		assert_int(rival.hash_parts()[1]).is_not_equal(raised.hash_parts()[1])
		# Only the "map" part differs (the header's map_version is equal), no other section.
		for part: int in range(2, rival.hash_parts().size()):
			assert_int(rival.hash_parts()[part]).is_equal(raised.hash_parts()[part])
	assert_array(World.hash_section_names().slice(0, 2)).is_equal(["header", "map"])


func test_the_symmetry_is_copied_to_the_world_and_never_hashed() -> void:
	var half: World = _world(Maps.grass(), Maps.plateau(), MapRelief.SYM_HALF_TURN)
	var turned: World = _world(Maps.grass(), Maps.plateau(), MapRelief.SYM_TRANSPOSE)
	assert_array([half.map_symmetry, turned.map_symmetry]).is_equal([0, 1])
	assert_int(turned.state_hash()).is_equal(half.state_hash())
	assert_array(Array(turned.hash_parts())).is_equal(Array(half.hash_parts()))
	assert_array([World.UNHASHED_SCALARS.has(&"map_symmetry")]).is_equal([true])
	assert_bool(World.HASHED_SCALARS.has(&"map_symmetry")).is_false()


func test_bridge_and_house_load_with_the_costs_of_the_data() -> void:
	var rows: Array[String] = Maps.put(Maps.put(Maps.grass(), 1, 1, "="), 2, 1, "H")
	var world: World = _world(rows, [])
	assert_int(world.terrain_ids.size()).is_equal(8)
	assert_array(world.terrain_ids.slice(6)).is_equal([&"bridge", &"house"])
	assert_array(Array(world.terrain_cost.slice(18))).is_equal([10, 10, 10, 0, 0, 0])
	assert_array(Array(world.terrain_buildable.slice(6))).is_equal([0, 0])
	for move_class: int in World.GROUND_CLASSES:
		assert_int(_cost(world, 1 * COLS + 1, move_class)).is_equal(10)
		assert_int(_cost(world, 1 * COLS + 2, move_class)).is_equal(0)
	assert_int(_cost(world, 1 * COLS + 2, AIR)).is_equal(World.GRASS_COST)


## A tank on the low ground south of the plateau, ordered to a point on top, goes up the ramp.
func test_a_tank_climbs_the_plateau_through_the_ramp_under_both_implementations(
	impl: int, _test_parameters := _both()
) -> void:
	var scenario: ScenarioDef = ScenarioDef.new()
	scenario.map = Maps.map(Maps.grass(), Maps.plateau())
	scenario.player_count = 1
	var spawn: SpawnDef = SpawnDef.new()
	spawn.owner = 1
	spawn.unit = load(TANK_PATH) as UnitDef
	spawn.count = 1
	spawn.origin_tile = Vector2i(1, 10)
	scenario.spawns = [spawn]
	var world: World = World.from_scenario(scenario, DetRandom.create(1, DetRandom.STREAM_SIM))
	assert_array(SimImpls.use(world, impl)).is_empty()
	var goal: Vector2i = Vector2i(2500, 2500)  # Tile (2, 2), on top.
	var order: Command = Command.move(1, PackedInt32Array([world.unit_id[0]]), goal.x, goal.y)
	order.tick = 0
	var on_ramp: bool = false
	var on_cliff: bool = false
	for tick: int in 700:
		var commands: Array[Command] = []
		if tick == 0:
			commands.append(order)
		Sim.step(world, commands)
		var level: int = world.height[world.cell_of(world.pos_x[0], world.pos_y[0])]
		on_ramp = on_ramp or level == RAMP
		on_cliff = on_cliff or level == CLIFF
	assert_bool(on_cliff).is_false()
	assert_bool(on_ramp).is_true()
	var distance: int = absi(world.pos_x[0] - goal.x) + absi(world.pos_y[0] - goal.y)
	assert_int(distance).is_less(1500)
	assert_int(world.height[world.cell_of(world.pos_x[0], world.pos_y[0])]).is_equal(HIGH)


func test_the_standard_terrain_set_is_grass_sand_scrub_rock_water_ore_bridge_house() -> void:
	# symbol, id, the cost for foot, wheeled and tracked, then whether a building may stand there
	# (grass and sand only; ore is passable for every class and not buildable, ADR 0018 section 2).
	# Scrub is the foot-only ground.
	var terrains: TerrainSetDef = load(Maps.TERRAIN_PATH)
	var rows: Array = []
	for terrain: TerrainDef in terrains.terrains:
		rows.append(
			[terrain.symbol, String(terrain.id)] + Array(terrain.cost) + [terrain.buildable]
		)
	(
		assert_array(rows)
		. is_equal(
			[
				[".", "grass", 10, 10, 10, true],
				[":", "sand", 10, 10, 10, true],
				["^", "scrub", 10, 0, 0, false],
				["#", "rock", 0, 0, 0, false],
				["~", "water", 0, 0, 0, false],
				["o", "ore", 10, 10, 10, false],
				["=", "bridge", 10, 10, 10, false],  # P681 (ADR 0055 section 7): flat deck.
				["H", "house", 0, 0, 0, false],  # P681: an abandoned house blocks every class.
			]
		)
	)
