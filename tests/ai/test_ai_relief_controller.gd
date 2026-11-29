extends GdUnitTestSuite
## `OpponentAi` and the relief facts (ADR 0055 section 11, plan row P683): the first think that
## sees an own Headquarters makes the facts once, from its centre tile; a flat map gets inactive
## facts, so no manager reads them and play is as it was.

const Rig: GDScript = preload("res://tests/ai/support/opponent_rig.gd")
const AiRig: GDScript = preload("res://tests/ai/support/ai_rig.gd")
const FactionRig: GDScript = preload("res://tests/ai/support/faction_rig.gd")
const ReliefRig: GDScript = preload("res://tests/sim/support/relief_rig.gd")


func _think(world: World, ai: OpponentAi) -> void:
	var out: Array[Command] = []
	ai.think(PlayerView.of(world, 1), out)


func test_a_flat_map_gets_inactive_facts_once() -> void:
	var world: World = FactionRig.start("fossil", "fossil")
	var ai: OpponentAi = Rig.opponent("fossil", "normal", 1, 1)
	assert_object(ai.memory.relief).is_null()
	_think(world, ai)
	var facts: ReliefFacts = ai.memory.relief
	assert_object(facts).is_not_null()
	assert_bool(facts.active).is_false()
	assert_bool(ai.memory.relief_on()).is_false()
	_think(world, ai)
	assert_object(ai.memory.relief).is_same(facts)


func test_a_relief_map_gets_the_facts_from_the_headquarters_centre() -> void:
	var world: World = FactionRig.start("fossil", "fossil")
	ReliefRig.apply(world, ReliefRig.crafted())
	var ai: OpponentAi = Rig.opponent("fossil", "normal", 1, 1)
	_think(world, ai)
	var facts: ReliefFacts = ai.memory.relief
	assert_bool(ai.memory.relief_on()).is_true()
	assert_int(facts.home_cell).is_equal(ReliefRig.HQ_CELL)
	assert_int(facts.ground_at(ReliefRig.HQ_CELL)).is_equal(0)
	assert_int(facts.mouth_count()).is_equal(5)
	assert_int(facts.ramp_count()).is_equal(3)


func test_a_player_without_a_headquarters_makes_no_facts() -> void:
	var world: World = FactionRig.start("fossil", "fossil")
	var ai: OpponentAi = Rig.opponent("fossil", "normal", 1, 1)
	var hq: int = AiRig.row_of(world, 1, "headquarters")
	world.hp[hq] = 0
	AiRig.kill(world, AiRig.loop_of(world), hq)
	_think(world, ai)
	assert_object(ai.memory.relief).is_null()
