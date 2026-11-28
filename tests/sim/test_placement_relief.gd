extends GdUnitTestSuite
## Placement on relief (plan row P681, ADR 0055 section 6): a plateau top takes a building, a ramp
## cell and every cell within `ramp_clearance_tiles` steps of one do not, and a footprint never
## holds a cliff (its foot cost is 0). The probe is the shipped 2x2 power plant on the 12 x 12
## plateau of relief_maps.gd: player 1's Headquarters (3x3) stands at (1, 1), on top, and the ramp
## is cut into the south edge at columns 5 to 7, rows 6 and 7.

const Maps: GDScript = preload("res://tests/sim/support/relief_maps.gd")
const HQ_PATH: String = "res://data/units/headquarters.tres"
const PLANT_PATH: String = "res://data/units/power_plant.tres"
const OK: int = Placement.Reason.OK
const GROUND: int = Placement.Reason.GROUND
const TOO_FAR: int = Placement.Reason.TOO_FAR


func _world(heights: Array[String] = Maps.plateau()) -> World:
	var scenario: ScenarioDef = ScenarioDef.new()
	scenario.map = Maps.map(Maps.grass(), heights)
	scenario.player_count = 1
	var spawn: SpawnDef = SpawnDef.new()
	spawn.owner = 1
	spawn.unit = load(HQ_PATH) as BuildingDef
	spawn.count = 1
	spawn.origin_tile = Vector2i(1, 1)
	scenario.spawns = [spawn]
	scenario.roster = [load(PLANT_PATH) as UnitDef]
	return World.from_scenario(scenario, DetRandom.create(1, DetRandom.STREAM_SIM))


func _plant(world: World, col: int, line: int) -> int:
	var plant: int = world.type_ids.find(&"power_plant")
	assert_int(plant).is_greater(-1)
	return Placement.reason(PlacementInput.of_world(world), 1, plant, col, line)


func test_a_plateau_top_takes_a_building() -> void:
	var world: World = _world()
	assert_int(_plant(world, 5, 3)).is_equal(OK)
	assert_int(_plant(world, 2, 5)).is_equal(OK)
	assert_int(_plant(world, 7, 2)).is_equal(OK)


func test_a_ramp_cell_is_not_buildable() -> void:
	var world: World = _world()
	assert_int(_plant(world, 5, 6)).is_equal(GROUND)
	assert_int(_plant(world, 6, 6)).is_equal(GROUND)
	world.ramp_clearance_tiles = 0
	assert_int(_plant(world, 6, 6)).is_equal(GROUND)


func test_the_cells_beside_a_ramp_are_not_buildable_for_the_clearance() -> void:
	var world: World = _world()
	# The cell above the ramp's top row, the flank cells beside it, and the cell below its foot.
	assert_int(_plant(world, 5, 4)).is_equal(GROUND)  # Covers (5, 5), above the ramp's top.
	assert_int(_plant(world, 3, 5)).is_equal(GROUND)  # Covers (4, 6), beside the ramp.
	assert_int(_plant(world, 5, 8)).is_equal(GROUND)  # Covers (5, 8), below the ramp's foot.
	# Two steps away is open ground: (3, 6) to (5, 6) is 2.
	assert_int(_plant(world, 2, 5)).is_equal(OK)
	# The ground at the foot that is out of reach is TOO_FAR, not GROUND: the clearance is not why.
	assert_int(_plant(world, 5, 9)).is_equal(TOO_FAR)


func test_the_clearance_is_the_rule_int() -> void:
	var world: World = _world()
	world.ramp_clearance_tiles = 0
	assert_int(_plant(world, 5, 4)).is_equal(OK)  # (5, 5) is next to the ramp, not on it.
	assert_int(_plant(world, 3, 5)).is_equal(OK)
	world.ramp_clearance_tiles = 2
	assert_int(_plant(world, 2, 5)).is_equal(GROUND)  # (3, 6) is two steps from (5, 6).
	assert_int(_plant(world, 5, 3)).is_equal(GROUND)  # (5, 4) is two steps from (5, 6).
	assert_int(_plant(world, 7, 2)).is_equal(OK)


func test_the_clearance_counts_steps_along_the_axes_not_the_square() -> void:
	var world: World = _world()
	# (4, 5) touches the ramp's top-left cell (5, 6) only at a corner: two steps, so open for 1.
	assert_int(_plant(world, 3, 4)).is_equal(OK)  # Covers (3, 4), (4, 4), (3, 5), (4, 5).
	world.ramp_clearance_tiles = 2
	assert_int(_plant(world, 3, 4)).is_equal(GROUND)


func test_a_footprint_never_holds_a_cliff() -> void:
	var world: World = _world()
	assert_int(_plant(world, 2, 6)).is_equal(GROUND)  # Covers (2, 7) and (3, 7): cliff cells.
	world.set_terrain(7 * 12 + 2, 0)  # Buildable terrain does not lift the cliff.
	assert_int(world.move_cost[7 * 12 + 2]).is_equal(0)
	assert_int(_plant(world, 2, 6)).is_equal(GROUND)


func test_a_map_without_a_height_layer_has_no_clearance() -> void:
	var flat: World = _world([])
	assert_int(_plant(flat, 5, 4)).is_equal(OK)
	assert_int(_plant(flat, 5, 6)).is_equal(OK)


func test_the_ghost_input_carries_the_height_and_the_rule() -> void:
	var world: World = _world()
	var copy: PlacementInput = PlacementInput.copy_of_world(world)
	assert_array(Array(copy.height)).is_equal(Array(world.height))
	assert_int(copy.ramp_clearance_tiles).is_equal(1)
	var plant: int = world.type_ids.find(&"power_plant")
	assert_int(Placement.reason(copy, 1, plant, 5, 4)).is_equal(GROUND)
	world.height.fill(0)  # The copy is the view's own: a later change does not reach it.
	assert_int(Placement.reason(copy, 1, plant, 5, 4)).is_equal(GROUND)
