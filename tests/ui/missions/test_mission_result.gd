extends GdUnitTestSuite
## The result screen after a mission (plan row P712, ADR 0056 section 14) on the real battle scene
## with the P701 rig's mission (five objectives, `hold` hidden) and a fake MenuFlow that names the
## mission: the objectives replace the units table, the stars show after a win ("STARS 2/3 +1
## NEW" and one line per star with its state word, P670), the rescued count shows and the
## delivered one does not at 0; NEXT MISSION shows only while the flow names a next mission and
## starts it once; RETRY restarts and MISSIONS leaves to the Missions screen. A loss shows no
## stars and no NEXT MISSION; a skirmish keeps its table and its words. At the six sizes every
## button is at least 48 dp and on screen.

const MatchRig: GDScript = preload("res://tests/ui/support/match_rig.gd")
const MenuRig: GDScript = preload("res://tests/support/menu_rig.gd")
const Rig: GDScript = preload("res://tests/sim/mission/mission_rig.gd")
const ScreenSizes: GDScript = preload("res://tests/support/screen_sizes.gd")
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const FakeFlow: GDScript = preload("res://tests/ui/support/fake_menu_flow.gd")
const FakeProgression: GDScript = preload("res://tests/ui/support/fake_progression.gd")
const FakeAudio: GDScript = preload("res://tests/ui/support/fake_audio.gd")
const UiStateGuard: GDScript = preload("res://tests/support/ui_state_guard.gd")
const MIN_DP: float = 48.0
const TOLERANCE_PX: float = 0.5

var _window_size_before: Vector2i
var _main: Node
var _flow: FakeFlow
var _progression: FakeProgression
var _audio: FakeAudio
var _words: Translation  ## Real-length words for the rig's keys, for the layout case.


func before() -> void:
	_window_size_before = get_window().size


func after() -> void:
	UiStateGuard.restore(get_window(), _window_size_before)


func before_test() -> void:
	MenuRig.begin()


func after_test() -> void:
	MenuRig.end()
	CommandQueue.clear()
	UiStateGuard.restore(get_window(), _window_size_before)
	_free_fakes()
	if _words != null:
		TranslationServer.remove_translation(_words)
		_words = null


func _free_fakes() -> void:
	if is_instance_valid(_flow):
		_flow.free()
	if is_instance_valid(_progression):
		_progression.free()
	if is_instance_valid(_audio):
		_audio.free()
	_flow = null
	_progression = null
	_audio = null


## A win with a star earned before and one new now, two captives rescued, and a next mission.
func test_a_win_shows_the_objectives_the_stars_and_next_mission() -> void:
	await _open(true)
	MatchRig.end(_main, [2])
	var screen: ResultScreen = _screen()
	var mission: MissionResult = screen.find_child("MissionResult", true, false)
	assert_str(screen._title.text).is_equal("VICTORY")
	assert_bool(mission.visible).is_true()
	assert_bool(screen._grid.visible).is_false()
	var lines: PackedStringArray = mission.objective_lines()
	assert_int(lines.size()).is_equal(4)  # `hold` is hidden.
	# Still open at the end, its target (the power plant) never seen: no count shows (fog).
	assert_str(lines[0]).is_equal("MISSED · mission.test.kill")
	assert_str(lines[1]).is_equal("DONE · mission.test.keep")  # A FAIL objective held to the end.
	assert_str(lines[2]).is_equal("BONUS · MISSED · mission.test.visit · Points 0 of 2")
	assert_str(lines[3]).is_equal("DONE · mission.test.collect")
	assert_array([mission.star_lit(0), mission.star_lit(1), mission.star_lit(2)]).is_equal(
		[true, true, false]
	)
	assert_str(mission.star_line(MissionResult.Star.WIN)).is_equal("DONE · Win")
	assert_str(mission.star_line(MissionResult.Star.BONUS)).is_equal("DONE · All bonus goals")
	assert_str(mission.star_line(MissionResult.Star.PAR)).is_equal("MISSED · Par 3:00 · you 3:21")
	assert_str(mission.new_stars_text()).is_equal("+1 NEW")
	assert_str(mission.star_count_text()).is_equal("2/3")
	assert_bool((mission.find_child("Rescued", true, false) as Label).visible).is_true()
	assert_str((mission.find_child("Rescued", true, false) as Label).text).is_equal("Rescued 2")
	assert_bool((mission.find_child("Delivered", true, false) as Label).visible).is_false()
	var next: Button = screen.find_child("NextMissionButton", true, false)
	assert_bool(next.visible).is_true()
	assert_str(next.text).is_equal("NEXT MISSION")
	assert_str(_button(screen, "PlayAgainButton").text).is_equal("RETRY")
	assert_str(_button(screen, "BackButton").text).is_equal("MISSIONS")
	next.pressed.emit()
	next.pressed.emit()  # A second tap while it starts does nothing.
	assert_array(_flow.started).is_equal([&"c1m2"])
	assert_bool(_button(screen, "BackButton").disabled).is_true()
	_flow.release.emit()
	await await_idle_frame()
	assert_bool(next.disabled).is_false()


## A replay that earns no new star pays 0 XP (ADR 0056, P707): the stars show, the XP box does not.
func test_a_replay_with_no_new_star_shows_the_stars_and_no_xp() -> void:
	await _open(true)
	_flow.award.base_xp = 0
	_flow.award.new_stars = 0
	MatchRig.end(_main, [2])
	await await_idle_frame()
	var screen: ResultScreen = _screen()
	var mission: MissionResult = screen.find_child("MissionResult", true, false)
	assert_bool((mission.find_child("Stars", true, false) as Control).visible).is_true()
	assert_str(mission.star_count_text()).is_equal("2/3")
	assert_str(mission.new_stars_text()).is_equal("")
	assert_bool((screen.find_child("XpBox", true, false) as Control).visible).is_false()


## The last mission of a chapter: no NEXT MISSION; RETRY restarts, MISSIONS leaves to the list.
func test_retry_and_missions_and_no_next_after_the_last_mission() -> void:
	await _open(true)
	_flow.next = null
	MatchRig.end(_main, [2])
	var screen: ResultScreen = _screen()
	assert_bool((screen.find_child("NextMissionButton", true, false) as Button).visible).is_false()
	_button(screen, "PlayAgainButton").pressed.emit()
	assert_int(_flow.restarts).is_equal(1)
	_flow.release.emit()
	await await_idle_frame()
	_button(screen, "BackButton").pressed.emit()
	assert_str(_flow.last_screen).is_equal(String(MenuRoutes.MISSIONS))
	_flow.release.emit()


## Within the par the third line is DONE with the player's time; a try with the rewarded credits
## cannot earn it and says so in place of the time (P670): Michael's lines, never colour alone.
func test_the_par_line_reads_the_time_or_the_assisted_retry() -> void:
	await _open(true)
	_flow.summary.ticks = 2700
	_flow.award.stars = 3
	_flow.award.new_stars = 2
	MatchRig.end(_main, [2])
	var mission: MissionResult = _screen().find_child("MissionResult", true, false)
	assert_bool(mission.star_lit(MissionResult.Star.PAR)).is_true()
	assert_str(mission.star_line(MissionResult.Star.PAR)).is_equal("DONE · Par 3:00 · you 3:00")
	assert_str(mission.star_count_text()).is_equal("3/3")
	assert_str(mission.new_stars_text()).is_equal("+2 NEW")
	_flow.summary.assisted = true
	_flow.award.stars = 2
	_screen()._show_xp()
	assert_bool(mission.star_lit(MissionResult.Star.PAR)).is_false()
	var credits: int = AdsSettingsDef.load_default().reward_retry_credits
	assert_str(mission.star_line(MissionResult.Star.PAR)).is_equal(
		"MISSED · Par 3:00 · +%d retry" % credits
	)


## A mission with no par has no par line; the other two stay.
func test_no_par_no_par_line() -> void:
	await _open(true)
	_flow.mission.par_ticks = 0
	MatchRig.end(_main, [2])
	var mission: MissionResult = _screen().find_child("MissionResult", true, false)
	assert_str(mission.star_line(MissionResult.Star.PAR)).is_equal("")
	assert_str(mission.star_line(MissionResult.Star.WIN)).is_equal("DONE · Win")


## Every line stands right of its glyph (P670). An objective's line wraps onto a second line and
## shows all of it, never cut at either end (NS22's look pass, Michael 2026-12-16), here with long
## words; a star's line runs and clips to its own rect, so it never slides under the glyph.
func test_a_long_line_wraps_or_runs_right_of_its_glyph() -> void:
	_long_words()
	await _open(true)
	MatchRig.end(_main, [2])
	await await_idle_frame()
	var mission: MissionResult = _screen().find_child("MissionResult", true, false)
	var goals: Array[Node] = mission.find_child("Objectives", true, false).get_children()
	var stars: Array[Node] = mission.find_children("Star?", "HBoxContainer", true, false)
	assert_int(goals.size() + stars.size()).is_equal(7)
	var panel: Rect2 = _screen().panel.get_global_rect()
	var wrapped: int = 0
	for row: Node in goals:
		var glyph: Control = row.get_child(0) as Control
		var line: Label = row.get_child(1) as Label
		assert_int(line.autowrap_mode).is_not_equal(TextServer.AUTOWRAP_OFF)
		assert_int(line.get_visible_line_count()).is_equal(line.get_line_count())
		assert_float(line.get_global_rect().position.x).is_greater_equal(
			glyph.get_global_rect().end.x
		)
		assert_bool(panel.grow(TOLERANCE_PX).encloses(line.get_global_rect())).is_true()
		wrapped += 1 if line.get_line_count() > 1 else 0
	assert_int(wrapped).is_greater(0)  # The long words do wrap somewhere.
	for row: Node in stars:
		var glyph: Control = row.get_child(0) as Control
		var star_line: TickerLabel = row.get_child(1) as TickerLabel
		assert_bool(star_line.clip_contents).is_true()
		assert_float(star_line.get_global_rect().position.x).is_greater_equal(
			glyph.get_global_rect().end.x
		)


## A loss: DEFEAT, the objectives, no stars and no NEXT MISSION (a loss pays nothing: no award).
func test_a_loss_shows_no_stars_and_no_next() -> void:
	await _open(false)
	_flow.next = null  # MenuFlow names a next mission only after a win.
	MatchRig.end(_main, [1])
	var screen: ResultScreen = _screen()
	var mission: MissionResult = screen.find_child("MissionResult", true, false)
	assert_str(screen._title.text).is_equal("DEFEAT")
	assert_int(mission.objective_lines().size()).is_equal(4)
	assert_str(mission.star_count_text()).is_equal("")
	assert_bool((mission.find_child("Stars", true, false) as Control).visible).is_false()
	assert_bool((screen.find_child("NextMissionButton", true, false) as Button).visible).is_false()
	assert_str(_button(screen, "PlayAgainButton").text).is_equal("RETRY")


## A skirmish keeps the units table, PLAY AGAIN and BACK.
func test_a_skirmish_keeps_its_table_and_words() -> void:
	await _open(true)
	_flow.setup = MatchSetup.new()
	MatchRig.end(_main, [2])
	var screen: ResultScreen = _screen()
	assert_bool(screen._grid.visible).is_true()
	assert_bool((screen.find_child("MissionResult", true, false) as Control).visible).is_false()
	assert_str(_button(screen, "PlayAgainButton").text).is_equal("PLAY AGAIN")
	assert_str(_button(screen, "BackButton").text).is_equal("BACK")


## At the six sizes, after a win and after a loss: the panel stands inside the safe area and
## nothing scrolls; every objective line is at least 30 % of the panel wide (a narrow column wraps
## into a tall panel); every visible button is at least 48 dp and inside the window.
func test_the_panel_fits_at_six_sizes_after_a_win_and_a_loss() -> void:
	_long_words()
	for win: bool in [true, false]:
		for size: Vector2i in ScreenSizes.ALL:
			var profile: UiMetrics = _profile(size)  # The phone's own dp, as on the device.
			UiScale.set_override(profile)
			get_window().size = profile.window_size
			await await_idle_frame()
			await _open(win)
			if not win:
				_flow.next = null
			MatchRig.end(_main, [2 if win else 1])
			for i: int in 3:
				await await_idle_frame()
			_assert_fits("%s %s" % [size, "win" if win else "loss"], win)
			_main.free()
			await await_idle_frame()


## The rig's objective keys with words as long as a real mission's (6 to 8 words).
func _long_words() -> void:
	_words = Translation.new()
	_words.locale = TranslationServer.get_locale()
	_words.add_message(&"mission.test.kill", "Destroy the power plant by the river")
	_words.add_message(&"mission.test.keep", "Keep at least one rifle squad alive")
	_words.add_message(&"mission.test.visit", "Visit both points with a rifle squad")
	_words.add_message(&"mission.test.collect", "Destroy every enemy building on the map")
	TranslationServer.add_translation(_words)


func _profile(size: Vector2i) -> UiMetrics:
	for profiles: Dictionary[StringName, UiMetrics] in [UiProfiles.all(), UiProfiles.portrait()]:
		for profile_name: StringName in profiles:
			if profiles[profile_name].window_size == size:
				return profiles[profile_name]
	return null


func _assert_fits(label: String, win: bool) -> void:
	var screen: ResultScreen = _screen()
	var shown: Rect2 = screen.get_viewport().get_visible_rect()
	var safe: Rect2 = SafeAreaMargin.rect_inside(shown, SafeAreaMargin.DEFAULT_MARGIN_DP)
	var panel: Rect2 = screen.panel.get_global_rect()
	(
		assert_bool(safe.grow(TOLERANCE_PX).encloses(panel))
		. override_failure_message("%s panel %s safe %s" % [label, panel, safe])
		. is_true()
	)
	(
		assert_bool(screen._scroll.get_v_scroll_bar().visible)
		. override_failure_message(label)
		. is_false()
	)
	var mission: MissionResult = screen.find_child("MissionResult", true, false)
	for row: Node in mission.find_child("Objectives", true, false).get_children():
		var line: Label = row.get_child(1) as Label
		assert_float(line.size.x).override_failure_message(label).is_greater_equal(
			panel.size.x * 0.3
		)
	var buttons: Array[String] = ["PlayAgainButton", "BackButton"]
	if win:
		buttons.append("NextMissionButton")
		# NEXT MISSION shares the row of RETRY and MISSIONS in both orientations (NS21: its own
		# row upright did not fit the floor).
		var shared: bool = (
			_button(screen, "NextMissionButton").get_parent()
			== _button(screen, "PlayAgainButton").get_parent()
		)
		assert_bool(shared).override_failure_message(label).is_true()
	for part: String in buttons:
		var button: Button = _button(screen, part)
		var rect: Rect2 = button.get_global_rect()
		var which: String = "%s %s" % [label, part]
		assert_bool(button.is_visible_in_tree()).override_failure_message(which).is_true()
		assert_float(rect.size.y).override_failure_message(which).is_greater_equal(
			UiScale.dp(MIN_DP) - TOLERANCE_PX
		)
		(
			assert_bool(shown.grow(TOLERANCE_PX).encloses(rect))
			. override_failure_message(which)
			. is_true()
		)


## The battle scene on the rig's mission, the screen wired to fakes: the flow names mission
## `c1m1`, its next `c1m2`, and (for a win) an award of 2 stars, 1 new, and 2 rescued.
func _open(win: bool) -> void:
	_main = auto_free(await MatchRig.open(self, MatchRig.DERRICK, 1, _use_rig))
	var screen: ResultScreen = _screen()
	_free_fakes()
	_flow = FakeFlow.new()
	_flow.runner = _main.get_node("MatchRunner")
	_flow.setup = MatchSetup.new()
	_flow.setup.mission_id = &"c1m1"
	_flow.next = MissionDef.new()
	_flow.next.id = &"c1m2"
	_flow.summary = MatchSummary.new()
	_flow.summary.captives_rescued = 2
	_flow.summary.bonus_done = win
	_flow.summary.ticks = 3001  # 200.07 s: "3:21", over the par of 3:00.
	_flow.mission = MissionDef.new()
	_flow.mission.id = &"c1m1"
	_flow.mission.par_ticks = 2700
	if win:
		_flow.award = XpAward.new()
		_flow.award.base_xp = 150
		_flow.award.stars = 2
		_flow.award.new_stars = 1
	_progression = FakeProgression.new()
	_progression.total = 300
	_audio = FakeAudio.new()
	screen.flow = _flow
	screen.progression = _progression
	screen.audio = _audio
	screen.rank_xp = PackedInt32Array([0, 100, 250, 500])


static func _use_rig(main: Node) -> void:
	(main.get_node("MatchRunner") as MatchRunner).scenario = Rig.scenario()


func _screen() -> ResultScreen:
	return _main.get_node("Hud/ResultScreen")


func _button(screen: ResultScreen, node_name: String) -> Button:
	return screen.find_child(node_name, true, false) as Button
