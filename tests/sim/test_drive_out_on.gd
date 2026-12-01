extends GdUnitTestSuite
## The drive-out turned on (plan row P796, ADR 0060 section 3) with the shipped data, on the real
## Kestrel Flats map and its seat-swapped twin: each player adds its own faction's vehicle factory
## by its Headquarters and queues its own tank (Ironward the Bullhead at the Heavy Yard, depth 1140;
## Facet the Torque at the Motor Hall, depth 1000). The gate opens for `exit_wait_ticks`, the tank
## is born in the doorway with `exit_left` n = ceil(depth / speed) and drives out in n ticks,
## landing on the factory's turned exit tile (its last step runs under the usual rules, so a
## neighbour's push may move it a little inside the tile; test_exit_spawn pins the exact centre on a
## clear map): the ADR's totals, 4 + 16 = 20 and 4 + 11 = 15 ticks, from every seat. Two runs of
## the same setup end on the same state hash.

const Rig: GDScript = preload("res://tests/sim/support/production_worlds.gd")
const Worlds: GDScript = preload("res://tests/sim/support/building_worlds.gd")
const SCENARIOS: Array[String] = [
	"res://data/scenarios/skirmish_kestrel_flats.tres",
	"res://data/scenarios/skirmish_kestrel_flats_mirrored.tres",
]
## faction id -> [factory, tank, n, ticks from the gate opening to orderable, then the same two for
## a factory facing EAST or WEST (P809s: the east depths 900 and 650, ceil(900 / 73) = 13 and
## ceil(650 / 93) = 7)]
const SIDES: Dictionary[StringName, Array] = {
	&"fossil": ["vehicle_factory", "heavy_tank", 16, 20, 13, 17],
	&"renew": ["renew_factory", "renew_tank", 11, 15, 7, 11],
}
const SEED: int = 42
const LIMIT: int = 2000  ## Ticks to wait for the tank to be done (a vehicle takes 225 and more).


func test_each_side_drives_its_tank_out_of_its_own_gate_from_both_seats() -> void:
	for path: String in SCENARIOS:
		var scenario: ScenarioDef = load(path) as ScenarioDef
		for player: int in [1, 2]:
			var side: Array = SIDES[scenario.factions[player].id]
			var label: String = "%s p%d %s" % [path.get_file(), player, side[1]]
			var got: Dictionary = _drive_out(scenario, player, side)
			var sideways: bool = got["facing"] == Buildings.Facing.EAST
			sideways = sideways or got["facing"] == Buildings.Facing.WEST
			assert_int(got["n"]).override_failure_message(label).is_equal(
				side[4] if sideways else side[2]
			)
			assert_int(got["ticks"]).override_failure_message(label).is_equal(
				side[5] if sideways else side[3]
			)
			assert_bool(got["landed"]).override_failure_message(label).is_true()
			assert_bool(got["held"]).override_failure_message(label).is_true()


func test_two_runs_of_the_same_drive_out_end_on_the_same_hash() -> void:
	var scenario: ScenarioDef = load(SCENARIOS[0]) as ScenarioDef
	var side: Array = SIDES[scenario.factions[1].id]
	var first: Dictionary = _drive_out(scenario, 1, side)
	var second: Dictionary = _drive_out(scenario, 1, side)
	assert_int(first["hash"]).is_equal(second["hash"])
	assert_int(first["tick"]).is_equal(second["tick"])


## Plays `player`'s drive-out: the factory by its Headquarters, the tank queued, then the ticks.
## Returns n (the tank's `exit_left` at birth), the ticks from the gate opening to the release,
## whether it landed on the exit tile and whether its order (a MOVE given while it left)
## was held until then, the factory's facing, the end tick and the state hash.
@warning_ignore("integer_division")
func _drive_out(scenario: ScenarioDef, player: int, side: Array) -> Dictionary:
	var world: World = World.from_scenario(scenario, DetRandom.create(SEED, DetRandom.STREAM_SIM))
	Rig.step(world)  # The first FOG explores round the start.
	var factory: int = _add_factory(world, player, String(side[0]))  # Its id.
	assert_int(factory).override_failure_message("no spot for the factory").is_greater(0)
	world.credits[player] = 100000
	Rig.step(world, [Rig.queue(world, player, String(side[1]))])
	var opened: int = -1
	for _tick: int in LIMIT:
		Rig.step(world)
		if world.exit_left[world.index_of(factory)] > 0:
			opened = world.tick
			break
	assert_int(opened).override_failure_message("the gate never opened").is_greater(0)
	var tank_type: int = Worlds.type_of(world, String(side[1]))
	var tank: int = 0
	var n: int = 0
	while tank == 0 and world.tick < opened + 30:
		Rig.step(world)
		for row: int in world.unit_count():
			if world.owner[row] == player and world.type_index[row] == tank_type:
				tank = world.unit_id[row]
				n = world.exit_left[row]
	assert_int(tank).override_failure_message("no tank was born").is_greater(0)
	# An order while it leaves: kept, and nothing acts on it until the release.
	var row_now: int = world.index_of(tank)
	var far: Vector2i = Vector2i(world.pos_x[row_now], world.pos_y[row_now] + 6000)
	Rig.step(world, [Command.move(player, PackedInt32Array([tank]), far.x, far.y)])
	var held: bool = true
	while world.exit_left[world.index_of(tank)] > 0 and world.tick < opened + 60:
		var before: int = world.goal_y[world.index_of(tank)]
		Rig.step(world)
		held = held and world.goal_y[world.index_of(tank)] == before
	var row: int = world.index_of(tank)
	var producer: int = world.index_of(factory)
	var exit: Vector2i = ProductionSpawn.exit_tile(
		world, producer, world.type_move_class[tank_type]
	)
	var landed: bool = Vector2i(world.pos_x[row], world.pos_y[row]) / World.MILLI_PER_TILE == exit
	held = held and world.goal_y[row] == far.y and world.order[row] == World.Order.MOVE
	return {
		"n": n,
		"ticks": world.tick - opened,
		"landed": landed,
		"facing": Buildings.facing_of(world, producer),
		"held": held,
		"tick": world.tick,
		"hash": world.state_hash(),
	}


## Adds `player`'s vehicle factory `id` complete at the first open spot (Placement OK) in growing
## rings round its Headquarters (its STRUCTURES producer, whichever side); its id, or 0.
func _add_factory(world: World, player: int, id: String) -> int:
	var type: int = Worlds.type_of(world, id)
	var centre: Vector2i = Vector2i(-1, -1)
	for row: int in world.unit_count():
		var kind: int = world.type_index[row]
		if world.owner[row] == player and world.type_produces[kind] == World.Tab.STRUCTURES:
			centre = world.footprint_origin(row)
	var input: PlacementInput = PlacementInput.of_world(world)
	for ring: int in range(3, 12):
		for dy: int in range(-ring, ring + 1):
			for dx: int in range(-ring, ring + 1):
				var col: int = centre.x + dx
				var line: int = centre.y + dy
				if Placement.reason(input, player, type, col, line) == Placement.Reason.OK:
					var added: int = world.add_building(player, type, col, line)
					if added != 0:
						return added
	return 0
