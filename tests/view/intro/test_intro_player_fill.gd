extends GdUnitTestSuite
## P898 (Michael, 2026-12-14: no loading bar to see when the game opens): the bar's shown fill and
## its percentage. On the real settings (the rig's `fill_rule`): the shown value never runs ahead
## of `progress()`, takes at least `bar_min_fill_ms` from 0 to 100 %, and the full bar holds
## `bar_hold_ms` before the open-out, so a load that is done at once still shows the bar run. A tap
## skips the wait. The label reads the shown value as a whole percentage.

const MENU_PATH: String = "res://scenes/menu/main_menu.tscn"
const SETTINGS_PATH: String = "res://data/intro_settings.tres"
const ScreenSizes: GDScript = preload("res://tests/support/screen_sizes.gd")

var _rig: IntroRig = IntroRig.new()
var _size: Vector2 = Vector2(ScreenSizes.ALL[0])


func before_test() -> void:
	_rig.setup(self, load(MENU_PATH) as PackedScene, _size)


func after_test() -> void:
	_rig.teardown(self)


func _player() -> IntroPlayer:
	return _rig.make(self, _size, false, false, Callable(), true)


func test_the_settings_give_a_visible_bar_and_a_minimum_fill() -> void:
	var settings: IntroSettings = load(SETTINGS_PATH) as IntroSettings
	assert_int(settings.bar_rect.size.y).is_greater_equal(12)  # About 9 dp on a 1080x2400 phone.
	assert_int(settings.bar_min_fill_ms).is_equal(1200)
	assert_int(settings.bar_hold_ms).is_equal(200)
	# The label stands above the bar, the bar above the wordmark, none overlapping.
	assert_int(settings.bar_label_rect.end.y).is_less_equal(settings.bar_rect.position.y)
	assert_int(settings.bar_rect.end.y).is_less_equal(settings.keyart_wordmark_rect.position.y)


func test_shown_never_runs_ahead_of_the_progress_or_the_clock() -> void:
	assert_float(IntroPlayer.shown_at(1.0, 0, 1200)).is_equal(0.0)
	assert_float(IntroPlayer.shown_at(1.0, 600, 1200)).is_equal(0.5)
	assert_float(IntroPlayer.shown_at(0.3, 600, 1200)).is_equal(0.3)
	assert_float(IntroPlayer.shown_at(1.0, 1200, 1200)).is_equal(1.0)
	assert_float(IntroPlayer.shown_at(0.7, 5000, 1200)).is_equal(0.7)
	assert_float(IntroPlayer.shown_at(0.4, 10, 0)).is_equal(0.4)  # No minimum: the real value.


func test_a_load_done_at_once_still_runs_the_bar_and_holds_it_full() -> void:
	var player: IntroPlayer = _player()
	var full: float = float(player.settings.bar_rect.size.x)
	_rig.loader.finish()
	_rig.at(player, 0)
	assert_float(player.bar_fill.size.x).is_equal(0.0)
	assert_str(player.bar_label.text).is_equal("0 %")
	_rig.at(player, 504)
	assert_float(player.bar_fill.size.x).is_equal_approx(full * 0.42, 0.001)
	assert_str(player.bar_label.text).is_equal("42 %")
	assert_int(player.phase).is_equal(IntroPlayer.Phase.DRIVE)  # Past min_ms, not yet full.
	_rig.at(player, 1199)
	assert_str(player.bar_label.text).is_equal("99 %")
	_rig.at(player, 1200)
	assert_float(player.bar_fill.size.x).is_equal(full)
	assert_str(player.bar_label.text).is_equal("100 %")
	_rig.at(player, 1399)
	assert_int(player.phase).is_equal(IntroPlayer.Phase.DRIVE)  # The full bar holds.
	_rig.at(player, 1400)
	assert_int(player.phase).is_equal(IntroPlayer.Phase.OPEN)


func test_a_slow_load_shows_its_own_progress() -> void:
	var player: IntroPlayer = _player()
	_rig.at(player, 0)
	_rig.at(player, 2000)
	assert_float(player.shown).is_equal(player.progress())
	assert_float(player.shown).is_less(1.0)
	_rig.loader.finish()
	_rig.at(player, 2001)
	assert_float(player.shown).is_equal(1.0)
	_rig.at(player, 2200)
	assert_int(player.phase).is_equal(IntroPlayer.Phase.DRIVE)  # Held 199 ms.
	_rig.at(player, 2201)
	assert_int(player.phase).is_equal(IntroPlayer.Phase.OPEN)


func test_a_tap_after_loading_skips_the_fill_and_the_hold() -> void:
	var player: IntroPlayer = _player()
	_rig.loader.finish()
	_rig.at(player, 0)
	_rig.at(player, 100)
	player.skip()
	_rig.at(player, 101)
	assert_int(player.phase).is_equal(IntroPlayer.Phase.OPEN)
	assert_str(player.bar_label.text).is_equal("100 %")


func test_the_label_fades_with_the_bar_in_the_open_out() -> void:
	var player: IntroPlayer = _player()
	_rig.loader.finish()
	_rig.at(player, 0)
	_rig.at(player, 1200)
	_rig.at(player, 1400)
	_rig.at(player, 1600)  # Half of the 400 ms open-out: the bar is gone after its first 40 %.
	assert_float(player.bar_label.modulate.a).is_equal(player.bar_fill.modulate.a)
	assert_float(player.bar_label.modulate.a).is_equal(0.0)


## Only the theme names a font (plan row P118): the percentage hides until the UI theme has loaded,
## then shows in the theme's `bar_label_type` face.
func test_the_percentage_shows_in_the_theme_face_once_the_theme_has_loaded() -> void:
	var player: IntroPlayer = _player()
	assert_bool(player.settings.load_paths.has(player.settings.ui_theme_path)).is_true()
	_rig.at(player, 0)
	assert_bool(player.bar_label.visible).is_false()
	_rig.at(player, 100)
	assert_bool(player.bar_label.visible).is_false()  # The theme is still loading.
	_rig.loader.states[player.settings.ui_theme_path] = IntroLoader.State.LOADED
	_rig.at(player, 200)
	assert_bool(player.bar_label.visible).is_true()
	var ui: Theme = load(player.settings.ui_theme_path) as Theme
	var face: Font = ui.get_font(&"font", player.settings.bar_label_type)
	assert_object(player.bar_label.label_settings.font).is_same(face)
	assert_str(player.bar_label.text).is_equal("16 %")


## The UI theme is the intro's one extra load: `ui_theme_path` is `load_paths[0]` in the shipped
## settings and in the defaults, so the label's face never waits on a path the intro does not load.
func test_the_ui_theme_is_the_first_of_the_loads() -> void:
	var shipped: IntroSettings = load(SETTINGS_PATH) as IntroSettings
	for settings: IntroSettings in [shipped, IntroSettings.new()]:
		assert_bool(settings.load_paths.is_empty()).is_false()
		assert_str(settings.ui_theme_path).is_equal(settings.load_paths[0])


## On the real settings a tap before the loads ends the motion but not the wait: the open-out
## starts on the first step after they are done (no fill or hold after the tap).
func test_a_tap_before_the_loads_still_waits_for_them() -> void:
	var player: IntroPlayer = _player()
	_rig.at(player, 0)
	_rig.at(player, 100)
	player.skip()
	_rig.at(player, 101)
	assert_int(player.phase).is_equal(IntroPlayer.Phase.SETTLED)
	_rig.at(player, 5000)
	assert_int(player.phase).is_equal(IntroPlayer.Phase.SETTLED)  # Still loading.
	_rig.loader.finish()
	_rig.at(player, 5001)
	assert_int(player.phase).is_equal(IntroPlayer.Phase.OPEN)


## A theme that fails to load leaves the percentage hidden (there is no face for it) while the bar
## still runs, and the intro opens out as usual: a failed load counts as done.
func test_the_label_stays_hidden_when_the_theme_load_fails() -> void:
	var player: IntroPlayer = _player()
	_rig.loader.finish()
	_rig.loader.states[player.settings.ui_theme_path] = IntroLoader.State.FAILED
	_rig.at(player, 0)
	_rig.at(player, 600)
	assert_bool(player.bar_label.visible).is_false()
	assert_float(player.shown).is_greater(0.0)
	_rig.at(player, 1200)
	_rig.at(player, 1400)
	assert_bool(player.bar_label.visible).is_false()
	assert_int(player.phase).is_equal(IntroPlayer.Phase.OPEN)
