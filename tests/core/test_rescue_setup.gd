extends GdUnitTestSuite
## The refinery rescue's setup and view (plan row 238): only Easy's level file turns it on;
## `MatchSetup.apply` gives the runner the human seat in a Skirmish and 0 elsewhere; the replay
## carries the seat (and only when it is set), so a replay or a resume plays the same match; the
## snapshot tells the build panel the price and the Sell button what the rescued refinery cost.

const RescueRig: GDScript = preload("res://tests/sim/support/rescue_rig.gd")
const Rig: GDScript = preload("res://tests/sim/support/production_worlds.gd")


func _setup(level: String) -> MatchSetup:
	var setup: MatchSetup = MatchSetup.new()
	setup.scenario_path = DevRoutes.SKIRMISH_DERRICK
	setup.match_seed = 4242
	setup.local_seat = 1
	setup.opponents = [load(DevRoutes.OPPONENT_RENEW) as AiDef]
	setup.opponent_levels = [load(level) as AiDifficultyDef]
	setup.first_opponent = 2
	return setup


func test_only_easy_turns_the_rescue_on() -> void:
	var levels: Array[String] = [DevRoutes.LEVEL_EASY, DevRoutes.LEVEL_NORMAL, DevRoutes.LEVEL_HARD]
	var on: Array[int] = []
	for level: String in levels:
		on.append((load(level) as AiDifficultyDef).refinery_rescue)
	assert_array(on).is_equal([1, 0, 0])
	assert_int(AiDifficultyDef.new().refinery_rescue).is_equal(0)


func test_the_rescue_seat_is_the_human_seat_in_a_skirmish_at_a_rescue_level_only() -> void:
	var runner: MatchRunner = auto_free(MatchRunner.new())
	assert_int(_setup(DevRoutes.LEVEL_EASY).apply(runner)).is_equal(OK)
	assert_int(runner.rescue_seat).is_equal(1)
	assert_bool(runner._rescue_level()).is_true()
	for level: String in [DevRoutes.LEVEL_NORMAL, DevRoutes.LEVEL_HARD]:
		var other: MatchRunner = auto_free(MatchRunner.new())
		assert_int(_setup(level).apply(other)).is_equal(OK)
		assert_bool(other._rescue_level()).is_false()
	var mixed: MatchRunner = auto_free(MatchRunner.new())
	var two: MatchSetup = _setup(DevRoutes.LEVEL_EASY)
	two.opponents.append(load(DevRoutes.OPPONENT_RENEW) as AiDef)
	two.opponent_levels.append(load(DevRoutes.LEVEL_HARD) as AiDifficultyDef)
	assert_int(two.apply(mixed)).is_equal(OK)
	assert_bool(mixed._rescue_level()).is_false()  # Easy beside Hard: the full price.
	mixed.opponent_levels = []
	assert_bool(mixed._rescue_level()).is_false()  # No level at all: no rescue.
	var lesson: MatchSetup = _setup(DevRoutes.LEVEL_EASY)
	lesson.lesson_id = &"lesson_1"
	var mission: MatchSetup = _setup(DevRoutes.LEVEL_EASY)
	mission.mission_id = &"c1m1"
	var watched: MatchSetup = _setup(DevRoutes.LEVEL_EASY)
	watched.first_opponent = 1  # AI-vs-AI: the computer plays seat 1.
	for setup: MatchSetup in [lesson, mission, watched]:
		var none: MatchRunner = auto_free(MatchRunner.new())
		assert_int(setup.apply(none)).is_equal(OK)
		assert_int(none.rescue_seat).is_equal(0)


## A match with the rescue, recorded and read back from bytes, plays again to the same hashes on a
## fresh world once the replay's setup is applied, and not without it.
func test_a_replay_carries_the_seat_and_plays_the_rescue_again() -> void:
	var world: World = RescueRig.world(1)
	var loop: MatchLoop = MatchLoop.create(null, "", 7, world)
	loop.step(world, [RescueRig.queue(world)])
	for _tick: int in 40:
		loop.step(world, [])
	loop.replay.finish(world)
	assert_int(world.rescue_paid).is_equal(RescueRig.CREDITS)
	var copy: Replay = Replay.from_bytes(loop.replay.to_bytes())
	assert_object(copy).is_not_null()
	assert_int(copy.rescue_seat).is_equal(1)
	var fresh: World = RescueRig.world(0)
	assert_int(Replay.play(copy, fresh, copy.final_tick)).is_equal(Replay.PLAY_DEFS_DIFFER)
	var again: World = RescueRig.world(0)
	copy.apply_setup(again)
	assert_int(Replay.play(copy, again, copy.final_tick)).is_equal(Replay.PLAY_MATCHED)
	assert_array([again.credits[1], again.rescue_paid]).is_equal([0, RescueRig.CREDITS])


func test_a_replay_without_the_seat_writes_no_key_and_a_wrong_key_is_refused() -> void:
	var world: World = RescueRig.world(0)
	var loop: MatchLoop = MatchLoop.create(null, "", 7, world)
	loop.step(world, [])
	var data: Dictionary = bytes_to_var(loop.replay.to_bytes())
	assert_bool(data.has(Replay.RESCUE_KEY)).is_false()
	assert_int(Replay.from_bytes(loop.replay.to_bytes()).rescue_seat).is_equal(0)
	data[Replay.RESCUE_KEY] = "1"
	assert_object(Replay.from_bytes(var_to_bytes(data))).is_null()


func test_the_snapshot_gives_the_panel_the_rescue_price_and_the_sell_button_what_was_paid() -> void:
	var world: World = RescueRig.world(1)
	var refinery: int = RescueRig.refinery(world)
	var snap: MatchSnapshot = MatchSnapshot.new()
	snap.capture(world, null)
	assert_int(snap.rescue_open).is_equal(1)
	assert_int(BuildSidebar.price_of(snap, 1, refinery)).is_equal(RescueRig.CREDITS)
	assert_int(BuildSidebar.price_of(snap, 2, refinery)).is_equal(RescueRig.cost(world))
	var plant: int = world.type_ids.find(&"power_plant")
	assert_int(BuildSidebar.price_of(snap, 1, plant)).is_equal(world.type_cost[plant])
	RescueRig.ready(world)
	Rig.step(world, [RescueRig.place()])
	var after: MatchSnapshot = MatchSnapshot.new()
	after.capture(world, null)
	assert_int(after.rescue_open).is_equal(0)
	assert_int(BuildSidebar.price_of(after, 1, refinery)).is_equal(RescueRig.cost(world))
	var row: int = RescueRig.refineries(world)[0]
	var wanted: int = Production.sale_refund(
		RescueRig.CREDITS, world.sell_refund_percent, world.hp[row], world.type_max_hp[refinery]
	)
	assert_int(BuildingOrders.refund(after, row)).is_equal(wanted)
	var off: MatchSnapshot = MatchSnapshot.new()
	off.capture(RescueRig.world(0), null)
	assert_int(BuildSidebar.price_of(off, 1, refinery)).is_equal(RescueRig.cost(world))
