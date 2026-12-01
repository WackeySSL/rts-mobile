extends GdUnitTestSuite
## Plan row P853 (ADR 0063 sections 4 and 6): `Placement.reason` with a `deployer_row` (no reach
## test, the deployer's own disc ignored, everything else as for a PLACE), `Placement.known_reason`
## (judged by what the player knows) and `PlayerView.deploy_placement` (the same answer the sim's
## DEPLOY will use). The tests build their own deployer type: a light tank (or a rifle squad on the
## fog map) that becomes a Headquarters (3 x 3), so no shipped data is needed. Fixed worlds.

const Worlds: GDScript = preload("res://tests/sim/support/building_worlds.gd")
const GridWorld: GDScript = preload("res://tests/sim/support/grid_world.gd")
const Memory: GDScript = preload("res://tests/sim/support/memory_worlds.gd")
const OK: int = Placement.Reason.OK
const OUTSIDE: int = Placement.Reason.OUTSIDE
const GROUND: int = Placement.Reason.GROUND
const OCCUPIED: int = Placement.Reason.OCCUPIED
const TOO_FAR: int = Placement.Reason.TOO_FAR
const CAP: int = Placement.Reason.CAP
const SIZE: int = 24
const ROSTER: Array[String] = [
	"headquarters",
	"power_plant",
	"defence_turret",
	"vehicle_factory",
	"refinery",
	"light_tank",
	"rifle_squad"
]
const T: int = World.MILLI_PER_TILE
const C: int = World.TILE_CENTRE


## An open 24 x 24 world (everything visible) whose light tank deploys into a Headquarters.
func _world(rock: Array = []) -> World:
	var world: World = Worlds.world(GridWorld.grass(SIZE, SIZE, rock), ROSTER, true)
	world.build_reach_tiles = 4
	world.building_cap = 40
	world.type_deploys_to[_type(world, "light_tank")] = _type(world, "headquarters")
	return world


func _type(world: World, id: String) -> int:
	return Worlds.type_of(world, id)


## A unit of `owner` standing on the centre of tile (col, line); returns its row.
func _unit(world: World, owner: int, id: String, col: int, line: int) -> int:
	return world.index_of(world.add_unit(owner, _type(world, id), col * T + C, line * T + C))


func _reason(world: World, player: int, col: int, line: int, deployer: int, lag: int = 0) -> int:
	var hq: int = _type(world, "headquarters")
	return Placement.reason(PlacementInput.of_world(world), player, hq, col, line, lag, deployer)


func test_without_a_deployer_the_reach_is_still_tested() -> void:
	var world: World = _world()
	world.add_building(1, _type(world, "headquarters"), 2, 2)
	assert_int(_reason(world, 1, 18, 18, -1)).is_equal(TOO_FAR)
	assert_int(_reason(world, 1, 6, 2, -1)).is_equal(OK)


func test_a_deploy_has_no_reach_test_anywhere_on_the_map() -> void:
	var world: World = _world()
	world.add_building(1, _type(world, "headquarters"), 2, 2)
	var tank: int = _unit(world, 1, "light_tank", 19, 19)
	assert_int(_reason(world, 1, 12, 12, -1)).is_equal(TOO_FAR)
	assert_int(_reason(world, 1, 12, 12, tank)).is_equal(OK)
	assert_int(_reason(world, 1, 18, 18, tank)).is_equal(OK)


func test_a_player_with_no_building_can_still_deploy() -> void:
	var world: World = _world()
	var tank: int = _unit(world, 1, "light_tank", 10, 10)
	assert_int(_reason(world, 1, 15, 15, -1)).is_equal(TOO_FAR)
	assert_int(_reason(world, 1, 15, 15, tank)).is_equal(OK)
	assert_int(_reason(world, 1, 9, 9, tank)).is_equal(OK)


func test_the_deployers_own_disc_is_ignored_and_any_other_unit_blocks() -> void:
	var world: World = _world()
	var before: int = _unit(world, 1, "rifle_squad", 20, 20)
	var tank: int = _unit(world, 1, "light_tank", 10, 10)
	var after: int = _unit(world, 1, "rifle_squad", 20, 21)
	assert_int(_reason(world, 1, 9, 9, -1)).is_equal(OCCUPIED)
	assert_int(_reason(world, 1, 9, 9, tank)).is_equal(OK)
	# The neighbouring rows are not the deployer: moving a unit onto the spot blocks it.
	for row: int in [before, after]:
		var x: int = world.pos_x[row]
		var y: int = world.pos_y[row]
		world.pos_x[row] = 10 * T + C
		world.pos_y[row] = 10 * T + C
		assert_int(_reason(world, 1, 9, 9, tank)).is_equal(OCCUPIED)
		world.pos_x[row] = x
		world.pos_y[row] = y
	assert_int(_reason(world, 1, 9, 9, tank)).is_equal(OK)


func test_an_enemy_or_own_second_vehicle_on_the_spot_is_occupied() -> void:
	for owner: int in [1, 2]:
		var world: World = _world()
		var tank: int = _unit(world, 1, "light_tank", 10, 10)
		_unit(world, owner, "light_tank", 11, 11)
		assert_int(_reason(world, 1, 9, 9, tank)).is_equal(OCCUPIED)


func test_the_disc_edge_and_the_lag_widen_like_a_place() -> void:
	var world: World = _world()
	var tank: int = _unit(world, 1, "light_tank", 10, 10)
	var other: int = _unit(world, 2, "rifle_squad", 20, 20)
	var radius: int = world.type_radius[_type(world, "rifle_squad")]
	world.pos_y[other] = 10 * T + C
	# The footprint (9..11) ends at x = 12000.
	world.pos_x[other] = 12000 + radius
	assert_int(_reason(world, 1, 9, 9, tank)).is_equal(OCCUPIED)
	world.pos_x[other] = 12000 + radius + 1
	assert_int(_reason(world, 1, 9, 9, tank)).is_equal(OK)
	assert_int(_reason(world, 1, 9, 9, tank, 40)).is_equal(OCCUPIED)


func test_terrain_buildings_and_the_map_edge_still_apply() -> void:
	var world: World = _world([Vector2i(10, 10)])
	var tank: int = _unit(world, 1, "light_tank", 5, 5)
	world.add_building(2, _type(world, "power_plant"), 16, 16)
	assert_int(_reason(world, 1, 9, 9, tank)).is_equal(GROUND)
	assert_int(_reason(world, 1, 15, 15, tank)).is_equal(GROUND)
	assert_int(_reason(world, 1, SIZE - 2, 5, tank)).is_equal(OUTSIDE)
	assert_int(_reason(world, 1, -1, 5, tank)).is_equal(OUTSIDE)
	assert_int(_reason(world, 1, 5, SIZE - 2, tank)).is_equal(OUTSIDE)
	assert_int(_reason(world, 1, 12, 12, tank)).is_equal(OK)
	# An own building next to the vehicle is ground too.
	world.add_building(1, _type(world, "defence_turret"), 5, 6)
	assert_int(_reason(world, 1, 4, 3, tank)).is_equal(OK)
	assert_int(_reason(world, 1, 4, 4, tank)).is_equal(GROUND)


func test_the_building_cap_still_applies_to_a_deploy() -> void:
	var world: World = _world()
	world.building_cap = 1
	world.add_building(1, _type(world, "headquarters"), 2, 2)
	var tank: int = _unit(world, 1, "light_tank", 15, 15)
	assert_int(_reason(world, 1, 14, 14, tank)).is_equal(CAP)
	world.building_cap = 2
	assert_int(_reason(world, 1, 14, 14, tank)).is_equal(OK)
	# Another player's buildings do not count against the player.
	world.add_building(2, _type(world, "headquarters"), 18, 2)
	assert_int(_reason(world, 1, 14, 14, tank)).is_equal(OK)


## The reasons a deploy gets on the nine 3 x 3 origins whose footprint covers `tile`.
func _gate_reasons(world: World, tank: int, tile: Vector2i) -> Array[int]:
	var found: Array[int] = []
	for dy: int in range(-2, 1):
		for dx: int in range(-2, 1):
			found.append(_reason(world, 1, tile.x + dx, tile.y + dy, tank))
	return found


func test_exit_and_dock_tiles_stay_clear_for_a_deploy_too() -> void:
	for id: String in ["vehicle_factory", "refinery"]:
		for owner: int in [1, 2]:
			var world: World = _world()
			var tank: int = _unit(world, 1, "light_tank", 21, 21)
			var made: int = world.add_building(owner, _type(world, id), 10, 2)
			var row: int = world.index_of(made)
			var type: int = world.type_index[row]
			var offset: Vector2i = Vector2i(world.type_exit_x[type], world.type_exit_y[type])
			if id == "refinery":
				offset = Vector2i(world.type_dock_x[type], world.type_dock_y[type])
			var tile: Vector2i = (
				world.footprint_origin(row) + Buildings.turned_at(world, row, offset)
			)
			var reasons: Array[int] = _gate_reasons(world, tank, tile)
			assert_array(reasons).override_failure_message("%s owner %d" % [id, owner]).contains(
				[OCCUPIED]
			)
			# With the gate switched off no footprint is OCCUPIED by the building.
			world.type_exit_x[type] = 0
			world.type_exit_y[type] = 0
			world.type_dock_x[type] = 0
			world.type_dock_y[type] = 0
			assert_array(_gate_reasons(world, tank, tile)).not_contains([OCCUPIED])


## Compares the view's answer with the sim's on every tile around the map.
func _agree(world: World, player: int, deployer: int, lag: int, seen: Dictionary) -> void:
	var view: PlayerView = PlayerView.of(world, player)
	var vehicle: int = view.row_of(world.unit_id[deployer])
	var input: PlacementInput = PlacementInput.of_world(world)
	var hq: int = _type(world, "headquarters")
	for line: int in range(-1, SIZE + 1):
		for col: int in range(-1, SIZE + 1):
			var want: int = Placement.reason(input, player, hq, col, line, lag, deployer)
			var got: int = view.deploy_placement(vehicle, col, line, lag)
			if got != want:
				fail(
					(
						"player %d (%d, %d) lag %d: view %d sim %d"
						% [player, col, line, lag, got, want]
					)
				)
				return
			seen[want] = true


## Returns [world, player 1's tank row, player 2's tank row].
func _busy_world(cap: int) -> Array:
	var world: World = _world([Vector2i(6, 14), Vector2i(7, 15)])
	world.building_cap = cap
	world.add_building(1, _type(world, "headquarters"), 2, 2)
	world.add_building(2, _type(world, "headquarters"), 18, 18)
	world.add_building(2, _type(world, "vehicle_factory"), 10, 2)
	world.add_building(1, _type(world, "refinery"), 3, 8)
	var one: int = _unit(world, 1, "light_tank", 9, 12)
	var two: int = _unit(world, 2, "light_tank", 14, 14)
	_unit(world, 1, "rifle_squad", 13, 6)
	_unit(world, 2, "rifle_squad", 6, 11)
	_unit(world, 2, "light_tank", 16, 9)
	return [world, one, two]


func test_the_view_agrees_with_the_sim_on_a_fully_seen_world() -> void:
	var seen: Dictionary = {}
	for cap: int in [40, 2]:
		var made: Array = _busy_world(cap)
		var world: World = made[0]
		for lag: int in [0, PlayerView.COMMAND_LAG_TICKS]:
			_agree(world, 1, made[1], lag, seen)
			_agree(world, 2, made[2], lag, seen)
	for reason: int in [OK, OUTSIDE, GROUND, OCCUPIED, CAP]:
		assert_bool(seen.has(reason)).override_failure_message(str(reason)).is_true()
	assert_bool(seen.has(TOO_FAR)).is_false()


func test_the_view_refuses_a_row_that_is_not_an_own_deployer() -> void:
	var made: Array = _busy_world(40)
	var world: World = made[0]
	var view: PlayerView = PlayerView.of(world, 1)
	var enemy: int = view.row_of(world.unit_id[made[2]])
	var rifle: int = view.own_rows[view.own_rows.size() - 1]
	assert_int(view.deploy_placement(enemy, 12, 12)).is_equal(PlayerView.MISSING)
	assert_int(view.deploy_placement(rifle, 12, 12)).is_equal(PlayerView.MISSING)
	assert_int(view.deploy_placement(-1, 12, 12)).is_equal(PlayerView.MISSING)
	assert_int(view.deploy_placement(9999, 12, 12)).is_equal(PlayerView.MISSING)
	assert_int(view.deploy_placement(view.row_of(world.unit_id[made[1]]), 20, 4)).is_equal(OK)


## The fog-real world of the last-seen suites: a rifle squad of player 1 deploys into a
## Headquarters (3 x 3) and sees nothing but what a case shows it.
func _fog_world() -> World:
	var world: World = Memory.world()
	world.build_reach_tiles = 4
	world.building_cap = 40
	var rifle: int = Worlds.type_of(world, "rifle_squad")
	world.type_deploys_to[rifle] = Worlds.type_of(world, "headquarters")
	return world


func _deployer(world: World) -> int:
	return world.index_of(world.add_unit(1, Worlds.type_of(world, "rifle_squad"), 2500, 6500))


func _known(world: World, row: int, col: int, line: int, lag: int = 0) -> int:
	var view: PlayerView = PlayerView.of(world, 1)
	return view.deploy_placement(view.row_of(world.unit_id[row]), col, line, lag)


## Shows player 1 every tile of the width x height block at (col, line).
func _see(world: World, col: int, line: int, width: int, height: int) -> void:
	for y: int in range(line, line + height):
		for x: int in range(col, col + width):
			Memory.show(world, 1, y * Memory.COLS + x)


func _sim(world: World, row: int, col: int, line: int) -> int:
	var hq: int = Worlds.type_of(world, "headquarters")
	return Placement.reason(PlacementInput.of_world(world), 1, hq, col, line, 0, row)


func test_known_reason_ignores_an_unseen_unit_and_counts_a_seen_one() -> void:
	var world: World = _fog_world()
	var deployer: int = _deployer(world)
	world.add_unit(2, Worlds.type_of(world, "rifle_squad"), 12500, 6500)
	var cell: int = 6 * Memory.COLS + 12
	assert_int(_sim(world, deployer, 11, 5)).is_equal(OCCUPIED)
	assert_int(_known(world, deployer, 11, 5)).is_equal(OK)
	Memory.show(world, 1, cell)
	assert_int(_known(world, deployer, 11, 5)).is_equal(OCCUPIED)
	Memory.show(world, 1, cell, false)
	assert_int(_known(world, deployer, 11, 5)).is_equal(OK)


func test_known_reason_counts_own_buildings_and_seen_enemy_buildings_for_ground() -> void:
	var world: World = _fog_world()
	var deployer: int = _deployer(world)
	Memory.build(world, 1, "power_plant", 8, 2)
	Memory.build(world, 2, "power_plant", 16, 2)
	assert_int(_known(world, deployer, 8, 2)).is_equal(GROUND)
	# The enemy building is unseen and unremembered: the ground looks free, the sim says GROUND.
	assert_int(_sim(world, deployer, 16, 2)).is_equal(GROUND)
	assert_int(_known(world, deployer, 16, 2)).is_equal(OK)
	_see(world, 16, 2, 2, 2)
	assert_int(_known(world, deployer, 16, 2)).is_equal(GROUND)


func test_known_reason_keeps_a_last_seen_building_after_it_is_gone() -> void:
	var world: World = _fog_world()
	var deployer: int = _deployer(world)
	var id: int = Memory.build(world, 2, "headquarters", 16, 6)
	var cell: int = Memory.cell_of(16, 6, 3, 3)
	Memory.show(world, 1, cell)
	Memory.turn(world, 1)
	Memory.show(world, 1, cell, false)
	assert_int(_known(world, deployer, 16, 6)).is_equal(GROUND)
	# It dies unseen: the record stays, the player does not know, the sim's ground is free.
	var unit: int = world.unit_id[deployer]
	Memory.destroy(world, id)
	deployer = world.index_of(unit)
	assert_int(_sim(world, deployer, 16, 6)).is_equal(OK)
	assert_int(_known(world, deployer, 16, 6)).is_equal(GROUND)


func test_known_reason_keeps_the_exit_tile_of_a_known_building_only() -> void:
	var world: World = _fog_world()
	var deployer: int = _deployer(world)
	var row: int = world.index_of(Memory.build(world, 2, "barracks", 14, 2))
	var type: int = world.type_index[row]
	assert_bool(world.type_exit_x[type] != 0 or world.type_exit_y[type] != 0).is_true()
	var exit: Vector2i = Vector2i(world.type_exit_x[type], world.type_exit_y[type])
	var tile: Vector2i = world.footprint_origin(row) + Buildings.turned_at(world, row, exit)
	var around: Array[Vector2i] = []
	for dy: int in range(-2, 1):
		for dx: int in range(-2, 1):
			around.append(tile + Vector2i(dx, dy))
	var hidden_gate: int = 0
	for origin: Vector2i in around:
		if _sim(world, deployer, origin.x, origin.y) == OCCUPIED:
			assert_int(_known(world, deployer, origin.x, origin.y)).is_equal(OK)
			hidden_gate += 1
	assert_int(hidden_gate).is_greater(0)
	_see(world, 14, 2, 2, 2)
	for origin: Vector2i in around:
		assert_int(_known(world, deployer, origin.x, origin.y)).is_equal(
			_sim(world, deployer, origin.x, origin.y)
		)


func test_known_reason_holds_the_footprint_of_an_own_vehicle_that_sets_up() -> void:
	var world: World = _fog_world()
	var deployer: int = _deployer(world)
	var rifle: int = Worlds.type_of(world, "rifle_squad")
	var other: int = world.index_of(world.add_unit(1, rifle, 20500, 8500))
	world.deploy_cell[other] = 3 * Memory.COLS + 14 + 1
	world.carry_mode[other] = Deploy.DEPLOYING
	# Driving only: nothing is reserved yet.
	assert_int(_known(world, deployer, 14, 3)).is_equal(OK)
	world.ready_tick[other] = 30
	for origin: Vector2i in [Vector2i(14, 3), Vector2i(16, 5), Vector2i(12, 1)]:
		assert_int(_known(world, deployer, origin.x, origin.y)).is_equal(GROUND)
	assert_int(_known(world, deployer, 17, 3)).is_equal(OK)
	assert_int(_known(world, deployer, 10, 3)).is_equal(OK)


func test_known_reason_has_no_reach_and_keeps_the_cap() -> void:
	var world: World = _fog_world()
	var deployer: int = _deployer(world)
	assert_int(_known(world, deployer, 18, 8)).is_equal(OK)
	world.building_cap = 0
	assert_int(_known(world, deployer, 18, 8)).is_equal(CAP)


func test_known_reason_reads_the_terrain_and_not_the_cost_under_a_hidden_building() -> void:
	var world: World = _fog_world()
	var deployer: int = _deployer(world)
	world.set_terrain(8 * Memory.COLS + 19, 2)
	assert_int(_known(world, deployer, 18, 7)).is_equal(GROUND)
	Memory.build(world, 2, "power_plant", 6, 8)
	assert_int(world.move_cost[8 * Memory.COLS + 6]).is_equal(0)
	assert_int(_known(world, deployer, 6, 8)).is_equal(OK)


## `PlacementKnown.build` with a kept `bare_ground` (the deploy aim's, P861) gives the same input as
## without, and never writes the kept array: the footprints are zeroed in a copy of it.
func test_a_kept_bare_ground_gives_the_same_input_and_stays_bare() -> void:
	var world: World = _fog_world()
	var deployer: int = _deployer(world)
	Memory.build(world, 1, "power_plant", 8, 2)
	var input: PlacementInput = PlacementInput.of_world(world)
	var ground: PackedByteArray = PlacementKnown.bare_ground(input, world.terrain_cost)
	var bare: PackedByteArray = ground.duplicate()
	var known: PackedByteArray = PackedByteArray()
	known.resize(world.unit_count())
	known.fill(1)
	var none: PackedInt32Array = PackedInt32Array()
	var free: Array[Rect2i] = [Rect2i(14, 3, 3, 3)]
	var built: PlacementInput = PlacementKnown.build(
		input, world.terrain_cost, 1, known, none, none, none, none, free
	)
	var kept: PlacementInput = PlacementKnown.build(
		input, world.terrain_cost, 1, known, none, none, none, none, free, ground
	)
	assert_array(kept.move_cost).is_equal(built.move_cost)
	assert_bool(kept.move_cost == bare).is_false()  # The plant and the reserved block are zeroed.
	assert_array(ground).is_equal(bare)  # The kept ground is untouched.
	assert_int(deployer).is_greater_equal(0)
