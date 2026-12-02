extends "res://tests/ui/support/attack_suite.gd"
## The feedback layers' one clock (row B22, `CoverClock`): match time that stops with the runner
## and while the full map or the pause menu hides the battle (`RevealBadge.battle_hidden`); the
## drawer, a partial cover the battle goes on behind, does not stop it. In the main scene the move
## marks, the deploy marks, the attack cues and the toast's notice all read it, so none of them runs
## out unseen behind a cover; it goes on from where it was over a new match, never counts a step
## back twice and never wraps.

const TICK_MS: float = 1000.0 / 15.0


func test_the_clock_runs_with_match_time_and_stops_while_covered_or_paused() -> void:
	await _open(ScreenSizes.LANDSCAPE[0])
	var clock: CoverClock = _main.get_node("CoverClock") as CoverClock
	_at(100, 0.0, clock)
	var start: int = clock.now_ms()
	_at(103, 0.0, clock)  # Three ticks of match time.
	assert_int(clock.now_ms() - start).is_between(floori(3.0 * TICK_MS), ceili(3.0 * TICK_MS))
	for cover: HudState.Unfold in [HudState.Unfold.RADAR, HudState.Unfold.PAUSE]:
		_feed.state.open(cover)
		var held: int = clock.now_ms()
		_at(_runner.snapshot.tick + 6, 0.5, clock)
		assert_int(clock.now_ms()).override_failure_message(str(cover)).is_equal(held)
		_feed.state.close(cover)
		_at(_runner.snapshot.tick + 1, 0.5, clock)  # The covered time is not made up.
		_runner.paused = true  # Resume let it run; this suite moves time by hand.
		assert_int(clock.now_ms() - held).override_failure_message(str(cover)).is_between(
			floori(TICK_MS), ceili(TICK_MS)
		)  # Whole ms of 66.7.
	_feed.state.open(HudState.Unfold.DRAWER)  # A partial cover: the battle goes on behind it.
	var drawer: int = clock.now_ms()
	_at(_runner.snapshot.tick + 3, 0.5, clock)  # The loop left alpha at 0.5: three whole ticks.
	assert_int(clock.now_ms() - drawer).is_between(floori(3.0 * TICK_MS) - 1, ceili(3.0 * TICK_MS))
	_feed.state.close(HudState.Unfold.DRAWER)
	_runner.paused = true
	var paused: int = clock.now_ms()
	for _frame: int in 5:
		_runner._process(0.1)  # A paused runner plays no tick and keeps its alpha.
		clock.step()
	assert_int(clock.now_ms()).is_equal(paused)


func test_the_clock_goes_on_over_a_new_match_and_never_goes_back() -> void:
	await _open(ScreenSizes.LANDSCAPE[0])
	var clock: CoverClock = _main.get_node("CoverClock") as CoverClock
	_at(400, 0.0, clock)
	var before: int = clock.now_ms()
	_runner.snapshot.match_serial += 1  # A new match starts at a low tick.
	_at(2, 0.0, clock)
	assert_int(clock.now_ms()).is_equal(before)
	_at(3, 0.0, clock)
	assert_int(clock.now_ms() - before).is_between(floori(TICK_MS), ceili(TICK_MS))
	# A new match whose first time is above the old one's: no jump of the difference either.
	var later: int = clock.now_ms()
	_runner.snapshot.match_serial += 1
	_at(50, 0.0, clock)
	assert_int(clock.now_ms()).is_equal(later)
	# A step back (a resume) is not counted twice: back one tick, then on to where it was.
	_at(60, 0.0, clock)
	var high: int = clock.now_ms()
	_at(59, 0.0, clock)
	_at(60, 0.0, clock)
	assert_int(clock.now_ms()).is_equal(high)


func test_every_feedback_layer_of_the_match_reads_the_cover_clock() -> void:
	await _open(ScreenSizes.LANDSCAPE[0])
	var clock: CoverClock = _main.get_node("CoverClock") as CoverClock
	var marks: MoveMarkerLayer = _main.get_node("MarkerLayer") as MoveMarkerLayer
	var deploys: DeployMarkerLayer = _main.get_node("DeployMarkerLayer") as DeployMarkerLayer
	assert_object(marks.cover_clock).is_same(clock)
	assert_object(deploys.cover_clock).is_same(clock)
	assert_object(_cues.cover_clock).is_same(clock)
	assert_object(_toast.cover_clock).is_same(clock)
	assert_bool(marks.clock == Callable(clock, &"now_ms")).is_true()
	assert_bool(deploys.clock == Callable(clock, &"now_ms")).is_true()
	assert_int(clock.process_priority).is_less(_cues.process_priority)


## The reveal-warning rule: a cue raised just before the full map opens is still up when it folds,
## and then runs its time out.
func test_a_cue_does_not_run_out_behind_the_full_map() -> void:
	await _open(ScreenSizes.LANDSCAPE[0])
	var clock: CoverClock = _main.get_node("CoverClock") as CoverClock
	var life: float = float(_feed.state.settings.attack_toast_ms)
	_at(100, 0.0, clock)
	_cues._process(0.0)
	_hit(_unit, _far())
	assert_bool(_cues.active).is_true()
	_feed.state.open(HudState.Unfold.RADAR)
	for step: int in int(life / TICK_MS) * 3:  # Three cue lives behind the map.
		_at(_runner.snapshot.tick + 1, 0.0, clock)
		_cues._process(0.0)
	assert_bool(_cues.active).is_true()
	_feed.state.close(HudState.Unfold.RADAR)
	var left: float = _cues.remaining_ms()
	assert_float(left).is_greater(life - TICK_MS * 2.0)
	for step: int in int(ceilf(left / TICK_MS)) + 1:
		_at(_runner.snapshot.tick + 1, 0.0, clock)
		_cues._process(0.0)
	assert_bool(_cues.active).is_false()


## The "Can't deploy here" notice freezes behind the full map and the pause menu too.
func test_the_toast_notice_freezes_while_covered() -> void:
	await _open(ScreenSizes.LANDSCAPE[0])
	var clock: CoverClock = _main.get_node("CoverClock") as CoverClock
	_at(100, 0.0, clock)
	_toast.notice("Can't deploy here", 500.0)
	_toast._process(0.0)
	for cover: HudState.Unfold in [HudState.Unfold.RADAR, HudState.Unfold.PAUSE]:
		_feed.state.open(cover)
		for _step: int in 30:
			_at(_runner.snapshot.tick + 1, 0.0, clock)
			_toast._process(0.0)
		assert_bool(_toast.notice_active()).override_failure_message(str(cover)).is_true()
		_feed.state.close(cover)
	for _step: int in 9:  # 600 ms uncovered: past the 500.
		_at(_runner.snapshot.tick + 1, 0.0, clock)
		_toast._process(0.0)
	assert_bool(_toast.notice_active()).is_false()


## Puts the published snapshot at `tick` and `alpha` and steps `clock` (the runner stays paused).
func _at(tick: int, alpha: float, clock: CoverClock) -> void:
	_runner.snapshot.tick = tick
	_runner._micro_ticks = roundi(alpha * float(MatchRunner.MICRO_TICKS_PER_TICK))
	clock.step()
