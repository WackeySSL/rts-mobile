extends GdUnitTestSuite
## Row 275 (Michael, 2026-12-22: the loading percentage does not show in the APK): the bar runs from
## 0 to 100 % over the loads in plain sight, and only then may the consent form open; the menu opens
## after its answer. A start with no form is as fast as before. The player runs the real
## `AdService.ensure_consent` on the fake UMP with its drawn form, wired as `_ready` wires the
## autoload, on the real settings (1200 ms fill, 200 ms hold).

const MENU_PATH: String = "res://scenes/menu/main_menu.tscn"
const ScreenSizes: GDScript = preload("res://tests/support/screen_sizes.gd")
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const PrefsRig: GDScript = preload("res://tests/support/prefs_rig.gd")
const UiStateGuard: GDScript = preload("res://tests/support/ui_state_guard.gd")
const AdConsentSnapshot: GDScript = preload("res://tests/support/ad_consent_snapshot.gd")

var _rig: IntroRig = IntroRig.new()
var _h: AdServiceHarness
var _ads: Node
var _ump: FakeUmp
var _window_size_before: Vector2i
var _held_by: IntroPlayer = null
## The hand-over's real menu asks the AdService autoload for consent; put its answer back after.
var _consent: Dictionary[StringName, Variant] = {}


func before() -> void:
	_window_size_before = get_window().size


func before_test() -> void:
	PrefsRig.begin()
	_consent = AdConsentSnapshot.take()
	_h = AdServiceHarness.new()
	_ads = auto_free(_h.make(false))
	_ads.fake_auto_close = false  # The form is drawn and waits for its button.
	add_child(_ads)
	_ump = AdServiceHarness.ump(_ads)
	_ump.consent_required = true


func after_test() -> void:
	_ump.close_unchanged()
	_rig.teardown(self)
	_h.dispose()
	PrefsRig.end()
	AdConsentSnapshot.restore(_consent)
	UiStateGuard.restore(get_window(), _window_size_before)


func _player(size: Vector2i) -> IntroPlayer:
	for profiles: Dictionary[StringName, UiMetrics] in [UiProfiles.all(), UiProfiles.portrait()]:
		for profile: UiMetrics in profiles.values():
			if profile.window_size == size:
				UiScale.set_override(profile)
	get_window().size = size
	_rig.setup(self, load(MENU_PATH) as PackedScene, Vector2(size))
	var player: IntroPlayer = _rig.make(
		self, Vector2(size), false, false, _ensure_consent_held, true
	)
	player.set_process(false)  # Only `_rig.at` steps it.
	_held_by = player
	return player


## `begin` runs inside `_rig.make`, before the test holds the player: the hold reads it late.
func _ensure_consent_held() -> bool:
	_ads.consent_form_held = func() -> bool:
		return not is_instance_valid(_held_by) or _held_by.holds_form()
	return await _ads.ensure_consent()


func test_the_form_opens_only_once_the_bar_is_full_sideways() -> void:
	await _check_order(ScreenSizes.LANDSCAPE[0])


func test_the_form_opens_only_once_the_bar_is_full_upright() -> void:
	await _check_order(ScreenSizes.PORTRAIT[0])


func _check_order(size: Vector2i) -> void:
	var player: IntroPlayer = _player(size)
	_rig.loader.finish()
	assert_int(_ump.info_updates).is_equal(1)  # Asked at the first frame, as ever.
	for row: Array in [[0, "0 %"], [120, "10 %"], [600, "50 %"], [1200, "100 %"], [1399, "100 %"]]:
		_rig.at(player, row[0])
		await AdServiceHarness.frames(2)
		var label: String = "%s at %d ms" % [size, row[0]]
		assert_str(player.bar_label.text).override_failure_message(label).is_equal(row[1])
		assert_object(_form()).override_failure_message(label).is_null()
	assert_int(_ump.forms_shown).is_equal(0)
	_rig.at(player, 1400)
	await AdServiceHarness.frames(2)
	assert_object(_form()).is_not_null()
	# The picture, the full bar and the percentage hold still behind the form.
	var at: Vector2 = player.picture.position
	assert_int(player.phase).is_equal(IntroPlayer.Phase.SETTLED)
	_rig.at(player, 60000)
	await AdServiceHarness.frames(2)
	assert_vector(player.picture.position).is_equal(at)
	assert_float(player.shown).is_equal(1.0)
	assert_int(player.phase).is_equal(IntroPlayer.Phase.SETTLED)
	assert_int(AdServiceHarness.fake(_ads).initializations).is_equal(0)  # No ad before the answer.
	(_form().find_child("Accept", true, false) as Button).pressed.emit()
	await AdServiceHarness.frames(2)
	_rig.at(player, 60001)
	assert_int(player.phase).is_equal(IntroPlayer.Phase.OPEN)


func test_a_slow_load_keeps_the_form_waiting_and_its_deadline_does_not_cut_it() -> void:
	var player: IntroPlayer = _player(ScreenSizes.LANDSCAPE[0])
	_rig.at(player, 0)
	_rig.at(player, 20000)
	_h.clock_ms = AdServiceHarness.consent_timeout_ms(_ads) * 3
	await AdServiceHarness.frames(3)
	assert_object(_form()).is_null()
	assert_bool(player.consent_done()).is_false()
	_rig.loader.finish()
	_rig.at(player, 20001)
	await AdServiceHarness.frames(2)
	assert_object(_form()).is_null()  # Full, not yet held.
	_rig.at(player, 20201)
	await AdServiceHarness.frames(2)
	assert_object(_form()).is_not_null()


## A tap stops the motion; the bar goes on and no form opens under the finger.
func test_a_tap_while_the_bar_runs_does_not_bring_the_form_forward() -> void:
	var player: IntroPlayer = _player(ScreenSizes.LANDSCAPE[0])
	_rig.loader.finish()
	_rig.at(player, 0)
	_rig.at(player, 300)
	player.skip()
	_rig.at(player, 600)
	await AdServiceHarness.frames(2)
	assert_int(player.phase).is_equal(IntroPlayer.Phase.SETTLED)
	assert_str(player.bar_label.text).is_equal("50 %")
	assert_object(_form()).is_null()
	_rig.at(player, 1200)
	_rig.at(player, 1400)
	await AdServiceHarness.frames(2)
	assert_object(_form()).is_not_null()


## A player who taps on past the full bar does not answer a form that opens between two taps: it
## waits until the taps have been over for `form_quiet_ms`.
func test_the_form_waits_until_the_taps_have_stopped() -> void:
	var player: IntroPlayer = _player(ScreenSizes.PORTRAIT[0])
	_rig.loader.finish()
	for ms: int in range(0, 2101, 300):
		_rig.at(player, ms)
		player.skip()
		await AdServiceHarness.frames(2)
		assert_object(_form()).override_failure_message("%d ms" % ms).is_null()
	var quiet: int = player.settings.form_quiet_ms
	_rig.at(player, 2100 + quiet - 1)
	await AdServiceHarness.frames(2)
	assert_object(_form()).is_null()
	_rig.at(player, 2100 + quiet)
	await AdServiceHarness.frames(2)
	assert_object(_form()).is_not_null()


## With no form to show the open-out starts at the fill and the hold (1400 ms), not a step later,
## and a tap still opens the menu at once.
func test_a_start_with_no_form_takes_no_longer() -> void:
	_ump.consent_required = false
	var player: IntroPlayer = _player(ScreenSizes.LANDSCAPE[0])
	assert_bool(player.consent_done()).is_true()  # In the frame that asked.
	_rig.loader.finish()
	_rig.at(player, 0)
	_rig.at(player, 1200)
	_rig.at(player, 1399)
	assert_int(player.phase).is_equal(IntroPlayer.Phase.DRIVE)
	_rig.at(player, 1400)
	assert_int(player.phase).is_equal(IntroPlayer.Phase.OPEN)


## An answer that comes after the bar is full opens the menu at once: no second hold.
func test_a_late_answer_with_no_form_opens_the_menu_at_once() -> void:
	_ump.consent_required = false
	_ump.info_never_answers = true
	var player: IntroPlayer = _player(ScreenSizes.LANDSCAPE[0])
	_rig.loader.finish()
	_rig.at(player, 0)
	_rig.at(player, 1200)
	assert_str(player.bar_label.text).is_equal("100 %")  # The consent has no share of the bar.
	_rig.at(player, 2500)
	assert_int(player.phase).is_equal(IntroPlayer.Phase.DRIVE)
	_ump.answer_info()
	await AdServiceHarness.frames(2)
	_rig.at(player, 2501)
	assert_int(player.phase).is_equal(IntroPlayer.Phase.OPEN)


## The production wiring: `_ready` hands the autoload the hold of the player itself, and a player
## that left the tree holds nothing.
func test_ready_wires_the_autoloads_hold_to_the_player() -> void:
	var before: Callable = AdService.consent_form_held
	_rig.setup(self, load(MENU_PATH) as PackedScene, Vector2(ScreenSizes.LANDSCAPE[0]))
	var player: IntroPlayer = auto_free(IntroPlayer.new())
	player.clock = func() -> int: return _rig.now
	player.loader = _rig.loader
	player.host = _rig.host
	player.start_music = Callable()
	player.set_process(false)
	add_child(player)
	assert_bool(AdService.consent_form_held == player.holds_form).is_true()
	assert_bool(player.holds_form()).is_true()
	remove_child(player)
	assert_bool(player.holds_form()).is_false()
	AdService.consent_form_held = before


func _form() -> FakeConsentForm:
	for child: Node in _ads.get_children():
		if child is FakeConsentForm and not child.is_queued_for_deletion():
			return child as FakeConsentForm
	return null
