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
	var view: PlayerView = PlayerView.of(world, 1)
	var snap: MatchSnapshot = MatchSnapshot.new()
	snap.capture(world, null)
	var aim: DeployAim = DeployAim.new()
	aim.id = id
	var row: int = snap.index_of(id)
	var lag: int = PlayerView.COMMAND_LAG_TICKS
	var differ: Array[String] = []
	var answers: Dictionary = {}
	for line: int in range(-1, Memory.ROWS + 1):
		for col: int in range(-1, Memory.COLS + 1):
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
