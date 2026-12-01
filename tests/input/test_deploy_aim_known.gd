extends GdUnitTestSuite
## The deploy ghost's verdict from the snapshot (`DeployAim.known_input` and `judge`, plan P861)
## equals `PlayerView.deploy_placement` with `COMMAND_LAG_TICKS` (P853, ADR 0063 section 6) on the
## same tick, for every origin of the map: an unseen and a seen enemy unit, own and enemy buildings
## seen or not, a last-seen record of a building gone, an exit tile, an own vehicle that sets up
## (its footprint reserved) and one that only drives, terrain under a hidden building, the cap. The
## fog world of the last-seen suites (24 x 12, nothing seen until a case says so); the deployer is
## a rifle squad that becomes a Headquarters.

const Worlds: GDScript = preload("res://tests/sim/support/building_worlds.gd")
const Memory: GDScript = preload("res://tests/sim/support/memory_worlds.gd")
const GridWorld: GDScript = preload("res://tests/sim/support/grid_world.gd")
const OPEN: int = 20  ## The open world's side, tiles.


func _world() -> World:
	var world: World = Memory.world()
	world.build_reach_tiles = 4
	world.building_cap = 40
	var rifle: int = Worlds.type_of(world, "rifle_squad")
	world.type_deploys_to[rifle] = Worlds.type_of(world, "headquarters")
	return world


func _see(world: World, col: int, line: int, width: int, height: int) -> void:
	for y: int in range(line, line + height):
		for x: int in range(col, col + width):
			Memory.show(world, 1, y * Memory.COLS + x)


## Every origin of the map (and a ring outside it) judged both ways for the deployer `id`.
func _agree(world: World, id: int, why: String) -> void:
	var cols: int = world.map_cols
	var lines: int = world.map_rows
	var view: PlayerView = PlayerView.of(world, 1)
	var snap: MatchSnapshot = MatchSnapshot.new()
	snap.capture(world, null)
	var aim: DeployAim = DeployAim.new()
	aim.id = id
	var row: int = snap.index_of(id)
	var lag: int = PlayerView.COMMAND_LAG_TICKS
	var differ: Array[String] = []
	var answers: Dictionary = {}
	for line: int in range(-1, lines + 1):
		for col: int in range(-1, cols + 1):
			var want: int = view.deploy_placement(view.row_of(id), col, line, lag)
			var got: int = aim.judge(snap, 1, row, Vector2i(col, line))
			answers[want] = true
			if want != got:
				differ.append("(%d, %d) %d vs %d" % [col, line, want, got])
	assert_array(differ).override_failure_message(why + ": " + str(differ)).is_empty()
	assert_int(answers.size()).override_failure_message(why).is_greater(1)


func test_the_snapshot_verdict_equals_the_player_view_everywhere() -> void:
	var world: World = _world()
	var rifle: int = Worlds.type_of(world, "rifle_squad")
	var id: int = world.add_unit(1, rifle, 2500, 6500)
	_agree(world, id, "empty")
	world.add_unit(2, rifle, 12500, 6500)  # Unseen, then seen.
	_agree(world, id, "unseen unit")
	Memory.show(world, 1, 6 * Memory.COLS + 12)
	_agree(world, id, "seen unit")
	Memory.build(world, 1, "power_plant", 8, 2)
	Memory.build(world, 2, "power_plant", 16, 2)
	_agree(world, id, "own building, unseen enemy one")
	_see(world, 16, 2, 2, 2)
	_agree(world, id, "seen enemy building")
	var hq: int = Memory.build(world, 2, "headquarters", 16, 6)
	var cell: int = Memory.cell_of(16, 6, 3, 3)
	Memory.show(world, 1, cell)
	Memory.turn(world, 1)
	Memory.show(world, 1, cell, false)
	Memory.destroy(world, hq)
	_agree(world, id, "last-seen record of a building gone")
	Memory.build(world, 2, "barracks", 4, 8)
	_agree(world, id, "unseen barracks and its exit")
	_see(world, 4, 8, 2, 2)
	_agree(world, id, "seen barracks and its exit")
	var other: int = world.index_of(world.add_unit(1, rifle, 20500, 8500))
	world.deploy_cell[other] = 3 * Memory.COLS + 14 + 1
	world.carry_mode[other] = Deploy.DEPLOYING
	_agree(world, id, "own vehicle driving to a spot")
	world.ready_tick[other] = 30
	_agree(world, id, "own vehicle setting up")
	world.set_terrain(8 * Memory.COLS + 19, 2)
	_agree(world, id, "rock")
	world.building_cap = 3
	_agree(world, id, "cap")


## The command lag (S2 of the review): a light tank (radius 400, speed 120) on the tile next to the
## footprint's edge is OCCUPIED with `COMMAND_LAG_TICKS` and free without it, in the snapshot
## verdict as in the view's; everything visible.
func test_the_lag_widens_a_moving_unit_as_in_the_player_view() -> void:
	var roster: Array[String] = ["headquarters", "light_tank", "rifle_squad"]
	var world: World = Worlds.world(GridWorld.grass(OPEN, OPEN), roster, true)
	world.building_cap = 40
	var rifle: int = Worlds.type_of(world, "rifle_squad")
	world.type_deploys_to[rifle] = Worlds.type_of(world, "headquarters")
	var id: int = world.add_unit(1, rifle, 2500, 2500)
	var tank: int = Worlds.type_of(world, "light_tank")
	assert_array([world.type_radius[tank], world.type_speed[tank]]).is_equal([400, 120])
	world.add_unit(2, tank, 10500, 10500)  # Tile (10, 10).
	_agree(world, id, "light tank")
	var snap: MatchSnapshot = MatchSnapshot.new()
	snap.capture(world, null)
	var hq: int = Worlds.type_of(world, "headquarters")
	var row: int = snap.index_of(id)
	var known: PlacementInput = DeployAim.known_input(snap, 1)
	for origin: Vector2i in [Vector2i(11, 9), Vector2i(7, 9), Vector2i(9, 11), Vector2i(9, 7)]:
		var why: String = str(origin)
		var lag: int = PlayerView.COMMAND_LAG_TICKS
		(
			assert_int(Placement.known_reason(known, 1, hq, origin.x, origin.y, lag, row))
			. override_failure_message(why)
			. is_equal(Placement.Reason.OCCUPIED)
		)
		(
			assert_int(Placement.known_reason(known, 1, hq, origin.x, origin.y, 0, row))
			. override_failure_message(why)
			. is_equal(Placement.Reason.OK)
		)


## P861b (lens 2 of P861): an enemy vehicle that sets up holds its footprint in the sim
## (`Deploy.run`, `Buildings.block`). Seen, the known input of both builders reserves it, so the
## ghost reads what the arrival will say (GROUND), not OK; unseen, it stays unknown (OK), as the
## player must not learn of it. The verdict at an overlapping origin is the sim's own arrival
## check for the local deployer standing there.
func test_a_seen_enemy_vehicle_setting_up_holds_its_footprint_as_in_the_sim() -> void:
	var world: World = _world()
	var rifle: int = Worlds.type_of(world, "rifle_squad")
	var id: int = world.add_unit(1, rifle, 2500, 6500)
	var enemy: int = world.index_of(world.add_unit(2, rifle, 13500, 4500))  # Footprint (12, 3).
	world.deploy_cell[enemy] = 3 * Memory.COLS + 12 + 1
	world.carry_mode[enemy] = Deploy.DEPLOYING
	Deploy.run(world)
	assert_int(world.ready_tick[enemy]).is_greater(0)
	var origin: Vector2i = Vector2i(14, 3)  # Overlaps the enemy's 3 x 3 by one column.
	_agree(world, id, "unseen enemy set-up")
	var view: PlayerView = PlayerView.of(world, 1)
	var row: int = view.row_of(id)
	(
		assert_int(view.deploy_placement(row, origin.x, origin.y, 0))
		. override_failure_message("unseen: unknown, so free")
		. is_equal(Placement.Reason.OK)
	)
	_see(world, 12, 3, 3, 3)
	_agree(world, id, "seen enemy set-up")
	# The local deployer arrives on the overlapping origin: the view's verdict is the sim's.
	var own: int = world.index_of(id)
	world.pos_x[own] = (origin.x + 1) * World.MILLI_PER_TILE + World.TILE_CENTRE
	world.pos_y[own] = (origin.y + 1) * World.MILLI_PER_TILE + World.TILE_CENTRE
	view = PlayerView.of(world, 1)
	var want: int = view.deploy_placement(view.row_of(id), origin.x, origin.y, 0)
	var snap: MatchSnapshot = MatchSnapshot.new()
	snap.capture(world, null)
	var aim: DeployAim = DeployAim.new()
	aim.id = id
	var lag: int = PlayerView.COMMAND_LAG_TICKS
	assert_int(aim.judge(snap, 1, snap.index_of(id), origin)).is_equal(
		view.deploy_placement(view.row_of(id), origin.x, origin.y, lag)
	)
	world.carry_mode[own] = Deploy.DEPLOYING
	world.deploy_cell[own] = origin.y * Memory.COLS + origin.x + 1
	world.events.clear()
	Deploy.run(world)
	assert_int(world.ready_tick[own]).is_equal(0)
	assert_int(world.events.size()).is_equal(World.EVENT_STRIDE)
	assert_int(world.events[0]).is_equal(World.Event.DEPLOY_REFUSED)
	assert_int(world.events[2]).is_equal(want)
	assert_int(want).is_equal(Placement.Reason.GROUND)
