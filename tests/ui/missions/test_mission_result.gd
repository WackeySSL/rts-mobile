extends GdUnitTestSuite
## The result screen after a mission (plan row P712, ADR 0056 section 14) on the real battle scene
## with the P701 rig's mission (five objectives, `hold` hidden) and a fake MenuFlow that names the
## mission: the objectives replace the units table, the stars show after a win (lit, "2/3", NEW on
## the one earned first now), the rescued count shows and the delivered one does not at 0; NEXT
## MISSION shows only while the flow names a next mission and starts it once; RETRY restarts and
## MISSIONS leaves to the Missions screen. A loss shows no stars and no NEXT MISSION; a skirmish
## keeps its table and its words. At the six sizes every button is at least 48 dp and on screen.

const MatchRig: GDScript = preload("res://tests/ui/support/match_rig.gd")
const MenuRig: GDScript = preload("res://tests/support/menu_rig.gd")
const Rig: GDScript = preload("res://tests/sim/mission/mission_rig.gd")
const ScreenSizes: GDScript = preload("res://tests/support/screen_sizes.gd")
const FakeFlow: GDScript = preload("res://tests/ui/support/fake_menu_flow.gd")
const FakeProgression: GDScript = preload("res://tests/ui/support/fake_progression.gd")
const FakeAudio: GDScript = preload("res://tests/ui/support/fake_audio.gd")
const MIN_DP: float = 48.0
const TOLERANCE_PX: float = 0.5

var _window_size_before: Vector2i
var _main: Node
var _flow: FakeFlow
var _progression: FakeProgression
var _audio: FakeAudio


func before() -> void:
	_window_size_before = get_window().size


func after() -> void:
	get_window().size = _window_size_before


func before_test() -> void:
	MenuRig.begin()


func after_test() -> void:
	MenuRig.end()
	UiScale.clear_override()
	CommandQueue.clear()
	get_window().size = _window_size_before
	_free_fakes()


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
	assert_str(lines[0]).contains("mission.test.kill")
	assert_str(lines[2]).starts_with("BONUS · ")
	assert_array([mission.star_lit(0), mission.star_lit(1), mission.star_lit(2)]).is_equal(
		[true, true, false]
	)
	assert_array([mission.star_new(0), mission.star_new(1), mission.star_new(2)]).is_equal(
		[false, true, false]
	)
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


## At the six sizes after a win: every visible button at least 48 dp and inside the window.
func test_the_buttons_are_large_and_on_screen_at_six_sizes() -> void:
	for size: Vector2i in ScreenSizes.ALL:
		get_window().size = size
		await await_idle_frame()
		await _open(true)
		MatchRig.end(_main, [2])
		for i: int in 3:
			await await_idle_frame()
		var screen: ResultScreen = _screen()
		var shown: Rect2 = screen.get_viewport().get_visible_rect()
		for part: String in ["NextMissionButton", "PlayAgainButton", "BackButton"]:
			var button: Button = _button(screen, part)
			var rect: Rect2 = button.get_global_rect()
			var label: String = "%s %s" % [size, part]
			assert_bool(button.is_visible_in_tree()).override_failure_message(label).is_true()
			assert_float(rect.size.y).override_failure_message(label).is_greater_equal(
				UiScale.dp(MIN_DP) - TOLERANCE_PX
			)
			(
				assert_bool(shown.grow(TOLERANCE_PX).encloses(rect))
				. override_failure_message(label)
				. is_true()
			)
		_main.free()
		await await_idle_frame()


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
