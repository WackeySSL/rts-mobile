extends GdUnitTestSuite
## The clear and loss harness on the fixture mission (plan row P713, ADR 0056 section 16): with its
## bot the fixture is won, with no orders it is lost when its time limit runs out, on the mission's
## own seed and two more, and a seed plays the same twice. Kept cheap for CI: 16 x 16 tiles, six
## units, three seeds, at most `CAP` ticks per run.

const Harness: GDScript = preload("res://tests/missions/support/mission_harness.gd")
const Fixture: GDScript = preload("res://tests/missions/support/fixture_mission.gd")
const CAP: int = 600
const SEEDS: Array[int] = [3, 11, 29]


func test_the_bot_clears_the_fixture_and_no_orders_lose_it() -> void:
	for match_seed: int in SEEDS:
		var won: Dictionary = Harness.play(
			Fixture.mission(), Fixture.scenario(), Fixture.bot(), match_seed, CAP
		)
		assert_str(won["end"]).override_failure_message(str(won)).is_equal("win")
		assert_int(won["ticks"]).is_less(Fixture.LIMIT_TICKS)
		var lost: Dictionary = Harness.play(
			Fixture.mission(), Fixture.scenario(), null, match_seed, CAP
		)
		assert_str(lost["end"]).override_failure_message(str(lost)).is_equal("loss")
		assert_int(lost["winner"]).is_equal(2)


func test_a_seed_plays_the_same_twice_and_a_short_cap_is_a_stall() -> void:
	var first: Dictionary = Harness.play(
		Fixture.mission(), Fixture.scenario(), Fixture.bot(), 3, CAP
	)
	var again: Dictionary = Harness.play(
		Fixture.mission(), Fixture.scenario(), Fixture.bot(), 3, CAP
	)
	assert_dict(again).is_equal(first)
	var short: Dictionary = Harness.play(Fixture.mission(), Fixture.scenario(), null, 3, 30)
	assert_dict(short).is_equal({"end": "stall", "ticks": 30, "winner": 0, "seed": 3})
