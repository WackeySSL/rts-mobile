extends GdUnitTestSuite
## A whole Hard-vs-Hard match of `OpponentAi` (plan row P180b, seed 1): the unit control (the
## step-back and the focus fire) runs on the shipped Hard level. It runs to its end or to 13 500
## ticks, and the sim must have dropped none of the Commands the two AIs sent (so the step-back
## `MOVE`s and the focus `ATTACK`s pass the sim's validation). Its end, its length and who wins are
## NOT asserted: the balance run judges those. Two asserts are seed-1 pins under exception 20: that
## step-backs and focus orders happen at all; a tuning row that zeroes one changes the seed and
## lists it. AI1c zeroed Hard's `unit_retreat_hp_percent` (Hard holds out), so no shipped level
## steps back any more: the match keeps the step-back on at the old Hard value, `STEPBACK_HP`, so
## the mechanism's MOVEs still meet the sim's validation in a whole match; every other number is the
## shipped Hard. Every think it checks the bounds no tuning can move: the goal keys within the cap
## and the army's and the staging's within two, no Command cut, the tests within the def's, the work
## within 3 and the step-back list within the AI's own unit count.

const AiRig: GDScript = preload("res://tests/ai/support/ai_rig.gd")
const FactionRig: GDScript = preload("res://tests/ai/support/faction_rig.gd")
const Rig: GDScript = preload("res://tests/ai/support/opponent_rig.gd")
const TICKS: int = 13500
const SEED: int = 1
## The step-back threshold this match plays with (Hard's before AI1c): the mechanism, not a tuning.
const STEPBACK_HP: int = 30


func test_a_hard_mirror_match_drops_no_command_and_keeps_every_bound() -> void:
	var world: World = FactionRig.start("fossil", "fossil")
	var loop: MatchLoop = AiRig.loop_of(world, SEED)
	var level: AiDifficultyDef = Rig.level_of("hard").duplicate()
	level.unit_retreat_hp_percent = STEPBACK_HP
	var ais: Array = []
	for player: int in [1, 2]:
		var stream: DetRandom = DetRandom.create(SEED, DetRandom.STREAM_AI_BASE + player)
		ais.append(OpponentAi.create(Rig.def_of("fossil"), level, player, stream))
	var cap: int = Rig.def_of("fossil").target_tests_max
	for _tick: int in TICKS:
		if world.match_end_tick > 0:
			break
		AiRig.tick(world, loop, ais)
		for ai: OpponentAi in ais:
			assert_int(ai.memory.goal_keys()).is_less_equal(ai.memory.goal_keys_max)
			assert_int(ai.memory.goal_keys_of(AiMemory.Owner.ARMY)).is_less_equal(2)
			assert_int(ai.memory.goal_keys_of(AiMemory.Owner.STAGING)).is_less_equal(2)
			assert_int(ai.commands_cut).is_equal(0)
			assert_int(ai.army.tests).is_less_equal(cap)
			assert_int(ai.memory.withdrawn_id.size()).is_less_equal(ai.memory.unit_id.size())
	assert_int(world.dropped_commands).is_equal(0)
	for ai: OpponentAi in ais:
		assert_int(ai.work_max).is_less_equal(3)
	# The control ran: the fights of 13 500 ticks hold orders of both kinds (seed 1).
	assert_int(ais[0].army.stepbacks + ais[1].army.stepbacks).is_greater(0)
	assert_int(ais[0].army.focuses + ais[1].army.focuses).is_greater(0)
