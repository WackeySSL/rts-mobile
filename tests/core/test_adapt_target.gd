extends GdUnitTestSuite
## The adapt target (ADR 0069 section 3, plan row ADAPT2): `MatchSetup.apply` gives the runner the
## human seat in a Skirmish and 0 elsewhere, and the runner hands it to its computer players.

const SCENARIO: String = DevRoutes.SKIRMISH_DERRICK


func _setup() -> MatchSetup:
	var setup: MatchSetup = MatchSetup.new()
	setup.scenario_path = SCENARIO
	setup.match_seed = 4242
	setup.local_seat = 1
	setup.opponents = [load(DevRoutes.OPPONENT_RENEW) as AiDef]
	setup.opponent_levels = [load(DevRoutes.LEVEL_HARD) as AiDifficultyDef]
	setup.first_opponent = 2
	setup.lesson_id = &"lesson_1"
	return setup


func _runner() -> MatchRunner:
	return auto_free(MatchRunner.new())


## ADR 0069 section 3 (ADAPT2): the computer adapts to the human seat in a Skirmish only; a lesson,
## a mission and an AI-vs-AI seat give no target. The runner hands the target to an opponent whose
## level has the cap on (Easy, Normal), never to Hard (ADR 0069 Q5, ADAPT3).
func test_the_adapt_target_is_the_human_seat_in_a_skirmish_only() -> void:
	var skirmish: MatchSetup = _setup()
	skirmish.lesson_id = &""
	var runner: MatchRunner = _runner()
	assert_int(skirmish.apply(runner)).is_equal(OK)
	assert_int(runner.adapt_target).is_equal(1)
	for level: String in [DevRoutes.LEVEL_EASY, DevRoutes.LEVEL_NORMAL, DevRoutes.LEVEL_HARD]:
		runner.opponent_levels = [load(level) as AiDifficultyDef]
		var built: Array[AiController] = runner._opponent_controllers()
		assert_int(built.size()).is_equal(1)
		var wanted: int = 0 if level == DevRoutes.LEVEL_HARD else 1
		assert_int((built[0] as OpponentAi).adapt_target).is_equal(wanted)
	var lesson: MatchSetup = _setup()
	var mission: MatchSetup = _setup()
	mission.lesson_id = &""
	mission.mission_id = &"c1m1"
	var watched: MatchSetup = _setup()
	watched.lesson_id = &""
	watched.first_opponent = 1  # AI-vs-AI: the computer plays seat 1.
	for setup: MatchSetup in [lesson, mission, watched]:
		var other: MatchRunner = _runner()
		assert_int(setup.apply(other)).is_equal(OK)
		assert_int(other.adapt_target).is_equal(0)
