extends GdUnitTestSuite
## P733: the rewarded retry on a lost mission's result, on the real battle scene with the P701
## rig's mission, the harness's AdService (fake mode) and a fake MenuFlow that names mission c1m1.
## A loss puts "RETRY WITH +500 CREDITS" (the AD mark, "No third star on this try") in the offer
## slot in place of Double XP, only while the ad is ready; a win or a skirmish never shows it. A
## tap grants in the reward callback (saved in the ads section) and then starts the mission once;
## a closed ad grants and starts nothing. An ad that loads late moves nothing under the finger, and
## at the six sizes the offer's button is at least 48 dp, inside the window and the safe area.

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
const LOSS: Array[int] = [1]
const WIN: Array[int] = [2]

var _window_size_before: Vector2i
var _main: Node
var _flow: FakeFlow
var _progression: FakeProgression
var _audio: FakeAudio
var _h: AdServiceHarness
var _service: Node
var _clock: int = 0


func before() -> void:
	_window_size_before = get_window().size


func after() -> void:
	UiStateGuard.restore(get_window(), _window_size_before)


func before_test() -> void:
	MenuRig.begin()
	_new_service()


func after_test() -> void:
	MenuRig.end()
	CommandQueue.clear()
	UiScale.clear_override()
	UiStateGuard.restore(get_window(), _window_size_before)
	_free_fakes()
	_h.dispose()


func _new_service() -> void:
	_h = AdServiceHarness.new()
	_service = auto_free(_h.make(true))
	add_child(_service)


func _free_fakes() -> void:
	for fake: Node in [_flow, _progression, _audio]:
		if is_instance_valid(fake):
			fake.free()
	_flow = null
	_progression = null
	_audio = null


## The battle scene on the rig's mission (or a skirmish setup), the screen wired to fakes and the
## harness's service.
func _open(mission: bool = true) -> void:
	_main = auto_free(await MatchRig.open(self, MatchRig.DERRICK, 1, _use_rig))
	var screen: ResultScreen = _screen()
	_free_fakes()
	_flow = FakeFlow.new()
	_flow.runner = _main.get_node("MatchRunner")
	_flow.setup = MatchSetup.new()
	if mission:
		_flow.setup.mission_id = &"c1m1"
		_flow.mission = MissionDef.new()
		_flow.mission.id = &"c1m1"
	_flow.summary = MatchSummary.new()
	_progression = FakeProgression.new()
	_audio = FakeAudio.new()
	screen.flow = _flow
	screen.progression = _progression
	screen.audio = _audio
	screen.rank_xp = PackedInt32Array([0, 100, 250, 500])
	screen.retry_factory = func() -> MissionRetryOffer:
		var made: MissionRetryOffer = MissionRetryOffer.new()
		made.use_service(_service)
		made.now_ms = func() -> int: return _clock
		return made
	screen.offer.use_service(_service)


static func _use_rig(main: Node) -> void:
	(main.get_node("MatchRunner") as MatchRunner).scenario = Rig.scenario()


func _screen() -> ResultScreen:
	return _main.get_node("Hud/ResultScreen")


func _retry() -> MissionRetryOffer:
	return _screen().retry_offer


func _offer_button() -> Button:
	return _retry().get_node("OfferButton") as Button


func _ledger() -> AdLedger:
	return _service._ledger


## A tap after the arm delay.
func _press() -> void:
	_clock += AdsSettingsDef.load_default().reward_arm_ms
	_offer_button().pressed.emit()


func test_a_loss_offers_the_retry_in_place_of_double_xp() -> void:
	await _open()
	MatchRig.end(_main, LOSS)
	var slot: OfferSlot = _screen().find_child("OfferSlot", true, false)
	assert_object(_retry().get_parent()).is_same(slot)
	assert_object(_screen().offer).is_null()  # Freed: never kept out of the tree.
	assert_int(slot.get_child_count()).is_equal(1)
	assert_bool(_retry().is_offered()).is_true()
	assert_str(_offer_button().text).is_equal("RETRY WITH +500 CREDITS")
	assert_str((_retry().find_child("AdMark", true, false) as Label).text).is_equal("AD ·")
	var note: Label = _retry().find_child("Note", true, false)
	assert_str(note.text).is_equal("No third star on this try")
	assert_float(_offer_button().get_global_rect().size.y).is_greater_equal(
		UiScale.dp(MIN_DP) - TOLERANCE_PX
	)


func test_a_win_and_a_skirmish_loss_never_offer_it() -> void:
	await _open()
	MatchRig.end(_main, WIN)
	assert_object(_retry()).is_null()  # Never made for a win.
	assert_object(_screen().offer.get_parent()).is_not_null()
	_main.free()
	CommandQueue.clear()
	await _open(false)
	MatchRig.end(_main, LOSS)
	assert_object(_retry()).is_null()


func test_a_tap_grants_in_the_callback_and_starts_the_mission_once() -> void:
	await _open()
	MatchRig.end(_main, LOSS)
	var saved_in_callback: Array[StringName] = []
	_retry().granted.connect(func() -> void: saved_in_callback.append(_ledger().retry_mission))
	_press()
	_press()  # A second tap while the ad runs does nothing.
	await AdServiceHarness.frames(3)
	assert_array(saved_in_callback).is_equal([&"c1m1"])
	assert_str(String(_h.save_service().get_section(&"ads").get("retry_mission", ""))).is_equal(
		"c1m1"
	)
	assert_array(_flow.started).is_equal([&"c1m1"])
	assert_array(_flow.rewarded_starts).is_equal([true])  # No interstitial after the ad.
	assert_bool(_retry().is_offered()).is_false()
	assert_bool((_screen().find_child("BackButton", true, false) as Button).disabled).is_true()
	_flow.release.emit()
	await await_idle_frame()
	assert_bool((_screen().find_child("BackButton", true, false) as Button).disabled).is_false()


func test_a_closed_ad_grants_and_starts_nothing() -> void:
	await _open()
	MatchRig.end(_main, LOSS)
	AdServiceHarness.fake(_service).grant_reward = false
	_press()
	await AdServiceHarness.frames(3)
	assert_str(String(_ledger().retry_mission)).is_empty()
	assert_array(_flow.started).is_empty()
	assert_bool(_retry().is_offered()).is_true()


func test_no_ad_no_button_and_a_late_ad_moves_nothing() -> void:
	await _open()
	AdServiceHarness.fake(_service).fill = false
	MatchRig.end(_main, LOSS)
	await await_idle_frame()
	assert_bool(_retry().is_offered()).is_false()
	assert_bool(_retry().is_visible_in_tree()).is_true()  # The space is held.
	var again: Control = _screen().find_child("PlayAgainButton", true, false)
	var before: Rect2 = again.get_global_rect()
	_press()
	await await_idle_frame()
	assert_str(String(_ledger().retry_mission)).is_empty()  # A tap on the hidden button: nothing.
	AdServiceHarness.fake(_service).fill = true
	_h.clock_ms += 60000
	_retry().refresh()
	await await_idle_frame()
	assert_bool(_retry().is_offered()).is_true()
	assert_that(again.get_global_rect()).is_equal(before)


## Both orientations at the six sizes: the panel inside the safe area; the offer's button, RETRY and
## MISSIONS at least 48 dp and inside the window.
func test_the_offer_fits_at_six_sizes() -> void:
	for size: Vector2i in ScreenSizes.ALL:
		var profile: UiMetrics = _profile(size)
		UiScale.set_override(profile)
		get_window().size = profile.window_size
		await await_idle_frame()
		await _open()
		MatchRig.end(_main, LOSS)
		for i: int in 3:
			await await_idle_frame()
		var label: String = str(size)
		var screen: ResultScreen = _screen()
		var shown: Rect2 = screen.get_viewport().get_visible_rect()
		var safe: Rect2 = SafeAreaMargin.rect_inside(shown, SafeAreaMargin.DEFAULT_MARGIN_DP)
		var panel: Rect2 = screen.panel.get_global_rect()
		(
			assert_bool(safe.grow(TOLERANCE_PX).encloses(panel))
			. override_failure_message(label)
			. is_true()
		)
		assert_bool(_retry().is_offered()).override_failure_message(label).is_true()
		for button: Button in [
			_offer_button(),
			screen.find_child("PlayAgainButton", true, false) as Button,
			screen.find_child("BackButton", true, false) as Button,
		]:
			var rect: Rect2 = button.get_global_rect()
			var which: String = "%s %s" % [label, button.name]
			assert_float(rect.size.y).override_failure_message(which).is_greater_equal(
				UiScale.dp(MIN_DP) - TOLERANCE_PX
			)
			(
				assert_bool(shown.grow(TOLERANCE_PX).encloses(rect))
				. override_failure_message(which)
				. is_true()
			)
		_main.free()
		CommandQueue.clear()
		await await_idle_frame()


func _profile(size: Vector2i) -> UiMetrics:
	for profiles: Dictionary[StringName, UiMetrics] in [UiProfiles.all(), UiProfiles.portrait()]:
		for profile_name: StringName in profiles:
			if profiles[profile_name].window_size == size:
				return profiles[profile_name]
	return null
