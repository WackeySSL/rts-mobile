extends GdUnitTestSuite
## A mission end to end through the real menus and HUD (plan row P717, ADR 0056 sections 13, 14
## and 16), on the P421 rig (`AdsWalk`: the real MenuFlow, AdService in fake mode, Progression on
## its own save with the shipped catalog, the real main scene):
## - one mission per chapter (chapter 1 now; P730 adds chapter 2's line to CHAPTERS): the Missions
##   screen, the side's tab, the first row, the briefing's START; the mission's bot plays it
##   through Commands queued as a player's (CommandQueue) until VICTORY on the real result screen;
##   NEXT MISSION starts the chapter's second mission;
## - the rewarded retry (P733): a loss there, the retry offer on DEFEAT, a tap, the reward in fake
##   mode, and the next try starts with the bonus and no interstitial. It runs once the retry is in
##   the tree (#1016); until then it is skipped, so the merge order sets no trap.
## Ticks are counted, nothing is timed.

const AdsWalk: GDScript = preload("res://tests/e2e/support/ads_walk.gd")
const BOTS: String = "res://tests/missions/bots/%s.tres"
## Per chapter: the side tab and its first and second missions.
const CHAPTERS: Array[Dictionary] = [{"side": &"fossil", "first": &"c1m1", "second": &"c1m2"}]
## Twenty minutes of match: every chapter-1 bot clears well inside it.
const CAP: int = 20 * 60 * Sim.TICK_RATE

var _walk: RefCounted


func before_test() -> void:
	_walk = AdsWalk.new(self)
	await _walk.open()
	_walk.flow.progression = _walk.progression  # Scores and unlocks on the rig's own save.


func after_test() -> void:
	_walk.close()


func test_each_chapter_from_the_missions_screen_to_victory_and_next_mission() -> void:
	for chapter: Dictionary in CHAPTERS:
		var first: StringName = chapter["first"]
		var label: String = String(first)
		var screen: MissionsScreen = MissionsScreen.new()
		screen.progression = _walk.progression
		screen.flow = _walk.flow
		await _walk.show(screen)
		var tab: Button = screen.find_child(String(chapter["side"]), true, false) as Button
		tab.pressed.emit()
		assert_str(String(screen.side())).is_equal(String(chapter["side"]))
		screen.row(first).pressed.emit()
		await _walk.frames(2)
		var briefing: MissionBriefing = _walk.stack.current() as MissionBriefing
		assert_object(briefing).override_failure_message(label).is_not_null()
		assert_str(String(briefing.def.id)).is_equal(label)
		(briefing.find_child("StartButton", true, false) as Button).pressed.emit()
		await _walk.until(func() -> bool: return _walk.flow.current_runner() != null)
		assert_str(String(_walk.flow.current_setup().mission_id)).is_equal(label)
		assert_str(_play_bot(first)).override_failure_message(label).is_equal("win")
		await _walk.frames(2)
		var result: ResultScreen = _walk.result()
		assert_bool(result.visible).override_failure_message(label).is_true()
		assert_str(result._title.text).is_equal("VICTORY")
		assert_bool(_walk.progression.missions.is_won(first)).is_true()
		var next: Button = result.find_child("NextMissionButton", true, false) as Button
		assert_bool(next.visible).override_failure_message(label).is_true()
		_walk.press(next)
		var second: StringName = chapter["second"]
		await _walk.until(func() -> bool: return _walk.flow.current_setup().mission_id == second)
		assert_str(String(_walk.flow.current_setup().mission_id)).is_equal(String(second))
		assert_int(_walk.mains.size()).is_equal(2)


# gdUnit4 reads `do_skip` and `skip_reason` itself.
# gdlint: disable=unused-argument
func test_a_lost_mission_retries_with_the_bonus_after_the_rewarded_ad(
	do_skip := not _has_retry(),
	skip_reason := "the rewarded retry (P733, #1016) is not on this tree yet"
) -> void:
	var def: MissionDef = _walk.progression.missions.catalog.find(CHAPTERS[0]["first"])
	_walk.make_interstitial_due()  # The caps would allow one after this loss.
	assert_int(await _walk.flow.start_mission(def)).is_equal(OK)
	await _walk.end_match(1)  # The local player surrenders: a loss.
	var result: ResultScreen = _walk.result()
	assert_str(result._title.text).is_equal("DEFEAT")
	var offer: RewardedOffer = result.get(&"retry_offer") as RewardedOffer
	offer.use_service(_walk.ads)
	offer.set(&"now_ms", func() -> int: return _walk.tap_ms)
	offer.refresh()
	assert_bool(offer.is_offered()).is_true()
	var shown: int = _walk.interstitials()
	_walk.press(offer.get_node("OfferButton") as Button)
	await _walk.until(func() -> bool: return _walk.mains.size() == 2)
	assert_int(_walk.mains.size()).is_equal(2)
	assert_int(_walk.rewarded()).is_equal(1)
	assert_int(_walk.interstitials()).is_equal(shown)  # None after the rewarded ad.
	var settings: AdsSettingsDef = AdsSettingsDef.load_default()
	var bonus: int = int(settings.get(&"reward_retry_credits"))
	assert_int(_walk.flow.current_runner().bonus_credits).is_equal(bonus)
	assert_int(_walk.flow.current_setup().bonus_starting_credits).is_equal(bonus)


# gdlint: enable=unused-argument


## The rewarded retry is in the tree once the result screen has its offer (P733).
func _has_retry() -> bool:
	return ResourceLoader.exists("res://game/ui/ads/MissionRetryOffer.gd")


## Plays the running match with the mission's bot on the local seat, its Commands queued as the
## player's taps are (CommandQueue), one tick at a time, to the end or CAP. The runner is paused,
## so only these steps move it. Returns "win", "loss" or "stall".
func _play_bot(id: StringName) -> String:
	var runner: MatchRunner = _walk.flow.current_runner()
	runner.paused = true
	var setup: MatchSetup = _walk.flow.current_setup()
	var local: int = setup.local_seat if setup.local_seat != 0 else setup.scenario().local_player
	var world: World = runner.world
	var bot: AiController = AiFactory.create(
		load(BOTS % id) as AiDef,
		null,
		local,
		DetRandom.create(setup.match_seed, DetRandom.STREAM_AI_BASE + local)
	)
	var controllers: Array[AiController] = [bot]
	var out: Array[Command] = []
	while runner.world.tick < CAP and runner.world.match_end_tick == 0:
		out.clear()
		AiDriver.think_all(world, controllers, out)
		for command: Command in out:
			CommandQueue.submit(command)
		runner.run_ticks(1)
		world = runner.world
	if runner.world.match_end_tick == 0:
		return "stall"
	return "win" if runner.world.winner == local else "loss"
