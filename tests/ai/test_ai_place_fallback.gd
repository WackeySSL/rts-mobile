extends GdUnitTestSuite
## The AI's dense placement fallback (plan row P697b). On a generated map a base by a corner can
## find every spiral slot off the map or on rough ground while buildable tiles lie between the
## slots; the economy then tries every tile offset within the spiral's reach, nearest first, in the
## base's own frame, but only after the head has missed a full cycle of spiral slots.
##
## The rigs are 40 x 40 of rock but for the two Headquarters and one 2 x 2 patch beside each, off
## the spiral's lattice and off the base's diagonal (a symmetric patch would hide a frame bug), the
## second seat's patch the half turn or the transpose of the first's.

const Rig: GDScript = preload("res://tests/ai/support/opponent_rig.gd")
const AiRig: GDScript = preload("res://tests/ai/support/ai_rig.gd")
const FactionRig: GDScript = preload("res://tests/ai/support/faction_rig.gd")

const SIZE: int = 40
const PLANT: int = 2  # The arena power plant's footprint side.
const HQ: int = 3  # The arena Headquarters' footprint side.
## [Headquarters 1, Headquarters 2, patch 1, patch 2] (top-left tiles) on the half-turn rig.
const HALF_TURN: Array[Vector2i] = [
	Vector2i(6, 6),
	Vector2i(SIZE - 6 - HQ, SIZE - 6 - HQ),
	Vector2i(11, 7),
	Vector2i(SIZE - 11 - PLANT, SIZE - 7 - PLANT),
]
## The same on the transpose rig: the first base bottom left, the second its transpose.
const TRANSPOSE: Array[Vector2i] = [
	Vector2i(6, 31), Vector2i(31, 6), Vector2i(11, 32), Vector2i(32, 11)
]


func test_a_cornered_base_places_on_the_patch_after_one_spiral_cycle_on_a_half_turn_map() -> void:
	var world: World = _world(HALF_TURN, MapRelief.SYM_HALF_TURN)
	assert_object(_placed(world, 1)).is_equal(HALF_TURN[2])
	assert_object(_placed(world, 2)).is_equal(HALF_TURN[3])


func test_the_transposed_seat_places_on_the_transposed_patch() -> void:
	var world: World = _world(TRANSPOSE, MapRelief.SYM_TRANSPOSE)
	assert_object(_placed(world, 1)).is_equal(TRANSPOSE[2])
	assert_object(_placed(world, 2)).is_equal(TRANSPOSE[3])


## Each seat takes the same number of thinks and checks to find its patch: the fallback walks the
## mirrored tiles in the same order.
func test_both_seats_spend_the_same_checks_on_each_rig() -> void:
	for rig: Array[Vector2i] in [HALF_TURN, TRANSPOSE]:
		var symmetry: int = MapRelief.SYM_TRANSPOSE if rig == TRANSPOSE else MapRelief.SYM_HALF_TURN
		var world: World = _world(rig, symmetry)
		var first: Dictionary = _search(world, 1)
		var second: Dictionary = _search(world, 2)
		assert_int(second["thinks"]).is_equal(first["thinks"])
		assert_int(second["checks"]).is_equal(first["checks"])


## The full-cycle rule and the budget: no think asks more places than `place_tries_per_think`, the
## spiral misses every slot before the fallback is tried, and the patch is found after that.
func test_the_fallback_waits_a_full_cycle_and_keeps_the_budget() -> void:
	var def: OpponentDef = Rig.def_of("fossil")
	var cycle: int = def.spiral_slots / def.place_tries_per_think
	var found: Dictionary = _search(_world(HALF_TURN, MapRelief.SYM_HALF_TURN), 1)
	assert_int(found["most"]).is_less_equal(def.place_tries_per_think)
	assert_int(found["thinks"]).is_greater(cycle)
	assert_int(found["first_dense"]).is_equal(cycle + 1)


## A PLACE found by the fallback resets the search: the next head starts on the spiral's first slot
func test_a_place_resets_the_search_for_the_next_head() -> void:
	var world: World = _world(HALF_TURN, MapRelief.SYM_HALF_TURN)
	var economy: AiEconomy = AiEconomy.create(Rig.def_of("fossil"), Rig.level_of("normal"), 1)
	var memory: AiMemory = AiMemory.create(Rig.def_of("fossil"))
	_ready_head(world, 1, "power_plant")
	var place: Command = _first_place(economy, memory, world, 1, 40)
	assert_object(place).is_not_null()
	assert_int(economy.get("_misses")).is_equal(0)
	assert_int(economy.get("_dense_resume")).is_equal(0)
	assert_int(memory.spiral_resume).is_equal(0)


## The tile where `player`'s ready power plant is placed (the PLACE's tile), or (-1, -1).
func _placed(world: World, player: int) -> Vector2i:
	var found: Dictionary = _search(world, player)
	return found["tile"]


## Runs `player`'s economy think by think on a ready power plant until it sends a PLACE (at most
## 40 thinks): the PLACE's tile, the thinks taken, the checks made, the most checks of one think
## and the first think that searched the fallback.
@warning_ignore("integer_division")
func _search(world: World, player: int) -> Dictionary:
	var economy: AiEconomy = AiEconomy.create(Rig.def_of("fossil"), Rig.level_of("normal"), player)
	var memory: AiMemory = AiMemory.create(Rig.def_of("fossil"))
	_ready_head(world, player, "power_plant")
	var slots: int = Rig.def_of("fossil").spiral_slots
	var result: Dictionary = {
		"tile": Vector2i(-1, -1), "thinks": 0, "checks": 0, "most": 0, "first_dense": -1
	}
	for think: int in 40:
		var dense_before: bool = economy.get("_misses") >= slots
		memory.commands_left = 99
		var out: Array[Command] = []
		economy.run(
			PlayerView.of(world, player),
			memory,
			DetRandom.create(1, DetRandom.STREAM_AI_BASE + player),
			out
		)
		result["thinks"] = think + 1
		result["checks"] += economy.placement_tries
		result["most"] = maxi(result["most"], economy.placement_tries)
		if dense_before and result["first_dense"] < 0:
			result["first_dense"] = think + 1
		for command: Command in out:
			if command.type == Command.Type.PLACE:
				result["tile"] = Vector2i(
					command.target_x / PlayerView.MILLI_PER_TILE,
					command.target_y / PlayerView.MILLI_PER_TILE
				)
				return result
	return result


func _first_place(
	economy: AiEconomy, memory: AiMemory, world: World, player: int, thinks: int
) -> Command:
	for _think: int in thinks:
		memory.commands_left = 99
		var out: Array[Command] = []
		economy.run(
			PlayerView.of(world, player),
			memory,
			DetRandom.create(1, DetRandom.STREAM_AI_BASE + player),
			out
		)
		for command: Command in out:
			if command.type == Command.Type.PLACE:
				return command
	return null


## The rig `spots` ([Headquarters 1, Headquarters 2, patch 1, patch 2]) as a World with the map's
## `symmetry`, every tile explored and both players rich.
func _world(spots: Array[Vector2i], symmetry: int) -> World:
	var scenario: ScenarioDef = FactionRig.scenario("fossil", "fossil")
	var lines: Array[String] = []
	for line: int in SIZE:
		var text: String = ""
		for column: int in SIZE:
			var open: bool = (
				_inside(column, line, spots[0], HQ)
				or _inside(column, line, spots[1], HQ)
				or _inside(column, line, spots[2], PLANT)
				or _inside(column, line, spots[3], PLANT)
			)
			text += "." if open else "#"
		lines.append(text)
	scenario.map.rows = PackedStringArray(lines)
	scenario.map.symmetry = symmetry
	var spawns: Array[SpawnDef] = []
	for player: int in [1, 2]:
		var spawn: SpawnDef = SpawnDef.new()
		spawn.owner = player
		spawn.unit = load(FactionRig.UNIT_DIR + "headquarters.tres") as UnitDef
		spawn.count = 1
		spawn.origin_tile = spots[player - 1]
		spawns.append(spawn)
	scenario.spawns = spawns
	var world: World = World.from_scenario(scenario)
	AiRig.explore_all(world)
	world.credits[1] = 100000
	world.credits[2] = 100000
	Power.run(world)
	return world


static func _inside(column: int, line: int, origin: Vector2i, side: int) -> bool:
	return (
		column >= origin.x
		and column < origin.x + side
		and line >= origin.y
		and line < origin.y + side
	)


## Makes the head of `player`'s STRUCTURES queue `id`, built and waiting for a PLACE.
func _ready_head(world: World, player: int, id: String) -> void:
	var type: int = AiRig.type_of(world, id)
	var queue: int = player * World.TABS + World.Tab.STRUCTURES
	world.queue_type[queue * world.queue_slots] = type
	world.queue_count[queue] = 1
	world.queue_progress[queue] = world.type_build_ticks[type] * Production.PROGRESS_PER_TICK
