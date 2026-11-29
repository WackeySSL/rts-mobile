extends GdUnitTestSuite
## The economy on relief (ADR 0055 section 11, plan row P683): the ore the base lays out round is
## the one nearest by ground distance, not in a straight line. Ore A stands on a plateau 4 tiles
## from the Headquarters' centre as the crow flies, and the only ramp is on the plateau's far side;
## ore B is 7 tiles away on open ground. Straight, A wins; on the ground B does, and with no ramp at
## all A cannot be walked to and is left out.

const Rig: GDScript = preload("res://tests/ai/support/opponent_rig.gd")
const AiRig: GDScript = preload("res://tests/ai/support/ai_rig.gd")
const ReliefRig: GDScript = preload("res://tests/sim/support/relief_rig.gd")

const ORE_A: Vector2i = Vector2i(12, 8)
const ORE_B: Vector2i = Vector2i(8, 14)


func _world(ramp: bool) -> World:
	var world: World = AiRig.start()
	world.ore_cell = PackedInt32Array(
		[ORE_A.y * ReliefRig.SIDE + ORE_A.x, ORE_B.y * ReliefRig.SIDE + ORE_B.x]
	)
	var lines: Array[String] = ReliefRig.blank(ReliefRig.SIDE)
	ReliefRig.fill(lines, Rect2i(10, 5, 9, 7), "1")
	if ramp:
		ReliefRig.fill(lines, Rect2i(17, 7, 2, 3), "r")
	ReliefRig.apply(world, lines)
	AiRig.explore_all(world)
	return world


## The ore cell player 1's economy latches at its first PLACE, with the facts in the memory unless
## `facts` is false.
func _ore(world: World, facts: bool) -> Vector2i:
	var economy: AiEconomy = AiEconomy.create(Rig.def_of("fossil"), Rig.level_of("normal"), 1)
	var memory: AiMemory = AiMemory.create(Rig.def_of("fossil"))
	if facts:
		memory.relief = PlayerView.of(world, 1).relief_facts(ReliefRig.HQ_CELL)
	var type: int = AiRig.type_of(world, "refinery")
	var queue: int = World.TABS + World.Tab.STRUCTURES
	world.queue_type[queue * world.queue_slots] = type
	world.queue_count[queue] = 1
	world.queue_progress[queue] = world.type_build_ticks[type] * Production.PROGRESS_PER_TICK
	for _think: int in 12:
		memory.commands_left = 99
		var out: Array[Command] = []
		economy.run(
			PlayerView.of(world, 1), memory, DetRandom.create(1, DetRandom.STREAM_AI_BASE + 1), out
		)
		if economy._ore.x >= 0:
			break
	return economy._ore


func test_without_facts_the_nearest_ore_in_a_straight_line_wins() -> void:
	assert_object(_ore(_world(true), false)).is_equal(ORE_A)


func test_with_facts_the_ore_nearest_by_ground_distance_wins() -> void:
	var world: World = _world(true)
	var facts: ReliefFacts = PlayerView.of(world, 1).relief_facts(ReliefRig.HQ_CELL)
	assert_int(facts.ground_at(ORE_B.y * ReliefRig.SIDE + ORE_B.x)).is_less(
		facts.ground_at(ORE_A.y * ReliefRig.SIDE + ORE_A.x)
	)
	assert_object(_ore(world, true)).is_equal(ORE_B)


func test_ore_no_ramp_leads_to_is_left_out() -> void:
	var world: World = _world(false)
	(
		assert_int(
			PlayerView.of(world, 1).relief_facts(ReliefRig.HQ_CELL).ground_at(
				ORE_A.y * ReliefRig.SIDE + ORE_A.x
			)
		)
		. is_equal(-1)
	)
	assert_object(_ore(world, true)).is_equal(ORE_B)


func test_a_flat_map_ranks_ore_as_before() -> void:
	var world: World = AiRig.start()
	world.ore_cell = PackedInt32Array(
		[ORE_A.y * ReliefRig.SIDE + ORE_A.x, ORE_B.y * ReliefRig.SIDE + ORE_B.x]
	)
	AiRig.explore_all(world)
	var facts: ReliefFacts = PlayerView.of(world, 1).relief_facts(ReliefRig.HQ_CELL)
	assert_bool(facts.active).is_false()
	assert_object(_ore(world, true)).is_equal(ORE_A)
