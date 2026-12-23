extends GdUnitTestSuite
## A new player against Easy and Normal (row 242, AI-H1, Michael 2026-12-16: "the attacks are too
## big and too frequent; you can't build up an army before it gets smashed"). Player 1 is a scripted
## weak player: an Easy-level computer at 35 % income (a new player's slower economy) that builds a
## base and an army at home and never attacks. Player 2 is the shipped Lumen Accord opponent at the
## level, adapting to player 1 as in a Skirmish (`AiDriver.think_all`), on Kestrel Flats. For 15
## minutes the weak player loses no building it had at 6:00 and ends with an army of at least
## `ARMY_MIN`, and the computer's army cap at 6:00 is at most `CAP_AT_SIX`. Before the row, Easy
## razed it to 3 buildings with 300 army left (seed 3) and left it 200 army (seed 5), and Normal
## defeated it at 10:58 and 13:06: the smaller waves of the lower adapt floors (E1, N2), the pauses
## after a wave (E2, N3), Easy's retreat (E3) and its missing all-in (E4) are what this pins;
## Normal keeps its all-in at 9:00 (N1 was dropped: the ai-maps first-wave bar is Normal's all-in).
## Row 253 (Michael 2026-12-17, "Easy is still far too hard, smashed in 10 minutes"): Easy's
## first wave waits to 12:00 (P1) and its floor is 500 (P2), so an idle player (no controller:
## its Headquarters alone) is not defeated by 18:00 (before: 9:41 on seed 3), and a builder at
## 20 % income keeps its base too. On Easy the builder also leads in army value at 15:00.
## Row 268 (Michael 2026-12-22, "Easy is still too hard, it is at Normal's level"): Easy matched a
## player who builds up with 70 % of the army plus half the armed buildings (about 17,000 at 12:00).
## Its share is 40 % of the army alone and a wave takes at most 2,500, on Easy only.
## Row 276 (Michael 2026-12-22, "Easy is still far too hard", won at 24:18 against 153 units): Easy
## banked its income under the cap and replaced every loss at once. Its income is 25 %, seated here
## as the runner does (`_seat_income`), and its share is 25 %.
## Felt difficulty stays Michael's playtest.

const Rig: GDScript = preload("res://tests/ai/support/opponent_rig.gd")
const AiRig: GDScript = preload("res://tests/ai/support/ai_rig.gd")
const Smoke: GDScript = preload("res://tests/smoke/smoke_run.gd")

const TICKS: int = 13500  # 15 minutes.
const BUILT_BY: int = 5400  # 6:00: the weak player's base stands.
const INCOME: int = 35
const BUILDER_TICKS: int = 12600  # 14:00: Easy's first wave has left (12:00 plus its jitter).
const IDLE_TICKS: int = 16200  # 18 minutes.
## Row 276: the most Easy may hold in credits and have built by the end of the builder's test.
const BANK_MAX: int = 1500
const BUILT_MAX: int = 50
## The army the weak player ends with at least: Easy's waves pause longer and turn back (E2, E3).
const ARMY_MIN: Dictionary[String, int] = {"easy": 2000, "normal": 1200}
## The most army the computer may hold at 6:00 against this player: the floors of E1 and N2 (was
## 2000 and 3000), since the weak player's strength is below them then.
## (Row 253's Easy floor of 500 is pinned by the idle case, whose strength stays under it.)
const CAP_AT_SIX: Dictionary[String, int] = {"easy": 1000, "normal": 2000}


func _cases() -> Array:
	return [["easy", 3, 35], ["easy", 5, 35], ["easy", 3, 20], ["normal", 3, 35], ["normal", 5, 35]]


func test_a_weak_player_keeps_its_base_and_builds_an_army(
	level: String, seed: int, income: int, _test_parameters := _cases()
) -> void:
	var world: World = Smoke.world_of(seed, Smoke.FLATS)
	WorldLoad.set_income(world, 1, income)
	WorldLoad.set_income(world, 2, Rig.level_of(level).income_percent)
	var opponent: OpponentAi = Rig.opponent("renew", level, 2, seed)
	opponent.adapt_target = 1
	var controllers: Array[AiController] = [_weak_player(seed), opponent]
	var loop: MatchLoop = AiRig.loop_of(world, seed)
	var built: int = -1
	var fewest: int = 1 << 30
	var cap: int = -1
	for _step: int in TICKS:
		var sent: Array[Command] = []
		AiDriver.think_all(world, controllers, sent)
		loop.step(world, sent)
		if world.tick == BUILT_BY:
			built = _buildings(world, 1)
			cap = opponent.production.adapt_cap
		if world.tick >= BUILT_BY:
			fewest = mini(fewest, _buildings(world, 1))
	var label: String = "%s seed %d at %d %%" % [level, seed, income]
	assert_int(world.defeated_tick[1]).override_failure_message(label).is_equal(0)
	assert_int(built).override_failure_message(label).is_greater(0)
	assert_int(fewest).override_failure_message(label + ": buildings").is_equal(built)
	assert_int(cap).override_failure_message(label + ": cap").is_between(0, CAP_AT_SIX[level])
	var army: int = SideStrength.of(world, 1).army_value
	assert_int(army).override_failure_message(label + ": army %d" % army).is_greater_equal(
		ARMY_MIN[level]
	)
	if level == "easy":
		var lead: int = SideStrength.of(world, 2).army_value
		assert_int(army).override_failure_message(label + ": army lead").is_greater(lead)


## Row 268: a player at full income who builds an army and four defences at home. Easy's army
## stays under half of the most the player had (its share is 25 %; at the old 70 % it held about
## 70 %), and it still attacks, with a wave of at most 2,500. Row 276: it has no bank to replace its
## losses from, and its base stands.
func test_easy_stays_well_under_a_player_who_builds_up_and_still_attacks() -> void:
	var world: World = Smoke.world_of(3, Smoke.FLATS)
	WorldLoad.set_income(world, 2, Rig.level_of("easy").income_percent)
	var opponent: OpponentAi = Rig.opponent("renew", "easy", 2, 3)
	opponent.adapt_target = 1
	var level: AiDifficultyDef = _home_level()
	level.refineries_max = 2
	level.harvesters_per_refinery = 2
	level.defences_max = 4
	level.reaction_ticks = 30
	level.commands_per_think_max = 8
	var controllers: Array[AiController] = [_player(level, 3), opponent]
	var loop: MatchLoop = AiRig.loop_of(world, 3)
	var most: int = 0
	var worst: int = 0
	var wave: int = 0
	for _step: int in BUILDER_TICKS:
		var sent: Array[Command] = []
		AiDriver.think_all(world, controllers, sent)
		loop.step(world, sent)
		wave = maxi(wave, opponent.memory.squad_launch_value[AiArmy.WAVE])
		if world.tick % 150 == 0:
			most = maxi(most, SideStrength.of(world, 1).army_value)
			worst = maxi(worst, SideStrength.of(world, 2).army_value)
	assert_int(most).is_greater(15000)  # The player did build up.
	assert_int(SideStrength.of(world, 1).defence_value).is_greater(0)
	var share: String = "Easy held %d against %d" % [worst, most]
	assert_int(worst * 100).override_failure_message(share).is_less(most * 50)
	assert_int(opponent.army.waves).is_greater(0)
	assert_int(wave).is_between(1, 2500)
	assert_int(world.stat_lost_buildings[1]).is_equal(0)
	assert_int(world.credits[2]).override_failure_message("bank").is_less(BANK_MAX)
	assert_int(world.stat_built[2]).override_failure_message("built").is_less(BUILT_MAX)
	assert_int(_buildings(world, 2)).override_failure_message("base").is_greater_equal(7)


## Row 253: a player who does nothing (its Headquarters alone, no controller) is not defeated on
## Easy by 18:00. Before the row Easy's one floor-sized wave levelled it at 9:41.
func test_an_idle_player_survives_easy_to_eighteen_minutes() -> void:
	var world: World = Smoke.world_of(3, Smoke.FLATS)
	WorldLoad.set_income(world, 2, Rig.level_of("easy").income_percent)
	var opponent: OpponentAi = Rig.opponent("renew", "easy", 2, 3)
	opponent.adapt_target = 1
	var controllers: Array[AiController] = [opponent]
	var loop: MatchLoop = AiRig.loop_of(world, 3)
	for _step: int in IDLE_TICKS:
		var sent: Array[Command] = []
		AiDriver.think_all(world, controllers, sent)
		loop.step(world, sent)
	assert_int(world.defeated_tick[1]).is_equal(0)
	assert_int(world.stat_lost_buildings[1]).is_equal(0)
	assert_int(opponent.production.adapt_cap).is_equal(500)  # P2: the floor against no army.


## Player 1: the Fossil Union opponent at Easy that never launches a wave and has no all-in or cap.
func _weak_player(seed: int) -> OpponentAi:
	return _player(_home_level(), seed)


func _home_level() -> AiDifficultyDef:
	var level: AiDifficultyDef = Rig.level_of("easy").duplicate() as AiDifficultyDef
	level.wave_first_tick = TICKS * 100
	level.all_in_tick = 0
	level.adapt_army_percent = 0
	return level


func _player(level: AiDifficultyDef, seed: int) -> OpponentAi:
	var stream: DetRandom = DetRandom.create(seed, DetRandom.STREAM_AI_BASE + 1)
	return OpponentAi.create(Rig.def_of("fossil"), level, 1, stream)


func _buildings(world: World, player: int) -> int:
	var count: int = 0
	for row: int in world.unit_count():
		if world.owner[row] == player and world.type_foot_w[world.type_index[row]] > 0:
			count += 1
	return count
